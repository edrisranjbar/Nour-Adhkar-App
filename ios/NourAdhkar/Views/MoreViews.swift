import SwiftUI
import CoreLocation
import AVFoundation
import UniformTypeIdentifiers

// Shared bits for the "more" destinations. Persian RTL comes from the app root.

private func moreBackground(_ store: AppStore) -> Color {
    store.darkMode ? Nour.darkBG : Nour.lightBG
}

private struct MoreEmptyState: View {
    let icon: String
    let text: String
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon).font(.largeTitle).foregroundStyle(Nour.accent)
            Text(text).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).nourCard()
    }
}

private func moreDateString(_ date: Date, calendar: Calendar, locale: String, format: String) -> String {
    let f = DateFormatter()
    f.calendar = calendar
    f.locale = Locale(identifier: locale)
    f.dateFormat = format
    return f.string(from: date)
}

// MARK: - Qibla compass

@MainActor
private final class QiblaHeadingManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var heading: Double?
    @Published var location: CLLocation?
    @Published var authorization: CLAuthorizationStatus
    @Published var errorMessage: String?

    private let manager = CLLocationManager()

    override init() {
        authorization = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.headingFilter = 1
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    var headingAvailable: Bool { CLLocationManager.headingAvailable() }

    func start() {
        authorization = manager.authorizationStatus
        if authorization == .notDetermined { manager.requestWhenInUseAuthorization() }
        if headingAvailable { manager.startUpdatingHeading() }
        manager.requestLocation()
    }

    func stop() { manager.stopUpdatingHeading() }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.authorization = status
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                if self.headingAvailable { self.manager.startUpdatingHeading() }
                self.manager.requestLocation()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let value = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        Task { @MainActor in self.heading = value }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let last = locations.last
        Task { @MainActor in self.location = last }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            if self.location == nil {
                self.errorMessage = "دریافت موقعیت ممکن نشد؛ از موقعیت ذخیره‌شده در تنظیمات استفاده می‌شود."
            }
        }
    }
}

struct QiblaView: View {
    @EnvironmentObject private var store: AppStore
    @StateObject private var compass = QiblaHeadingManager()

    /// Prefer the saved prayer place; fall back to the live GPS fix.
    private var coordinate: (lat: Double, lon: Double, label: String)? {
        if store.place.isValid {
            return (store.place.latitude, store.place.longitude, store.place.name)
        }
        if let loc = compass.location {
            return (loc.coordinate.latitude, loc.coordinate.longitude, "موقعیت فعلی")
        }
        return nil
    }

    private var bearing: Double? {
        coordinate.map { PrayerCalculator.qibla(lat: $0.lat, lon: $0.lon) }
    }

