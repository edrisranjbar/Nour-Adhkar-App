import Foundation
import AVFoundation
import MediaPlayer
import UserNotifications

// MARK: - Reciters (everyayah.com, one MP3 per ayah: <folder>/SSSAAA.mp3)
//
// Same source Android uses (QuranAyahReciters.kt): EveryAyah primary,
// QuranicAudio's mirror as fallback with identical folder names.

struct QuranReciterInfo: Identifiable, Hashable, Sendable {
    let folder: String
    let name: String
    var id: String { folder }

    func ayahURL(surah: Int, ayah: Int, mirror: Bool = false) -> URL? {
        let base = mirror
            ? "https://mirrors.quranicaudio.com/everyayah"
            : "https://everyayah.com/data"
        return URL(string: String(format: "%@/%@/%03d%03d.mp3", base, folder, surah, ayah))
    }

    static let all: [QuranReciterInfo] = [
        .init(folder: "Alafasy_128kbps", name: "مشاری راشد العفاسی"),
        .init(folder: "Abdul_Basit_Murattal_192kbps", name: "عبدالباسط عبدالصمد (مرتل)"),
        .init(folder: "Husary_128kbps", name: "محمود خلیل الحصری"),
        .init(folder: "Minshawy_Murattal_128kbps", name: "محمد صدیق المنشاوی (مرتل)"),
        .init(folder: "MaherAlMuaiqly128kbps", name: "ماهر المعیقلی"),
        .init(folder: "Saood_ash-Shuraym_128kbps", name: "سعود الشریم"),
        .init(folder: "Hudhaify_128kbps", name: "علی بن عبدالرحمن الحذیفی"),
        .init(folder: "Abu_Bakr_Ash-Shaatree_128kbps", name: "ابوبکر الشاطری"),
        .init(folder: "Nasser_Alqatami_128kbps", name: "ناصر القطامی"),
        .init(folder: "Muhammad_Jibreel_128kbps", name: "محمد جبریل"),
        .init(folder: "Muhammad_Ayyoub_128kbps", name: "محمد ایوب"),
        .init(folder: "Ghamadi_40kbps", name: "سعد الغامدی"),
    ]
}

enum AudioRepeatMode: String, CaseIterable, Identifiable, Sendable {
    case off, ayah, surah
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .off: return "بدون تکرار"
        case .ayah: return "تکرار آیه"
        case .surah: return "تکرار سوره"
        }
    }
    var next: AudioRepeatMode {
        switch self {
        case .off: return .ayah
        case .ayah: return .surah
        case .surah: return .off
        }
    }
}

struct DownloadedSurahAudio: Identifiable, Hashable, Sendable {
    let reciterFolder: String
    let reciterName: String
    let surah: Int
    let ayahCount: Int
    let sizeBytes: Int64
    var id: String { "\(reciterFolder)/\(surah)" }
    var sizeText: String { ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file) }
}

// MARK: - Quran audio engine
//
// Singleton so playback survives leaving the audio screen. Plays a surah
// ayah by ayah, preferring a downloaded file, then EveryAyah, then the
// QuranicAudio mirror. Supports seek within the current ayah, playback
// rate, repeat ayah/surah, background audio (Info.plist already declares
// UIBackgroundModes=audio), lock-screen controls and Now Playing info,
// and downloading whole surahs for offline listening.

@MainActor
final class AudioService: ObservableObject {
    static let shared = AudioService()

    @Published private(set) var reciter: QuranReciterInfo?
    @Published var selectedReciter: QuranReciterInfo {
        didSet { UserDefaults.standard.set(selectedReciter.folder, forKey: Self.reciterKey) }
    }
    @Published private(set) var surahNumber: Int?
    @Published private(set) var surahName: String = ""
    @Published private(set) var ayahCount: Int = 0
    @Published private(set) var ayah: Int = 0
    /// User intent: true while playing or buffering, false when paused.
    @Published private(set) var isPlaying = false
    @Published private(set) var isBuffering = false
    @Published private(set) var currentTime: Double = 0
    @Published private(set) var duration: Double = 0
    @Published var playbackRate: Float = 1 {
        didSet {
            playbackRate = min(2, max(0.5, playbackRate))
            if isPlaying { player.rate = playbackRate }
            updateNowPlaying()
        }
    }
    @Published var repeatMode: AudioRepeatMode = .off {
        didSet { UserDefaults.standard.set(repeatMode.rawValue, forKey: Self.repeatKey) }
    }
    @Published private(set) var errorMessage: String?
    @Published private(set) var isDownloading = false
    @Published private(set) var downloadProgress: Double?
    @Published private(set) var downloadLabel: String?
    @Published private(set) var downloadedSurahs: [DownloadedSurahAudio] = []
    @Published private(set) var totalDownloadedBytes: Int64 = 0

