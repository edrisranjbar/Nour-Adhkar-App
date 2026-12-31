import SwiftUI
import AVFoundation

// MARK: - Surah catalogue (Persian name + ayah count, mushaf order)

private struct QuranSurahInfo: Identifiable, Hashable {
    let number: Int
    let persianName: String
    let arabicName: String
    let ayahCount: Int
    var id: Int { number }
}

private let quranSurahs: [QuranSurahInfo] = {
    let persian = ["فاتحه","بقره","آل‌عمران","نساء","مائده","انعام","اعراف","انفال","توبه","یونس",
        "هود","یوسف","رعد","ابراهیم","حجر","نحل","اسراء","کهف","مریم","طه",
        "انبیاء","حج","مؤمنون","نور","فرقان","شعراء","نمل","قصص","عنکبوت","روم",
        "لقمان","سجده","احزاب","سبأ","فاطر","یس","صافات","ص","زمر","غافر",
        "فصلت","شوری","زخرف","دخان","جاثیه","احقاف","محمد","فتح","حجرات","ق",
        "ذاریات","طور","نجم","قمر","رحمن","واقعه","حدید","مجادله","حشر","ممتحنه",
        "صف","جمعه","منافقون","تغابن","طلاق","تحریم","ملک","قلم","حاقه","معارج",
        "نوح","جن","مزمل","مدثر","قیامت","انسان","مرسلات","نبأ","نازعات","عبس",
        "تکویر","انفطار","مطففین","انشقاق","بروج","طارق","اعلی","غاشیه","فجر","بلد",
        "شمس","لیل","ضحی","شرح","تین","علق","قدر","بینه","زلزله","عادیات",
        "قارعه","تکاثر","عصر","همزه","فیل","قریش","ماعون","کوثر","کافرون","نصر",
        "مسد","اخلاص","فلق","ناس"]
    let arabic = ["الفاتحة","البقرة","آل عمران","النساء","المائدة","الأنعام","الأعراف","الأنفال","التوبة","يونس",
        "هود","يوسف","الرعد","إبراهيم","الحجر","النحل","الإسراء","الكهف","مريم","طه",
        "الأنبياء","الحج","المؤمنون","النور","الفرقان","الشعراء","النمل","القصص","العنكبوت","الروم",
        "لقمان","السجدة","الأحزاب","سبأ","فاطر","يس","الصافات","ص","الزمر","غافر",
        "فصلت","الشورى","الزخرف","الدخان","الجاثية","الأحقاف","محمد","الفتح","الحجرات","ق",
        "الذاريات","الطور","النجم","القمر","الرحمن","الواقعة","الحديد","المجادلة","الحشر","الممتحنة",
        "الصف","الجمعة","المنافقون","التغابن","الطلاق","التحريم","الملك","القلم","الحاقة","المعارج",
        "نوح","الجن","المزمل","المدثر","القيامة","الإنسان","المرسلات","النبأ","النازعات","عبس",
        "التكوير","الانفطار","المطففين","الانشقاق","البروج","الطارق","الأعلى","الغاشية","الفجر","البلد",
        "الشمس","الليل","الضحى","الشرح","التين","العلق","القدر","البينة","الزلزلة","العاديات",
        "القارعة","التكاثر","العصر","الهمزة","الفيل","قريش","الماعون","الكوثر","الكافرون","النصر",
        "المسد","الإخلاص","الفلق","الناس"]
    let counts = [7,286,200,176,120,165,206,75,129,109,123,111,43,52,99,128,111,110,98,135,
        112,78,118,64,77,227,93,88,69,60,34,30,73,54,45,83,182,88,75,85,
        54,53,89,59,37,35,38,29,18,45,60,49,62,55,78,96,29,22,24,13,
        14,11,11,18,12,12,30,52,52,44,28,28,20,56,40,31,50,40,46,42,
        29,19,36,25,22,17,19,26,30,20,15,21,11,8,8,19,5,8,8,11,11,
        8,3,9,5,4,7,3,6,3,5,4,5,6]
    return (0..<114).map { QuranSurahInfo(number: $0 + 1, persianName: persian[$0],
                                          arabicName: arabic[$0], ayahCount: counts[$0]) }
}()