    /// Signed turn still needed: positive = turn right (clockwise).
    private var turn: Double? {
        guard let bearing, let heading = compass.heading else { return nil }
        var diff = (bearing - heading).truncatingRemainder(dividingBy: 360)
        if diff > 180 { diff -= 360 }
        if diff < -180 { diff += 360 }
        return diff
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let coordinate, let bearing {
                    compassDial(bearing: bearing)

                    VStack(spacing: 6) {
                        Text("جهت قبله: \(faNum(String(Int(bearing.rounded())))) درجه از شمال")
                            .font(.headline)
                        Text("مبنای محاسبه: \(coordinate.label)").font(.caption).foregroundStyle(.secondary)
                        if let turn {
                            if abs(turn) < 5 {
                                Label("بالای گوشی رو به قبله است", systemImage: "checkmark.circle.fill")
                                    .foregroundStyle(Nour.accent).font(.subheadline.bold())
                            } else if turn > 0 {
                                Text("گوشی را \(faNum(String(Int(abs(turn).rounded())))) درجه به راست بچرخانید")
                                    .font(.subheadline)
                            } else {
                                Text("گوشی را \(faNum(String(Int(abs(turn).rounded())))) درجه به چپ بچرخانید")
                                    .font(.subheadline)
                            }
                        } else if !compass.headingAvailable {
                            Text("حسگر قطب‌نما در این دستگاه در دسترس نیست؛ جهت قبله نسبت به شمال جغرافیایی نمایش داده شده است.")
                                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        } else {
                            Text("در حال اتصال به قطب‌نما… گوشی را صاف نگه دارید.")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity).nourCard()
                } else {
                    MoreEmptyState(icon: "location.slash",
                                   text: "موقعیت را مشخص کنید: در تنظیمات، شهر و مختصات را وارد کنید یا اجازه دسترسی به موقعیت را بدهید.")
                    Button("به‌روزرسانی موقعیت") { compass.start() }
                        .buttonStyle(.borderedProminent).tint(Nour.accent)
                }

                if compass.authorization == .denied || compass.authorization == .restricted {
                    Text("دسترسی به موقعیت رد شده است؛ قطب‌نما بدون آن هم جهت ذخیره‌شده را نشان می‌دهد. برای موقعیت زنده، از تنظیمات آیفون اجازه بدهید.")
                        .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                if let error = compass.errorMessage, coordinate != nil {
                    Text(error).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                Text("برای دقت بیشتر، گوشی را صاف نگه دارید و از فلز و آهنربا دور کنید؛ در صورت نیاز قطب‌نما را با حرکت هشت‌مانند کالیبره کنید.")
                    .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .padding(16)
        }
        .background(moreBackground(store))
        .navigationTitle("قبله")
        .onAppear { compass.start() }
        .onDisappear { compass.stop() }
    }

    private func compassDial(bearing: Double) -> some View {
        let heading = compass.heading ?? 0
        let aligned = turn.map { abs($0) < 5 } ?? false
        return ZStack {
            Circle().fill(Nour.primaryContainer.opacity(0.5))
            Circle().stroke(Nour.sage, lineWidth: 2)
            // Cardinal points rotate against the heading so they stay true to the world.
            ForEach([("شمال", 0.0), ("شرق", 90.0), ("جنوب", 180.0), ("غرب", 270.0)], id: \.0) { label, angle in
                Text(label)
                    .font(.caption.bold())
                    .foregroundStyle(angle == 0 ? .red : .secondary)
                    .offset(y: -118)
                    .rotationEffect(.degrees(angle - heading))
            }
            ForEach(0..<12, id: \.self) { i in
                Rectangle()
                    .fill(Color.secondary.opacity(0.5))
                    .frame(width: 2, height: i % 3 == 0 ? 14 : 8)
                    .offset(y: -132)
                    .rotationEffect(.degrees(Double(i) * 30 - heading))
            }
            // Qibla arrow.
            VStack(spacing: 2) {
                Image(systemName: "location.north.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(aligned ? Nour.accent : .orange)
                Text("قبله").font(.caption.bold())
                    .foregroundStyle(aligned ? Nour.accent : .orange)
                Spacer()
            }
            .frame(height: 210)
            .rotationEffect(.degrees(bearing - heading))
            Circle().fill(Nour.accent).frame(width: 10, height: 10)
        }
        .frame(width: 290, height: 290)
        .padding(.top, 8)
        .accessibilityLabel("قطب‌نمای قبله، جهت \(faNum(String(Int(bearing.rounded())))) درجه")
    }
}

// MARK: - Calendar (Jalali / Hijri / Gregorian)

struct CalendarView: View {
    @EnvironmentObject private var store: AppStore
    @State private var displayedMonth = Date()
    @State private var selectedDay = Calendar.current.startOfDay(for: Date())

    private var persian: Calendar {
        var c = Calendar(identifier: .persian)
        c.locale = Locale(identifier: "fa_IR")
        return c
    }
    private var hijri: Calendar { Calendar(identifier: .islamicUmalQura) }

    private var monthStart: Date {
        let comps = persian.dateComponents([.year, .month], from: displayedMonth)
        return persian.date(from: comps) ?? displayedMonth
    }

    private var monthDays: [Date?] {
        let start = monthStart
        let count = persian.range(of: .day, in: .month, for: start)?.count ?? 30
        // weekday: 1 = Sunday ... 7 = Saturday; the Persian week starts on Saturday.
        let leading = persian.component(.weekday, from: start) % 7
        var cells: [Date?] = Array(repeating: nil, count: leading)
        for offset in 0..<count {
            cells.append(persian.date(byAdding: .day, value: offset, to: start))
        }
        while cells.count % 7 != 0 { cells.append(nil) }
        return cells
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 12) {
                    HStack {
                        Button {
                            displayedMonth = persian.date(byAdding: .month, value: -1, to: monthStart) ?? displayedMonth
                        } label: { Image(systemName: "chevron.right") }
                        .accessibilityLabel("ماه قبل")
                        Spacer()
                        Text(faNum(moreDateString(monthStart, calendar: persian, locale: "fa_IR", format: "MMMM yyyy")))
                            .font(.headline)
                        Spacer()
                        Button {
                            displayedMonth = persian.date(byAdding: .month, value: 1, to: monthStart) ?? displayedMonth
                        } label: { Image(systemName: "chevron.left") }
                        .accessibilityLabel("ماه بعد")
                    }
                    .foregroundStyle(Nour.accent)

                    HStack(spacing: 0) {
                        ForEach(["شنبه", "یکشنبه", "دوشنبه", "سه‌شنبه", "چهارشنبه", "پنجشنبه", "جمعه"], id: \.self) { day in
                            Text(day).font(.caption2).foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity)
                        }
                    }

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                        ForEach(Array(monthDays.enumerated()), id: \.offset) { _, day in
                            if let day {
                                dayCell(day)
                            } else {
                                Color.clear.frame(height: 44)
                            }
                        }
                    }

                    Button("امروز") {
                        displayedMonth = Date()
                        selectedDay = Calendar.current.startOfDay(for: Date())
                    }
                    .font(.subheadline.bold()).foregroundStyle(Nour.accent)
                }
                .nourCard()

                detailCard
                monthOccasionsCard
                hijriOffsetCard
            }
            .padding(16)
        }
        .background(moreBackground(store))
        .navigationTitle("تقویم")
    }

    private func dayCell(_ day: Date) -> some View {
        let isToday = Calendar.current.isDateInToday(day)
        let isSelected = Calendar.current.isDate(day, inSameDayAs: selectedDay)
        let hasActivity = store.activityDays.contains(AppStore.dayKey(day))
        let hasOccasion = CalendarOccasions.hasOccasion(on: day, hijriOffset: store.hijriOffset)
        return Button { selectedDay = Calendar.current.startOfDay(for: day) } label: {
            VStack(spacing: 2) {
                Text(persian.component(.day, from: day).fa)
                    .font(.body)
                    .foregroundStyle(isSelected ? .white : (isToday ? Nour.accent : .primary))
                HStack(spacing: 3) {
                    Circle()
                        .fill(hasActivity ? (isSelected ? Color.white : Nour.accent) : Color.clear)
                        .frame(width: 5, height: 5)
                    Circle()
                        .fill(hasOccasion ? (isSelected ? Color.white : Color.orange) : Color.clear)
                        .frame(width: 5, height: 5)
                }
            }
            .frame(maxWidth: .infinity).frame(height: 44)
            .background(isSelected ? Nour.accent : (isToday ? Nour.primaryContainer : Color.clear))
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }

    private var detailCard: some View {
        let hijriDate = Calendar.current.date(byAdding: .day, value: store.hijriOffset, to: selectedDay) ?? selectedDay
        let done = store.checklist[AppStore.dayKey(selectedDay)]?.count ?? 0
        let occasions = CalendarOccasions.occasions(on: selectedDay,
                                                    hijriOffset: store.hijriOffset)
        return VStack(alignment: .leading, spacing: 10) {
            Label(faNum(moreDateString(selectedDay, calendar: persian, locale: "fa_IR", format: "EEEE d MMMM yyyy")),
                  systemImage: "calendar").font(.headline)
            Divider()
            row("تاریخ قمری", faNum(moreDateString(hijriDate, calendar: hijri, locale: "ar_SA", format: "d MMMM yyyy")) + " هـ")
            row("تاریخ میلادی", faNum(moreDateString(selectedDay, calendar: Calendar(identifier: .gregorian),
                                                     locale: "en_US", format: "d MMMM yyyy")))
            if Calendar.current.isDateInToday(selectedDay) {
                row("چک‌لیست امروز", "\(done.fa) از \(dailyChecklist.count.fa) مورد")
            } else if done > 0 {
                row("چک‌لیست این روز", "\(done.fa) مورد انجام شده")
            }
            if store.activityDays.contains(AppStore.dayKey(selectedDay)) {
                Label("فعالیت این روز ثبت شده است", systemImage: "checkmark.circle.fill")
                    .font(.subheadline).foregroundStyle(Nour.accent)
            }
            if !occasions.isEmpty {
                Divider()
                ForEach(occasions) { occasion in
                    occasionRow(occasion)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).nourCard()
    }

    private func occasionRow(_ occasion: CalendarOccasion) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Label(occasion.title, systemImage: "moon.stars")
                .font(.subheadline.bold()).foregroundStyle(Nour.accent)
            Text(occasion.detail).font(.subheadline).lineSpacing(4)
            if let source = occasion.source {
                Text(source).font(.caption).foregroundStyle(.secondary)
            }
            if occasion.isDisputed {
                Text("تاریخ این مناسبت میان منابع اختلافی است.")
                    .font(.caption).foregroundStyle(.orange)
            }
        }
    }

    @ViewBuilder
    private var monthOccasionsCard: some View {
        let entries = CalendarOccasions.occasions(
            in: monthDays.compactMap { $0 }, hijriOffset: store.hijriOffset)
        if !entries.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("مناسبت‌های \(faNum(moreDateString(monthStart, calendar: persian, locale: "fa_IR", format: "MMMM")))")
                    .font(.headline)
                ForEach(Array(entries.enumerated()), id: \.offset) { _, entry in
                    Button {
                        selectedDay = Calendar.current.startOfDay(for: entry.date)
                    } label: {
                        HStack(alignment: .top, spacing: 10) {
                            Text(persian.component(.day, from: entry.date).fa)
                                .font(.headline).foregroundStyle(Nour.accent)
                                .frame(width: 34, height: 34)
                                .background(Nour.primaryContainer).clipShape(Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.occasion.title)
                                    .font(.subheadline.bold()).foregroundStyle(.primary)
                                Text(entry.occasion.detail)
                                    .font(.caption).foregroundStyle(.secondary)
                                    .multilineTextAlignment(.leading)
                            }
                            Spacer()
                        }
                    }
                    .buttonStyle(.plain)
                }
                Text("نقطه نارنجی در تقویم نشانه مناسبت است. تاریخ قمری بر پایه تقویم ام‌القری محاسبه می‌شود و ممکن است با رؤیت هلال در منطقه شما فرق داشته باشد.")
                    .font(.caption).foregroundStyle(.secondary).lineSpacing(4)
            }
            .frame(maxWidth: .infinity, alignment: .leading).nourCard()
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Text(value).bold()
        }
        .font(.subheadline)
    }

    private var hijriOffsetCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("تنظیم تاریخ قمری").font(.headline)
            Text(store.hijriOffset == 0
                 ? "تاریخ قمری: تقویم ام‌القری"
                 : "تاریخ قمری: ام‌القری، \(store.hijriOffset > 0 ? "\(store.hijriOffset.fa) روز جلوتر" : "\((-store.hijriOffset).fa) روز عقب‌تر")")
                .font(.subheadline).foregroundStyle(.secondary)
            Stepper("اصلاح: \(store.hijriOffset > 0 ? "+" : "")\(faNum(String(store.hijriOffset))) روز",
                    value: $store.hijriOffset, in: -2...2)
            if store.hijriOffset != 0 {
                Button("بازگشت به محاسبه ام‌القری") { store.hijriOffset = 0 }
                    .font(.subheadline).foregroundStyle(Nour.accent)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).nourCard()
    }
}

