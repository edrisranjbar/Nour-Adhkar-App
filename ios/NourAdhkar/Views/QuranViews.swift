import SwiftUI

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

// Quran text comes from QuranDataService (bundled -> cache -> network),
// audio from AudioService/AdhanPlayer. See Services/.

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

private func quranTimeText(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return faNum("0:00") }
    let total = Int(seconds.rounded())
    return faNum(String(format: "%d:%02d", total / 60, total % 60))
}

// MARK: - Surah list

struct QuranView: View {
    @EnvironmentObject private var store: AppStore
    @StateObject private var data = QuranDataService.shared
    @StateObject private var audio = AudioService.shared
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
                            Text("تلاوت سوره‌ها با قاری دلخواه، دانلود آفلاین، اذان و اذکار صوتی")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.left").font(.caption).foregroundStyle(.secondary)
                    }
                    .nourCard()
                }
                .buttonStyle(.plain)

                QuranOfflineCard()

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
                            if audio.downloadedAyahCount(
                                reciterFolder: audio.selectedReciter.folder,
                                surah: info.number) >= info.ayahCount {
                                Image(systemName: "arrow.down.circle.fill")
                                    .foregroundStyle(Nour.accent)
                                    .accessibilityLabel("صوت این سوره دریافت شده است")
                            }
                            Text(info.arabicName).font(.title3).foregroundStyle(.secondary)
                        }
                        .nourCard()
                    }
                    .buttonStyle(.plain)
                }

                if filtered.isEmpty {
                    Text("سوره‌ای پیدا نشد.").foregroundStyle(.secondary).padding(.top, 24)
                }

                Text("متن عربی: Tanzil (tanzil.net) ـ ترجمه: \(data.translation.displayName)")
                    .font(.caption2).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center).padding(.top, 8)
            }
            .padding(16)
        }
        .background(store.darkMode ? Nour.darkBG : Nour.lightBG)
        .navigationTitle("قرآن")
        .searchable(text: $query, prompt: "جست‌وجوی سوره")
        .safeAreaInset(edge: .bottom) { QuranMiniPlayer() }
        .onAppear {
            bookmark = QuranBookmark.last
            data.selectTranslation(languageCode: store.language)
            data.loadIfNeeded()
            data.refreshCacheInfo()
            audio.refreshDownloads()
        }
    }
}

// MARK: - Offline status / download-all / storage