private func quranNormalized(_ s: String) -> String {
    var t = s
    for (a, b) in [("ي", "ی"), ("ك", "ک"), ("ة", "ه"), ("ؤ", "و"), ("إ", "ا"), ("أ", "ا"),
                   ("آ", "ا"), ("ٰ", ""), ("‌", ""), (" ", "")] {
        t = t.replacingOccurrences(of: a, with: b)
    }
    // Persian/Arabic-Indic digits -> Latin, so "١٨" and "۱۸" both find surah 18.
    let fa = "۰۱۲۳۴۵۶۷۸۹", ar = "٠١٢٣٤٥٦٧٨٩"
    return String(t.map { c in
        if let i = fa.firstIndex(of: c) { return Character(String(fa.distance(from: fa.startIndex, to: i))) }
        if let i = ar.firstIndex(of: c) { return Character(String(ar.distance(from: ar.startIndex, to: i))) }
        return c
    })
}

// MARK: - Quran text download / cache / parse

private struct QuranAyahText: Identifiable, Hashable, Sendable {
    let surah: Int
    let number: Int
    let arabic: String
    let translation: String
    var id: String { "\(surah):\(number)" }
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

@MainActor
private final class QuranTextStore: ObservableObject {
    static let shared = QuranTextStore()
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?
    private var cache: [Int: [QuranAyahText]] = [:]
    private var loadTask: Task<Void, Never>?

    private static let xmlURL = URL(string: "https://raw.githubusercontent.com/edrisranjbar/Nour-Adhkar-App/main/app/src/main/assets/quran/tanzil-uthmani.xml")!
    private static let translationURL = URL(string: "https://raw.githubusercontent.com/edrisranjbar/Nour-Adhkar-App/main/app/src/main/assets/quran/translation-fa-khorramdel.txt")!

    func ayat(surah: Int) -> [QuranAyahText]? { cache[surah] }
    var isReady: Bool { !cache.isEmpty }

    func loadIfNeeded(force: Bool = false) {
        if isLoading || (isReady && !force) { return }
        isLoading = true
        errorMessage = nil
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            do {
                let parsed = try await Self.downloadAndParse(force: force)
                guard let self, !Task.isCancelled else { return }
                self.cache = parsed
                self.isLoading = false
            } catch {
                guard let self, !Task.isCancelled else { return }
                self.isLoading = false
                self.errorMessage = "دریافت متن قرآن ممکن نشد. اتصال اینترنت را بررسی کنید و دوباره تلاش کنید."
            }
        }
    }

    /// Downloads both files once into Application Support, then reads from disk.
    private nonisolated static func downloadAndParse(force: Bool) async throws -> [Int: [QuranAyahText]] {
        let dir = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                              appropriateFor: nil, create: true)
            .appendingPathComponent("NourAdhkar/quran", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let xmlData = try await cachedData(url: xmlURL, file: dir.appendingPathComponent("tanzil-uthmani.xml"), force: force)
        let faData = try await cachedData(url: translationURL, file: dir.appendingPathComponent("translation-fa-khorramdel.txt"), force: force)
        return try await Task.detached(priority: .userInitiated) {
            // Translation lines: "surah|ayah|text" (comment lines start with #).
            var translations: [String: String] = [:]
            if let text = String(data: faData, encoding: .utf8) {
                for line in text.split(separator: "\n") where !line.hasPrefix("#") {
                    let parts = line.split(separator: "|", maxSplits: 2, omittingEmptySubsequences: false)
                    if parts.count == 3 { translations["\(parts[0]):\(parts[1])"] = String(parts[2]) }
                }
            }
            let delegate = TanzilXMLDelegate()
            let parser = XMLParser(data: xmlData)
            parser.delegate = delegate
            guard parser.parse(), !delegate.ayat.isEmpty else { throw URLError(.cannotParseResponse) }
            var result: [Int: [QuranAyahText]] = [:]
            for (surah, list) in delegate.ayat {
                result[surah] = list.sorted { $0.0 < $1.0 }.map {
                    QuranAyahText(surah: surah, number: $0.0, arabic: $0.1,
                                  translation: translations["\(surah):\($0.0)"] ?? "")
                }
            }
            return result
        }.value
    }