// MARK: - Qaza (missed fasts)

struct QazaView: View {
    @EnvironmentObject private var store: AppStore
    @State private var recentDates: [String] = []
    @State private var editingTotal = false
    @State private var draftTotal = 0

    private static let datesKey = "nour.qaza.recentDates"
    private var remaining: Int { max(0, store.qazaTotal - store.qazaDone) }
    private var progress: Double {
        store.qazaTotal > 0 ? Double(store.qazaDone) / Double(store.qazaTotal) : 0
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 12) {
                    if store.qazaTotal == 0 {
                        Image(systemName: "moon.stars").font(.largeTitle).foregroundStyle(Nour.accent)
                        Text("تعداد روزه‌های فوت‌شده را ثبت کنید تا پیشرفت قضای آن‌ها را دنبال کنید.")
                            .multilineTextAlignment(.center).foregroundStyle(.secondary)
                    } else if remaining == 0 {
                        Image(systemName: "checkmark.seal.fill").font(.largeTitle).foregroundStyle(Nour.accent)
                        Text("همه‌ی روزه‌ها ادا شد").font(.title3.bold())
                        Text("تقبل الله").foregroundStyle(.secondary)
                    } else {
                        Text(remaining.fa).font(.system(size: 56, weight: .bold)).foregroundStyle(Nour.accent)
                        Text("روزه باقی‌مانده").foregroundStyle(.secondary)
                    }
                    if store.qazaTotal > 0 {
                        ProgressView(value: progress).tint(Nour.accent)
                        HStack {
                            Text("ادا شده: \(store.qazaDone.fa)")
                            Spacer()
                            Text("مجموع: \(store.qazaTotal.fa)")
                        }
                        .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity).nourCard()

                if remaining > 0 {
                    Button {
                        store.qazaDone = min(store.qazaTotal, store.qazaDone + 1)
                        recentDates.insert(AppStore.dayKey(), at: 0)
                        recentDates = Array(recentDates.prefix(30))
                        saveDates()
                        store.markActivity()
                        store.haptic()
                    } label: {
                        Label("یک روز ادا شد", systemImage: "checkmark.circle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(Nour.accent).controlSize(.large)
                }

                HStack(spacing: 12) {
                    Button {
                        draftTotal = store.qazaTotal
                        editingTotal = true
                    } label: {
                        Label(store.qazaTotal == 0 ? "ثبت تعداد روزه‌های فوت‌شده" : "ویرایش تعداد",
                              systemImage: "pencil").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered).tint(Nour.accent)
                    if store.qazaDone > 0 {
                        Button(role: .destructive) {
                            store.qazaDone = max(0, store.qazaDone - 1)
                            if !recentDates.isEmpty { recentDates.removeFirst(); saveDates() }
                        } label: {
                            Label("واگرد آخرین روز", systemImage: "arrow.uturn.backward")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                }

                if !recentDates.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("آخرین روزهای ادا‌شده").font(.headline)
                        ForEach(Array(recentDates.prefix(10).enumerated()), id: \.offset) { _, key in
                            HStack {
                                Image(systemName: "checkmark.circle").foregroundStyle(Nour.accent)
                                Text(faDateLabel(key)).font(.subheadline)
                                Spacer()
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).nourCard()
                }
            }
            .padding(16)
        }
        .background(moreBackground(store))
        .navigationTitle("قضای روزه")
        .onAppear {
            recentDates = UserDefaults.standard.stringArray(forKey: Self.datesKey) ?? []
        }
        .sheet(isPresented: $editingTotal) {
            NavigationStack {
                Form {
                    Section("تعداد روزه‌های فوت‌شده") {
                        Stepper("تعداد روزها: \(draftTotal.fa)", value: $draftTotal, in: 0...10000)
                        TextField("تعداد", value: $draftTotal, format: .number)
                            .keyboardType(.numberPad)
                    }
                }
                .navigationTitle("ویرایش تعداد")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("انصراف") { editingTotal = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("ذخیره") {
                            store.qazaTotal = max(0, draftTotal)
                            store.qazaDone = min(store.qazaDone, store.qazaTotal)
                            editingTotal = false
                        }
                    }
                }
            }
            .presentationDetents([.medium])
            .environment(\.layoutDirection, .rightToLeft)
        }
    }

    private func saveDates() {
        UserDefaults.standard.set(recentDates, forKey: Self.datesKey)
    }

    private func faDateLabel(_ key: String) -> String {
        let parser = DateFormatter()
        parser.dateFormat = "yyyy-MM-dd"
        parser.locale = Locale(identifier: "en_US_POSIX")
        guard let date = parser.date(from: key) else { return faNum(key) }
        var persian = Calendar(identifier: .persian)
        persian.locale = Locale(identifier: "fa_IR")
        return faNum(moreDateString(date, calendar: persian, locale: "fa_IR", format: "EEEE d MMMM yyyy"))
    }
}

// MARK: - Scholars (api.adhkar.ir/api/scholars, bundled fallback)

private struct NourLecture: Identifiable, Hashable {
    let id: String
    let title: String
    let description: String
    let audioURL: URL?
    let durationSec: Int?
}

private struct NourScholar: Identifiable, Hashable {
    let id: String
    let name: String
    let tagline: String
    let bio: String
    let photoURL: URL?
    let lectures: [NourLecture]
}

private struct FlexibleID: Decodable {
    let value: String
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let s = try? container.decode(String.self) { value = s }
        else if let i = try? container.decode(Int.self) { value = String(i) }
        else { value = UUID().uuidString }
    }
}

private struct ScholarDTO: Decodable {
    struct LectureDTO: Decodable {
        let id: FlexibleID?
        let title: String
        let description: String?
        let audioUrl: String?
        let durationSec: Int?
    }
    let id: FlexibleID
    let name: String
    let tagline: String?
    let bio: String?
    let photoUrl: String?
    let lectures: [LectureDTO]?
}

private struct ScholarsEnvelope: Decodable {
    let data: [ScholarDTO]?
    let scholars: [ScholarDTO]?
}

private enum ScholarsService {
    static let cacheKey = "nour.scholars.cache"
    static let fallback: [NourScholar] = [
        NourScholar(id: "ziaei", name: "شیخ ضیایی", tagline: "سخنرانی‌ها و دروس", bio: "", photoURL: nil, lectures: []),
        NourScholar(id: "pordel", name: "شیخ محمد صالح پردل", tagline: "سخنرانی‌ها و دروس", bio: "", photoURL: nil, lectures: []),
    ]

    static func decode(_ data: Data) -> [NourScholar]? {
        let decoder = JSONDecoder()
        let dtos: [ScholarDTO]?
        if let envelope = try? decoder.decode(ScholarsEnvelope.self, from: data) {
            dtos = envelope.data ?? envelope.scholars
        } else {
            dtos = try? decoder.decode([ScholarDTO].self, from: data)
        }
        guard let dtos, !dtos.isEmpty else { return nil }
        return dtos.map { dto in
            NourScholar(
                id: dto.id.value,
                name: dto.name,
                tagline: dto.tagline ?? "",
                bio: dto.bio ?? "",
                photoURL: dto.photoUrl.flatMap { $0.hasPrefix("http") ? URL(string: $0) : nil },
                lectures: (dto.lectures ?? []).enumerated().map { index, lecture in
                    NourLecture(
                        id: "\(dto.id.value)-\(lecture.id?.value ?? String(index))",
                        title: lecture.title,
                        description: lecture.description ?? "",
                        audioURL: lecture.audioUrl.flatMap { URL(string: $0) },
                        durationSec: (lecture.durationSec ?? 0) > 0 ? lecture.durationSec : nil)
                })
        }
    }

