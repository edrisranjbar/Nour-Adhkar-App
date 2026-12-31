import Foundation
import Network

// MARK: - Quran text: bundled -> cache -> network, with offline download-all
//
// Android ships the Quran text in app/src/main/assets/quran/. On iOS the same
// files are fetched at build/CI time by ios/Scripts/fetch-quran.sh into
// NourAdhkar/Resources/quran/ so a release build is fully offline. When the
// bundled copies are absent (plain checkout, script not run yet) this service
// downloads the Arabic text + the chosen translation once into Application
// Support and serves them from disk afterwards. "Download all" additionally
// fetches every translation and the Madani layout assets for offline use.
//
// Tafsir (assets/quran/tafsir/, nine nested directories on Android) is
// deliberately not fetched here: it is large, has no iOS reader yet, and
// should be added explicitly when a tafsir UI exists.

struct QuranAyahText: Identifiable, Hashable, Sendable {
    let surah: Int
    let number: Int
    let arabic: String
    let translation: String
    var id: String { "\(surah):\(number)" }
}

/// Translations bundled on Android under assets/quran/translation-*.txt.
/// Each line is "surah|ayah|text"; comment lines start with "#".
enum QuranTranslation: String, CaseIterable, Identifiable, Sendable {
    case faKhorramdel = "fa-khorramdel"
    case faIslamhouse = "fa-islamhouse"
    case arMuyassar = "ar-muyassar"
    case enRowwad = "en-rowwad"
    case urJunagarhi = "ur-junagarhi"
    case ckbBamoki = "ckb-bamoki"

    var id: String { rawValue }

    var fileName: String {
        switch self {
        case .faKhorramdel: return "translation-fa-khorramdel.txt"
        case .faIslamhouse: return "translation-fa-islamhouse.txt"
        case .arMuyassar: return "translation-ar-muyassar.txt"
        case .enRowwad: return "translation-en-rowwad.txt"
        case .urJunagarhi: return "translation-ur-junagarhi.txt"
        case .ckbBamoki: return "translation-ckb-bamoki.txt"
        }
    }

    var displayName: String {
        switch self {
        case .faKhorramdel: return "فارسی ـ دکتر مصطفی خرمدل"
        case .faIslamhouse: return "فارسی ـ اسلام‌هاوس"
        case .arMuyassar: return "عربی ـ التفسیر المیسر"
        case .enRowwad: return "English ـ Rowwad"
        case .urJunagarhi: return "اردو ـ جوناگڑھی"
        case .ckbBamoki: return "کوردی ـ بامۆکی"
        }
    }

    /// Default translation for an app language code (AppStore.language:
    /// "fa", "ar", "en", "ur", "ckb"/"ku", "prs"/"fa-AF" for Dari).
    static func forLanguageCode(_ code: String) -> QuranTranslation {
        let base = code.lowercased().split(separator: "-").first.map(String.init) ?? code.lowercased()
        switch base {
        case "ar": return .arMuyassar
        case "en": return .enRowwad
        case "ur": return .urJunagarhi
        case "ckb", "ku": return .ckbBamoki
        default: return .faKhorramdel // fa, prs (Dari), anything unknown
        }
    }
}

enum QuranDataSource: String, Sendable {
    case none, bundled, cache, network
    var displayName: String {
        switch self {
        case .none: return "دریافت نشده"
        case .bundled: return "داخل برنامه (آفلاین)"
        case .cache: return "ذخیره‌شده روی دستگاه (آفلاین)"
        case .network: return "دریافت‌شده از اینترنت"
        }
    }
}

@MainActor
final class QuranDataService: ObservableObject {
    static let shared = QuranDataService()