    private let player = AVPlayer()
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var interruptionObserver: NSObjectProtocol?
    private var routeObserver: NSObjectProtocol?
    private var statusObservation: NSKeyValueObservation?
    private var timeControlObservation: NSKeyValueObservation?
    private var downloadTask: Task<Void, Never>?
    private var finishedSurah = false
    private var lastNowPlayingSecond = -1

    private enum ItemSource { case local, primary, mirror }
    private var itemSource: ItemSource = .primary

    private static let reciterKey = "nour.quran.reciterFolder"
    private static let repeatKey = "nour.quran.repeatMode"
    nonisolated static let rateOptions: [Float] = [0.75, 1, 1.25, 1.5, 2]

    init() {
        let folder = UserDefaults.standard.string(forKey: Self.reciterKey)
        selectedReciter = QuranReciterInfo.all.first { $0.folder == folder }
            ?? QuranReciterInfo.all[0]
        repeatMode = UserDefaults.standard.string(forKey: Self.repeatKey)
            .flatMap(AudioRepeatMode.init(rawValue:)) ?? .off
        player.automaticallyWaitsToMinimizeStalling = true

        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.25, preferredTimescale: 600), queue: .main
        ) { [weak self] time in
            Task { @MainActor in self?.tick(time) }
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main
        ) { [weak self] note in
            Task { @MainActor in
                guard let self, let item = note.object as? AVPlayerItem,
                      item === self.player.currentItem else { return }
                self.handleItemEnded()
            }
        }
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            Task { @MainActor in self?.handleInterruption(note) }
        }
        routeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main
        ) { [weak self] note in
            Task { @MainActor in
                guard let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                      AVAudioSession.RouteChangeReason(rawValue: raw) == .oldDeviceUnavailable
                else { return }
                self?.pause()
            }
        }
        timeControlObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
            let status = player.timeControlStatus
            Task { @MainActor in
                guard let self else { return }
                self.isBuffering = self.isPlaying && status == .waitingToPlayAtSpecifiedRate
            }
        }
        configureRemoteCommands()
        refreshDownloads()
    }

    // MARK: Playback

    func play(reciter: QuranReciterInfo, surahNumber: Int, surahName: String,
              ayahCount: Int, fromAyah: Int = 1) {
        self.reciter = reciter
        selectedReciter = reciter
        self.surahNumber = surahNumber
        self.surahName = surahName
        self.ayahCount = ayahCount
        errorMessage = nil
        finishedSurah = false
        activateSession()
        load(ayah: min(max(1, fromAyah), max(1, ayahCount)))
    }

    func togglePlayPause() {
        guard surahNumber != nil else { return }
        if isPlaying {
            pause()
        } else if finishedSurah {
            finishedSurah = false
            load(ayah: 1)
        } else if player.currentItem == nil, let reciter, let surahNumber {
            play(reciter: reciter, surahNumber: surahNumber, surahName: surahName,
                 ayahCount: ayahCount, fromAyah: max(1, ayah))
        } else {
            activateSession()
            player.playImmediately(atRate: playbackRate)
            isPlaying = true
            updateNowPlaying()
        }
    }

    func pause() {
        player.pause()
        isPlaying = false
        isBuffering = false
        updateNowPlaying()
    }

    func stop() {
        player.pause()
        player.replaceCurrentItem(with: nil)
        isPlaying = false
        isBuffering = false
        finishedSurah = false
        surahNumber = nil
        ayah = 0
        currentTime = 0
        duration = 0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        try? AVAudioSession.sharedInstance().setActive(
            false, options: .notifyOthersOnDeactivation)
    }

    func nextAyah() {
        guard ayah < ayahCount else { return }
        finishedSurah = false
        load(ayah: ayah + 1)
    }

    func previousAyah() {
        guard ayah > 1 else { return }
        finishedSurah = false
        load(ayah: ayah - 1)
    }

    func playAyah(_ number: Int) {
        guard (1...max(1, ayahCount)).contains(number) else { return }
        finishedSurah = false
        load(ayah: number)
    }

    /// Seek within the current ayah (slider support).
    func seek(to seconds: Double) {
        guard player.currentItem != nil else { return }
        let target = min(max(0, seconds), duration > 0 ? duration : seconds)
        currentTime = target
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600),
                    toleranceBefore: .zero, toleranceAfter: .zero)
        updateNowPlaying()
    }

    func seekBy(_ delta: Double) { seek(to: currentTime + delta) }

    private func load(ayah: Int, source: ItemSource? = nil) {
        guard let reciter, let surahNumber else { return }
        self.ayah = ayah
        currentTime = 0
        duration = 0
        lastNowPlayingSecond = -1

        let chosen: ItemSource
        let url: URL?
        if let source {
            chosen = source
            url = source == .local
                ? Self.localAyahURL(reciterFolder: reciter.folder, surah: surahNumber, ayah: ayah)
                : reciter.ayahURL(surah: surahNumber, ayah: ayah, mirror: source == .mirror)
        } else if let local = Self.localAyahURL(reciterFolder: reciter.folder, surah: surahNumber, ayah: ayah),
                  FileManager.default.fileExists(atPath: local.path) {
            chosen = .local
            url = local
        } else {
            chosen = .primary
            url = reciter.ayahURL(surah: surahNumber, ayah: ayah)
        }
        guard let url else {
            errorMessage = "نشانی صوت این آیه ساخته نشد."
            isPlaying = false
            return
        }
        itemSource = chosen
        let item = AVPlayerItem(url: url)
        statusObservation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            guard item.status == .failed else { return }
            Task { @MainActor in self?.handleItemFailure() }
        }
        player.replaceCurrentItem(with: item)
        activateSession()
        player.playImmediately(atRate: playbackRate)
        isPlaying = true
        isBuffering = chosen != .local
        updateNowPlaying()
    }

    /// local -> primary -> mirror -> error. A corrupt download or a dead
    /// host therefore degrades to the next source instead of silence.
    private func handleItemFailure() {
        switch itemSource {
        case .local:
            load(ayah: ayah, source: .primary)
        case .primary:
            load(ayah: ayah, source: .mirror)
        case .mirror:
            isPlaying = false
            isBuffering = false
            errorMessage = "پخش صوت ممکن نشد. اتصال اینترنت را بررسی کنید یا سوره را برای آفلاین دریافت کنید."
            updateNowPlaying()
        }
    }

    private func handleItemEnded() {
        switch repeatMode {
        case .ayah:
            load(ayah: ayah)
        case .surah where ayah >= ayahCount:
            load(ayah: 1)
        default:
            if ayah < ayahCount {
                load(ayah: ayah + 1)
            } else {
                isPlaying = false
                isBuffering = false
                finishedSurah = true
                currentTime = duration
                updateNowPlaying()
            }
        }
    }

    private func tick(_ time: CMTime) {
        let seconds = time.seconds
        if seconds.isFinite { currentTime = max(0, seconds) }
        if let itemDuration = player.currentItem?.duration.seconds,
           itemDuration.isFinite, itemDuration > 0 {
            duration = itemDuration
        }
        let whole = Int(currentTime)
        if whole != lastNowPlayingSecond {
            lastNowPlayingSecond = whole
            updateNowPlaying()
        }
    }

    private func activateSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default)
        try? session.setActive(true)
    }

    private func handleInterruption(_ note: Notification) {
        guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        switch type {
        case .began:
            if isPlaying { pause() }
        case .ended:
            let optionsRaw = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            if AVAudioSession.InterruptionOptions(rawValue: optionsRaw).contains(.shouldResume),
               surahNumber != nil, !finishedSurah {
                activateSession()
                player.playImmediately(atRate: playbackRate)
                isPlaying = true
            }
        @unknown default:
            break
        }
    }

    // MARK: Now Playing + remote commands

    private func updateNowPlaying() {
        guard surahNumber != nil, let reciter else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: "سوره \(surahName) ـ آیه \(ayah.fa) از \(ayahCount.fa)",
            MPMediaItemPropertyArtist: reciter.name,
            MPMediaItemPropertyAlbumTitle: "اذکار نور",
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
            MPNowPlayingInfoPropertyIsLiveStream: false,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(playbackRate) : 0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: Double(playbackRate),
        ]
        if duration > 0 { info[MPMediaItemPropertyPlaybackDuration] = duration }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in if self?.isPlaying == false { self?.togglePlayPause() } }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.togglePlayPause() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.nextAyah() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.previousAyah() }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            let position = event.positionTime
            Task { @MainActor in self?.seek(to: position) }
            return .success
        }
        center.skipForwardCommand.preferredIntervals = [10]
        center.skipForwardCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.seekBy(10) }
            return .success
        }
        center.skipBackwardCommand.preferredIntervals = [10]
        center.skipBackwardCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.seekBy(-10) }
            return .success
        }
    }

    // MARK: Offline audio downloads (Documents/QuranAudio/<folder>/SSSAAA.mp3)

    nonisolated static var downloadsDirectory: URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent("QuranAudio", isDirectory: true)
    }

    nonisolated static func localAyahURL(reciterFolder: String, surah: Int, ayah: Int) -> URL? {
        downloadsDirectory?
            .appendingPathComponent(reciterFolder, isDirectory: true)
            .appendingPathComponent(String(format: "%03d%03d.mp3", surah, ayah))
    }

    func isAyahDownloaded(reciterFolder: String, surah: Int, ayah: Int) -> Bool {
        guard let url = Self.localAyahURL(reciterFolder: reciterFolder, surah: surah, ayah: ayah) else {
            return false
        }
        return Self.isValidMP3File(at: url)
    }

    func downloadedAyahCount(reciterFolder: String, surah: Int) -> Int {
        downloadedSurahs.first { $0.reciterFolder == reciterFolder && $0.surah == surah }?.ayahCount ?? 0
    }

    /// Downloads every ayah of a surah sequentially (gentle on the host and
    /// on metered connections), skipping files already present and valid.
    /// Individual failures are counted and reported; the rest still land.
    func downloadSurah(reciter: QuranReciterInfo, surahNumber: Int,
                       surahName: String, ayahCount: Int) {
        guard !isDownloading, ayahCount > 0 else { return }
        isDownloading = true
        errorMessage = nil
        downloadProgress = 0
        downloadLabel = "سوره \(surahName) ـ \(reciter.name)"
        downloadTask = Task { [weak self] in
            guard let self else { return }
            var failures = 0
            for ayah in 1...ayahCount {
                if Task.isCancelled { break }
                self.downloadProgress = Double(ayah - 1) / Double(ayahCount)
                if self.isAyahDownloaded(reciterFolder: reciter.folder, surah: surahNumber, ayah: ayah) {
                    continue
                }
                let ok = await Self.downloadAyahFile(
                    reciter: reciter, surah: surahNumber, ayah: ayah)
                if !ok && !Task.isCancelled { failures += 1 }
            }
            let wasCancelled = Task.isCancelled
            self.isDownloading = false
            self.downloadProgress = nil
            self.downloadLabel = nil
            self.refreshDownloads()
            if wasCancelled {
                self.errorMessage = "دریافت صوت متوقف شد؛ آیه‌های گرفته‌شده روی دستگاه مانده‌اند."
            } else if failures > 0 {
                self.errorMessage = "دریافت \(failures.fa) آیه از سوره \(surahName) ممکن نشد. دوباره تلاش کنید تا فقط همان‌ها گرفته شوند."
            }
        }
    }

    func cancelDownload() { downloadTask?.cancel() }

    private nonisolated static func downloadAyahFile(
        reciter: QuranReciterInfo, surah: Int, ayah: Int
    ) async -> Bool {
        guard let destination = localAyahURL(reciterFolder: reciter.folder, surah: surah, ayah: ayah)
        else { return false }
        for mirror in [false, true] {
            guard let url = reciter.ayahURL(surah: surah, ayah: ayah, mirror: mirror) else { continue }
            for attempt in 0..<2 {
                if Task.isCancelled { return false }
                if attempt > 0 {
                    try? await Task.sleep(nanoseconds: 600_000_000)
                }
                do {
                    var request = URLRequest(url: url)
                    request.timeoutInterval = 45
                    let (data, response) = try await URLSession.shared.data(for: request)
                    if let http = response as? HTTPURLResponse,
                       !(200..<300).contains(http.statusCode) { continue }
                    guard isValidMP3Data(data) else { continue }
                    try FileManager.default.createDirectory(
                        at: destination.deletingLastPathComponent(),
                        withIntermediateDirectories: true)
                    try data.write(to: destination, options: .atomic)
                    excludeFromBackup(destination.deletingLastPathComponent())
                    return true
                } catch is CancellationError {
                    return false
                } catch {
                    continue
                }
            }
        }
        return false
    }

    /// MP3 sanity: non-trivial size plus an ID3 tag or an MPEG frame sync,
    /// so an HTML error page is never saved as "audio".
    nonisolated static func isValidMP3Data(_ data: Data) -> Bool {
        guard data.count > 2048 else { return false }
        let head = [UInt8](data.prefix(3))
        if head == [0x49, 0x44, 0x33] { return true } // "ID3"
        return head.count >= 2 && head[0] == 0xFF && (head[1] & 0xE0) == 0xE0
    }

    nonisolated static func isValidMP3File(at url: URL) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? handle.close() }
        let head = (try? handle.read(upToCount: 3)) ?? nil
        guard let head, head.count == 3 else { return false }
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? NSNumber
        guard (size?.intValue ?? 0) > 2048 else { return false }
        let bytes = [UInt8](head)
        if bytes == [0x49, 0x44, 0x33] { return true }
        return bytes[0] == 0xFF && (bytes[1] & 0xE0) == 0xE0
    }

    private nonisolated static func excludeFromBackup(_ url: URL) {
        var url = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
    }

    func refreshDownloads() {
        var groups: [String: DownloadedSurahAudio] = [:]
        var total: Int64 = 0
        let fm = FileManager.default
        if let root = Self.downloadsDirectory,
           let folders = try? fm.contentsOfDirectory(atPath: root.path) {
            for folder in folders {
                let dir = root.appendingPathComponent(folder, isDirectory: true)
                guard let files = try? fm.contentsOfDirectory(atPath: dir.path) else { continue }
                for file in files where file.hasSuffix(".mp3") {
                    let stem = String(file.dropLast(4))
                    guard stem.count == 6, let surah = Int(stem.prefix(3)),
                          (1...114).contains(surah) else { continue }
                    let path = dir.appendingPathComponent(file).path
                    let size = ((try? fm.attributesOfItem(atPath: path))?[.size] as? NSNumber)?
                        .int64Value ?? 0
                    total += size
                    let key = "\(folder)/\(surah)"
                    let name = QuranReciterInfo.all.first { $0.folder == folder }?.name ?? folder
                    if let existing = groups[key] {
                        groups[key] = DownloadedSurahAudio(
                            reciterFolder: folder, reciterName: name, surah: surah,
                            ayahCount: existing.ayahCount + 1,
                            sizeBytes: existing.sizeBytes + size)
                    } else {
                        groups[key] = DownloadedSurahAudio(
                            reciterFolder: folder, reciterName: name, surah: surah,
                            ayahCount: 1, sizeBytes: size)
                    }
                }
            }
        }
        downloadedSurahs = groups.values.sorted {
            ($0.surah, $0.reciterFolder) < ($1.surah, $1.reciterFolder)
        }
        totalDownloadedBytes = total
    }

    var totalDownloadedText: String {
        ByteCountFormatter.string(fromByteCount: totalDownloadedBytes, countStyle: .file)
    }

    func deleteDownloaded(reciterFolder: String, surah: Int) {
        guard let root = Self.downloadsDirectory else { return }
        let dir = root.appendingPathComponent(reciterFolder, isDirectory: true)
        if let files = try? FileManager.default.contentsOfDirectory(atPath: dir.path) {
            for file in files where file.hasPrefix(String(format: "%03d", surah)) {
                try? FileManager.default.removeItem(at: dir.appendingPathComponent(file))
            }
        }
        refreshDownloads()
    }

    func deleteAllDownloads() {
        if let root = Self.downloadsDirectory {
            try? FileManager.default.removeItem(at: root)
        }
        refreshDownloads()
    }
}