    static func cached() -> [NourScholar] {
        if let data = UserDefaults.standard.data(forKey: cacheKey), let list = decode(data) { return list }
        return fallback
    }

    static func fetch() async throws -> [NourScholar] {
        let url = URL(string: "https://api.adhkar.ir/api/scholars")!
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 15
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        guard let list = decode(data) else { throw URLError(.cannotParseResponse) }
        UserDefaults.standard.set(data, forKey: cacheKey)
        return list
    }
}

struct ScholarsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var scholars: [NourScholar] = ScholarsService.cached()
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                if let errorMessage {
                    Label(errorMessage, systemImage: "wifi.slash")
                        .font(.subheadline).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity).nourCard()
                }
                if scholars.isEmpty {
                    MoreEmptyState(icon: "person.2", text: "فهرستی برای نمایش نیست.")
                }
                ForEach(scholars) { scholar in
                    NavigationLink { ScholarDetailView(scholar: scholar) } label: {
                        HStack(spacing: 14) {
                            scholarAvatar(scholar, size: 64)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(scholar.name).font(.headline).foregroundStyle(.primary)
                                if !scholar.tagline.isEmpty {
                                    Text(scholar.tagline).font(.subheadline).foregroundStyle(.secondary)
                                }
                                Text(scholar.lectures.isEmpty
                                     ? "سخنرانی‌ها به‌زودی اضافه می‌شود"
                                     : "\(scholar.lectures.count.fa) سخنرانی")
                                    .font(.caption).foregroundStyle(Nour.accent)
                            }
                            Spacer()
                            Image(systemName: "chevron.left").font(.caption).foregroundStyle(.secondary)
                        }
                        .nourCard()
                    }
                    .buttonStyle(.plain)
                }
                if isLoading { ProgressView().padding(.top, 8) }
            }
            .padding(16)
        }
        .background(moreBackground(store))
        .navigationTitle("علما و سخنرانی‌ها")
        .refreshable { await refresh() }
        .task { await refresh() }
    }

    private func refresh() async {
        isLoading = true
        defer { isLoading = false }
        do {
            scholars = try await ScholarsService.fetch()
            errorMessage = nil
        } catch {
            if scholars.isEmpty { scholars = ScholarsService.fallback }
            errorMessage = "به‌روزرسانی انجام نشد. اتصال اینترنت را بررسی کنید."
        }
    }
}

private func scholarAvatar(_ scholar: NourScholar, size: CGFloat) -> some View {
    Group {
        if let url = scholar.photoURL {
            AsyncImage(url: url) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                ZStack {
                    Nour.primaryContainer
                    Image(systemName: "person.fill").foregroundStyle(Nour.accent)
                }
            }
        } else {
            ZStack {
                Nour.primaryContainer
                Text(String(scholar.name.replacingOccurrences(of: "شیخ ", with: "").prefix(1)))
                    .font(.title2.bold()).foregroundStyle(Nour.accent)
            }
        }
    }
    .frame(width: size, height: size)
    .clipShape(Circle())
}

private struct ScholarDetailView: View {
    @EnvironmentObject private var store: AppStore
    let scholar: NourScholar
    @State private var player: AVPlayer?
    @State private var playingID: String?
    @State private var isPlaying = false

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                VStack(spacing: 10) {
                    scholarAvatar(scholar, size: 96)
                    Text(scholar.name).font(.title3.bold())
                    if !scholar.tagline.isEmpty {
                        Text(scholar.tagline).foregroundStyle(.secondary)
                    }
                    if !scholar.bio.isEmpty {
                        Text(scholar.bio).font(.subheadline).lineSpacing(5)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .frame(maxWidth: .infinity).nourCard()

                if scholar.lectures.isEmpty {
                    MoreEmptyState(icon: "mic", text: "سخنرانی‌های این استاد به‌زودی اضافه می‌شود.")
                } else {
                    ForEach(Array(scholar.lectures.enumerated()), id: \.element.id) { index, lecture in
                        lectureCard(index: index, lecture: lecture)
                    }
                }
            }
            .padding(16)
        }
        .background(moreBackground(store))
        .navigationTitle(scholar.name)
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            player?.pause()
            isPlaying = false
        }
    }

    private func lectureCard(index: Int, lecture: NourLecture) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Button { toggle(lecture) } label: {
                    Image(systemName: playingID == lecture.id && isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.title).foregroundStyle(Nour.accent)
                }
                .disabled(lecture.audioURL == nil)
                VStack(alignment: .leading, spacing: 2) {
                    Text(lecture.title).font(.headline)
                    HStack(spacing: 8) {
                        Text("سخنرانی \((index + 1).fa)")
                        if let duration = lecture.durationSec {
                            Text("\((duration / 60).fa) دقیقه")
                        }
                    }
                    .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                ShareLink(item: shareText(lecture)) { Image(systemName: "square.and.arrow.up") }
                    .foregroundStyle(Nour.accent)
                    .accessibilityLabel("اشتراک‌گذاری سخنرانی")
            }
            if !lecture.description.isEmpty {
                Text(lecture.description).font(.subheadline).foregroundStyle(.secondary).lineSpacing(5)
            }
            if playingID == lecture.id {
                HStack(spacing: 20) {
                    Button { seek(by: -10) } label: { Image(systemName: "gobackward.10") }
                    Button { toggle(lecture) } label: {
                        Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    }
                    Button { seek(by: 10) } label: { Image(systemName: "goforward.10") }
                    Spacer()
                }
                .foregroundStyle(Nour.accent)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).nourCard()
    }

    private func toggle(_ lecture: NourLecture) {
        if playingID == lecture.id, let player {
            if isPlaying { player.pause() } else { player.play() }
            isPlaying.toggle()
            return
        }
        guard let url = lecture.audioURL else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        let newPlayer = AVPlayer(url: url)
        player = newPlayer
        playingID = lecture.id
        newPlayer.play()
        isPlaying = true
    }

    private func seek(by seconds: Double) {
        guard let player else { return }
        let target = CMTimeGetSeconds(player.currentTime()) + seconds
        player.seek(to: CMTime(seconds: max(0, target), preferredTimescale: 1))
    }

    private func shareText(_ lecture: NourLecture) -> String {
        var parts = ["\(lecture.title) ـ \(scholar.name)"]
        if !lecture.description.isEmpty { parts.append(lecture.description) }
        if let url = lecture.audioURL { parts.append(url.absoluteString) }
        parts.append("اذکار نور")
        return parts.joined(separator: "\n\n")
    }
}

// MARK: - Articles (api.adhkar.ir/api/app-articles)

private struct NourArticleBlock: Identifiable, Hashable {
    let id: Int
    let type: String
    let text: String
}

private struct NourArticle: Identifiable, Hashable {
    let id: String
    let title: String
    let summary: String
    let blocks: [NourArticleBlock]
    let coverURL: URL?
    let author: String
    var readMinutes: Int {
        let words = blocks.map(\.text).joined(separator: " ").split(whereSeparator: \.isWhitespace).count
        return max(1, words / 180)
    }
}

private struct ArticleDTO: Decodable {
    struct BlockDTO: Decodable { let type: String; let text: String }
    struct UserDTO: Decodable { let name: String? }
    let id: FlexibleID?
    let slug: String?
    let title: String
    let excerpt: String?
    let content: String?
    let blocks: [BlockDTO]?
    let coverUrl: String?
    let user: UserDTO?
}

private struct ArticlesEnvelope: Decodable { let data: [ArticleDTO] }

private func stripHTML(_ html: String) -> String {
    var text = html
    for (a, b) in [("</p>", "\n\n"), ("<br>", "\n"), ("<br/>", "\n"), ("<br />", "\n"),
                   ("&nbsp;", " "), ("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"),
                   ("&quot;", "\""), ("&#39;", "'")] {
        text = text.replacingOccurrences(of: a, with: b, options: .caseInsensitive)
    }
    text = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
    return text.trimmingCharacters(in: .whitespacesAndNewlines)
}