    private nonisolated static func cachedData(url: URL, file: URL, force: Bool) async throws -> Data {
        if !force, let data = try? Data(contentsOf: file), !data.isEmpty { return data }
        let (data, response) = try await URLSession.shared.data(from: url)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            // Fall back to a stale cache rather than failing outright.
            if let stale = try? Data(contentsOf: file), !stale.isEmpty { return stale }
            throw URLError(.badServerResponse)
        }
        try? data.write(to: file, options: .atomic)
        return data
    }
}

// MARK: - Last-read bookmark (UserDefaults)

private enum QuranBookmark {
    static let surahKey = "nour.quran.lastSurah"
    static let ayahKey = "nour.quran.lastAyah"
    static var last: (surah: Int, ayah: Int)? {
        let s = UserDefaults.standard.integer(forKey: surahKey)
        let a = UserDefaults.standard.integer(forKey: ayahKey)
        return (1...114).contains(s) && a > 0 ? (s, a) : nil
    }
    static func save(surah: Int, ayah: Int) {
        UserDefaults.standard.set(surah, forKey: surahKey)
        UserDefaults.standard.set(ayah, forKey: ayahKey)
    }
}

// MARK: - Surah list

struct QuranView: View {
    @EnvironmentObject private var store: AppStore
    @StateObject private var textStore = QuranTextStore.shared
    @State private var query = ""
    @State private var bookmark = QuranBookmark.last

    private var filtered: [QuranSurahInfo] {
        let q = quranNormalized(query.trimmingCharacters(in: .whitespaces))
        guard !q.isEmpty else { return quranSurahs }
        return quranSurahs.filter {
            quranNormalized($0.persianName).contains(q) || quranNormalized($0.arabicName).contains(q)
                || String($0.number) == q
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                if let bookmark, let info = quranSurahs.first(where: { $0.number == bookmark.surah }) {
                    NavigationLink {
                        QuranReaderView(surah: info, initialAyah: bookmark.ayah)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "bookmark.fill").foregroundStyle(Nour.accent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("ادامه تلاوت").font(.subheadline.bold())
                                Text("سوره \(info.persianName)، آیه \(bookmark.ayah.fa)")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.left").font(.caption).foregroundStyle(.secondary)
                        }
                        .nourCard()
                    }
                    .buttonStyle(.plain)
                }

                NavigationLink { QuranAudioView() } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "headphones").foregroundStyle(Nour.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("قرآن صوتی").font(.subheadline.bold())
                            Text("تلاوت سوره‌ها با قاری دلخواه").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.left").font(.caption).foregroundStyle(.secondary)
                    }
                    .nourCard()
                }
                .buttonStyle(.plain)

                if textStore.isLoading && !textStore.isReady {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("در حال دریافت متن قرآن…").font(.subheadline).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity).nourCard()
                } else if let error = textStore.errorMessage, !textStore.isReady {
                    VStack(spacing: 10) {
                        Text(error).font(.subheadline).multilineTextAlignment(.center)
                        Button("تلاش دوباره") { textStore.loadIfNeeded(force: true) }
                            .buttonStyle(.borderedProminent).tint(Nour.accent)
                    }
                    .frame(maxWidth: .infinity).nourCard()
                }

                ForEach(filtered) { info in
                    NavigationLink { QuranReaderView(surah: info, initialAyah: 1) } label: {
                        HStack(spacing: 12) {
                            Text(info.number.fa)
                                .font(.subheadline.bold()).foregroundStyle(Nour.accent)
                                .frame(width: 40, height: 40)
                                .background(Nour.primaryContainer)
                                .clipShape(Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                Text("سوره \(info.persianName)").font(.body.bold())
                                Text("\(info.ayahCount.fa) آیه").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(info.arabicName).font(.title3).foregroundStyle(.secondary)
                        }
                        .nourCard()
                    }
                    .buttonStyle(.plain)
                }

                if filtered.isEmpty {
                    Text("سوره‌ای پیدا نشد.").foregroundStyle(.secondary).padding(.top, 24)
                }

                Text("متن عربی: Tanzil (tanzil.net) ـ ترجمه فارسی: دکتر مصطفی خرمدل")
                    .font(.caption2).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center).padding(.top, 8)
            }
            .padding(16)
        }
        .background(store.darkMode ? Nour.darkBG : Nour.lightBG)
        .navigationTitle("قرآن")
        .searchable(text: $query, prompt: "جست‌وجوی سوره")
        .onAppear {
            bookmark = QuranBookmark.last
            textStore.loadIfNeeded()
        }
    }
}

