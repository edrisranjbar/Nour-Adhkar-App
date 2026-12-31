import AppIntents
import SwiftUI
import WidgetKit

// Self-contained widget extension: no app-target code is linked in. All data
// comes precomputed from the App Group shared defaults written by the app's
// WidgetBridge (prayer times for today + 2 days, tasbih count, checklist
// progress). Key names and SharedPrayer are duplicated from WidgetBridge.swift
// on purpose — change both together.

private let appGroupID = "group.ir.adhkar.app"

private enum Key {
    static let prayers = "widget.prayers.v1"
    static let placeName = "widget.placeName"
    static let tasbihDhikr = "widget.tasbih.dhikr"
    static let tasbihCount = "widget.tasbih.count"
    static let tasbihTarget = "widget.tasbih.target"
    static let checklistDone = "widget.checklist.done"
    static let checklistTotal = "widget.checklist.total"
    static let checklistStreak = "widget.checklist.streak"
    static let checklistNext = "widget.checklist.next"
    static let checklistDay = "widget.checklist.day"
}

private struct SharedPrayer: Codable {
    let name: String
    let epoch: Double
    let isPrayer: Bool
    var date: Date { Date(timeIntervalSince1970: epoch) }
}

private struct Snapshot {
    var prayers: [SharedPrayer] = []
    var placeName = ""
    var tasbihDhikr = "سُبْحَانَ اللَّهِ"
    var tasbihCount = 0
    var tasbihTarget = 33
    var checklistDone = 0
    var checklistTotal = 0
    var checklistStreak = 0
    var checklistNext: [String] = []

    static func load(now: Date = Date()) -> Snapshot {
        var s = Snapshot()
        guard let d = UserDefaults(suiteName: appGroupID) else { return s }
        if let data = d.data(forKey: Key.prayers),
           let decoded = try? JSONDecoder().decode([SharedPrayer].self, from: data) {
            s.prayers = decoded.sorted { $0.epoch < $1.epoch }
        }
        s.placeName = d.string(forKey: Key.placeName) ?? ""
        if let dhikr = d.string(forKey: Key.tasbihDhikr), !dhikr.isEmpty { s.tasbihDhikr = dhikr }
        s.tasbihCount = d.integer(forKey: Key.tasbihCount)
        let target = d.integer(forKey: Key.tasbihTarget)
        if target > 0 { s.tasbihTarget = target }
        // Checklist counts are only valid for the day they were written.
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        if d.string(forKey: Key.checklistDay) == f.string(from: now) {
            s.checklistDone = d.integer(forKey: Key.checklistDone)
            s.checklistTotal = d.integer(forKey: Key.checklistTotal)
            s.checklistNext = d.stringArray(forKey: Key.checklistNext) ?? []
        }
        s.checklistStreak = d.integer(forKey: Key.checklistStreak)
        return s
    }

    func nextPrayer(after now: Date) -> SharedPrayer? {
        prayers.first { $0.isPrayer && $0.date > now }
    }

    /// The 6 entries of the calendar day containing `now` (or the next 6).
    func dayPrayers(now: Date) -> [SharedPrayer] {
        let cal = Calendar.current
        let today = prayers.filter { cal.isDate($0.date, inSameDayAs: now) }
        return today.isEmpty ? Array(prayers.filter { $0.date > now }.prefix(6)) : today
    }
}

// MARK: - Shared styling (mirrors the app's Nour palette, duplicated)

private enum Palette {
    static let accent = Color(red: 0x3A / 255, green: 0x69 / 255, blue: 0x31 / 255)
    static let sage = Color(red: 0xDC / 255, green: 0xE6 / 255, blue: 0xD5 / 255)
    static let lightBG = Color(red: 0xF7 / 255, green: 0xFA / 255, blue: 0xF3 / 255)
    static let darkBG = Color(red: 0x11 / 255, green: 0x13 / 255, blue: 0x11 / 255)
}

private func faDigits(_ value: Int) -> String {
    let digits = Array("۰۱۲۳۴۵۶۷۸۹")
    return String(value).map { c in c.wholeNumberValue.map { digits[$0] } ?? c }.reduce("") { $0 + String($1) }
}

private func timeText(_ date: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "fa_IR")
    f.dateFormat = "HH:mm"
    return f.string(from: date)
}

private extension View {
    func widgetChrome() -> some View {
        self
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "fa_IR"))
            .containerBackground(for: .widget) {
                Color(light: Palette.lightBG, dark: Palette.darkBG)
            }
    }
}

