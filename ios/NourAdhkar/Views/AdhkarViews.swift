import SwiftUI

/// Maps the Material icon names stored in adhkar.json to SF Symbols.
func nourIcon(_ name: String) -> String {
    switch name {
    case "wb_sunny": return "sun.max.fill"
    case "nights_stay": return "moon.stars.fill"
    case "today": return "calendar"
    case "alarm": return "alarm.fill"
    case "wc": return "door.left.hand.closed"
    case "checkroom": return "tshirt.fill"
    case "restaurant", "restaurant_menu": return "fork.knife"
    case "logout": return "rectangle.portrait.and.arrow.right"
    case "login": return "rectangle.portrait.and.arrow.forward"
    case "mosque": return "building.columns.fill"
    case "campaign": return "megaphone.fill"
    case "self_improvement": return "figure.mind.and.body"
    case "directions_car": return "car.fill"
    case "flight_takeoff": return "airplane.departure"
    case "flight_land": return "airplane.arrival"
    case "bedtime": return "bed.double.fill"
    case "brightness_3": return "moon.fill"
    case "volunteer_activism": return "heart.fill"
    case "menu_book", "book": return "book.fill"
    case "favorite": return "heart.fill"
    default: return "sparkles"
    }
}

struct AdhkarCollectionsView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.colorScheme) var scheme
    @State private var query = ""

    private var categories: [Category] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return store.bundle.categories }
        return store.bundle.categories.filter {
            $0.title.contains(q) || $0.description.contains(q)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                NavigationLink {
                    FavoritesView()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "heart.fill")
                            .font(.title3).foregroundStyle(.red)
                            .frame(width: 44, height: 44)
                            .background(Nour.primaryContainer)
                            .clipShape(Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text("علاقه‌مندی‌ها").font(.headline).foregroundStyle(.primary)
                            Text("\(store.favorites.count.fa) ذکر ذخیره‌شده")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.left").foregroundStyle(.secondary)
                    }
                    .nourCard()
                }
                .buttonStyle(.plain)

                ForEach(categories) { category in
                    NavigationLink {
                        CategoryView(category: category)
                    } label: {
                        CategoryRow(category: category)
                    }
                    .buttonStyle(.plain)
                }

                if categories.isEmpty {
                    Text("نتیجه‌ای پیدا نشد")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                }
            }
            .padding(16)
        }
        .background(scheme == .dark ? Nour.darkBG : Nour.lightBG)
        .navigationTitle("اذکار و دعاها")
        .searchable(text: $query, prompt: "جست‌وجو در مجموعه‌ها")
    }
}

struct CategoryRow: View {
    @EnvironmentObject var store: AppStore
    let category: Category

    var body: some View {
        let progress = store.progress(cat: category.id)
        HStack(spacing: 12) {
            Image(systemName: nourIcon(category.icon))
                .font(.title3).foregroundStyle(Nour.accent)
                .frame(width: 48, height: 48)
                .background(Nour.primaryContainer)
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(category.title).font(.headline).foregroundStyle(.primary)
                Text(category.description)
                    .font(.caption).foregroundStyle(.secondary)
                    .lineLimit(2).multilineTextAlignment(.leading)
                HStack(spacing: 8) {
                    ProgressView(value: progress)
                        .tint(Nour.accent)
                    Text("\(category.count.fa) ذکر")
                        .font(.caption2).foregroundStyle(.secondary)
                        .fixedSize()
                }
            }
            Spacer(minLength: 0)
            if progress >= 1 {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Nour.accent)
            } else {
                Image(systemName: "chevron.left").foregroundStyle(.secondary)
            }
        }
        .nourCard()
    }
}

struct CategoryView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.colorScheme) var scheme
    let category: Category
    @State private var confirmReset = false

    private var items: [DhikrItem] { store.items(category.id) }
    private var doneCount: Int {
        items.filter { store.count(cat: category.id, id: $0.id) >= $0.target }.count
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                ForEach(items) { item in
                    DhikrCard(category: category, item: item)
                }
                if items.isEmpty {
                    Text("ذکری در این مجموعه نیست")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                }
            }
            .padding(16)
        }
        .background(scheme == .dark ? Nour.darkBG : Nour.lightBG)
        .navigationTitle(category.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    store.fontScale = max(0.8, store.fontScale - 0.1)
                } label: {
                    Image(systemName: "textformat.size.smaller")
                }
                Button {
                    store.fontScale = min(1.6, store.fontScale + 0.1)
                } label: {
                    Image(systemName: "textformat.size.larger")
                }
                Button(role: .destructive) {
                    confirmReset = true
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                }
            }
        }
        .confirmationDialog("شمارش همه ذکرهای این مجموعه بازنشانی شود؟",
                            isPresented: $confirmReset, titleVisibility: .visible) {
            Button("بازنشانی", role: .destructive) { store.reset(cat: category.id) }
            Button("انصراف", role: .cancel) {}
        }
    }

    private var header: some View {
        let progress = store.progress(cat: category.id)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: nourIcon(category.icon))
                    .foregroundStyle(Nour.accent)
                Text(category.description)
                    .font(.subheadline).foregroundStyle(.secondary)
                Spacer()
            }
            ProgressView(value: progress).tint(Nour.accent)
            HStack {
                Text("\(doneCount.fa) از \(items.count.fa) ذکر کامل شده")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Text("\(Int(progress * 100).fa)٪")
                    .font(.caption.bold()).foregroundStyle(Nour.accent)
            }
        }
        .nourCard()
    }
}