// MARK: - Reader

private struct QuranReaderView: View {
    @EnvironmentObject private var store: AppStore
    @StateObject private var textStore = QuranTextStore.shared
    let surah: QuranSurahInfo
    let initialAyah: Int
    @State private var showTranslation = true
    @State private var markedAyah: Int?

    var body: some View {
        Group {
            if let ayat = textStore.ayat(surah: surah.number) {
                reader(ayat: ayat)
            } else if textStore.isLoading {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("در حال دریافت متن قرآن…").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(spacing: 12) {
                    Text(textStore.errorMessage ?? "متن قرآن هنوز دریافت نشده است.")
                        .multilineTextAlignment(.center).foregroundStyle(.secondary)
                    Button("دریافت متن قرآن") { textStore.loadIfNeeded(force: true) }
                        .buttonStyle(.borderedProminent).tint(Nour.accent)
                }
                .padding(24).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(store.darkMode ? Nour.darkBG : Nour.lightBG)
        .navigationTitle("سوره \(surah.persianName)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Toggle(isOn: $showTranslation) { Image(systemName: "text.book.closed") }
                    .toggleStyle(.button)
                    .accessibilityLabel("نمایش ترجمه")
            }
        }
        .onAppear {
            textStore.loadIfNeeded()
            markedAyah = QuranBookmark.last?.surah == surah.number ? QuranBookmark.last?.ayah : nil
            QuranBookmark.save(surah: surah.number, ayah: max(1, initialAyah))
        }
    }

    private func reader(ayat: [QuranAyahText]) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 10) {
                    VStack(spacing: 4) {
                        Text(surah.arabicName).font(.title2.bold())
                        Text("سوره \(surah.persianName) ـ \(surah.ayahCount.fa) آیه")
                            .font(.caption).foregroundStyle(.secondary)
                        if surah.number != 1 && surah.number != 9 {
                            Text("بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ")
                                .font(.title3).padding(.top, 6)
                        }
                    }
                    .frame(maxWidth: .infinity).nourCard()

                    ForEach(ayat) { ayah in
                        ayahCard(ayah).id(ayah.number)
                    }
                }
                .padding(16)
            }
            .onAppear {
                if initialAyah > 1 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        withAnimation { proxy.scrollTo(initialAyah, anchor: .top) }
                    }
                }
            }
        }
    }

    private func ayahCard(_ ayah: QuranAyahText) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(ayah.number.fa)
                    .font(.caption.bold()).foregroundStyle(Nour.accent)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Nour.primaryContainer).clipShape(Capsule())
                Spacer()
                Button {
                    QuranBookmark.save(surah: surah.number, ayah: ayah.number)
                    markedAyah = ayah.number
                    store.haptic()
                } label: {
                    Image(systemName: markedAyah == ayah.number ? "bookmark.fill" : "bookmark")
                }
                .accessibilityLabel("نشانه‌گذاری این آیه")
                ShareLink(item: shareText(ayah)) { Image(systemName: "square.and.arrow.up") }
                    .accessibilityLabel("اشتراک‌گذاری آیه")
            }
            Text(ayah.arabic)
                .font(.system(size: 24 * store.fontScale))
                .lineSpacing(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .multilineTextAlignment(.leading)
            if showTranslation && !ayah.translation.isEmpty {
                Divider()
                Text(ayah.translation)
                    .font(.system(size: 16 * store.fontScale))
                    .lineSpacing(6).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .nourCard()
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(markedAyah == ayah.number ? Nour.accent : Color.clear, lineWidth: 1.5)
        )
        .onTapGesture {
            QuranBookmark.save(surah: surah.number, ayah: ayah.number)
            markedAyah = ayah.number
        }
    }

    private func shareText(_ ayah: QuranAyahText) -> String {
        var parts = [ayah.arabic]
        if !ayah.translation.isEmpty { parts.append(ayah.translation) }
        parts.append("سوره \(surah.persianName)، آیه \(ayah.number.fa) ـ اذکار نور")
        return parts.joined(separator: "\n\n")
    }
}

