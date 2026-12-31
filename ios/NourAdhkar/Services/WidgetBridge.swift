import Foundation
import WidgetKit

// Writes the App Group shared defaults the widget extension reads, then asks
// WidgetKit to reload. The widget target is self-contained and shares no code
// with the app, so the key names and the SharedPrayer shape below are
// duplicated verbatim in NourAdhkarWidgets.swift — change both together.
//
// Call sites for the parent to wire (AppStore / app entry, not edited here):
//   1. App launch + scenePhase == .active:
//        WidgetBridge.syncAll(store: store)
//        WidgetBridge.adoptWidgetTasbihCount(store: store) // before syncAll
//   2. AppStore.place setter / reschedulePrayers(): WidgetBridge.syncPrayers(place: place)
//   3. tasbihCount / tasbihDhikr didSet (or TasbihView tap):
//        WidgetBridge.syncTasbih(dhikr: tasbihDhikr, count: tasbihCount)
//   4. toggleChecklist(_:) / markActivity():
//        WidgetBridge.syncChecklist(store: self)
// Reloads are throttled to one per 5 s unless force: true, so rapid tasbih
// taps do not burn the WidgetKit reload budget.
enum WidgetBridge {
    static let appGroupID = "group.ir.adhkar.app"

    enum Key {
        static let prayers = "widget.prayers.v1"        // Data: JSON [SharedPrayer], today + 2 days
        static let placeName = "widget.placeName"       // String
        static let updatedAt = "widget.updatedAt"       // Double, epoch seconds
        static let tasbihDhikr = "widget.tasbih.dhikr"  // String
        static let tasbihCount = "widget.tasbih.count"  // Int (widget + button increments this too)
        static let tasbihTarget = "widget.tasbih.target"// Int
        static let checklistDone = "widget.checklist.done"      // Int
        static let checklistTotal = "widget.checklist.total"    // Int
        static let checklistStreak = "widget.checklist.streak"  // Int, days
        static let checklistNext = "widget.checklist.next"      // [String], up to 3 remaining titles
        static let checklistDay = "widget.checklist.day"        // String yyyy-MM-dd the counts belong to
    }

    // Mirrored in the widget extension. `epoch` is seconds since 1970.
    struct SharedPrayer: Codable {
        let name: String
        let epoch: Double
        let isPrayer: Bool // false for sunrise (طلوع), shown but never "next"
    }

    private static var defaults: UserDefaults? { UserDefaults(suiteName: appGroupID) }
    private static var lastReload = Date.distantPast

    // MARK: - Sync entry points

    @MainActor
    static func syncAll(store: AppStore, tasbihTarget: Int = 33) {
        syncPrayers(place: store.place, reload: false)
        syncTasbih(dhikr: store.tasbihDhikr, count: store.tasbihCount, target: tasbihTarget, reload: false)
        syncChecklist(store: store, reload: false)
        reload(force: true)
    }

    /// Precomputes 3 days of prayer times with PrayerCalculator so the widget
    /// never needs the calculator (or the place) itself. 3 days keeps the
    /// "next prayer" correct over a weekend without the app being opened.
    static func syncPrayers(place: PrayerPlace, reload: Bool = true) {
        guard let defaults else { return }
        var entries: [SharedPrayer] = []
        if place.isValid {
            for dayOffset in 0..<3 {
                let day = Date().addingTimeInterval(Double(dayOffset) * 86_400)
                let times = PrayerCalculator.times(place: place, date: day)
                for (index, time) in times.enumerated() {
                    guard let time, prayerNames.indices.contains(index) else { continue }
                    entries.append(SharedPrayer(name: prayerNames[index],
                                                epoch: time.timeIntervalSince1970,
                                                isPrayer: index != 1)) // 1 == طلوع
                }
            }
        }
        if let data = try? JSONEncoder().encode(entries.sorted { $0.epoch < $1.epoch }) {
            defaults.set(data, forKey: Key.prayers)
        }
        defaults.set(place.name, forKey: Key.placeName)
        defaults.set(Date().timeIntervalSince1970, forKey: Key.updatedAt)
        if reload { self.reload() }
    }

    static func syncTasbih(dhikr: String, count: Int, target: Int = 33, reload: Bool = true) {
        guard let defaults else { return }
        defaults.set(dhikr, forKey: Key.tasbihDhikr)
        defaults.set(max(0, count), forKey: Key.tasbihCount)
        defaults.set(max(1, target), forKey: Key.tasbihTarget)
        if reload { self.reload() }
    }

    @MainActor
    static func syncChecklist(store: AppStore, reload: Bool = true) {
        guard let defaults else { return }
        let done = store.todayChecklist
        let remaining = dailyChecklist.filter { !done.contains($0.id) }.map(\.title)
        defaults.set(done.count, forKey: Key.checklistDone)
        defaults.set(dailyChecklist.count, forKey: Key.checklistTotal)
        defaults.set(store.streak, forKey: Key.checklistStreak)
        defaults.set(Array(remaining.prefix(3)), forKey: Key.checklistNext)
        defaults.set(AppStore.dayKey(), forKey: Key.checklistDay)
        if reload { self.reload() }
    }

    /// The dhikr widget's + button increments the shared count in the
    /// extension. On foreground, adopt it when it is ahead of the app count
    /// for the same dhikr, so widget taps are not lost on the next sync.
    @MainActor
    static func adoptWidgetTasbihCount(store: AppStore) {
        guard let defaults,
              defaults.string(forKey: Key.tasbihDhikr) == store.tasbihDhikr else { return }
        let shared = defaults.integer(forKey: Key.tasbihCount)
        if shared > store.tasbihCount { store.tasbihCount = shared }
    }

    static func reload(force: Bool = false) {
        let now = Date()
        guard force || now.timeIntervalSince(lastReload) >= 5 else { return }
        lastReload = now
        WidgetCenter.shared.reloadAllTimelines()
    }
}