private struct QuranOfflineCard: View {
    @StateObject private var data = QuranDataService.shared
    @State private var confirmClear = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: data.isOfflineAvailable ? "checkmark.icloud.fill" : "icloud.and.arrow.down")
                    .foregroundStyle(Nour.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text(data.isOfflineAvailable ? "متن قرآن آفلاین در دسترس است" : "متن قرآن هنوز آفلاین نیست")
                        .font(.subheadline.bold())
                    Text("منبع: \(data.source.displayName)\(data.isOnline ? "" : " ـ بدون اینترنت")")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if !data.isOnline {
                    Label("آفلاین", systemImage: "wifi.slash")
                        .font(.caption.bold()).foregroundStyle(.orange)
                }
            }

            Picker("ترجمه", selection: Binding(
                get: { data.translation },
                set: { data.setTranslation($0) }
            )) {
                ForEach(QuranTranslation.allCases) { translation in
                    Text(translation.displayName).tag(translation)
                }
            }
            .pickerStyle(.menu)

            if data.isLoading && !data.isReady {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("در حال دریافت متن قرآن…").font(.subheadline).foregroundStyle(.secondary)
                }
            }

            if let progress = data.downloadProgress {
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: progress)
                    HStack {
                        Text("دریافت همه فایل‌های قرآن برای آفلاین… \(Int(progress * 100).fa)٪")
                            .font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Button("توقف") { data.cancelDownloadAll() }
                            .font(.caption.bold())
                    }
                    if let label = data.downloadLabel {
                        Text(label).font(.caption2).foregroundStyle(.secondary)
                            .lineLimit(1).truncationMode(.middle)
                    }
                }
            } else {
                HStack(spacing: 10) {
                    Button {
                        data.downloadAll()
                    } label: {
                        Label("دریافت همه برای آفلاین", systemImage: "arrow.down.circle")
                    }
                    .buttonStyle(.borderedProminent).tint(Nour.accent)
                    .disabled(!data.isOnline)
                    if data.errorMessage != nil || !data.isReady {
                        Button("تلاش دوباره") { data.retry() }
                            .buttonStyle(.bordered)
                    }
                }
                Text("همه ترجمه‌ها و فایل‌های متن قرآن (حدود ۱۵ مگابایت) روی دستگاه ذخیره می‌شود تا بدون اینترنت هم خوانده شود.")
                    .font(.caption2).foregroundStyle(.secondary)
            }

            if let error = data.errorMessage {
                Text(error).font(.caption).foregroundStyle(.red)
            }

            Divider()
            HStack {
                Text("حجم ذخیره‌شده روی دستگاه: \(faNum(data.cacheSizeText))")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("حذف فایل‌های دانلودی", role: .destructive) { confirmClear = true }
                    .font(.caption)
                    .disabled(data.cacheSizeBytes == 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .nourCard()
        .confirmationDialog("فایل‌های دانلودی متن قرآن حذف شود؟",
                            isPresented: $confirmClear, titleVisibility: .visible) {
            Button("حذف شود", role: .destructive) { data.clearCache() }
            Button("انصراف", role: .cancel) {}
        } message: {
            Text("متن داخل برنامه (اگر همراه نسخه منتشر شده باشد) حذف نمی‌شود و متن در حال نمایش تا پایان این نوبت می‌ماند.")
        }
    }
}

// MARK: - Reader

private struct QuranReaderView: View {
    @EnvironmentObject private var store: AppStore
    @StateObject private var data = QuranDataService.shared
    @StateObject private var audio = AudioService.shared
    let surah: QuranSurahInfo
    let initialAyah: Int
    @State private var showTranslation = true
    @State private var markedAyah: Int?

