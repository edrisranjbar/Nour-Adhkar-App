import Foundation
import UIKit
import AuthenticationServices
import CryptoKit
import Security

extension Notification.Name {
    /// Posted after an import / iCloud pull / server sync rewrote the
    /// raw store in UserDefaults. `AppStore.Saved` is private and
    /// `AppStore` does not observe this yet, so in-memory state only
    /// picks the merged data up on next launch unless AppStore adds:
    /// `NotificationCenter.default.addObserver(forName: .nourStoreDidImport, ...) { _ in load() }`
    /// (see integration notes). The UI tells the user to relaunch.
    static let nourStoreDidImport = Notification.Name("nour.store.didImport")
}

enum SyncError: LocalizedError {
    case noLocalData
    case invalidFile
    case iCloudUnavailable
    case iCloudFileMissing
    case notSignedIn
    case googleNotConfigured
    case googleCancelled
    case server(status: Int, message: String?)
    case network

    var errorDescription: String? {
        switch self {
        case .noLocalData: return "هنوز داده‌ای برای خروجی گرفتن ثبت نشده است."
        case .invalidFile: return "این فایل، پشتیبان معتبر اذکار نور نیست."
        case .iCloudUnavailable:
            return "آی‌کلاد در دسترس نیست. از تنظیمات آیفون وارد حساب آی‌کلاد شوید و آی‌کلاد درایو را فعال کنید."
        case .iCloudFileMissing: return "پشتیبانی در آی‌کلاد پیدا نشد."
        case .notSignedIn: return "برای همگام‌سازی با سرور ابتدا وارد حساب شوید."
        case .googleNotConfigured:
            return "ورود با گوگل هنوز در این نسخه فعال نشده است. پشتیبان‌گیری با فایل و آی‌کلاد در دسترس است."
        case .googleCancelled: return "ورود با گوگل لغو شد."
        case .server(let status, let message):
            if let message, !message.isEmpty { return message }
            switch status {
            case 401, 403: return "نشست حساب پایان یافته است. دوباره وارد شوید."
            case 413: return "حجم داده برای همگام‌سازی بیش از حد مجاز است."
            case 429: return "درخواست‌های زیادی ارسال شده است. کمی صبر کنید."
            case 503: return "این روش ورود در حال حاضر روی سرور فعال نیست."
            default: return "سرور همگام‌سازی موقتاً در دسترس نیست. پیشرفت روی گوشی محفوظ است."
            }
        case .network: return "اتصال به سرور برقرار نشد. اینترنت را بررسی کنید؛ پیشرفت روی گوشی محفوظ است."
        }
    }
}

struct SyncSummary {
    var counts: Int
    var checklistDays: Int
    var favorites: Int
    var activityDays: Int
}

/// Progress export/import, iCloud backup, account sign-in and REST sync.
///
/// Android audit (edrisranjbar/Nour-Adhkar-App, via GitHub code search):
/// - `POST https://api.adhkar.ir/api/progress/sync` (Bearer JWT,
///   `{version:1, records:[{key,modified,device,deleted,value}]}` ->
///   `{records:[...]}`, 4 MB / 10,000-record bound, one 401 refresh
///   retry via `POST /api/auth/refresh`). Records are per-item
///   last-write-wins with deletion tombstones (`ProgressRecords.kt`);
///   snapshot keys are built in `ProgressSnapshot.kt`.
/// - Account: `POST /api/auth/google {id_token}` -> `{token,user}`;
///   email login/register/verify/reset endpoints also exist but
///   Android currently ships Google-only sign-in (`EmailSignInEnabled`
///   is false), so iOS mirrors Google-only.
/// - Other api.adhkar.ir endpoints (app-adhkar, app-articles,
///   scholars, app-version, event-countdown, app-inbox) are content,
///   not sync, and are handled elsewhere.
///
/// Because `AppStore.Saved` is private, everything here works on the
/// raw JSON stored under UserDefaults key `nour-store-v1` and posts
/// `.nourStoreDidImport` after rewriting it. Merge policy is
/// loss-averse: per-day adhkar counts take the max, checklist /
/// favorites / activity days / tasks union, qaza and tasbih counters
/// take the max, tasbih history unions; remaining settings take the
/// incoming value. Deletions therefore do not propagate through
/// file/iCloud/server union merges (Android tombstones are read but
/// not applied) — nothing is ever silently removed.
@MainActor
final class SyncService: NSObject {
    static let shared = SyncService()