    @Published private(set) var isLoading = false
    @Published private(set) var isDownloadingAll = false
    /// 0...1 while download-all runs, nil otherwise.
    @Published private(set) var downloadProgress: Double?
    @Published private(set) var downloadLabel: String?
    @Published private(set) var errorMessage: String?
    @Published private(set) var source: QuranDataSource = .none
    @Published private(set) var translation: QuranTranslation
    @Published private(set) var cacheSizeBytes: Int64 = 0
    /// True when Arabic text + current translation exist on device
    /// (bundled or cached), so the reader works with no connection.
    @Published private(set) var isOfflineAvailable = false
    @Published private(set) var isOnline = true
    @Published private(set) var lastValidatedAt: Date?

    private var ayatBySurah: [Int: [QuranAyahText]] = [:]
    private var loadTask: Task<Void, Never>?
    private var downloadAllTask: Task<Void, Never>?
    private var loadGeneration = 0
    private let pathMonitor = NWPathMonitor()

    private static let translationKey = "nour.quran.translation"
    nonisolated static let arabicFileName = "tanzil-uthmani.xml"

    /// Same location the previous QuranViews store used, so existing
    /// downloads on a user's device are picked up, not re-fetched.
    nonisolated static var cacheDirectory: URL? {
        guard let base = try? FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask,
            appropriateFor: nil, create: true) else { return nil }
        return base.appendingPathComponent("NourAdhkar/quran", isDirectory: true)
    }

    /// Every file fetch-quran.sh bundles and download-all can fetch.
    /// minBytes guards against truncated/error-page downloads being cached
    /// as if they were the real asset (real sizes noted from Android).
    struct AssetFile: Sendable {
        let name: String
        let minBytes: Int
    }
    nonisolated static let assetFiles: [AssetFile] = [
        .init(name: "tanzil-uthmani.xml", minBytes: 1_000_000),          // 1,541,387
        .init(name: "translation-fa-khorramdel.txt", minBytes: 1_500_000), // 2,428,989
        .init(name: "translation-fa-islamhouse.txt", minBytes: 1_000_000), // 1,603,384
        .init(name: "translation-ar-muyassar.txt", minBytes: 1_500_000),   // 2,530,469
        .init(name: "translation-en-rowwad.txt", minBytes: 700_000),       // 1,141,446
        .init(name: "translation-ur-junagarhi.txt", minBytes: 900_000),    // 1,461,160
        .init(name: "translation-ckb-bamoki.txt", minBytes: 1_000_000),    // 1,683,402
        .init(name: "kfgqpc-hafs.txt", minBytes: 900_000),                 // 1,370,408
        .init(name: "madani-display.txt", minBytes: 900_000),              // 1,468,305
        .init(name: "madani-lines.json", minBytes: 10_000),                // 28,623
        .init(name: "page-index.json", minBytes: 10_000),                  // 21,099
        .init(name: "digital-khatt-old-madina-OFL.txt", minBytes: 1_000),  // 4,356
        .init(name: "madani-header-art-NOTICE.txt", minBytes: 1_000),      // 5,214
        .init(name: "madani-layout-LICENSE.txt", minBytes: 500),           // 1,092
    ]

    nonisolated static func remoteURL(fileName: String) -> URL? {
        URL(string: "https://raw.githubusercontent.com/edrisranjbar/Nour-Adhkar-App/main/app/src/main/assets/quran/\(fileName)")
    }

    init() {
        let saved = UserDefaults.standard.string(forKey: Self.translationKey)
        translation = saved.flatMap(QuranTranslation.init(rawValue:)) ?? .faKhorramdel
        pathMonitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            Task { @MainActor in self?.isOnline = online }
        }
        pathMonitor.start(queue: DispatchQueue(label: "ir.adhkar.quran.path"))
        refreshCacheInfo()
    }

    deinit { pathMonitor.cancel() }

    var isReady: Bool { !ayatBySurah.isEmpty }
    func ayat(surah: Int) -> [QuranAyahText]? { ayatBySurah[surah] }

    var cacheSizeText: String {
        ByteCountFormatter.string(fromByteCount: cacheSizeBytes, countStyle: .file)
    }

    // MARK: Translation choice

    func setTranslation(_ newValue: QuranTranslation) {
        guard newValue != translation else { return }
        translation = newValue
        UserDefaults.standard.set(newValue.rawValue, forKey: Self.translationKey)
        refreshCacheInfo()
        load(forceNetwork: false, forceReload: true)
    }

    /// Follow the app language unless the user picked a translation manually.
    func selectTranslation(languageCode: String) {
        guard UserDefaults.standard.string(forKey: Self.translationKey) == nil else { return }
        setTranslation(.forLanguageCode(languageCode))
    }

    // MARK: Loading (bundled -> cache -> network, per file)

    func loadIfNeeded(force: Bool = false) {
        if isLoading { return }
        if isReady && !force { return }
        load(forceNetwork: force, forceReload: force)
    }

    /// Explicit retry after a failure: re-download, but keep showing any
    /// already-loaded text if the network is still unreachable.
    func retry() { load(forceNetwork: true, forceReload: true) }

    private func load(forceNetwork: Bool, forceReload: Bool) {
        if isLoading && !forceReload { return }
        loadGeneration += 1
        let generation = loadGeneration
        let wantedTranslation = translation
        isLoading = true
        errorMessage = nil
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            do {
                let result = try await Self.resolveAndParse(
                    translation: wantedTranslation, forceNetwork: forceNetwork)
                guard let self, !Task.isCancelled, generation == self.loadGeneration else { return }
                self.ayatBySurah = result.ayat
                self.source = result.source
                self.lastValidatedAt = Date()
                self.isLoading = false
                self.refreshCacheInfo()
            } catch {
                guard let self, !Task.isCancelled, generation == self.loadGeneration else { return }
                self.isLoading = false
                self.refreshCacheInfo()
                if self.isReady {
                    self.errorMessage = "به‌روزرسانی متن قرآن ممکن نشد؛ نسخه ذخیره‌شده نمایش داده می‌شود."
                } else if !self.isOnline {
                    self.errorMessage = "متن قرآن هنوز روی دستگاه نیست و اتصال اینترنت هم برقرار نیست. پس از اتصال، «تلاش دوباره» را بزنید."
                } else {
                    self.errorMessage = "دریافت متن قرآن ممکن نشد. اتصال اینترنت را بررسی کنید و دوباره تلاش کنید."
                }
            }
        }
    }

    private struct LoadResult: Sendable {
        let ayat: [Int: [QuranAyahText]]
        let source: QuranDataSource
    }

    private nonisolated static func resolveAndParse(
        translation: QuranTranslation, forceNetwork: Bool
    ) async throws -> LoadResult {
        let cacheDir = cacheDirectory
        if let cacheDir {
            try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        }
        do {
            let xml = try await resolve(fileName: arabicFileName, cacheDir: cacheDir, forceNetwork: forceNetwork)
            let fa = try await resolve(fileName: translation.fileName, cacheDir: cacheDir, forceNetwork: forceNetwork)
            let ayat = try await Task.detached(priority: .userInitiated) {
                try parse(xmlData: xml.data, translationData: fa.data)
            }.value
            return LoadResult(ayat: ayat, source: weakest(xml.source, fa.source))
        } catch {
            // A corrupt cache must not brick the reader: drop the cached
            // copies and try the network (or bundled files) once more.
            guard !forceNetwork, let cacheDir else { throw error }
            var removedCache = false
            for name in [arabicFileName, translation.fileName] {
                let file = cacheDir.appendingPathComponent(name)
                if FileManager.default.fileExists(atPath: file.path) {
                    try? FileManager.default.removeItem(at: file)
                    removedCache = true
                }
            }
            guard removedCache else { throw error }
            let xml = try await resolve(fileName: arabicFileName, cacheDir: cacheDir, forceNetwork: false)
            let fa = try await resolve(fileName: translation.fileName, cacheDir: cacheDir, forceNetwork: false)
            let ayat = try await Task.detached(priority: .userInitiated) {
                try parse(xmlData: xml.data, translationData: fa.data)
            }.value
            return LoadResult(ayat: ayat, source: weakest(xml.source, fa.source))
        }
    }

    private nonisolated static func weakest(_ a: QuranDataSource, _ b: QuranDataSource) -> QuranDataSource {
        if a == .network || b == .network { return .network }
        if a == .cache || b == .cache { return .cache }
        return .bundled
    }

    private struct ResolvedFile: Sendable {
        let data: Data
        let source: QuranDataSource
    }

    private nonisolated static func resolve(
        fileName: String, cacheDir: URL?, forceNetwork: Bool
    ) async throws -> ResolvedFile {
        let minBytes = assetFiles.first { $0.name == fileName }?.minBytes ?? 1
        if !forceNetwork {
            if let bundled = bundledURL(fileName: fileName),
               let data = try? Data(contentsOf: bundled), data.count >= minBytes {
                return ResolvedFile(data: data, source: .bundled)
            }
            if let cacheDir {
                let file = cacheDir.appendingPathComponent(fileName)
                if let data = try? Data(contentsOf: file), data.count >= minBytes {
                    return ResolvedFile(data: data, source: .cache)
                }
            }
        }
        guard let url = remoteURL(fileName: fileName) else { throw URLError(.badURL) }
        do {
            let data = try await downloadWithRetry(url: url, minBytes: minBytes, progress: nil)
            if let cacheDir {
                try? data.write(to: cacheDir.appendingPathComponent(fileName), options: .atomic)
            }
            return ResolvedFile(data: data, source: .network)
        } catch {
            // Forced refresh failed: a stale on-device copy beats an error.
            if let bundled = bundledURL(fileName: fileName),
               let data = try? Data(contentsOf: bundled), data.count >= minBytes {
                return ResolvedFile(data: data, source: .bundled)
            }
            if let cacheDir,
               let data = try? Data(contentsOf: cacheDir.appendingPathComponent(fileName)),
               data.count >= minBytes {
                return ResolvedFile(data: data, source: .cache)
            }
            throw error
        }
    }

    /// fetch-quran.sh puts files in Resources/quran/. Xcode's synchronized
    /// folder may preserve that subfolder or flatten resources into the
    /// bundle root depending on project settings, so try both (file names
    /// are unique, so the flat lookup is unambiguous).
    nonisolated static func bundledURL(fileName: String) -> URL? {
        let ns = fileName as NSString
        let name = ns.deletingPathExtension
        let ext = ns.pathExtension
        for subdir in ["quran", "Resources/quran", nil] as [String?] {
            if let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: subdir) {
                return url
            }
        }
        return nil
    }

    nonisolated static func isBundled(fileName: String) -> Bool { bundledURL(fileName: fileName) != nil }

    // MARK: Download all (progress, cancel, per-file validation)

    func downloadAll() {
        guard !isDownloadingAll else { return }
        isDownloadingAll = true
        errorMessage = nil
        downloadProgress = 0
        downloadAllTask = Task { [weak self] in
            guard let self else { return }
            let files = Self.assetFiles
            var failures: [String] = []
            for (index, file) in files.enumerated() {
                if Task.isCancelled { break }
                self.downloadLabel = file.name
                self.downloadProgress = Double(index) / Double(files.count)
                // Already on device (bundled by CI or cached) counts as done.
                if Self.isBundled(fileName: file.name) || self.cachedFileIsValid(file) {
                    continue
                }
                guard let url = Self.remoteURL(fileName: file.name),
                      let cacheDir = Self.cacheDirectory else {
                    failures.append(file.name)
                    continue
                }
                try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
                do {
                    let base = Double(index) / Double(files.count)
                    let span = 1.0 / Double(files.count)
                    let data = try await Self.downloadWithRetry(url: url, minBytes: file.minBytes) { received, expected in
                        guard expected > 0 else { return }
                        let fraction = base + span * min(1, Double(received) / Double(expected))
                        Task { @MainActor [weak self] in
                            if self?.isDownloadingAll == true { self?.downloadProgress = fraction }
                        }
                    }
                    try Self.validate(data: data, fileName: file.name)
                    try data.write(to: cacheDir.appendingPathComponent(file.name), options: .atomic)
                } catch {
                    if Task.isCancelled { break }
                    failures.append(file.name)
                }
            }
            let wasCancelled = Task.isCancelled
            self.isDownloadingAll = false
            self.downloadProgress = nil
            self.downloadLabel = nil
            self.refreshCacheInfo()
            if wasCancelled {
                self.errorMessage = "دریافت همه فایل‌ها متوقف شد؛ فایل‌های گرفته‌شده روی دستگاه مانده‌اند."
            } else if !failures.isEmpty {
                self.errorMessage = "دریافت \(failures.count.fa) فایل ممکن نشد (\(failures.joined(separator: "، "))). دوباره تلاش کنید."
            }
            if !self.isReady { self.loadIfNeeded() }
        }
    }

    func cancelDownloadAll() { downloadAllTask?.cancel() }

    private func cachedFileIsValid(_ file: AssetFile) -> Bool {
        guard let dir = Self.cacheDirectory else { return false }
        let url = dir.appendingPathComponent(file.name)
        guard let size = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? NSNumber,
              size.intValue >= file.minBytes else { return false }
        return true
    }

    // MARK: Cache bookkeeping

    func refreshCacheInfo() {
        var total: Int64 = 0
        if let dir = Self.cacheDirectory,
           let names = try? FileManager.default.contentsOfDirectory(atPath: dir.path) {
            for name in names {
                let path = dir.appendingPathComponent(name).path
                if let size = (try? FileManager.default.attributesOfItem(atPath: path))?[.size] as? NSNumber {
                    total += size.int64Value
                }
            }
        }
        cacheSizeBytes = total
        let xmlAsset = Self.assetFiles.first { $0.name == Self.arabicFileName }
        let trAsset = Self.assetFiles.first { $0.name == translation.fileName }
        let xmlOnDevice = Self.isBundled(fileName: Self.arabicFileName)
            || (xmlAsset.map(cachedFileIsValid) ?? false)
        let trOnDevice = Self.isBundled(fileName: translation.fileName)
            || (trAsset.map(cachedFileIsValid) ?? false)
        isOfflineAvailable = xmlOnDevice && trOnDevice
    }

    /// Deletes downloaded copies only; bundled files (if CI fetched them)
    /// stay, and text already in memory keeps showing for this session.
    func clearCache() {
        if let dir = Self.cacheDirectory {
            try? FileManager.default.removeItem(at: dir)
        }
        refreshCacheInfo()
        if !isOfflineAvailable && !isReady {
            source = .none
        }
    }

    // MARK: Download + validation primitives

    /// Up to 3 attempts with backoff on transient failures (offline,
    /// timeout, 429/5xx). Cancellation is never retried.
    nonisolated static func downloadWithRetry(
        url: URL, minBytes: Int,
        progress: (@Sendable (Int64, Int64) -> Void)?
    ) async throws -> Data {
        var lastError: Error = URLError(.unknown)
        for attempt in 0..<3 {
            if attempt > 0 {
                try await Task.sleep(nanoseconds: UInt64(attempt) * 700_000_000)
            }
            do {
                var request = URLRequest(url: url)
                request.timeoutInterval = 60
                let (bytes, response) = try await URLSession.shared.bytes(for: request)
                if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                    if http.statusCode == 429 || http.statusCode >= 500 {
                        lastError = URLError(.badServerResponse)
                        continue
                    }
                    throw URLError(.badServerResponse)
                }
                let expected = response.expectedContentLength
                var data = Data()
                if expected > 0 { data.reserveCapacity(Int(min(expected, 16_000_000))) }
                for try await byte in bytes {
                    data.append(byte)
                    if data.count % 65_536 == 0 {
                        try Task.checkCancellation()
                        progress?(Int64(data.count), expected)
                    }
                }
                progress?(Int64(data.count), expected)
                guard data.count >= minBytes else { throw URLError(.cannotParseResponse) }
                return data
            } catch is CancellationError {
                throw CancellationError()
            } catch let error as URLError where error.code == .cancelled {
                throw CancellationError()
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    nonisolated static func validate(data: Data, fileName: String) throws {
        if fileName.hasSuffix(".json") {
            guard (try? JSONSerialization.jsonObject(with: data)) != nil else {
                throw URLError(.cannotParseResponse)
            }
        } else if fileName.hasSuffix(".xml") {
            let head = String(data: data.prefix(512), encoding: .utf8) ?? ""
            guard head.contains("<?xml") || head.contains("<quran") else {
                throw URLError(.cannotParseResponse)
            }
        } else {
            guard String(data: data.prefix(4096), encoding: .utf8) != nil else {
                throw URLError(.cannotParseResponse)
            }
        }
    }

    // MARK: Parsing (strict: 114 surahs, per-surah ayah counts, 6236 ayat)

    nonisolated static let expectedAyahCounts = [7,286,200,176,120,165,206,75,129,109,123,111,43,52,99,128,111,110,98,135,
        112,78,118,64,77,227,93,88,69,60,34,30,73,54,45,83,182,88,75,85,
        54,53,89,59,37,35,38,29,18,45,60,49,62,55,78,96,29,22,24,13,
        14,11,11,18,12,12,30,52,52,44,28,28,20,56,40,31,50,40,46,42,
        29,19,36,25,22,17,19,26,30,20,15,21,11,8,8,19,5,8,8,11,11,
        8,3,9,5,4,7,3,6,3,5,4,5,6]

    nonisolated static func parse(xmlData: Data, translationData: Data) throws -> [Int: [QuranAyahText]] {
        var translations: [String: String] = [:]
        translations.reserveCapacity(6236)
        if let text = String(data: translationData, encoding: .utf8) {
            for rawLine in text.split(separator: "\n") where !rawLine.hasPrefix("#") {
                let line = rawLine.hasSuffix("\r") ? rawLine.dropLast() : rawLine[...]
                let parts = line.split(separator: "|", maxSplits: 2, omittingEmptySubsequences: false)
                if parts.count == 3 {
                    translations["\(parts[0]):\(parts[1])"] = String(parts[2])
                }
            }
        }
        // Some translations merge or split a handful of ayat; require a
        // near-complete file rather than an exact count so a valid
        // translation is never rejected, while a truncated one is.
        guard translations.count >= 6000 else { throw URLError(.cannotParseResponse) }

        let delegate = TanzilXMLDelegate()
        let parser = XMLParser(data: xmlData)
        parser.delegate = delegate
        guard parser.parse(), delegate.ayat.count == 114 else {
            throw URLError(.cannotParseResponse)
        }
        var result: [Int: [QuranAyahText]] = [:]
        var total = 0
        for surah in 1...114 {
            guard let list = delegate.ayat[surah],
                  list.count == expectedAyahCounts[surah - 1] else {
                throw URLError(.cannotParseResponse)
            }
            total += list.count
            result[surah] = list.sorted { $0.0 < $1.0 }.map {
                QuranAyahText(surah: surah, number: $0.0, arabic: $0.1,
                              translation: translations["\(surah):\($0.0)"] ?? "")
            }
        }
        guard total == 6236 else { throw URLError(.cannotParseResponse) }
        return result
    }
}

private final class TanzilXMLDelegate: NSObject, XMLParserDelegate {
    var ayat: [Int: [(Int, String)]] = [:]
    private var surah = 0
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String]) {
        if elementName == "sura" {
            surah = Int(attributeDict["index"] ?? "") ?? 0
        } else if elementName == "aya", surah > 0,
                  let n = Int(attributeDict["index"] ?? ""), let text = attributeDict["text"] {
            ayat[surah, default: []].append((n, text))
        }
    }
}