private extension Color {
    init(light: Color, dark: Color) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light)
        })
    }
}

// MARK: - Timeline

private struct NourEntry: TimelineEntry {
    let date: Date
    let snapshot: Snapshot
}

private struct NourProvider: TimelineProvider {
    func placeholder(in context: Context) -> NourEntry {
        var s = Snapshot()
        s.placeName = "قشم"
        s.prayers = ["صبح", "طلوع", "ظهر", "عصر", "مغرب", "عشاء"].enumerated().map { i, name in
            SharedPrayer(name: name,
                         epoch: Date().addingTimeInterval(Double(i + 1) * 3600).timeIntervalSince1970,
                         isPrayer: i != 1)
        }
        s.checklistDone = 7; s.checklistTotal = 19; s.checklistStreak = 5
        s.checklistNext = ["اذکار شامگاه", "تلاوت قرآن"]
        return NourEntry(date: Date(), snapshot: s)
    }

    func getSnapshot(in context: Context, completion: @escaping (NourEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context)
                                     : NourEntry(date: Date(), snapshot: .load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NourEntry>) -> Void) {
        let now = Date()
        let snapshot = Snapshot.load(now: now)
        // One entry now, plus one at each upcoming prayer time so the
        // "next prayer" flips on time even if the app is never opened.
        var dates = [now]
        dates += snapshot.prayers.filter { $0.isPrayer && $0.date > now }.prefix(10).map(\.date)
        let entries = dates.map { NourEntry(date: $0, snapshot: snapshot) }
        // Refresh at the next midnight (new checklist day / prayer set),
        // or in an hour if the precomputed prayers have run out.
        let midnight = Calendar.current.nextDate(after: now,
                                                 matching: DateComponents(hour: 0, minute: 1),
                                                 matchingPolicy: .nextTime)
            ?? now.addingTimeInterval(3600)
        let exhausted = snapshot.nextPrayer(after: now) == nil
        let refresh = exhausted ? min(midnight, now.addingTimeInterval(3600)) : midnight
        completion(Timeline(entries: entries, policy: .after(refresh)))
    }
}

// MARK: - Prayer widget (small: next prayer; medium: next + today's times)

private struct PrayerWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NourEntry

    var body: some View {
        let now = entry.date
        let next = entry.snapshot.nextPrayer(after: now)
        Group {
            if let next {
                if family == .systemMedium {
                    medium(next: next, now: now)
                } else {
                    small(next: next, now: now)
                }
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "moon.stars.fill").foregroundStyle(Palette.accent)
                    Text("اوقات شرعی").font(.headline)
                    Text("برای تنظیم شهر، برنامه را باز کنید")
                        .font(.caption).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
        }
        .widgetChrome()
        .widgetURL(URL(string: "nouradhkar://prayers"))
    }

    private func small(next: SharedPrayer, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(entry.snapshot.placeName.isEmpty ? "اوقات شرعی" : entry.snapshot.placeName,
                  systemImage: "moon.stars.fill")
                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            Spacer()
            Text("نماز \(next.name)").font(.title3.bold()).foregroundStyle(Palette.accent)
            Text(timeText(next.date)).font(.title.bold()).monospacedDigit()
            Text(timerInterval: now...next.date, countsDown: true)
                .font(.caption).foregroundStyle(.secondary).monospacedDigit()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func medium(next: SharedPrayer, now: Date) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("نماز بعدی").font(.caption).foregroundStyle(.secondary)
                Text(next.name).font(.title2.bold()).foregroundStyle(Palette.accent)
                Text(timeText(next.date)).font(.title3.bold()).monospacedDigit()
                Text(timerInterval: now...next.date, countsDown: true)
                    .font(.caption2).foregroundStyle(.secondary).monospacedDigit()
                if !entry.snapshot.placeName.isEmpty {
                    Text(entry.snapshot.placeName).font(.caption2).foregroundStyle(.secondary)
                }
            }
            Divider()
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                ForEach(entry.snapshot.dayPrayers(now: now), id: \.epoch) { prayer in
                    let isNext = prayer.epoch == next.epoch
                    VStack(spacing: 1) {
                        Text(prayer.name)
                            .font(.caption2)
                            .foregroundStyle(isNext ? Palette.accent : .secondary)
                        Text(timeText(prayer.date))
                            .font(isNext ? .caption.bold() : .caption).monospacedDigit()
                            .foregroundStyle(isNext ? Palette.accent : .primary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 3)
                    .background(isNext ? Palette.sage.opacity(0.55) : .clear,
                                in: RoundedRectangle(cornerRadius: 8))
                }
            }
        }
    }
}