private enum ArticlesService {
    static let cacheKey = "nour.articles.cache"

    static func decode(_ data: Data) -> [NourArticle]? {
        let decoder = JSONDecoder()
        let dtos: [ArticleDTO]?
        if let envelope = try? decoder.decode(ArticlesEnvelope.self, from: data) {
            dtos = envelope.data
        } else {
            dtos = try? decoder.decode([ArticleDTO].self, from: data)
        }
        guard let dtos else { return nil }
        return dtos.enumerated().compactMap { index, dto in
            let title = stripHTML(dto.title)
            guard !title.isEmpty else { return nil }
            var blocks = (dto.blocks ?? []).enumerated().map {
                NourArticleBlock(id: $0.offset, type: $0.element.type.lowercased(), text: stripHTML($0.element.text))
            }.filter { !$0.text.isEmpty }
            if blocks.isEmpty, let content = dto.content {
                blocks = stripHTML(content)
                    .components(separatedBy: "\n\n")
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                    .enumerated()
                    .map { NourArticleBlock(id: $0.offset, type: "paragraph", text: $0.element) }
            }
            let summary = dto.excerpt.map(stripHTML).flatMap { $0.isEmpty ? nil : $0 }
                ?? String((blocks.first?.text ?? "").prefix(140))
            return NourArticle(
                id: dto.slug.flatMap { $0.isEmpty ? nil : $0 } ?? dto.id?.value ?? "article-\(index)",
                title: title,
                summary: summary,
                blocks: blocks,
                coverURL: dto.coverUrl.flatMap { $0.hasPrefix("https://") ? URL(string: $0) : nil },
                author: dto.user?.name.flatMap { $0.isEmpty ? nil : $0 } ?? "اذکار نور")
        }
    }

    static func cached() -> [NourArticle] {
        guard let data = UserDefaults.standard.data(forKey: cacheKey) else { return [] }
        return decode(data) ?? []
    }

    static func fetch() async throws -> [NourArticle] {
        let url = URL(string: "https://api.adhkar.ir/api/app-articles")!
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 20
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        guard let list = decode(data) else { throw URLError(.cannotParseResponse) }
        UserDefaults.standard.set(data, forKey: cacheKey)
        return list
    }
}

struct ArticlesView: View {
    @EnvironmentObject private var store: AppStore
    @State private var articles: [NourArticle] = ArticlesService.cached()
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var query = ""
    @State private var savedOnly = false
    @State private var savedIDs: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "nour.articles.saved") ?? [])

    private var filtered: [NourArticle] {
        articles.filter { article in
            (!savedOnly || savedIDs.contains(article.id))
                && (query.isEmpty || article.title.contains(query) || article.summary.contains(query))
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                Picker("", selection: $savedOnly) {
                    Text("همه مقالات").tag(false)
                    Text("ذخیره‌شده‌ها").tag(true)
                }
                .pickerStyle(.segmented)

                if let errorMessage {
                    VStack(spacing: 8) {
                        Text(errorMessage).font(.subheadline).multilineTextAlignment(.center)
                        Button("تلاش دوباره") { Task { await refresh() } }
                            .buttonStyle(.borderedProminent).tint(Nour.accent)
                    }
                    .frame(maxWidth: .infinity).nourCard()
                }

                if isLoading && articles.isEmpty {
                    ProgressView().padding(.top, 24)
                } else if filtered.isEmpty {
                    MoreEmptyState(icon: savedOnly ? "bookmark" : "doc.text",
                                   text: savedOnly ? "هنوز مقاله‌ای ذخیره نکرده‌اید." : "مقاله‌ای پیدا نشد.")
                }

                ForEach(filtered) { article in
                    NavigationLink {
                        ArticleReaderView(article: article, isSaved: savedIDs.contains(article.id)) {
                            toggleSaved(article.id)
                        }
                    } label: {
                        articleCard(article)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .background(moreBackground(store))
        .navigationTitle("مقالات")
        .searchable(text: $query, prompt: "جست‌وجو در مقالات")
        .refreshable { await refresh() }
        .task { await refresh() }
    }

    private func articleCard(_ article: NourArticle) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if let cover = article.coverURL {
                AsyncImage(url: cover) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    ZStack { Nour.primaryContainer; Image(systemName: "doc.text").foregroundStyle(Nour.accent) }
                }
                .frame(maxWidth: .infinity).frame(height: 160)
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            HStack(alignment: .top, spacing: 8) {
                Text(article.title).font(.headline).foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                Spacer()
                Button { toggleSaved(article.id) } label: {
                    Image(systemName: savedIDs.contains(article.id) ? "bookmark.fill" : "bookmark")
                        .foregroundStyle(Nour.accent)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("ذخیره مقاله")
            }
            if !article.summary.isEmpty {
                Text(article.summary).font(.subheadline).foregroundStyle(.secondary)
                    .lineLimit(3).multilineTextAlignment(.leading)
            }
            HStack(spacing: 12) {
                Label(article.author, systemImage: "person")
                Label("\(article.readMinutes.fa) دقیقه مطالعه", systemImage: "clock")
            }
            .font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading).nourCard()
    }

    private func toggleSaved(_ id: String) {
        if savedIDs.contains(id) { savedIDs.remove(id) } else { savedIDs.insert(id) }
        UserDefaults.standard.set(Array(savedIDs), forKey: "nour.articles.saved")
    }

    private func refresh() async {
        isLoading = true
        defer { isLoading = false }
        do {
            articles = try await ArticlesService.fetch()
            errorMessage = nil
        } catch {
            errorMessage = articles.isEmpty
                ? "دریافت مقالات ممکن نشد. لطفاً دوباره تلاش کنید."
                : "به‌روزرسانی مقالات ناموفق بود."
        }
    }
}

private struct ArticleReaderView: View {
    @EnvironmentObject private var store: AppStore
    let article: NourArticle
    let isSaved: Bool
    let onToggleSaved: () -> Void
    @State private var saved: Bool

    init(article: NourArticle, isSaved: Bool, onToggleSaved: @escaping () -> Void) {
        self.article = article
        self.isSaved = isSaved
        self.onToggleSaved = onToggleSaved
        _saved = State(initialValue: isSaved)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let cover = article.coverURL {
                    AsyncImage(url: cover) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        ZStack { Nour.primaryContainer; ProgressView() }
                    }
                    .frame(maxWidth: .infinity).frame(height: 200)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                Text(article.title).font(.title2.bold())
                HStack(spacing: 12) {
                    Label(article.author, systemImage: "person")
                    Label("\(article.readMinutes.fa) دقیقه مطالعه", systemImage: "clock")
                }
                .font(.caption).foregroundStyle(.secondary)
                Divider()
                if article.blocks.isEmpty {
                    Text(article.summary).font(.body).lineSpacing(7)
                } else {
                    ForEach(article.blocks) { block in
                        blockView(block)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
        }
        .background(moreBackground(store))
        .navigationTitle("مقاله")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    saved.toggle()
                    onToggleSaved()
                } label: {
                    Image(systemName: saved ? "bookmark.fill" : "bookmark")
                }
                .accessibilityLabel("ذخیره مقاله")
                ShareLink(item: shareText) { Image(systemName: "square.and.arrow.up") }
                    .accessibilityLabel("اشتراک‌گذاری مقاله")
            }
        }
    }

    @ViewBuilder
    private func blockView(_ block: NourArticleBlock) -> some View {
        switch block.type {
        case "heading", "h1", "h2", "h3", "title":
            Text(block.text).font(.title3.bold()).padding(.top, 6)
        case "quote", "blockquote":
            HStack(spacing: 10) {
                Rectangle().fill(Nour.accent).frame(width: 3)
                Text(block.text).italic().foregroundStyle(.secondary)
            }
        case "list", "bullet":
            Label(block.text, systemImage: "circle.fill")
                .font(.body).lineSpacing(6)
                .labelStyle(.titleAndIcon)
        default:
            Text(block.text)
                .font(.system(size: 17 * store.fontScale))
                .lineSpacing(7)
        }
    }

    private var shareText: String {
        let body = article.blocks.map(\.text).joined(separator: "\n\n")
        return "\(article.title)\n\n\(body.isEmpty ? article.summary : body)\n\nاذکار نور"
    }
}