struct DhikrCard: View {
    @EnvironmentObject var store: AppStore
    let category: Category
    let item: DhikrItem

    private var count: Int { store.count(cat: category.id, id: item.id) }
    private var isDone: Bool { count >= item.target }
    private var isFavorite: Bool { store.isFavorite(cat: category.id, id: item.id) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(item.arabic)
                .font(.system(size: 23 * store.fontScale, weight: .medium, design: .serif))
                .lineSpacing(10)
                .frame(maxWidth: .infinity, alignment: .leading)

            if !item.translation.isEmpty {
                Text(item.translation)
                    .font(.system(size: 15 * store.fontScale))
                    .foregroundStyle(.secondary)
                    .lineSpacing(6)
            }
            if !item.source.isEmpty {
                Text(item.source)
                    .font(.caption).foregroundStyle(Nour.accent)
                    .lineSpacing(4)
            }

            HStack(spacing: 10) {
                // Big tap-to-count button
                Button {
                    store.increment(cat: category.id, item: item)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: isDone ? "checkmark" : "hand.tap.fill")
                        Text("\(count.fa) / \(item.target.fa)")
                            .font(.headline.monospacedDigit())
                    }
                    .foregroundStyle(isDone ? Color.white : Nour.accent)
                    .padding(.horizontal, 18).padding(.vertical, 10)
                    .background(isDone ? Nour.accent : Nour.primaryContainer)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    store.decrement(cat: category.id, item: item)
                } label: {
                    Image(systemName: "minus.circle")
                        .font(.title3).foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .disabled(count == 0)
                .accessibilityLabel("یک شماره کم کن")

                Spacer()

                Button {
                    store.toggleFavorite(cat: category.id, id: item.id)
                    store.haptic()
                } label: {
                    Image(systemName: isFavorite ? "heart.fill" : "heart")
                        .font(.title3)
                        .foregroundStyle(isFavorite ? .red : .secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isFavorite ? "حذف از علاقه‌مندی‌ها" : "افزودن به علاقه‌مندی‌ها")

                ShareLink(item: shareText) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.title3).foregroundStyle(.secondary)
                }
                .accessibilityLabel("اشتراک‌گذاری ذکر")
            }
        }
        .nourCard()
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(isDone ? Nour.accent : Color.clear, lineWidth: 1.5)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            if !isDone { store.increment(cat: category.id, item: item) }
        }
    }

    private var shareText: String {
        var parts = [item.arabic]
        if !item.translation.isEmpty { parts.append(item.translation) }
        if !item.source.isEmpty { parts.append(item.source) }
        parts.append("ذکر از اذکار نور")
        return parts.joined(separator: "\n\n")
    }
}

struct FavoritesView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.colorScheme) var scheme

    private var entries: [(category: Category, item: DhikrItem)] {
        var result: [(Category, DhikrItem)] = []
        for key in store.favorites.sorted() {
            let parts = key.split(separator: ":", maxSplits: 1)
            guard parts.count == 2, let itemID = Int(parts[1]),
                  let category = store.bundle.categories.first(where: { $0.id == String(parts[0]) }),
                  let item = store.items(category.id).first(where: { $0.id == itemID })
            else { continue }
            result.append((category, item))
        }
        return result
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if entries.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "heart")
                            .font(.system(size: 44)).foregroundStyle(.secondary)
                        Text("هنوز ذکری به علاقه‌مندی‌ها اضافه نکرده‌اید")
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 60)
                }
                ForEach(Array(entries.enumerated()), id: \.offset) { _, entry in
                    VStack(alignment: .leading, spacing: 8) {
                        NavigationLink {
                            CategoryView(category: entry.category)
                        } label: {
                            HStack {
                                Text(entry.category.title)
                                    .font(.caption.bold()).foregroundStyle(Nour.accent)
                                Spacer()
                                Image(systemName: "chevron.left")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        DhikrCard(category: entry.category, item: entry.item)
                    }
                }
            }
            .padding(16)
        }
        .background(scheme == .dark ? Nour.darkBG : Nour.lightBG)
        .navigationTitle("علاقه‌مندی‌ها")
        .navigationBarTitleDisplayMode(.inline)
    }
}