    nonisolated static let storeKey = "nour-store-v1"
    nonisolated static let apiBase = "https://api.adhkar.ir/api"
    private static let iCloudEnabledKey = "nour.sync.icloudEnabled"
    private static let lastSyncKey = "nour.sync.lastSync"
    private static let deviceIDKey = "nour.sync.deviceID"
    private static let iCloudFileName = "nour-progress.json"

    private var authSession: ASWebAuthenticationSession?

    // MARK: - State

    nonisolated var iCloudEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: Self.iCloudEnabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.iCloudEnabledKey) }
    }

    nonisolated var lastSyncDate: Date? {
        get {
            let t = UserDefaults.standard.double(forKey: Self.lastSyncKey)
            return t > 0 ? Date(timeIntervalSince1970: t) : nil
        }
        set {
            UserDefaults.standard.set(newValue?.timeIntervalSince1970 ?? 0,
                                      forKey: Self.lastSyncKey)
        }
    }

    nonisolated var isSignedIn: Bool { Self.keychainToken() != nil }

    nonisolated var accountName: String { UserDefaults.standard.string(forKey: "nour.account.name") ?? "" }
    nonisolated var accountEmail: String { UserDefaults.standard.string(forKey: "nour.account.email") ?? "" }

    nonisolated var googleClientID: String? {
        let value = Bundle.main.object(forInfoDictionaryKey: "GoogleClientID") as? String
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }
    nonisolated var isGoogleConfigured: Bool { googleClientID != nil }

    // MARK: - Raw store access

    typealias JSONObject = [String: Any]

    static func currentStoreDict() -> JSONObject? {
        guard let data = UserDefaults.standard.data(forKey: storeKey),
              let obj = try? JSONSerialization.jsonObject(with: data),
              let dict = obj as? JSONObject else { return nil }
        return dict
    }

    private static func writeStoreDict(_ dict: JSONObject) throws {
        let data = try JSONSerialization.data(withJSONObject: dict, options: [.sortedKeys])
        UserDefaults.standard.set(data, forKey: storeKey)
        NotificationCenter.default.post(name: .nourStoreDidImport, object: nil)
    }

    private static let knownKeys: Set<String> = [
        "darkMode", "fontScale", "vibration", "sound", "notifications",
        "morningTime", "eveningTime", "kahfFriday", "onboarded",
        "hijriOffset", "language", "places", "activePlaceID",
        "adhanEnabled", "postPrayerReminder", "counts", "favorites",
        "checklist", "personalTasks", "tasbihDhikr", "tasbihCount",
        "customDhikrs", "tasbihHistory", "qazaTotal", "qazaDone",
        "activityDays",
    ]

    // MARK: - Export / import (file share)

    /// Envelope wrapping the raw store so future formats can evolve;
    /// import also accepts a bare store object.
    func exportData() throws -> Data {
        guard let store = Self.currentStoreDict() else { throw SyncError.noLocalData }
        let formatter = ISO8601DateFormatter()
        let envelope: JSONObject = [
            "format": "nour-progress",
            "version": 1,
            "exportedAt": formatter.string(from: Date()),
            "store": store,
        ]
        return try JSONSerialization.data(withJSONObject: envelope,
                                          options: [.prettyPrinted, .sortedKeys])
    }

    /// Writes the export to a shareable temporary file.
    func makeExportFile() throws -> URL {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmm"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("nour-progress-\(formatter.string(from: Date())).json")
        try exportData().write(to: url, options: [.atomic])
        return url
    }

    @discardableResult
    func importData(_ data: Data) throws -> SyncSummary {
        guard let obj = try? JSONSerialization.jsonObject(with: data),
              let dict = obj as? JSONObject else { throw SyncError.invalidFile }
        let incoming: JSONObject
        if let store = dict["store"] as? JSONObject {
            incoming = store
        } else {
            incoming = dict
        }
        guard !Self.knownKeys.isDisjoint(with: incoming.keys) else {
            throw SyncError.invalidFile
        }
        let merged = Self.merge(local: Self.currentStoreDict() ?? [:], incoming: incoming)
        try Self.writeStoreDict(merged)
        lastSyncDate = Date()
        return Self.summary(of: merged)
    }

    /// Imports a file picked with `.fileImporter` (security-scoped).
    @discardableResult
    func importFile(at url: URL) throws -> SyncSummary {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { throw SyncError.invalidFile }
        return try importData(data)
    }

    // MARK: - Merge

    static func merge(local: JSONObject, incoming: JSONObject) -> JSONObject {
        var result = local
        // Settings and anything unrecognised: incoming wins.
        for (key, value) in incoming { result[key] = value }

        // Per-day adhkar counts ("yyyy-MM-dd|cat:id"): max per key.
        var counts = intDict(local["counts"])
        for (key, value) in intDict(incoming["counts"]) {
            counts[key] = max(counts[key] ?? 0, value)
        }
        if !counts.isEmpty { result["counts"] = counts }

        // Checklist: union per date.
        var checklist = checklistDict(local["checklist"])
        for (date, ids) in checklistDict(incoming["checklist"]) {
            checklist[date] = Array(Set(checklist[date] ?? []).union(ids)).sorted()
        }
        if !checklist.isEmpty { result["checklist"] = checklist }

        // Set-like string arrays: union.
        for key in ["favorites", "activityDays", "adhanEnabled"] {
            let union = Set(stringArray(local[key])).union(stringArray(incoming[key]))
            if !union.isEmpty { result[key] = Array(union).sorted() }
        }
        // Ordered string lists: local order first, then new incoming.
        for key in ["personalTasks", "customDhikrs"] {
            var seen: Set<String> = []
            var merged: [String] = []
            for item in stringArray(local[key]) + stringArray(incoming[key])
            where !seen.contains(item) {
                seen.insert(item); merged.append(item)
            }
            if !merged.isEmpty { result[key] = merged }
        }

        // Counters: max, never regress.
        for key in ["tasbihCount", "qazaTotal", "qazaDone"] {
            let value = max(intValue(local[key]), intValue(incoming[key]))
            if local[key] != nil || incoming[key] != nil { result[key] = value }
        }
        if intValue(result["qazaDone"]) > intValue(result["qazaTotal"]),
           result["qazaTotal"] != nil {
            result["qazaDone"] = intValue(result["qazaTotal"])
        }

        // Tasbih history: union by id, falling back to dhikr+count+date.
        var history: [JSONObject] = []
        var seenHistory: Set<String> = []
        for entry in dictArray(local["tasbihHistory"]) + dictArray(incoming["tasbihHistory"]) {
            let key = (entry["id"] as? String)
                ?? "\(entry["dhikr"] as? String ?? "")|\(intValue(entry["count"]))|\(entry["date"] ?? "")"
            if !seenHistory.contains(key) {
                seenHistory.insert(key); history.append(entry)
            }
        }
        if !history.isEmpty { result["tasbihHistory"] = history }
        return result
    }

    private static func summary(of dict: JSONObject) -> SyncSummary {
        SyncSummary(counts: intDict(dict["counts"]).values.reduce(0, +),
                    checklistDays: checklistDict(dict["checklist"]).count,
                    favorites: stringArray(dict["favorites"]).count,
                    activityDays: stringArray(dict["activityDays"]).count)
    }

    // MARK: - iCloud ubiquity container

    /// Nil when iCloud is signed out or the app has no iCloud
    /// entitlement/container configured; callers fall back to file
    /// export/import and say so instead of pretending to sync.
    nonisolated var iCloudContainerURL: URL? {
        FileManager.default.url(forUbiquityContainerIdentifier: nil)
    }
    nonisolated var isICloudAvailable: Bool { iCloudContainerURL != nil }

    private func iCloudFileURL() throws -> URL {
        guard let container = iCloudContainerURL else { throw SyncError.iCloudUnavailable }
        let documents = container.appendingPathComponent("Documents", isDirectory: true)
        try? FileManager.default.createDirectory(at: documents,
                                                 withIntermediateDirectories: true)
        return documents.appendingPathComponent(Self.iCloudFileName)
    }

    /// Uploads the current export to the ubiquity container.
    func pushToICloud() async throws {
        let url = try iCloudFileURL()
        let data = try exportData()
        try await Task.detached(priority: .utility) {
            var coordinatorError: NSError?
            var writeError: Error?
            NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing,
                                           error: &coordinatorError) { target in
                do { try data.write(to: target, options: [.atomic]) }
                catch { writeError = error }
            }
            if let coordinatorError { throw coordinatorError }
            if let writeError { throw writeError }
        }.value
        lastSyncDate = Date()
    }

    /// Downloads the iCloud backup and merges it into the local store.
    @discardableResult
    func pullFromICloud() async throws -> SyncSummary {
        let url = try iCloudFileURL()
        let data = try await Task.detached(priority: .utility) { () throws -> Data in
            // Ask iCloud to materialise the file if it is only a placeholder.
            try? FileManager.default.startDownloadingUbiquitousItem(at: url)
            var coordinatorError: NSError?
            var readData: Data?
            var readError: Error?
            NSFileCoordinator().coordinate(readingItemAt: url, options: [],
                                           error: &coordinatorError) { target in
                do { readData = try Data(contentsOf: target) }
                catch { readError = error }
            }
            if let coordinatorError { throw coordinatorError }
            if let readError { throw readError }
            guard let readData else { throw SyncError.iCloudFileMissing }
            return readData
        }.value
        return try importData(data)
    }

    // MARK: - Google sign-in (OAuth 2.0 + PKCE, no fake login)

    /// Real Google sign-in: ASWebAuthenticationSession with PKCE
    /// against accounts.google.com, code exchange at
    /// oauth2.googleapis.com, then the Google ID token is posted to
    /// the Nour API (`POST /api/auth/google {id_token}`), exactly as
    /// Android does with its Credential Manager ID token. The
    /// returned Nour JWT is kept in the Keychain.
    ///
    /// Requires Info.plist `GoogleClientID` (an iOS OAuth client id)
    /// plus a `CFBundleURLTypes` entry for the reversed-client-id
    /// scheme, and the backend `GOOGLE_CLIENT_IDS` must include that
    /// client id (it becomes the ID token's `aud`). Without the
    /// client id this throws `.googleNotConfigured` and the UI shows
    /// a graceful message; no account is invented.
    func signInWithGoogle() async throws {
        guard let clientID = googleClientID else { throw SyncError.googleNotConfigured }
        let redirectScheme = Self.redirectScheme(for: clientID)
        let redirectURI = "\(redirectScheme):/oauth2redirect"
        let verifier = Self.randomURLSafeString(byteCount: 64)
        let challenge = Self.base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))
        let state = Self.randomURLSafeString(byteCount: 32)

        var components = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: "openid email profile"),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "nonce", value: Self.randomURLSafeString(byteCount: 32)),
        ]
        guard let authURL = components.url else { throw SyncError.network }

        let callbackURL = try await authenticate(url: authURL, scheme: redirectScheme)
        let callback = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)
        let items = callback?.queryItems ?? []
        guard items.first(where: { $0.name == "state" })?.value == state,
              let code = items.first(where: { $0.name == "code" })?.value else {
            throw SyncError.googleCancelled
        }

        let idToken = try await exchangeCode(code, verifier: verifier,
                                             clientID: clientID, redirectURI: redirectURI)
        try await loginToNourAPI(idToken: idToken)
    }

    private func authenticate(url: URL, scheme: String) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: scheme) {
                [weak self] callbackURL, error in
                Task { @MainActor in self?.authSession = nil }
                if let callbackURL {
                    continuation.resume(returning: callbackURL)
                } else if let error = error as? ASWebAuthenticationSessionError,
                          error.code == .canceledLogin {
                    continuation.resume(throwing: SyncError.googleCancelled)
                } else {
                    continuation.resume(throwing: SyncError.network)
                }
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            authSession = session
            if !session.start() {
                authSession = nil
                continuation.resume(throwing: SyncError.network)
            }
        }
    }

    private func exchangeCode(_ code: String, verifier: String,
                              clientID: String, redirectURI: String) async throws -> String {
        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let fields = [
            "code": code, "client_id": clientID, "redirect_uri": redirectURI,
            "grant_type": "authorization_code", "code_verifier": verifier,
        ]
        request.httpBody = fields
            .map { "\(Self.formEncode($0.key))=\(Self.formEncode($0.value))" }
            .joined(separator: "&").data(using: .utf8)
        let json = try await Self.sendJSON(request)
        guard let idToken = json["id_token"] as? String, !idToken.isEmpty else {
            throw SyncError.network
        }
        return idToken
    }

    private func loginToNourAPI(idToken: String) async throws {
        var request = URLRequest(url: URL(string: "\(Self.apiBase)/auth/google")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.setValue("ios", forHTTPHeaderField: "X-Nour-Client")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["id_token": idToken])
        let json = try await Self.sendJSON(request)
        guard let token = json["token"] as? String, !token.isEmpty else {
            throw SyncError.server(status: 200, message: json["message"] as? String)
        }
        Self.saveKeychainToken(token)
        let user = json["user"] as? JSONObject ?? [:]
        UserDefaults.standard.set(user["name"] as? String ?? "", forKey: "nour.account.name")
        UserDefaults.standard.set(user["email"] as? String ?? "", forKey: "nour.account.email")
    }

    func signOut() {
        let token = Self.keychainToken()
        Self.deleteKeychainToken()
        UserDefaults.standard.set("", forKey: "nour.account.name")
        UserDefaults.standard.set("", forKey: "nour.account.email")
        // Local progress and the cloud backup are preserved (Android parity).
        guard let token else { return }
        Task.detached(priority: .utility) {
            var request = URLRequest(url: URL(string: "\(Self.apiBase)/auth/logout")!)
            request.httpMethod = "POST"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            request.httpBody = Data("{}".utf8)
            _ = try? await URLSession.shared.data(for: request)
        }
    }

    // MARK: - REST sync (api.adhkar.ir/api/progress/sync)

    /// Pushes local progress as Android-format records and merges the
    /// server's records back. One 401 triggers `POST /api/auth/refresh`
    /// and a single retry with the identical payload, mirroring
    /// Android `ProgressSyncApi`.
    @discardableResult
    func syncWithServer() async throws -> SyncSummary {
        guard let token = Self.keychainToken() else { throw SyncError.notSignedIn }
        guard let store = Self.currentStoreDict() else { throw SyncError.noLocalData }
        let records = Self.records(from: store)
        let payload: JSONObject = ["version": 1, "records": records]
        let body = try JSONSerialization.data(withJSONObject: payload)
        guard body.count <= 4_000_000 else {
            throw SyncError.server(status: 413, message: nil)
        }
        var activeToken = token
        var response: JSONObject
        do {
            response = try await Self.progressSyncRequest(body: body, token: activeToken)
        } catch SyncError.server(let status, _) where status == 401 {
            activeToken = try await refreshToken(current: activeToken)
            response = try await Self.progressSyncRequest(body: body, token: activeToken)
        }
        let remote = (response["records"] as? [Any]) ?? []
        let merged = Self.applyRemoteRecords(remote, to: Self.currentStoreDict() ?? store)
        try Self.writeStoreDict(merged)
        lastSyncDate = Date()
        return Self.summary(of: merged)
    }

    private func refreshToken(current: String) async throws -> String {
        var request = URLRequest(url: URL(string: "\(Self.apiBase)/auth/refresh")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(current)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.setValue("ios", forHTTPHeaderField: "X-Nour-Client")
        request.httpBody = Data("{}".utf8)
        let json = try await Self.sendJSON(request)
        guard let token = json["token"] as? String, !token.isEmpty else {
            throw SyncError.server(status: 401, message: nil)
        }
        Self.saveKeychainToken(token)
        return token
    }

    private static func progressSyncRequest(body: Data, token: String) async throws -> JSONObject {
        var request = URLRequest(url: URL(string: "\(apiBase)/progress/sync")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.setValue("ios", forHTTPHeaderField: "X-Nour-Client")
        request.httpBody = body
        return try await sendJSON(request)
    }

    private static func sendJSON(_ request: URLRequest) async throws -> JSONObject {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw SyncError.network
        }
        let json = ((try? JSONSerialization.jsonObject(with: data)) as? JSONObject) ?? [:]
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw SyncError.server(status: http.statusCode,
                                   message: json["message"] as? String)
        }
        return json
    }

    // MARK: - Android record mapping

    private static var deviceID: String {
        if let existing = UserDefaults.standard.string(forKey: deviceIDKey) { return existing }
        let id = UUID().uuidString
        UserDefaults.standard.set(id, forKey: deviceIDKey)
        return id
    }

    /// Builds `ProgressSnapshot.kt`-shaped records where the iOS model
    /// maps cleanly (activity days and checklist use epoch days,
    /// set members are base64url-encoded), plus one `ios:progress`
    /// record carrying the full iOS progress for iOS-to-iOS fidelity.
    /// Credentials, location and notification settings never sync.
    private static func records(from store: JSONObject) -> [JSONObject] {
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        var records: [JSONObject] = []
        func add(_ key: String, _ value: Any) {
            records.append(["key": key, "modified": now, "device": deviceID,
                            "deleted": false, "value": value])
        }
        for day in stringArray(store["activityDays"]) {
            if let epoch = epochDay(fromDayKey: day) {
                add("s:activity_day_keys:\(base64URL(Data(String(epoch).utf8)))", true)
            }
        }
        for favorite in stringArray(store["favorites"]) {
            add("s:favorite_dhikr_keys:\(base64URL(Data(favorite.utf8)))", true)
        }
        for dhikr in stringArray(store["customDhikrs"]) {
            add("s:custom_dhikr:\(base64URL(Data(dhikr.utf8)))", true)
        }
        for (date, ids) in checklistDict(store["checklist"]) {
            guard let epoch = epochDay(fromDayKey: date) else { continue }
            for id in ids {
                add("s:daily_checklist_\(epoch):\(base64URL(Data(id.utf8)))", true)
            }
        }
        // Today's adhkar counters in Android's Room-row shape
        // (id "category_dhikrId"); older days stay in ios:progress.
        let today = dayKey(Date())
        let targets = adhkarTargets()
        for (key, count) in intDict(store["counts"]) where key.hasPrefix(today + "|") {
            let rest = String(key.dropFirst(today.count + 1)) // "cat:id"
            let parts = rest.split(separator: ":", maxSplits: 1)
            guard parts.count == 2, let dhikrID = Int(parts[1]) else { continue }
            let category = String(parts[0])
            add("d:\(category)_\(dhikrID)", [
                "category": category, "dhikr": dhikrID, "count": count,
                "target": targets[rest] ?? count, "updated": now,
            ] as JSONObject)
        }
        for entry in dictArray(store["tasbihHistory"]) {
            let name = entry["dhikr"] as? String ?? ""
            let count = intValue(entry["count"])
            // AppStore encodes Date as seconds since 2001-01-01.
            let seconds = doubleValue(entry["date"]) + 978_307_200
            let millis = Int64(seconds * 1000)
            let hash = SHA256.hash(data: Data("\(millis)|\(name)|\(count)".utf8))
                .map { String(format: "%02x", $0) }.joined()
            add("h:\(hash)", ["name": name, "count": count, "time": millis] as JSONObject)
        }
        var progress: JSONObject = [:]
        for key in ["counts", "checklist", "favorites", "activityDays",
                    "personalTasks", "customDhikrs", "tasbihDhikr",
                    "tasbihCount", "tasbihHistory", "qazaTotal", "qazaDone"] {
            if let value = store[key] { progress[key] = value }
        }
        add("ios:progress", progress)
        return records
    }

    /// Merges server records into the local store dict. Union/max
    /// semantics as in `merge`; `deleted` tombstones are intentionally
    /// not applied to progress sets (see type doc).
    private static func applyRemoteRecords(_ records: [Any], to local: JSONObject) -> JSONObject {
        var incoming: JSONObject = [:]
        var activity = Set(stringArray(local["activityDays"]))
        var favorites = Set(stringArray(local["favorites"]))
        var custom = stringArray(local["customDhikrs"])
        var checklist = checklistDict(local["checklist"])
        var counts = intDict(local["counts"])
        var history = dictArray(local["tasbihHistory"])
        let today = dayKey(Date())

        for raw in records {
            guard let record = raw as? JSONObject,
                  let key = record["key"] as? String,
                  (record["deleted"] as? Bool) != true else { continue }
            let value = record["value"]
            if key == "ios:progress", let progress = value as? JSONObject {
                incoming = progress
            } else if key.hasPrefix("s:activity_day_keys:"),
                      let member = decodeMember(key, prefix: "s:activity_day_keys:"),
                      let epoch = Int(member), let day = dayKey(fromEpochDay: epoch) {
                activity.insert(day)
            } else if key.hasPrefix("s:favorite_dhikr_keys:"),
                      let member = decodeMember(key, prefix: "s:favorite_dhikr_keys:") {
                favorites.insert(member)
            } else if key.hasPrefix("s:custom_dhikr:"),
                      let member = decodeMember(key, prefix: "s:custom_dhikr:"),
                      !custom.contains(member) {
                custom.append(member)
            } else if key.hasPrefix("s:daily_checklist_") {
                // s:daily_checklist_<epochDay>:<base64url member>
                let rest = String(key.dropFirst("s:daily_checklist_".count))
                let parts = rest.split(separator: ":", maxSplits: 1)
                if parts.count == 2, let epoch = Int(parts[0]),
                   let day = dayKey(fromEpochDay: epoch),
                   let member = base64URLDecode(String(parts[1])) {
                    var ids = Set(checklist[day] ?? [])
                    ids.insert(member)
                    checklist[day] = Array(ids).sorted()
                }
            } else if key.hasPrefix("d:"), let row = value as? JSONObject,
                      let category = row["category"] as? String {
                // Android counters have no date; only apply rows
                // updated today so a stale row cannot inflate today.
                let updated = doubleValue(row["updated"]) / 1000
                if updated > 0,
                   dayKey(Date(timeIntervalSince1970: updated)) == today {
                    let countKey = "\(today)|\(category):\(intValue(row["dhikr"]))"
                    counts[countKey] = max(counts[countKey] ?? 0, intValue(row["count"]))
                }
            } else if key.hasPrefix("h:"), let row = value as? JSONObject {
                let name = row["name"] as? String ?? ""
                let count = intValue(row["count"])
                let millis = doubleValue(row["time"])
                let exists = history.contains {
                    ($0["dhikr"] as? String) == name && intValue($0["count"]) == count
                        && abs((doubleValue($0["date"]) + 978_307_200) * 1000 - millis) < 1000
                }
                if !name.isEmpty, !exists {
                    history.append([
                        "id": UUID().uuidString, "dhikr": name, "count": count,
                        "date": millis / 1000 - 978_307_200,
                    ] as JSONObject)
                }
            }
        }

        var merged = merge(local: local, incoming: incoming)
        merged["activityDays"] = Array(activity.union(stringArray(merged["activityDays"]))).sorted()
        merged["favorites"] = Array(favorites.union(stringArray(merged["favorites"]))).sorted()
        var mergedCustom = stringArray(merged["customDhikrs"])
        for item in custom where !mergedCustom.contains(item) { mergedCustom.append(item) }
        merged["customDhikrs"] = mergedCustom
        var mergedChecklist = checklistDict(merged["checklist"])
        for (date, ids) in checklist {
            mergedChecklist[date] = Array(Set(mergedChecklist[date] ?? []).union(ids)).sorted()
        }
        merged["checklist"] = mergedChecklist
        var mergedCounts = intDict(merged["counts"])
        for (key, value) in counts { mergedCounts[key] = max(mergedCounts[key] ?? 0, value) }
        merged["counts"] = mergedCounts
        if history.count > dictArray(merged["tasbihHistory"]).count {
            merged["tasbihHistory"] = history
        }
        return merged
    }

    // MARK: - Small helpers

    private static func adhkarTargets() -> [String: Int] {
        guard let url = Bundle.main.url(forResource: "adhkar", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let obj = try? JSONSerialization.jsonObject(with: data),
              let root = obj as? JSONObject,
              let adhkar = root["adhkar"] as? JSONObject else { return [:] }
        var targets: [String: Int] = [:]
        for (category, rawItems) in adhkar {
            for item in (rawItems as? [Any]) ?? [] {
                guard let item = item as? JSONObject else { continue }
                targets["\(category):\(intValue(item["id"]))"] = intValue(item["target"])
            }
        }
        return targets
    }

    private static func dayKey(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter.string(from: date)
    }

    private static func epochDay(fromDayKey key: String) -> Int? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        guard let date = formatter.date(from: key) else { return nil }
        return Int(floor(date.timeIntervalSince1970 / 86_400))
    }

    private static func dayKey(fromEpochDay epoch: Int) -> String? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter.string(from: Date(timeIntervalSince1970: Double(epoch) * 86_400))
    }

    private static func stringArray(_ value: Any?) -> [String] {
        ((value as? [Any]) ?? []).compactMap { $0 as? String }
    }

    private static func intDict(_ value: Any?) -> [String: Int] {
        var result: [String: Int] = [:]
        for (key, raw) in (value as? JSONObject) ?? [:] { result[key] = intValue(raw) }
        return result
    }

    private static func checklistDict(_ value: Any?) -> [String: [String]] {
        var result: [String: [String]] = [:]
        for (key, raw) in (value as? JSONObject) ?? [:] { result[key] = stringArray(raw) }
        return result
    }

    private static func dictArray(_ value: Any?) -> [JSONObject] {
        ((value as? [Any]) ?? []).compactMap { $0 as? JSONObject }
    }

    private static func intValue(_ value: Any?) -> Int {
        if let number = value as? NSNumber { return number.intValue }
        if let string = value as? String { return Int(string) ?? 0 }
        return 0
    }

    private static func doubleValue(_ value: Any?) -> Double {
        if let number = value as? NSNumber { return number.doubleValue }
        if let string = value as? String { return Double(string) ?? 0 }
        return 0
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func base64URLDecode(_ string: String) -> String? {
        var base64 = string
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while base64.count % 4 != 0 { base64 += "=" }
        guard let data = Data(base64Encoded: base64) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static func decodeMember(_ key: String, prefix: String) -> String? {
        base64URLDecode(String(key.dropFirst(prefix.count)))
    }

    private static func randomURLSafeString(byteCount: Int) -> String {
        var bytes = [UInt8](repeating: 0, count: byteCount)
        _ = SecRandomCopyBytes(kSecRandomDefault, byteCount, &bytes)
        return base64URL(Data(bytes))
    }

    private static func formEncode(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    /// iOS OAuth clients redirect to the reversed client id scheme,
    /// e.g. `com.googleusercontent.apps.123-abc:/oauth2redirect`.
    /// An explicit Info.plist `GoogleRedirectScheme` overrides it.
    private static func redirectScheme(for clientID: String) -> String {
        if let scheme = Bundle.main.object(forInfoDictionaryKey: "GoogleRedirectScheme") as? String,
           !scheme.trimmingCharacters(in: .whitespaces).isEmpty {
            return scheme.trimmingCharacters(in: .whitespaces)
        }
        let suffix = ".apps.googleusercontent.com"
        if clientID.hasSuffix(suffix) {
            return "com.googleusercontent.apps." + String(clientID.dropLast(suffix.count))
        }
        return "ir.adhkar.app"
    }

    // MARK: - Keychain (Nour JWT)

    private static let keychainService = "ir.adhkar.app.account"
    private static let keychainAccount = "jwt"

    nonisolated private static func keychainToken() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    nonisolated private static func saveKeychainToken(_ token: String) {
        deleteKeychainToken()
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecValueData as String: Data(token.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    nonisolated private static func deleteKeychainToken() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
        ]
        SecItemDelete(query as CFDictionary)
    }
}

extension SyncService: ASWebAuthenticationPresentationContextProviding {
    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession)
        -> ASPresentationAnchor {
        // ASWebAuthenticationSession asks on the main thread.
        MainActor.assumeIsolated {
            let scenes = UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
            for scene in scenes {
                if let window = scene.windows.first(where: { $0.isKeyWindow }) {
                    return window
                }
            }
            return scenes.first?.windows.first ?? ASPresentationAnchor()
        }
    }
}