// MARK: - Favorites

struct AchievementsView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        let achievements = nourAchievements(store)
        let unlocked = achievements.filter(\.unlocked).count
        return ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 8) {
                    Image(systemName: "trophy.fill").font(.largeTitle).foregroundStyle(.orange)
                    Text("\(unlocked.fa) از \(achievements.count.fa) نشان")
                        .font(.headline)
                    ProgressView(value: achievements.isEmpty ? 0 : Double(unlocked) / Double(achievements.count))
                        .tint(Nour.accent)
                    Text("مداومت فعلی: \(store.streak.fa) روز").font(.subheadline).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity).nourCard()

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(achievements) { achievement in
                        VStack(spacing: 8) {
                            Image(systemName: achievement.unlocked ? achievement.icon : "lock.fill")
                                .font(.title)
                                .foregroundStyle(achievement.unlocked ? Nour.accent : .secondary)
                                .frame(width: 60, height: 60)
                                .background(achievement.unlocked ? Nour.primaryContainer : Color.secondary.opacity(0.12))
                                .clipShape(Circle())
                            Text(achievement.title).font(.subheadline.bold()).multilineTextAlignment(.center)
                            Text(achievement.detail).font(.caption).foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity).nourCard()
                        .opacity(achievement.unlocked ? 1 : 0.65)
                    }
                }
            }
            .padding(16)
        }
        .background(moreBackground(store))
        .navigationTitle("دستاوردها")
    }
}

struct StatsView: View {
    @EnvironmentObject private var store: AppStore

    private var todayCountsTotal: Int {
        let prefix = AppStore.dayKey() + "|"
        return store.counts.filter { $0.key.hasPrefix(prefix) }.values.reduce(0, +)
    }
    private var tasbihTotal: Int {
        store.tasbihHistory.reduce(0) { $0 + $1.count } + store.tasbihCount
    }
    private var checklistTotal: Int { store.checklist.values.reduce(0) { $0 + $1.count } }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    statCard(icon: "flame.fill", value: store.streak.fa, label: "روز مداومت پیاپی")
                    statCard(icon: "calendar", value: store.activityDays.count.fa, label: "روز فعال")
                    statCard(icon: "checklist", value: "\(store.todayChecklist.count.fa)/\(dailyChecklist.count.fa)",
                             label: "چک‌لیست امروز")
                    statCard(icon: "hands.sparkles", value: todayCountsTotal.fa, label: "ذکر ثبت‌شده امروز")
                    statCard(icon: "circle.dotted", value: tasbihTotal.fa, label: "مجموع تسبیح")
                    statCard(icon: "heart.fill", value: store.favorites.count.fa, label: "ذکر محبوب")
                    statCard(icon: "checkmark.seal", value: checklistTotal.fa, label: "مجموع اعمال چک‌لیست")
                    statCard(icon: "moon.stars", value: "\(store.qazaDone.fa)/\(store.qazaTotal.fa)",
                             label: "روزه قضای ادا‌شده")
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("پیشرفت دسته‌های امروز").font(.headline)
                    if store.bundle.categories.isEmpty {
                        Text("دسته‌ای در دسترس نیست.").foregroundStyle(.secondary)
                    }
                    ForEach(store.bundle.categories) { category in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(category.title).font(.subheadline)
                                Spacer()
                                Text("\(faNum(String(Int((store.progress(cat: category.id) * 100).rounded()))))٪")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            ProgressView(value: store.progress(cat: category.id)).tint(Nour.accent)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading).nourCard()

                if !store.tasbihHistory.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("آخرین تسبیح‌ها").font(.headline)
                        ForEach(store.tasbihHistory.suffix(5).reversed()) { session in
                            HStack {
                                Text(session.dhikr).lineLimit(1)
                                Spacer()
                                Text(session.count.fa).bold().foregroundStyle(Nour.accent)
                            }
                            .font(.subheadline)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).nourCard()
                }
            }
            .padding(16)
        }
        .background(moreBackground(store))
        .navigationTitle("آمار")
    }

    private func statCard(icon: String, value: String, label: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon).foregroundStyle(Nour.accent)
            Text(value).font(.title2.bold())
            Text(label).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).nourCard()
    }
}

// MARK: - About / Account / Inbox

struct AboutView: View {
    @EnvironmentObject private var store: AppStore

    private var version: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "۱٫۰"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        return faNum(build.map { "\(short) (\($0))" } ?? short)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 10) {
                    Image(systemName: "moon.stars.fill").font(.system(size: 56)).foregroundStyle(Nour.accent)
                    Text("اذکار نور").font(.largeTitle.bold())
                    Text("نسخه \(version)").font(.subheadline).foregroundStyle(.secondary)
                    Text("همراهی آرام برای اذکار روزانه، دعاها، تسبیح، قرآن، اوقات شرعی و مداومت در اعمال؛ با تمرکز بر سادگی و حریم خصوصی. داده‌های شما روی همین دستگاه می‌ماند.")
                        .multilineTextAlignment(.center).lineSpacing(6)
                }
                .frame(maxWidth: .infinity).nourCard()

                VStack(alignment: .leading, spacing: 12) {
                    Text("منابع").font(.headline)
                    sourceRow("متن قرآن", "Tanzil ـ tanzil.net")
                    sourceRow("ترجمه فارسی قرآن", "دکتر مصطفی خرمدل (تفسیر نور)")
                    sourceRow("صوت قرآن", "everyayah.com")
                    sourceRow("مقالات و سخنرانی‌ها", "api.adhkar.ir")
                    sourceRow("محاسبه اوقات شرعی", "محاسبه نجومی روی دستگاه")
                }
                .frame(maxWidth: .infinity, alignment: .leading).nourCard()

                VStack(spacing: 10) {
                    if let url = URL(string: "https://adhkar.ir") {
                        Link(destination: url) {
                            Label("وب‌سایت اذکار نور", systemImage: "globe").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered).tint(Nour.accent)
                    }
                    ShareLink(item: "اذکار نور ـ همراه اذکار روزانه، قرآن و اوقات شرعی\nhttps://adhkar.ir") {
                        Label("معرفی به دوستان", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(Nour.accent)
                }
            }
            .padding(16)
        }
        .background(moreBackground(store))
        .navigationTitle("درباره برنامه")
    }

    private func sourceRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Text(value).multilineTextAlignment(.leading)
        }
        .font(.subheadline)
    }
}

struct AccountView: View {
    @EnvironmentObject private var store: AppStore
    @AppStorage("nour.account.name") private var name = ""
    @AppStorage("nour.account.email") private var email = ""
    @State private var savedMessage = false
    @State private var syncBusy = false
    @State private var syncMessage: String?
    @State private var syncError: String?
    @State private var exportURL: URL?
    @State private var importing = false
    @State private var iCloudOn = SyncService.shared.iCloudEnabled
    @State private var accountTick = 0