    var body: some View {
        Group {
            if let ayat = data.ayat(surah: surah.number) {
                reader(ayat: ayat)
            } else if data.isLoading {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("در حال دریافت متن قرآن…").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(spacing: 12) {
                    Image(systemName: data.isOnline ? "exclamationmark.triangle" : "wifi.slash")
                        .font(.title).foregroundStyle(.secondary)
                    Text(data.errorMessage ?? "متن قرآن هنوز دریافت نشده است.")
                        .multilineTextAlignment(.center).foregroundStyle(.secondary)
                    Button("دریافت متن قرآن") { data.retry() }
                        .buttonStyle(.borderedProminent).tint(Nour.accent)
                        .disabled(!data.isOnline)
                }
                .padding(24).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(store.darkMode ? Nour.darkBG : Nour.lightBG)
        .navigationTitle("سوره \(surah.persianName)")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { QuranMiniPlayer() }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("ترجمه", selection: Binding(
                        get: { data.translation },
                        set: { data.setTranslation($0) }
                    )) {
                        ForEach(QuranTranslation.allCases) { translation in
                            Text(translation.displayName).tag(translation)
                        }
                    }
                    Toggle(isOn: $showTranslation) { Label("نمایش ترجمه", systemImage: "text.book.closed") }
                    Button {
                        audio.play(reciter: audio.selectedReciter, surahNumber: surah.number,
                                   surahName: surah.persianName, ayahCount: surah.ayahCount)
                    } label: {
                        Label("پخش صوتی سوره", systemImage: "play.circle")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("گزینه‌های خواندن")
            }
        }
        .onAppear {
            data.loadIfNeeded()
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
                        Text("سوره \(surah.persianName) ـ \(surah.ayahCount.fa) آیه ـ \(data.translation.displayName)")
                            .font(.caption).foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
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

    private func isPlayingThis(_ ayah: QuranAyahText) -> Bool {
        audio.surahNumber == surah.number && audio.ayah == ayah.number && audio.isPlaying
    }

    private func ayahCard(_ ayah: QuranAyahText) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(ayah.number.fa)
                    .font(.caption.bold()).foregroundStyle(Nour.accent)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Nour.primaryContainer).clipShape(Capsule())
                if audio.isAyahDownloaded(reciterFolder: audio.selectedReciter.folder,
                                           surah: surah.number, ayah: ayah.number) {
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.caption).foregroundStyle(Nour.accent)
                        .accessibilityLabel("صوت این آیه دریافت شده است")
                }
                Spacer()
                Button {
                    if isPlayingThis(ayah) {
                        audio.pause()
                    } else {
                        audio.play(reciter: audio.selectedReciter, surahNumber: surah.number,
                                   surahName: surah.persianName, ayahCount: surah.ayahCount,
                                   fromAyah: ayah.number)
                    }
                } label: {
                    Image(systemName: isPlayingThis(ayah) ? "pause.circle.fill" : "play.circle")
                }
                .accessibilityLabel(isPlayingThis(ayah) ? "توقف پخش این آیه" : "پخش از این آیه")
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
                .stroke(isPlayingThis(ayah) ? Nour.accent
                        : (markedAyah == ayah.number ? Nour.accent.opacity(0.5) : Color.clear),
                        lineWidth: 1.5)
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

// MARK: - Mini player (playback continues outside the audio screen)

private struct QuranMiniPlayer: View {
    @StateObject private var audio = AudioService.shared

    var body: some View {
        if audio.surahNumber != nil {
            HStack(spacing: 14) {
                Button { audio.togglePlayPause() } label: {
                    if audio.isBuffering {
                        ProgressView()
                    } else {
                        Image(systemName: audio.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                            .font(.title)
                    }
                }
                .accessibilityLabel(audio.isPlaying ? "توقف" : "پخش")
                VStack(alignment: .leading, spacing: 2) {
                    Text("سوره \(audio.surahName)").font(.subheadline.bold()).lineLimit(1)
                    Text("\(audio.reciter?.name ?? "") ـ آیه \(audio.ayah.fa) از \(audio.ayahCount.fa)")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                Button { audio.nextAyah() } label: { Image(systemName: "forward.fill") }
                    .disabled(audio.ayah >= audio.ayahCount)
                    .accessibilityLabel("آیه بعد")
                Button { audio.stop() } label: { Image(systemName: "stop.circle") }
                    .accessibilityLabel("بستن پخش‌کننده")
            }
            .foregroundStyle(Nour.accent)
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(.ultraThinMaterial)
        }
    }
}

// MARK: - Quran audio screen

struct QuranAudioView: View {
    @EnvironmentObject private var store: AppStore
    @StateObject private var audio = AudioService.shared
    @State private var query = ""
    @State private var confirmDeleteAll = false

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
                reciterCard
                if let error = audio.errorMessage {
                    Text(error).font(.subheadline).foregroundStyle(.red)
                        .frame(maxWidth: .infinity).nourCard()
                }
                if audio.isDownloading {
                    downloadingCard
                }
                downloadsCard
                AdhanAudioCard()
                ForEach(filtered) { info in
                    surahRow(info)
                }
                if filtered.isEmpty {
                    Text("سوره‌ای پیدا نشد.").foregroundStyle(.secondary).padding(.top, 24)
                }
                Text("صوت: everyayah.com ـ سوره‌های دریافت‌شده بدون اینترنت پخش می‌شوند.")
                    .font(.caption2).foregroundStyle(.secondary).padding(.top, 8)
            }
            .padding(16)
        }
        .background(store.darkMode ? Nour.darkBG : Nour.lightBG)
        .navigationTitle("قرآن صوتی")
        .searchable(text: $query, prompt: "جست‌وجوی سوره")
        .safeAreaInset(edge: .bottom) { QuranPlayerBar() }
        .onAppear { audio.refreshDownloads() }
        .confirmationDialog("همه صوت‌های دانلودی حذف شود؟",
                            isPresented: $confirmDeleteAll, titleVisibility: .visible) {
            Button("حذف همه", role: .destructive) { audio.deleteAllDownloads() }
            Button("انصراف", role: .cancel) {}
        }
    }

    private var reciterCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("انتخاب قاری").font(.headline)
            ForEach(QuranReciterInfo.all) { reciter in
                Button {
                    audio.selectedReciter = reciter
                    // Switching reciter mid-surah restarts the current ayah
                    // with the new voice.
                    if let surahNumber = audio.surahNumber,
                       let info = quranSurahs.first(where: { $0.number == surahNumber }) {
                        audio.play(reciter: reciter, surahNumber: info.number,
                                   surahName: info.persianName, ayahCount: info.ayahCount,
                                   fromAyah: max(1, audio.ayah))
                    }
                } label: {
                    HStack {
                        Image(systemName: audio.selectedReciter == reciter ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(audio.selectedReciter == reciter ? Nour.accent : .secondary)
                        Text(reciter.name).foregroundStyle(.primary)
                        Spacer()
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).nourCard()
    }

    private var downloadingCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("در حال دریافت صوت…").font(.subheadline.bold())
                Spacer()
                Button("توقف") { audio.cancelDownload() }.font(.caption.bold())
            }
            if let progress = audio.downloadProgress {
                ProgressView(value: progress)
                Text("\(audio.downloadLabel ?? "") ـ \(Int(progress * 100).fa)٪")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).nourCard()
    }

    private var downloadsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("دانلودهای آفلاین").font(.headline)
                Spacer()
                Text(faNum(audio.totalDownloadedText))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if audio.downloadedSurahs.isEmpty {
                Text("هنوز سوره‌ای دریافت نشده است. با دکمه دانلود کنار هر سوره، صوت آن برای پخش بدون اینترنت ذخیره می‌شود.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                ForEach(audio.downloadedSurahs) { item in
                    HStack(spacing: 10) {
                        Image(systemName: "arrow.down.circle.fill").foregroundStyle(Nour.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("سوره \(quranSurahs.first { $0.number == item.surah }?.persianName ?? item.surah.fa)")
                                .font(.subheadline.bold())
                            Text("\(item.reciterName) ـ \(item.ayahCount.fa) آیه ـ \(faNum(item.sizeText))")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button(role: .destructive) {
                            audio.deleteDownloaded(reciterFolder: item.reciterFolder, surah: item.surah)
                        } label: {
                            Image(systemName: "trash")
                        }
                        .accessibilityLabel("حذف دانلود این سوره")
                    }
                }
                Button("حذف همه دانلودها", role: .destructive) { confirmDeleteAll = true }
                    .font(.caption)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).nourCard()
    }

    private func surahRow(_ info: QuranSurahInfo) -> some View {
        let downloaded = audio.downloadedAyahCount(
            reciterFolder: audio.selectedReciter.folder, surah: info.number)
        let isCurrent = audio.surahNumber == info.number
            && audio.reciter == audio.selectedReciter
        return HStack(spacing: 12) {
            Button {
                if isCurrent {
                    audio.togglePlayPause()
                } else {
                    audio.play(reciter: audio.selectedReciter, surahNumber: info.number,
                               surahName: info.persianName, ayahCount: info.ayahCount)
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: isCurrent && audio.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.title2).foregroundStyle(Nour.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("سوره \(info.persianName)").font(.body.bold()).foregroundStyle(.primary)
                        Text(isCurrent
                             ? "آیه \(audio.ayah.fa) از \(info.ayahCount.fa)"
                             : "\(info.ayahCount.fa) آیه")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .buttonStyle(.plain)
            Spacer()
            if downloaded >= info.ayahCount {
                Label("آفلاین", systemImage: "checkmark.circle.fill")
                    .font(.caption).foregroundStyle(Nour.accent)
            } else {
                if downloaded > 0 {
                    Text("\(downloaded.fa)/\(info.ayahCount.fa)")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Button {
                    audio.downloadSurah(reciter: audio.selectedReciter, surahNumber: info.number,
                                        surahName: info.persianName, ayahCount: info.ayahCount)
                } label: {
                    Image(systemName: "arrow.down.circle").font(.title3)
                }
                .disabled(audio.isDownloading)
                .accessibilityLabel("دریافت صوت سوره \(info.persianName) برای آفلاین")
            }
        }
        .nourCard()
    }
}

// MARK: - Full player bar (seek, rate, repeat)

private struct QuranPlayerBar: View {
    @StateObject private var audio = AudioService.shared
    @State private var scrubValue: Double?

    var body: some View {
        if audio.surahNumber != nil {
            VStack(spacing: 8) {
                HStack(spacing: 10) {
                    Text(quranTimeText(scrubValue ?? audio.currentTime))
                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    Slider(
                        value: Binding(
                            get: { scrubValue ?? audio.currentTime },
                            set: { scrubValue = $0 }
                        ),
                        in: 0...max(audio.duration, 0.1)
                    ) { editing in
                        if !editing, let value = scrubValue {
                            audio.seek(to: value)
                            scrubValue = nil
                        }
                    }
                    .disabled(audio.duration <= 0)
                    .accessibilityLabel("جای پخش در آیه")
                    Text(quranTimeText(audio.duration))
                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                HStack(spacing: 18) {
                    Button { audio.previousAyah() } label: { Image(systemName: "backward.fill") }
                        .disabled(audio.ayah <= 1)
                        .accessibilityLabel("آیه قبل")
                    Button { audio.seekBy(-10) } label: {
                        Image(systemName: "gobackward.10")
                    }
                    .accessibilityLabel("ده ثانیه عقب")
                    Button { audio.togglePlayPause() } label: {
                        if audio.isBuffering {
                            ProgressView().frame(width: 44, height: 44)
                        } else {
                            Image(systemName: audio.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                                .font(.system(size: 44))
                        }
                    }
                    .accessibilityLabel(audio.isPlaying ? "توقف" : "پخش")
                    Button { audio.seekBy(10) } label: {
                        Image(systemName: "goforward.10")
                    }
                    .accessibilityLabel("ده ثانیه جلو")
                    Button { audio.nextAyah() } label: { Image(systemName: "forward.fill") }
                        .disabled(audio.ayah >= audio.ayahCount)
                        .accessibilityLabel("آیه بعد")
                    Spacer()
                    VStack(alignment: .leading, spacing: 2) {
                        Text("سوره \(audio.surahName)").font(.subheadline.bold()).lineLimit(1)
                        Text("آیه \(audio.ayah.fa) از \(audio.ayahCount.fa)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                HStack(spacing: 18) {
                    Menu {
                        ForEach(AudioService.rateOptions, id: \.self) { rate in
                            Button {
                                audio.playbackRate = rate
                            } label: {
                                if audio.playbackRate == rate {
                                    Label(faNum(String(format: "%.2gx", Double(rate))), systemImage: "checkmark")
                                } else {
                                    Text(faNum(String(format: "%.2gx", Double(rate))))
                                }
                            }
                        }
                    } label: {
                        Label(faNum(String(format: "%.2gx", Double(audio.playbackRate))),
                              systemImage: "speedometer")
                            .font(.caption.bold())
                    }
                    .accessibilityLabel("سرعت پخش")
                    Button {
                        audio.repeatMode = audio.repeatMode.next
                    } label: {
                        Label(audio.repeatMode.displayName,
                              systemImage: audio.repeatMode == .ayah ? "repeat.1" : "repeat")
                            .font(.caption.bold())
                            .foregroundStyle(audio.repeatMode == .off ? .secondary : Nour.accent)
                    }
                    .accessibilityLabel("حالت تکرار: \(audio.repeatMode.displayName)")
                    Spacer()
                    Text(audio.reciter?.name ?? "")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    Button { audio.stop() } label: { Image(systemName: "stop.circle") }
                        .accessibilityLabel("بستن پخش‌کننده")
                }
            }
            .foregroundStyle(Nour.accent)
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(.ultraThinMaterial)
        }
    }
}

// MARK: - Adhan + adhkar speech card

private struct AdhanAudioCard: View {
    @EnvironmentObject private var store: AppStore
    @StateObject private var adhan = AdhanPlayer.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("اذان و اذکار صوتی").font(.headline)

            Picker("صدای اذان", selection: $adhan.selectedRecordingID) {
                ForEach(AdhanPlayer.recordings) { recording in
                    Text(recording.name).tag(recording.id)
                }
            }
            .pickerStyle(.menu)

            if !adhan.anyBundled && !adhan.hasCustomDownload {
                Text("فایل‌های اذان هنوز در این نسخه برنامه نیستند (با اسکریپت prepare-adhan در ساخت نهایی اضافه می‌شوند). تا آن زمان می‌توانید نشانی اینترنتی یک فایل اذان را وارد کنید یا خوانش متنی را بشنوید.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            HStack(spacing: 12) {
                Button {
                    adhan.toggleAdhan()
                } label: {
                    Label(adhan.isPlaying ? "توقف اذان" : "پخش اذان",
                          systemImage: adhan.isPlaying ? "stop.circle.fill" : "play.circle.fill")
                }
                .buttonStyle(.borderedProminent).tint(Nour.accent)
                VStack(alignment: .leading, spacing: 4) {
                    Text("بلندی صدا: \(Int(adhan.volume * 100).fa)٪")
                        .font(.caption).foregroundStyle(.secondary)
                    Slider(value: $adhan.volume, in: 0.1...1, step: 0.1)
                        .accessibilityLabel("بلندی صدای اذان")
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text("اذان دلخواه از اینترنت").font(.subheadline.bold())
                TextField("https://…/adhan.mp3", text: $adhan.customURLString)
                    .textFieldStyle(.roundedBorder)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .environment(\.layoutDirection, .leftToRight)
                HStack(spacing: 10) {
                    Button {
                        adhan.downloadCustomAdhan()
                    } label: {
                        if adhan.isDownloadingCustom {
                            ProgressView()
                        } else {
                            Label("دریافت و ذخیره", systemImage: "arrow.down.circle")
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(adhan.isDownloadingCustom)
                    if adhan.hasCustomDownload {
                        Label("ذخیره شده است", systemImage: "checkmark.circle.fill")
                            .font(.caption).foregroundStyle(Nour.accent)
                        Button("حذف", role: .destructive) { adhan.deleteCustomAdhan() }
                            .font(.caption)
                    }
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text("خوانش اذکار با صدای مصنوعی عربی").font(.subheadline.bold())
                if adhan.isSpeaking {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("در حال خواندن \(adhan.speakingIndex.fa) از \(adhan.speakingTotal.fa)…")
                            .font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Button("توقف", role: .destructive) { adhan.stopSpeech() }
                            .font(.caption.bold())
                    }
                } else {
                    HStack(spacing: 10) {
                        Button("اذکار صبحگاه") {
                            adhan.speak(texts: store.items("morning").map(\.arabic))
                        }
                        .buttonStyle(.bordered)
                        Button("اذکار شامگاه") {
                            adhan.speak(texts: store.items("evening").map(\.arabic))
                        }
                        .buttonStyle(.bordered)
                        Button("متن اذان") { adhan.speakAdhanText() }
                            .buttonStyle(.bordered)
                    }
                    Text("این خوانش، صدای ضبط‌شده مؤذن نیست؛ متن عربی با صدای مصنوعی دستگاه خوانده می‌شود.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }

            if let error = adhan.errorMessage {
                Text(error).font(.caption).foregroundStyle(.red)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).nourCard()
    }
}
