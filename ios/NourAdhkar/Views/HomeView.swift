import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.colorScheme) var scheme
    @Binding var selectedTab: Int
    @State private var query = ""
    @State private var feeling: Int? = nil
    @State private var showMore = false

    private let feelings: [(title: String, emoji: String)] = [
        ("نگرانم", "😟"), ("غمگینم", "😔"), ("پشیمانم", "😞"),
        ("عصبانی‌ام", "😠"), ("خسته و تحت فشارم", "😫"), ("آرام و شکرگزارم", "🙂"),
    ]
    private let homeCollectionIDs = ["morning", "evening", "quran_prayers", "sunnah_prayers"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                searchField
                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    prayerCard
                    ayahCard
                    collectionsSection
                    shortcutsSection
                } else {
                    searchResults
                }
            }
            .padding(16)
        }
        .background(scheme == .dark ? Nour.darkBG : Nour.lightBG)
        .navigationTitle("اذکار نور")
        .toolbar { ToolbarItem(placement: .topBarLeading) { Button { showMore = true } label: { Image(systemName: "line.3.horizontal") } } }
        .sheet(isPresented: $showMore) { MoreView(selectedTab: $selectedTab) }
    }

    // MARK: - Header / streak

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "moon.stars.fill")
                .font(.title).foregroundStyle(Nour.accent)
                .frame(width: 52, height: 52)
                .background(Nour.primaryContainer)
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text("السلام علیکم").font(.title3.bold())
                Text(todayText).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(spacing: 2) {
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill").foregroundStyle(.orange)
                    Text(store.streak.fa).font(.headline.monospacedDigit())
                }
                Text("روز متوالی").font(.caption2).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(Nour.primaryContainer)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }

    private var todayText: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "fa_IR")
        f.dateFormat = "EEEE d MMMM yyyy"
        return faNum(f.string(from: Date()))
    }

    // MARK: - Search adhkar

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("جست‌وجوی ذکر یا دعا", text: $query)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
        .background(scheme == .dark ? Nour.darkCard : Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Nour.sage.opacity(0.7)))
    }

    private var searchMatches: [(category: Category, item: DhikrItem)] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard q.count >= 2 else { return [] }
        var result: [(Category, DhikrItem)] = []
        for category in store.bundle.categories {
            for item in store.items(category.id)
            where item.arabic.contains(q) || item.translation.contains(q) {
                result.append((category, item))
                if result.count >= 20 { return result }
            }
        }
        return result
    }

    private var searchResults: some View {
        VStack(alignment: .leading, spacing: 12) {
            if searchMatches.isEmpty {
                Text("ذکری با این مشخصات یافت نشد.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 30)
            }
            ForEach(Array(searchMatches.enumerated()), id: \.offset) { _, match in
                NavigationLink {
                    CategoryView(category: match.category)
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(match.category.title)
                            .font(.caption.bold()).foregroundStyle(Nour.accent)
                        Text(match.item.arabic)
                            .font(.system(size: 17, design: .serif))
                            .foregroundStyle(.primary)
                            .lineLimit(3).multilineTextAlignment(.leading)
                        if !match.item.translation.isEmpty {
                            Text(match.item.translation)
                                .font(.caption).foregroundStyle(.secondary)
                                .lineLimit(2).multilineTextAlignment(.leading)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .nourCard()
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Prayer card (compact, 6 times in 3 rows)

    private var prayerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("اوقات شرعی", systemImage: "clock.fill")
                    .font(.headline).foregroundStyle(Nour.accent)
                Spacer()
                if store.place.isValid {
                    Text(store.place.name)
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            if store.place.isValid {
                TimelineView(.periodic(from: Date(), by: 60)) { context in
                    VStack(alignment: .leading, spacing: 12) {
                        if let next = store.nextPrayer() {
                            Text("تا نماز \(next.name): \(countdownText(to: next.date, from: context.date))")
                                .font(.subheadline.bold())
                                .foregroundStyle(Nour.accent)
                        }
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())],
                                  spacing: 8) {
                            ForEach(0..<6, id: \.self) { i in
                                prayerCell(index: i, now: context.date)
                            }
                        }
                    }
                }
            } else {
                Text("برای دیدن اوقات شرعی، شهر خود را در تنظیمات انتخاب کنید.")
                    .font(.subheadline).foregroundStyle(.secondary)
                Button {
                    selectedTab = 4
                } label: {
                    Label("تنظیمات اوقات شرعی", systemImage: "gearshape")
                        .font(.subheadline.bold())
                }
                .buttonStyle(.borderedProminent)
                .tint(Nour.accent)
            }
        }
        .nourCard()
    }

    private func prayerCell(index: Int, now: Date) -> some View {
        let times = store.prayerTimes()
        let time = times.indices.contains(index) ? times[index] : nil
        let isNext = nextPrayerIndex(now: now) == index
        return HStack {
            Text(prayerNames[index])
                .font(.subheadline)
                .foregroundStyle(isNext ? Color.white : .primary)
            Spacer()
            Text(time.map(timeText) ?? "—")
                .font(.subheadline.bold().monospacedDigit())
                .foregroundStyle(isNext ? Color.white : Nour.accent)
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .background(isNext ? Nour.accent : Nour.primaryContainer.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func nextPrayerIndex(now: Date) -> Int? {
        let times = store.prayerTimes()
        for i in [0, 2, 3, 4, 5] {
            if let t = times[i], t > now { return i }
        }
        return nil
    }

    private func timeText(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: store.place.timeZoneID) ?? .current
        f.dateFormat = "HH:mm"
        return faNum(f.string(from: date))
    }

    private func countdownText(to date: Date, from now: Date) -> String {
        let totalMinutes = max(0, Int(date.timeIntervalSince(now)) / 60)
        let h = totalMinutes / 60
        let m = totalMinutes % 60
        if h > 0 { return "\(h.fa) ساعت و \(m.fa) دقیقه" }
        return "\(m.fa) دقیقه"
    }

    // MARK: - Ayah of the day + feeling picker

    private var dayIndex: Int {
        Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1
    }

    private var shownAyah: Ayah? {
        let ayat = store.bundle.ayat
        guard !ayat.isEmpty else { return nil }
        if let feeling {
            return ayat[(feeling * 3 + dayIndex) % ayat.count]
        }
        return ayat[dayIndex % ayat.count]
    }

    private var ayahCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(feeling == nil ? "آیه روز" : "آیه‌ای برای حال امروزت",
                      systemImage: "book.fill")
                    .font(.headline).foregroundStyle(Nour.accent)
                Spacer()
                if feeling != nil {
                    Button("تغییر حال") { feeling = nil }
                        .font(.caption.bold())
                        .foregroundStyle(Nour.accent)
                }
            }

            if let ayah = shownAyah {
                Text(ayah.text)
                    .font(.system(size: 21 * store.fontScale, weight: .medium, design: .serif))
                    .lineSpacing(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(ayah.translation)
                    .font(.subheadline).foregroundStyle(.secondary)
                    .lineSpacing(6)
                HStack {
                    Text(faNum(ayah.reference))
                        .font(.caption.bold()).foregroundStyle(Nour.accent)
                    Spacer()
                    ShareLink(item: "\(ayah.text)\n\n\(ayah.translation)\n\(ayah.reference)\n\nذکر از اذکار نور") {
                        Image(systemName: "square.and.arrow.up")
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if feeling == nil {
                Divider()
                Text("امروز دلت چه حالی دارد؟")
                    .font(.subheadline.bold())
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())],
                          spacing: 8) {
                    ForEach(Array(feelings.enumerated()), id: \.offset) { index, item in
                        Button {
                            feeling = index
                            store.haptic()
                        } label: {
                            HStack(spacing: 6) {
                                Text(item.emoji)
                                Text(item.title)
                                    .font(.subheadline)
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 12).padding(.vertical, 10)
                            .background(Nour.primaryContainer.opacity(0.6))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else if let feeling {
                Text("\(feelings[feeling].emoji) \(feelings[feeling].title)")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .nourCard()
    }

    // MARK: - Home collections

    private var collectionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("اذکار و دعاها").font(.headline)
                Spacer()
                NavigationLink {
                    AdhkarCollectionsView()
                } label: {
                    HStack(spacing: 2) {
                        Text("همه").font(.caption.bold())
                        Image(systemName: "chevron.left").font(.caption2.bold())
                    }
                    .foregroundStyle(Nour.accent)
                }
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())],
                      spacing: 12) {
                ForEach(homeCollectionIDs, id: \.self) { id in
                    if let category = store.bundle.categories.first(where: { $0.id == id }) {
                        NavigationLink {
                            CategoryView(category: category)
                        } label: {
                            collectionCard(category)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func collectionCard(_ category: Category) -> some View {
        let progress = store.progress(cat: category.id)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: nourIcon(category.icon))
                    .font(.title3).foregroundStyle(Nour.accent)
                    .frame(width: 42, height: 42)
                    .background(Nour.primaryContainer)
                    .clipShape(Circle())
                Spacer()
                if progress >= 1 {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Nour.accent)
                } else if progress > 0 {
                    Text("\(Int(progress * 100).fa)٪")
                        .font(.caption.bold()).foregroundStyle(Nour.accent)
                }
            }
            Text(category.title)
                .font(.subheadline.bold()).foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
            Text("\(category.count.fa) ذکر")
                .font(.caption).foregroundStyle(.secondary)
            ProgressView(value: progress).tint(Nour.accent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .nourCard()
    }

    // MARK: - Shortcuts

    private var shortcutsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("دسترسی سریع").font(.headline)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()),
                                GridItem(.flexible())], spacing: 12) {
                shortcut(title: "تسبیح", icon: "circle.dotted") { selectedTab = 2 }
                shortcut(title: "چک‌لیست", icon: "checklist") { selectedTab = 3 }
                shortcut(title: "قرآن کریم", icon: "book.fill") { selectedTab = 1 }
                NavigationLink {
                    AdhkarCollectionsView()
                } label: {
                    shortcutLabel(title: "اذکار و ادعیه", icon: "sparkles")
                }
                .buttonStyle(.plain)
                NavigationLink {
                    FavoritesView()
                } label: {
                    shortcutLabel(title: "علاقه‌مندی‌ها", icon: "heart.fill")
                }
                .buttonStyle(.plain)
                shortcut(title: "تنظیمات", icon: "gearshape.fill") { selectedTab = 4 }
            }
        }
    }

    private func shortcut(title: String, icon: String,
                          action: @escaping () -> Void) -> some View {
        Button(action: action) {
            shortcutLabel(title: title, icon: icon)
        }
        .buttonStyle(.plain)
    }

    private func shortcutLabel(title: String, icon: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title3).foregroundStyle(Nour.accent)
                .frame(width: 46, height: 46)
                .background(Nour.primaryContainer)
                .clipShape(Circle())
            Text(title)
                .font(.caption.bold()).foregroundStyle(.primary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(scheme == .dark ? Nour.darkCard : Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16)
            .stroke(Nour.sage.opacity(scheme == .dark ? 0.25 : 1)))
    }
}