// MARK: - Quran audio (everyayah.com, streamed ayah by ayah through a surah)

private struct QuranReciterInfo: Identifiable, Hashable {
    let folder: String
    let name: String
    var id: String { folder }
    /// everyayah.com serves one file per ayah: SSSAAA.mp3
    func ayahURL(surah: Int, ayah: Int) -> URL? {
        URL(string: String(format: "https://everyayah.com/data/%@/%03d%03d.mp3", folder, surah, ayah))
    }
}

private let quranReciters: [QuranReciterInfo] = [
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

@MainActor
private final class QuranAudioPlayer: ObservableObject {
    @Published private(set) var reciter: QuranReciterInfo?
    @Published private(set) var surah: QuranSurahInfo?
    @Published private(set) var ayah = 0
    @Published private(set) var isPlaying = false
    @Published private(set) var errorMessage: String?

    private let player = AVPlayer()
    private var endObserver: NSObjectProtocol?
    private var statusObservation: NSKeyValueObservation?

    init() {
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main
        ) { [weak self] note in
            Task { @MainActor in
                guard let self, let item = note.object as? AVPlayerItem,
                      item === self.player.currentItem else { return }
                self.advance()
            }
        }
    }

    deinit {
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
    }

    func play(reciter: QuranReciterInfo, surah: QuranSurahInfo, fromAyah: Int = 1) {
        self.reciter = reciter
        self.surah = surah
        errorMessage = nil
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        load(ayah: min(max(1, fromAyah), surah.ayahCount))
    }

    private func load(ayah: Int) {
        guard let reciter, let surah, let url = reciter.ayahURL(surah: surah.number, ayah: ayah) else { return }
        self.ayah = ayah
        let item = AVPlayerItem(url: url)
        statusObservation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            guard item.status == .failed else { return }
            Task { @MainActor in
                self?.isPlaying = false
                self?.errorMessage = "پخش صوت ممکن نشد. اتصال اینترنت را بررسی کنید."
            }
        }
        player.replaceCurrentItem(with: item)
        player.play()
        isPlaying = true
    }

    private func advance() {
        guard let surah else { return }
        if ayah < surah.ayahCount {
            load(ayah: ayah + 1)
        } else {
            isPlaying = false
            ayah = surah.ayahCount
        }
    }

    func togglePlayPause() {
        guard surah != nil else { return }
        if isPlaying {
            player.pause()
            isPlaying = false
        } else {
            if player.currentItem == nil, let reciter, let surah {
                play(reciter: reciter, surah: surah, fromAyah: ayah)
            } else {
                player.play()
                isPlaying = true
            }
        }
    }

    func nextAyah() {
        guard let surah, ayah < surah.ayahCount else { return }
        load(ayah: ayah + 1)
    }

    func previousAyah() {
        guard surah != nil, ayah > 1 else { return }
        load(ayah: ayah - 1)
    }

    func stop() {
        player.pause()
        player.replaceCurrentItem(with: nil)
        isPlaying = false
        surah = nil
        ayah = 0
    }
}