// MARK: - Adhan + adhkar speech
//
// Android bundles seven adhan recordings in res/raw (see
// licenses/adhan-audio.md); ios/Scripts/prepare-adhan.sh copies them into
// Resources/adhan/ and converts the 13.7s default excerpt to adhan.caf for
// notifications. Until that script has run there is no adhan file in the
// bundle, and this player says so plainly instead of faking one: the user
// can download an adhan from a URL they provide, or hear the adhan text /
// adhkar read by the Arabic speech synthesizer, clearly labelled as such.

struct AdhanRecordingInfo: Identifiable, Hashable, Sendable {
    let id: String        // Android raw resource name, e.g. "adhan_makkah"
    let name: String
    var fileName: String { "\(id).mp3" }
}

@MainActor
final class AdhanPlayer: NSObject, ObservableObject {
    static let shared = AdhanPlayer()

    /// Same set and default as Android (AdhanSound.kt).
    nonisolated static let recordings: [AdhanRecordingInfo] = [
        .init(id: "adhan_hayya_salah", name: "اذان کوتاه علی بن احمد ملا (پیش‌فرض)"),
        .init(id: "adhan_makkah", name: "اذان حرم مکی ـ علی بن احمد ملا"),
        .init(id: "adhan_madinah", name: "اذان حرم مدنی"),
        .init(id: "adhan_alafasy", name: "اذان مشاری راشد العفاسی"),
        .init(id: "adhan_abdulbasit", name: "اذان عبدالباسط عبدالصمد"),
        .init(id: "adhan_dossary", name: "اذان یاسر الدوسری"),
        .init(id: "adhan_qatami", name: "اذان ناصر القطامی"),
    ]
    nonisolated static let defaultRecordingID = "adhan_hayya_salah"
    /// Spoken only on explicit request, never presented as a recording.
    nonisolated static let adhanText = "الله أكبر، الله أكبر، الله أكبر، الله أكبر. أشهد أن لا إله إلا الله، أشهد أن لا إله إلا الله. أشهد أن محمدا رسول الله، أشهد أن محمدا رسول الله. حي على الصلاة، حي على الصلاة. حي على الفلاح، حي على الفلاح. الله أكبر، الله أكبر. لا إله إلا الله."