    private var sync: SyncService { SyncService.shared }
    private var signedIn: Bool { _ = accountTick; return sync.isSignedIn }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 10) {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.system(size: 64)).foregroundStyle(Nour.accent)
                    Text(name.isEmpty ? "مهمان" : name).font(.title3.bold())
                    if signedIn {
                        if !email.isEmpty {
                            Text(email).font(.caption).foregroundStyle(.secondary)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                        Text("وارد حساب اذکار نور شده‌اید").font(.caption).foregroundStyle(Nour.accent)
                    } else {
                        Text("حساب محلی روی این دستگاه").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity).nourCard()

                accountCard
                syncCard

                VStack(alignment: .leading, spacing: 14) {
                    Text("مشخصات").font(.headline)
                    TextField("نام", text: $name)
                        .textContentType(.name)
                        .padding(12)
                        .background(Nour.primaryContainer.opacity(0.5))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    TextField("ایمیل", text: $email)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .autocapitalization(.none)
                        .environment(\.layoutDirection, .leftToRight)
                        .padding(12)
                        .background(Nour.primaryContainer.opacity(0.5))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    Button {
                        savedMessage = true
                        store.haptic()
                    } label: {
                        Label("ذخیره", systemImage: "checkmark").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(Nour.accent)
                    if savedMessage {
                        Label("ذخیره شد", systemImage: "checkmark.circle.fill")
                            .font(.subheadline).foregroundStyle(Nour.accent)
                    }
                    Text("نام و ایمیل روی همین دستگاه ذخیره می‌شود. ورود با گوگل حساب اذکار نور را برای همگام‌سازی پیشرفت فعال می‌کند؛ استفاده بدون حساب هم ممکن است.")
                        .font(.caption).foregroundStyle(.secondary).lineSpacing(4)
                }
                .frame(maxWidth: .infinity, alignment: .leading).nourCard()

                VStack(alignment: .leading, spacing: 10) {
                    Text("خلاصه فعالیت").font(.headline)
                    HStack { Text("مداومت").foregroundStyle(.secondary); Spacer(); Text("\(store.streak.fa) روز").bold() }
                    HStack { Text("روزهای فعال").foregroundStyle(.secondary); Spacer(); Text(store.activityDays.count.fa).bold() }
                    HStack { Text("علاقه‌مندی‌ها").foregroundStyle(.secondary); Spacer(); Text(store.favorites.count.fa).bold() }
                }
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading).nourCard()
            }
            .padding(16)
        }
        .background(moreBackground(store))
        .navigationTitle("حساب کاربری")
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json],
                      allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                runSync {
                    let summary = try sync.importFile(at: url)
                    return "پشتیبان بازیابی شد: \(summary.activityDays.fa) روز فعال و \(summary.favorites.fa) علاقه‌مندی. \(Self.relaunchNote)"
                }
            case .failure:
                syncError = "انتخاب فایل انجام نشد."
            }
        }
    }

    private static let relaunchNote =
        "برای نمایش داده‌های ادغام‌شده، برنامه را ببندید و دوباره باز کنید."

    private var accountCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("حساب اذکار نور").font(.headline)
            if signedIn {
                Text("پیشرفت شما با حساب‌تان همگام می‌شود. خروج از حساب، پیشرفت روی گوشی و پشتیبان ابری را پاک نمی‌کند.")
                    .font(.subheadline).foregroundStyle(.secondary).lineSpacing(4)
                Button(role: .destructive) {
                    sync.signOut()
                    name = ""
                    email = ""
                    accountTick += 1
                    syncMessage = "از حساب خارج شدید. پیشرفت روی گوشی محفوظ است."
                    syncError = nil
                } label: {
                    Label("خروج از حساب", systemImage: "rectangle.portrait.and.arrow.right")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            } else {
                Button {
                    runSync {
                        try await sync.signInWithGoogle()
                        name = sync.accountName
                        email = sync.accountEmail
                        accountTick += 1
                        return "ورود با گوگل انجام شد."
                    }
                } label: {
                    Label("ورود با گوگل", systemImage: "person.crop.circle.badge.checkmark")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).tint(Nour.accent)
                .disabled(syncBusy)
                if !sync.isGoogleConfigured {
                    Text("ورود با گوگل هنوز در این نسخه فعال نشده است. پشتیبان‌گیری با فایل و آی‌کلاد در دسترس است و برنامه بدون حساب هم کامل کار می‌کند.")
                        .font(.caption).foregroundStyle(.secondary).lineSpacing(4)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).nourCard()
    }

    private var syncCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("پشتیبان و همگام‌سازی").font(.headline)
                Spacer()
                if syncBusy { ProgressView() }
            }
            if let last = sync.lastSyncDate {
                Text("آخرین همگام‌سازی: \(faNum(moreDateString(last, calendar: Calendar(identifier: .persian), locale: "fa_IR", format: "d MMMM yyyy، HH:mm")))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let syncMessage {
                Label(syncMessage, systemImage: "checkmark.circle.fill")
                    .font(.subheadline).foregroundStyle(Nour.accent).lineSpacing(4)
            }
            if let syncError {
                Label(syncError, systemImage: "exclamationmark.triangle")
                    .font(.subheadline).foregroundStyle(.orange).lineSpacing(4)
            }

            Button {
                runSync {
                    let summary = try await sync.syncWithServer()
                    return "همگام‌سازی با سرور انجام شد: \(summary.activityDays.fa) روز فعال. \(Self.relaunchNote)"
                }
            } label: {
                Label("همگام‌سازی با سرور", systemImage: "arrow.triangle.2.circlepath")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered).tint(Nour.accent)
            .disabled(syncBusy || !signedIn)
            if !signedIn {
                Text("برای همگام‌سازی با سرور ابتدا وارد حساب شوید.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Toggle(isOn: $iCloudOn) {
                Label("پشتیبان آی‌کلاد", systemImage: "icloud")
            }
            .tint(Nour.accent)
            .disabled(syncBusy)
            .onChange(of: iCloudOn) { _, enabled in
                sync.iCloudEnabled = enabled
                guard enabled else { return }
                runSync {
                    // Merge whatever is already in iCloud first, then
                    // upload the merged result; a missing backup is fine.
                    _ = try? await sync.pullFromICloud()
                    try await sync.pushToICloud()
                    return "پشتیبان آی‌کلاد به‌روز شد. \(Self.relaunchNote)"
                } onFailure: {
                    iCloudOn = false
                    sync.iCloudEnabled = false
                }
            }
            if !sync.isICloudAvailable {
                Text("آی‌کلاد در دسترس نیست؛ از فایل پشتیبان استفاده کنید.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                Button {
                    runSync {
                        let summary = try await sync.pullFromICloud()
                        return "پشتیبان آی‌کلاد بازیابی شد: \(summary.activityDays.fa) روز فعال. \(Self.relaunchNote)"
                    }
                } label: {
                    Label("بازیابی از آی‌کلاد", systemImage: "icloud.and.arrow.down")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered).tint(Nour.accent)
                .disabled(syncBusy)
            }

            HStack(spacing: 12) {
                Button {
                    do {
                        exportURL = try sync.makeExportFile()
                        syncError = nil
                        syncMessage = "فایل پشتیبان آماده است؛ با دکمه اشتراک‌گذاری آن را ذخیره یا ارسال کنید."
                    } catch {
                        syncError = (error as? SyncError)?.errorDescription
                            ?? "ساختن فایل پشتیبان انجام نشد."
                    }
                } label: {
                    Label("خروجی پشتیبان", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered).tint(Nour.accent)
                Button { importing = true } label: {
                    Label("بازیابی از فایل", systemImage: "square.and.arrow.down")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered).tint(Nour.accent)
                .disabled(syncBusy)
            }
            if let exportURL {
                ShareLink(item: exportURL) {
                    Label("اشتراک‌گذاری فایل پشتیبان", systemImage: "doc.badge.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).tint(Nour.accent)
            }
            Text("در بازیابی، شمارش‌های هر روز و چک‌لیست و علاقه‌مندی‌ها ادغام می‌شوند و چیزی از پیشرفت شما حذف نمی‌شود.")
                .font(.caption).foregroundStyle(.secondary).lineSpacing(4)
        }
        .frame(maxWidth: .infinity, alignment: .leading).nourCard()
    }

    private func runSync(_ work: @escaping () async throws -> String,
                         onFailure: (() -> Void)? = nil) {
        syncBusy = true
        syncMessage = nil
        syncError = nil
        Task { @MainActor in
            do {
                syncMessage = try await work()
                store.haptic()
            } catch {
                syncError = (error as? SyncError)?.errorDescription
                    ?? "همگام‌سازی انجام نشد. پیشرفت روی گوشی محفوظ است."
                onFailure?()
            }
            syncBusy = false
            accountTick += 1
        }
    }
}

struct InboxView: View {
    @EnvironmentObject private var store: AppStore
    @State private var readIDs: Set<String> =
        Set(UserDefaults.standard.stringArray(forKey: "nour.inbox.read") ?? [])

    private struct Notice: Identifiable {
        let id: String
        let icon: String
        let title: String
        let body: String
    }

    private var notices: [Notice] {
        var list: [Notice] = []
        if let next = store.nextPrayer() {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "fa_IR")
            formatter.dateFormat = "HH:mm"
            list.append(.init(id: "next-prayer-\(AppStore.dayKey())-\(next.name)", icon: "clock",
                              title: "نماز بعدی: \(next.name)",
                              body: "ساعت \(faNum(formatter.string(from: next.date)))"))
        } else if !store.place.isValid {
            list.append(.init(id: "set-place", icon: "location",
                              title: "موقعیت نماز را مشخص کنید",
                              body: "در تنظیمات، شهر و مختصات را وارد کنید تا اوقات شرعی و قبله دقیق نمایش داده شود."))
        }
        if Calendar.current.component(.weekday, from: Date()) == 6 {
            list.append(.init(id: "kahf-\(AppStore.dayKey())", icon: "book",
                              title: "جمعه و سوره کهف",
                              body: "تلاوت سوره کهف در روز جمعه را فراموش نکنید."))
        }
        let qazaRemaining = max(0, store.qazaTotal - store.qazaDone)
        if qazaRemaining > 0 {
            list.append(.init(id: "qaza-\(qazaRemaining)", icon: "moon.stars",
                              title: "روزه قضا",
                              body: "\(qazaRemaining.fa) روزه قضا باقی مانده است."))
        }
        if store.streak >= 3 {
            list.append(.init(id: "streak-\(store.streak)", icon: "flame.fill",
                              title: "مداومت \(store.streak.fa) روزه",
                              body: "آفرین! مداومت خود را حفظ کنید."))
        }
        if !store.notifications {
            list.append(.init(id: "enable-notifications", icon: "bell",
                              title: "یادآور اذکار خاموش است",
                              body: "از تنظیمات، یادآور صبحگاه و شامگاه را فعال کنید."))
        }
        return list
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                if notices.isEmpty {
                    MoreEmptyState(icon: "tray", text: "پیام تازه‌ای ندارید.")
                }
                ForEach(notices) { notice in
                    Button {
                        readIDs.insert(notice.id)
                        UserDefaults.standard.set(Array(readIDs), forKey: "nour.inbox.read")
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: notice.icon)
                                .foregroundStyle(Nour.accent)
                                .frame(width: 40, height: 40)
                                .background(Nour.primaryContainer).clipShape(Circle())
                            VStack(alignment: .leading, spacing: 4) {
                                Text(notice.title).font(.headline).foregroundStyle(.primary)
                                Text(notice.body).font(.subheadline).foregroundStyle(.secondary)
                                    .multilineTextAlignment(.leading)
                            }
                            Spacer()
                            if !readIDs.contains(notice.id) {
                                Circle().fill(Nour.accent).frame(width: 9, height: 9).padding(.top, 6)
                            }
                        }
                        .nourCard()
                    }
                    .buttonStyle(.plain)
                }
                if notices.contains(where: { !readIDs.contains($0.id) }) {
                    Button("همه را خوانده علامت بزن") {
                        readIDs.formUnion(notices.map(\.id))
                        UserDefaults.standard.set(Array(readIDs), forKey: "nour.inbox.read")
                    }
                    .font(.subheadline.bold()).foregroundStyle(Nour.accent)
                }
            }
            .padding(16)
        }
        .background(moreBackground(store))
        .navigationTitle("صندوق پیام")
    }
}