struct QuranAudioView: View {
    @EnvironmentObject private var store: AppStore
    @StateObject private var audio = QuranAudioPlayer()
    @State private var selectedReciter = quranReciters[0]
    @State private var query = ""

    private var filtered: [QuranSurahInfo] {
        let q = quranNormalized(query.trimmingCharacters(in: .whitespaces))
        guard !q.isEmpty else { return quranSurahs }
        return quranSurahs.filter {
            quranNormalized($0.persianName).contains(q) || quranNormalized($0.arabicName).contains(q)
                || String($0.number) == q
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("انتخاب قاری").font(.headline)
                    ForEach(quranReciters) { reciter in
                        Button {
                            selectedReciter = reciter
                            // Switching reciter mid-surah restarts the current ayah with the new voice.
                            if let surah = audio.surah {
                                audio.play(reciter: reciter, surah: surah, fromAyah: max(1, audio.ayah))
                            }
                        } label: {
                            HStack {
                                Image(systemName: selectedReciter == reciter ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(selectedReciter == reciter ? Nour.accent : .secondary)
                                Text(reciter.name).foregroundStyle(.primary)
                                Spacer()
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading).nourCard()

                if let error = audio.errorMessage {
                    Text(error).font(.subheadline).foregroundStyle(.red)
                        .frame(maxWidth: .infinity).nourCard()
                }

                ForEach(filtered) { info in
                    Button {
                        if audio.surah == info && audio.reciter == selectedReciter {
                            audio.togglePlayPause()
                        } else {
                            audio.play(reciter: selectedReciter, surah: info)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: audio.surah == info && audio.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                                .font(.title2).foregroundStyle(Nour.accent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("سوره \(info.persianName)").font(.body.bold()).foregroundStyle(.primary)
                                Text("\(info.ayahCount.fa) آیه").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if audio.surah == info {
                                Text("آیه \(audio.ayah.fa) از \(info.ayahCount.fa)")
                                    .font(.caption).foregroundStyle(Nour.accent)
                            }
                        }
                        .nourCard()
                    }
                    .buttonStyle(.plain)
                }

                if filtered.isEmpty {
                    Text("سوره‌ای پیدا نشد.").foregroundStyle(.secondary).padding(.top, 24)
                }
                Text("صوت: everyayah.com ـ برای پخش، اتصال اینترنت لازم است.")
                    .font(.caption2).foregroundStyle(.secondary).padding(.top, 8)
            }
            .padding(16)
        }
        .background(store.darkMode ? Nour.darkBG : Nour.lightBG)
        .navigationTitle("قرآن صوتی")
        .searchable(text: $query, prompt: "جست‌وجوی سوره")
        .safeAreaInset(edge: .bottom) {
            if let surah = audio.surah {
                HStack(spacing: 16) {
                    Button { audio.previousAyah() } label: { Image(systemName: "backward.fill") }
                        .disabled(audio.ayah <= 1)
                    Button { audio.togglePlayPause() } label: {
                        Image(systemName: audio.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                            .font(.largeTitle)
                    }
                    Button { audio.nextAyah() } label: { Image(systemName: "forward.fill") }
                        .disabled(audio.ayah >= surah.ayahCount)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("سوره \(surah.persianName)").font(.subheadline.bold())
                        Text("\(audio.reciter?.name ?? "") ـ آیه \(audio.ayah.fa) از \(surah.ayahCount.fa)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button { audio.stop() } label: { Image(systemName: "stop.circle") }
                }
                .foregroundStyle(Nour.accent)
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(.ultraThinMaterial)
            }
        }
    }
}