    @Published var selectedRecordingID: String {
        didSet { UserDefaults.standard.set(selectedRecordingID, forKey: Self.recordingKey) }
    }
    /// 0.1...1, mirroring Android's adhan volume slider.
    @Published var volume: Float = 1 {
        didSet {
            volume = min(1, max(0.1, volume))
            player.volume = volume
            UserDefaults.standard.set(volume, forKey: Self.volumeKey)
        }
    }
    @Published var customURLString: String {
        didSet { UserDefaults.standard.set(customURLString, forKey: Self.customURLKey) }
    }
    @Published private(set) var isPlaying = false
    @Published private(set) var isSpeaking = false
    @Published private(set) var speakingIndex = 0
    @Published private(set) var speakingTotal = 0
    @Published private(set) var isDownloadingCustom = false
    @Published private(set) var hasCustomDownload = false
    @Published private(set) var errorMessage: String?

    private let player = AVPlayer()
    private let synthesizer = AVSpeechSynthesizer()
    private var endObserver: NSObjectProtocol?
    private var speechQueue: [String] = []

    private static let recordingKey = "nour.adhan.recordingID"
    private static let volumeKey = "nour.adhan.volume"
    private static let customURLKey = "nour.adhan.customURL"

    override init() {
        selectedRecordingID = UserDefaults.standard.string(forKey: Self.recordingKey)
            ?? Self.defaultRecordingID
        customURLString = UserDefaults.standard.string(forKey: Self.customURLKey) ?? ""
        super.init()
        let savedVolume = UserDefaults.standard.float(forKey: Self.volumeKey)
        volume = savedVolume > 0 ? min(1, max(0.1, savedVolume)) : 1
        player.volume = volume
        synthesizer.delegate = self
        hasCustomDownload = Self.customDownloadURL() != nil
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main
        ) { [weak self] note in
            Task { @MainActor in
                guard let self, let item = note.object as? AVPlayerItem,
                      item === self.player.currentItem else { return }
                self.isPlaying = false
            }
        }
    }

    var selectedRecording: AdhanRecordingInfo {
        Self.recordings.first { $0.id == selectedRecordingID } ?? Self.recordings[0]
    }

    var isSelectedBundled: Bool { Self.bundledURL(recording: selectedRecording) != nil }
    var anyBundled: Bool { Self.recordings.contains { Self.bundledURL(recording: $0) != nil } }

    /// Bundled adhan MP3s live in Resources/adhan/ after prepare-adhan.sh;
    /// try subfolder and flat bundle locations like QuranDataService does.
    nonisolated static func bundledURL(recording: AdhanRecordingInfo) -> URL? {
        for ext in ["mp3", "m4a", "caf", "wav"] {
            for subdir in ["adhan", "Resources/adhan", nil] as [String?] {
                if let url = Bundle.main.url(forResource: recording.id, withExtension: ext, subdirectory: subdir) {
                    return url
                }
            }
        }
        return nil
    }

    // MARK: Notification sound (for Notify.schedulePrayer integration)
    //
    // iOS plays a custom notification sound only from a .caf/.aiff/.wav file
    // in the app bundle root (or Library/Sounds), at most 30 seconds.
    // prepare-adhan.sh creates adhan.caf from the 13.7s hayya_salah excerpt.
    // Parent integration: in Notifications.swift use
    // `c.sound = AdhanPlayer.notificationSound` for prayer notifications.
    nonisolated static var hasBundledNotificationSound: Bool {
        Bundle.main.url(forResource: "adhan", withExtension: "caf") != nil
    }
    nonisolated static var notificationSound: UNNotificationSound {
        hasBundledNotificationSound
            ? UNNotificationSound(named: UNNotificationSoundName("adhan.caf"))
            : .default
    }

    // MARK: Playback

    /// Priority: bundled recording -> downloaded custom file -> custom URL
    /// stream -> honest error. Never substitutes a tone or TTS silently.
    func playAdhan() {
        stopSpeech()
        errorMessage = nil
        if let url = Self.bundledURL(recording: selectedRecording) {
            play(url: url)
        } else if let url = Self.customDownloadURL() {
            play(url: url)
        } else if let url = validatedCustomURL() {
            play(url: url)
        } else {
            isPlaying = false
            errorMessage = "فایل اذان در این نسخه برنامه نیست. یا نشانی اینترنتی اذان را وارد و دریافت کنید، یا خوانش متنی اذان را بشنوید."
        }
    }

    private func play(url: URL) {
        AudioService.shared.pause()
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default)
        try? session.setActive(true)
        player.volume = volume
        player.replaceCurrentItem(with: AVPlayerItem(url: url))
        player.play()
        isPlaying = true
    }

    func stopAdhan() {
        player.pause()
        player.replaceCurrentItem(with: nil)
        isPlaying = false
    }

    func toggleAdhan() { isPlaying ? stopAdhan() : playAdhan() }

    // MARK: Custom adhan URL

    func validatedCustomURL() -> URL? {
        let trimmed = customURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), url.scheme == "https" else { return nil }
        return url
    }

    nonisolated static var customDirectory: URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent("Adhan", isDirectory: true)
    }

    nonisolated static func customDownloadURL() -> URL? {
        guard let dir = customDirectory,
              let files = try? FileManager.default.contentsOfDirectory(atPath: dir.path)
        else { return nil }
        for file in files where file.hasPrefix("custom-adhan.") {
            return dir.appendingPathComponent(file)
        }
        return nil
    }

    func downloadCustomAdhan() {
        guard !isDownloadingCustom else { return }
        guard let url = validatedCustomURL() else {
            errorMessage = "نشانی اذان باید یک لینک https معتبر به فایل صوتی باشد."
            return
        }
        let ext = url.pathExtension.lowercased()
        guard ["mp3", "m4a", "caf", "wav", "aac"].contains(ext) else {
            errorMessage = "پسوند فایل اذان باید mp3 یا m4a یا caf یا wav باشد."
            return
        }
        isDownloadingCustom = true
        errorMessage = nil
        Task { [weak self] in
            do {
                var request = URLRequest(url: url)
                request.timeoutInterval = 120
                let (data, response) = try await URLSession.shared.data(for: request)
                if let http = response as? HTTPURLResponse,
                   !(200..<300).contains(http.statusCode) {
                    throw URLError(.badServerResponse)
                }
                guard data.count > 10_000, data.count <= 30_000_000 else {
                    throw URLError(.dataLengthExceedsMaximum)
                }
                if ext == "mp3", !AudioService.isValidMP3Data(data) {
                    throw URLError(.cannotParseResponse)
                }
                guard let dir = Self.customDirectory else { throw URLError(.cannotCreateFile) }
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                if let old = Self.customDownloadURL() {
                    try? FileManager.default.removeItem(at: old)
                }
                try data.write(to: dir.appendingPathComponent("custom-adhan.\(ext)"), options: .atomic)
                self?.hasCustomDownload = true
            } catch {
                self?.errorMessage = "دریافت اذان از این نشانی ممکن نشد. لینک و اتصال اینترنت را بررسی کنید."
            }
            self?.isDownloadingCustom = false
        }
    }

    func deleteCustomAdhan() {
        if let url = Self.customDownloadURL() {
            try? FileManager.default.removeItem(at: url)
        }
        hasCustomDownload = false
    }

    // MARK: Adhkar / adhan text speech (AVSpeechSynthesizer, Arabic)

    var hasArabicVoice: Bool {
        AVSpeechSynthesisVoice.speechVoices().contains { $0.language.hasPrefix("ar") }
    }

    /// Reads Arabic texts one by one. `rateMultiplier` 0.7...1.3 around the
    /// system default rate. Used for morning/evening adhkar and, only when
    /// the user explicitly asks, the adhan text.
    func speak(texts: [String], rateMultiplier: Float = 0.9) {
        let cleaned = texts
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !cleaned.isEmpty else { return }
        stopAdhan()
        AudioService.shared.pause()
        errorMessage = nil
        if !hasArabicVoice {
            errorMessage = "صدای عربی روی این دستگاه نصب نیست؛ خوانش ممکن است درست نباشد. از تنظیمات iOS، دسترس‌پذیری، محتوای گفتاری، صدای عربی را اضافه کنید."
        }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio)
        try? session.setActive(true)
        synthesizer.stopSpeaking(at: .immediate)
        speechQueue = cleaned
        speakingIndex = 0
        speakingTotal = cleaned.count
        isSpeaking = true
        let voice = AVSpeechSynthesisVoice(language: "ar-SA")
            ?? AVSpeechSynthesisVoice.speechVoices().first { $0.language.hasPrefix("ar") }
        for text in cleaned {
            let utterance = AVSpeechUtterance(string: text)
            utterance.voice = voice
            utterance.rate = min(AVSpeechUtteranceMaximumSpeechRate,
                                 max(AVSpeechUtteranceMinimumSpeechRate,
                                     AVSpeechUtteranceDefaultSpeechRate * rateMultiplier))
            utterance.postUtteranceDelay = 0.4
            synthesizer.speak(utterance)
        }
    }

    func speakAdhanText() { speak(texts: [Self.adhanText], rateMultiplier: 0.8) }

    func stopSpeech() {
        synthesizer.stopSpeaking(at: .immediate)
        isSpeaking = false
        speakingIndex = 0
        speakingTotal = 0
        speechQueue = []
    }
}

extension AdhanPlayer: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                       didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            speakingIndex += 1
            if speakingIndex >= speakingTotal {
                isSpeaking = false
                speakingIndex = 0
                speakingTotal = 0
                speechQueue = []
            }
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                       didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            isSpeaking = false
            speakingIndex = 0
            speakingTotal = 0
            speechQueue = []
        }
    }
}