struct PrayerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ir.adhkar.app.widget.prayer", provider: NourProvider()) { entry in
            PrayerWidgetView(entry: entry)
        }
        .configurationDisplayName("اوقات شرعی")
        .description("نماز بعدی و اوقات امروز")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Dhikr counter widget (interactive + button, iOS 17)

struct IncrementDhikrIntent: AppIntent {
    static var title: LocalizedStringResource = "شمارش ذکر"
    static var description = IntentDescription("یک ذکر به شمارنده اضافه می‌کند")

    func perform() async throws -> some IntentResult {
        if let defaults = UserDefaults(suiteName: appGroupID) {
            defaults.set(defaults.integer(forKey: Key.tasbihCount) + 1, forKey: Key.tasbihCount)
        }
        return .result()
    }
}

private struct DhikrWidgetView: View {
    let entry: NourEntry

    var body: some View {
        let s = entry.snapshot
        let progress = s.tasbihTarget > 0
            ? Double(s.tasbihCount % s.tasbihTarget) / Double(s.tasbihTarget) : 0
        VStack(spacing: 6) {
            Text(s.tasbihDhikr)
                .font(.headline).foregroundStyle(Palette.accent)
                .lineLimit(2).multilineTextAlignment(.center)
            ZStack {
                Circle().stroke(Palette.sage, lineWidth: 8)
                Circle()
                    .trim(from: 0, to: s.tasbihCount > 0 && s.tasbihCount % s.tasbihTarget == 0 ? 1 : progress)
                    .stroke(Palette.accent, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text(faDigits(s.tasbihCount)).font(.title2.bold()).monospacedDigit()
                    Text("از \(faDigits(s.tasbihTarget))")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
            .frame(width: 86, height: 86)
            Button(intent: IncrementDhikrIntent()) {
                Label("ذکر", systemImage: "plus.circle.fill").font(.caption.bold())
            }
            .buttonStyle(.borderedProminent)
            .tint(Palette.accent)
        }
        .widgetChrome()
        .widgetURL(URL(string: "nouradhkar://tasbih"))
    }
}

struct DhikrWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ir.adhkar.app.widget.dhikr", provider: NourProvider()) { entry in
            DhikrWidgetView(entry: entry)
        }
        .configurationDisplayName("شمارنده ذکر")
        .description("ذکر جاری و شمارش آن، با دکمه شمارش")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Checklist / streak widget

private struct ChecklistWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NourEntry

    var body: some View {
        let s = entry.snapshot
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("چک‌لیست امروز", systemImage: "checklist")
                    .font(.caption.bold()).foregroundStyle(Palette.accent)
                Spacer()
                if s.checklistStreak > 0 {
                    Label("\(faDigits(s.checklistStreak)) روز", systemImage: "flame.fill")
                        .font(.caption.bold()).foregroundStyle(.orange)
                }
            }
            if s.checklistTotal > 0 {
                Text("\(faDigits(s.checklistDone)) از \(faDigits(s.checklistTotal)) انجام شد")
                    .font(.title3.bold())
                ProgressView(value: Double(s.checklistDone), total: Double(s.checklistTotal))
                    .tint(Palette.accent)
                if s.checklistDone >= s.checklistTotal {
                    Text("همه اعمال امروز کامل شد").font(.caption).foregroundStyle(.secondary)
                } else if family == .systemMedium {
                    ForEach(s.checklistNext, id: \.self) { title in
                        Label(title, systemImage: "circle")
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                } else if let next = s.checklistNext.first {
                    Text("بعدی: \(next)").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            } else {
                Spacer()
                Text("برای شروع چک‌لیست امروز، برنامه را باز کنید")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetChrome()
        .widgetURL(URL(string: "nouradhkar://checklist"))
    }
}

struct ChecklistWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ir.adhkar.app.widget.checklist", provider: NourProvider()) { entry in
            ChecklistWidgetView(entry: entry)
        }
        .configurationDisplayName("چک‌لیست و استمرار")
        .description("پیشرفت اعمال امروز و روزهای استمرار")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct NourAdhkarWidgets: WidgetBundle {
    var body: some Widget {
        PrayerWidget()
        DhikrWidget()
        ChecklistWidget()
    }
}