// MARK: - More menu

struct MoreView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedTab: Int

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    sectionTitle("دسترسی سریع")
                    HStack(spacing: 10) {
                        tabButton(title: "خانه", icon: "house", tab: 0)
                        tabButton(title: "قرآن", icon: "book", tab: 1)
                        tabButton(title: "تسبیح", icon: "circle.dotted", tab: 2)
                        tabButton(title: "چک‌لیست", icon: "checklist", tab: 3)
                        tabButton(title: "تنظیمات", icon: "gearshape", tab: 4)
                    }

                    sectionTitle("عبادت و قرآن")
                    menuLink("قرآن", "book", "تلاوت با ترجمه فارسی") { QuranView() }
                    menuLink("قرآن صوتی", "headphones", "تلاوت سوره‌ها با قاری دلخواه") { QuranAudioView() }
                    menuLink("تفسیر قرآن", "text.book.closed", "۹ تفسیر فارسی و عربی، آفلاین") { TafsirView() }
                    menuLink("قبله", "location.north.circle", "جهت قبله با قطب‌نما") { QiblaView() }
                    menuLink("تقویم", "calendar", "شمسی، قمری و مناسبت‌ها") { CalendarView() }
                    menuLink("قضای روزه", "moon.stars", "پیگیری روزه‌های فوت‌شده") { QazaView() }

                    sectionTitle("محتوا")
                    menuLink("علما و سخنرانی‌ها", "person.2", "سخنرانی‌های شیخ ضیایی و شیخ محمد صالح پردل") { ScholarsView() }
                    menuLink("مقالات", "doc.text", "مقالات آموزشی و معنوی") { ArticlesView() }
                    menuLink("علاقه‌مندی‌ها", "heart", "ذکرهای ذخیره‌شده") { FavoritesView() }

                    sectionTitle("پیشرفت")
                    menuLink("دستاوردها", "trophy", "نشان‌ها و مداومت") { AchievementsView() }
                    menuLink("آمار", "chart.bar", "خلاصه فعالیت و پیشرفت") { StatsView() }
                    menuLink("صندوق پیام", "tray", "یادآوری‌ها و پیام‌ها") { InboxView() }

                    sectionTitle("برنامه")
                    menuLink("حساب کاربری", "person.crop.circle", "حساب، پشتیبان و همگام‌سازی") { AccountView() }
                    menuLink("تنظیمات", "gearshape", "عمومی، اعلان‌ها و اوقات شرعی") { SettingsView() }
                    menuLink("درباره برنامه", "info.circle", "نسخه و منابع") { AboutView() }
                }
                .padding(16)
            }
            .background(moreBackground(store))
            .navigationTitle("بیشتر")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("بستن") { dismiss() }
                }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "fa_IR"))
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title).font(.headline).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 6)
    }

    private func tabButton(title: String, icon: String, tab: Int) -> some View {
        Button {
            selectedTab = tab
            dismiss()
        } label: {
            VStack(spacing: 6) {
                Image(systemName: icon).font(.title3)
                Text(title).font(.caption2)
            }
            .foregroundStyle(selectedTab == tab ? Nour.accent : .primary)
            .frame(maxWidth: .infinity).padding(.vertical, 12)
            .background(Nour.primaryContainer.opacity(selectedTab == tab ? 0.9 : 0.45))
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }

    private func menuLink<Destination: View>(_ title: String, _ icon: String, _ subtitle: String,
                                             @ViewBuilder destination: () -> Destination) -> some View {
        NavigationLink { destination() } label: {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .foregroundStyle(Nour.accent)
                    .frame(width: 42, height: 42)
                    .background(Nour.primaryContainer).clipShape(Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.body.bold()).foregroundStyle(.primary)
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.left").font(.caption).foregroundStyle(.secondary)
            }
            .nourCard()
        }
        .buttonStyle(.plain)
    }
}
