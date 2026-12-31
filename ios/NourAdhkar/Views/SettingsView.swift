import SwiftUI
import CoreLocation

// MARK: - GPS helper for the prayer-place form

@MainActor
private final class SettingsLocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var isLocating = false
    @Published var errorMessage: String?
    var onLocation: ((CLLocation, String?, String?) -> Void)?

    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func requestLocation() {
        errorMessage = nil
        switch manager.authorizationStatus {
        case .notDetermined:
            isLocating = true
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            errorMessage = "دسترسی به موقعیت رد شده است؛ از تنظیمات آیفون اجازه بدهید یا مختصات را دستی وارد کنید."
        default:
            isLocating = true
            manager.requestLocation()
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            guard self.isLocating else { return }
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.manager.requestLocation()
            } else if status == .denied || status == .restricted {
                self.isLocating = false
                self.errorMessage = "دسترسی به موقعیت رد شده است؛ مختصات را دستی وارد کنید."
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in
            self.isLocating = false
            // Reverse-geocode a city name for the place label; coordinates matter more.
            let placemarks = try? await CLGeocoder().reverseGeocodeLocation(location)
            let placemark = placemarks?.first
            let name = placemark?.locality ?? placemark?.administrativeArea
            self.onLocation?(location, name, placemark?.timeZone?.identifier)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            self.isLocating = false
            self.errorMessage = "دریافت موقعیت ممکن نشد. دوباره تلاش کنید یا مختصات را دستی وارد کنید."
        }
    }
}

// MARK: - Settings

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @StateObject private var gps = SettingsLocationManager()
    @State private var section = 0
    @State private var draft = PrayerPlace()
    @State private var draftLoaded = false
    @State private var placeSaved = false
    @StateObject private var citySearch = CitySearch()
    @State private var cityQuery = ""

    private let timeZones = [
        "Asia/Tehran", "Asia/Kabul", "Asia/Dubai", "Asia/Riyadh", "Asia/Qatar",
        "Asia/Kuwait", "Asia/Baghdad", "Asia/Karachi", "Asia/Dhaka", "Asia/Kuala_Lumpur",
        "Asia/Singapore", "Asia/Jakarta", "Europe/London", "Europe/Berlin",
        "America/New_York", "America/Chicago", "America/Los_Angeles", "UTC",
    ]

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $section) {
                Text("عمومی").tag(0)
                Text("اعلان‌ها").tag(1)
                Text("اوقات شرعی").tag(2)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            Form {
                switch section {
                case 1: notificationSection
                case 2: prayerSection
                default: generalSection
                }
            }
            .scrollContentBackground(.hidden)
        }
        .background(store.darkMode ? Nour.darkBG : Nour.lightBG)
        .navigationTitle("تنظیمات")
        .onAppear {
            if !draftLoaded {
                draft = store.place
                if draft.offsets.count < 6 {
                    draft.offsets += Array(repeating: 0, count: 6 - draft.offsets.count)
                }
                draftLoaded = true
            }
            gps.onLocation = { location, name, zoneID in
                draft.latitude = (location.coordinate.latitude * 10000).rounded() / 10000
                draft.longitude = (location.coordinate.longitude * 10000).rounded() / 10000
                if let name, !name.isEmpty { draft.name = name }
                if let zoneID { draft.timeZoneID = zoneID }
                placeSaved = false
            }
        }
    }

    // MARK: General

    @ViewBuilder
    private var generalSection: some View {
        Section("نمایش و بازخورد") {
            Toggle(isOn: $store.darkMode) {
                Label("حالت تاریک", systemImage: "moon")
                Text("نمایش آرام‌تر در محیط کم‌نور")
            }
            Toggle(isOn: $store.vibration) {
                Label("لرزش هنگام لمس", systemImage: "iphone.radiowaves.left.and.right")
                Text("ویبره ملایم در موقع ثبت تکرارها")
            }
            Toggle(isOn: $store.sound) {
                Label("پخش صدای ملایم", systemImage: "speaker.wave.2")
                Text("پخش صدای کوتاه همراه لرزش")
            }
        }
        Section("اندازه قلم متون") {
            Slider(value: $store.fontScale, in: 0.85...1.4, step: 0.05) {
                Text("اندازه قلم")
            } minimumValueLabel: {
                Text("کوچک").font(.caption)
            } maximumValueLabel: {
                Text("خیلی بزرگ").font(.caption)
            }
            HStack {
                Text(fontScaleLabel).foregroundStyle(.secondary)
                Spacer()
                Text("\(faNum(String(Int((store.fontScale * 100).rounded()))))٪").bold()
            }
            .font(.subheadline)
            Text("بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ")
                .font(.system(size: 22 * store.fontScale))
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 4)
        }
        Section(header: Text(L10n.t("settings.language_calendar", language: store.language))) {
            Picker(selection: $store.language) {
                ForEach(L10n.supportedCodes, id: \.self) { code in
                    Text(L10n.nativeName(code)).tag(code)
                }
            } label: {
                Text(L10n.t("settings.language", language: store.language))
            }
            .onChange(of: store.language) { _, newValue in
                // AppStore persists `language` in its own blob; mirror it to the
                // plain `app_language` default L10n reads (same key as Android).
                // Applied live: NourAdhkarApp derives locale/layoutDirection and
                // tab labels from store.language, so no restart is needed.
                UserDefaults.standard.set(L10n.normalize(newValue), forKey: "app_language")
            }
            Text(L10n.t("settings.language_note", language: store.language))
                .font(.caption).foregroundStyle(.secondary)
            Stepper("اصلاح تاریخ قمری: \(store.hijriOffset > 0 ? "+" : "")\(faNum(String(store.hijriOffset))) روز",
                    value: $store.hijriOffset, in: -2...2)
            Text("اگر تاریخ قمری محل شما با تقویم ام‌القری یک روز تفاوت دارد، از اینجا اصلاح کنید.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private var fontScaleLabel: String {
        switch store.fontScale {
        case ..<0.95: return "کوچک"
        case ..<1.1: return "استاندارد"
        case ..<1.25: return "بزرگ"
        default: return "خیلی بزرگ"
        }
    }

    // MARK: Notifications

    @ViewBuilder
    private var notificationSection: some View {
        Section("یادآوری‌های روزانه") {
            Toggle(isOn: $store.notifications) {
                Label("فعال‌سازی یادآور اذکار", systemImage: "bell")
                Text("نمایش اعلان در ساعت‌های تعیین‌شده")
            }
            if store.notifications {
                DatePicker("ساعت یادآوری صبحگاه",
                           selection: timeBinding($store.morningTime),
                           displayedComponents: .hourAndMinute)
                DatePicker("ساعت یادآوری شامگاه",
                           selection: timeBinding($store.eveningTime),
                           displayedComponents: .hourAndMinute)
                Toggle(isOn: $store.kahfFriday) {
                    Label("یادآوری سوره کهف در جمعه", systemImage: "book")
                    Text("جمعه ساعت ۹ صبح")
                }
                Toggle(isOn: $store.postPrayerReminder) {
                    Label("یادآوری اذکار بعد از نماز", systemImage: "hands.sparkles")
                }
            }
        }
        Section {
            Button {
                Notify.request()
            } label: {
                Label("درخواست اجازه اعلان", systemImage: "bell.badge")
            }
            Text("اگر اعلان‌ها نمی‌رسند، در تنظیمات آیفون اجازه اعلان اذکار نور را بررسی کنید. اذان هر نماز در بخش اوقات شرعی جداگانه فعال می‌شود.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    /// Bridges the store's "HH:mm" strings to a DatePicker.
    private func timeBinding(_ value: Binding<String>) -> Binding<Date> {
        Binding(
            get: {
                let parts = value.wrappedValue.split(separator: ":").compactMap { Int($0) }
                var comps = DateComponents()
                comps.hour = parts.count > 0 ? parts[0] : 6
                comps.minute = parts.count > 1 ? parts[1] : 0
                return Calendar.current.date(from: comps) ?? Date()
            },
            set: { date in
                let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
                value.wrappedValue = String(format: "%02d:%02d", comps.hour ?? 0, comps.minute ?? 0)
            })
    }

    // MARK: Prayer place & adhan

    @ViewBuilder
    private var prayerSection: some View {
        Section("موقعیت") {
            TextField("نام شهر", text: $draft.name)
            TextField("جست‌وجوی شهر (آفلاین)", text: $cityQuery)
                .onChange(of: cityQuery) { _, q in Task { await citySearch.loadIfNeeded(); citySearch.search(q) } }
            if citySearch.loading { ProgressView() }
            ForEach(citySearch.results) { city in
                Button("\(city.name)، \(city.country)") {
                    draft.name = city.name; draft.latitude = city.latitude; draft.longitude = city.longitude; draft.timeZoneID = city.timeZoneID; cityQuery = ""; citySearch.results = []; placeSaved = false
                }
            }
            HStack {
                Text("عرض جغرافیایی").foregroundStyle(.secondary)
                Spacer()
                TextField("۰٫۰", value: $draft.latitude, format: .number)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .environment(\.layoutDirection, .leftToRight)
                    .frame(width: 130)
            }
            HStack {
                Text("طول جغرافیایی").foregroundStyle(.secondary)
                Spacer()
                TextField("۰٫۰", value: $draft.longitude, format: .number)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .environment(\.layoutDirection, .leftToRight)
                    .frame(width: 130)
            }
            Button {
                gps.requestLocation()
            } label: {
                if gps.isLocating {
                    HStack { ProgressView(); Text("در حال دریافت موقعیت…") }
                } else {
                    Label("استفاده از موقعیت فعلی (GPS)", systemImage: "location.fill")
                }
            }
            .disabled(gps.isLocating)
            if let error = gps.errorMessage {
                Text(error).font(.caption).foregroundStyle(.red)
            }
            if !draft.name.isEmpty && !draft.isValid {
                Text("برای محاسبه اوقات، نام شهر و مختصات معتبر لازم است (عرض بین ۹۰- تا ۹۰ و طول بین ۱۸۰- تا ۱۸۰).")
                    .font(.caption).foregroundStyle(.orange)
            }
        }

        Section("محاسبه") {
            Picker("روش محاسبه", selection: $draft.method) {
                ForEach(prayerMethods, id: \.0) { method in
                    Text(method.1).tag(method.0)
                }
            }
            Toggle(isOn: $draft.hanafi) {
                Label("عصر به روش حنفی", systemImage: "sun.max")
                Text("سایه دو برابر؛ در غیر این صورت روش جمهور")
            }
            Picker("منطقه زمانی", selection: $draft.timeZoneID) {
                ForEach(timeZoneOptions, id: \.self) { zone in
                    Text(zone).tag(zone)
                }
            }
        }

        Section("اصلاح دستی اوقات (دقیقه)") {
            ForEach(0..<6, id: \.self) { index in
                Stepper("\(prayerNames[index]): \(offsetLabel(draft.offsets.indices.contains(index) ? draft.offsets[index] : 0))",
                        value: offsetBinding(index), in: -30...30)
            }
        }

        Section("اذان") {
            ForEach([0, 2, 3, 4, 5], id: \.self) { index in
                Toggle(isOn: adhanBinding(prayerNames[index])) {
                    Label("اذان نماز \(prayerNames[index])", systemImage: "speaker.wave.3")
                }
            }
            Text("اعلان اذان برای هفت روز آینده بر اساس موقعیت ذخیره‌شده برنامه‌ریزی می‌شود.")
                .font(.caption).foregroundStyle(.secondary)
        }

        if draft.isValid {
            Section("اوقات امروز (\(draft.name))") {
                let times = PrayerCalculator.times(place: draft, date: Date())
                ForEach(0..<6, id: \.self) { index in
                    HStack {
                        Text(prayerNames[index])
                        Spacer()
                        Text(times.indices.contains(index) ? timeLabel(times[index]) : "—")
                            .bold().foregroundStyle(Nour.accent)
                    }
                }
                let bearing = PrayerCalculator.qibla(lat: draft.latitude, lon: draft.longitude)
                HStack {
                    Label("جهت قبله", systemImage: "location.north.circle")
                    Spacer()
                    Text("\(faNum(String(Int(bearing.rounded())))) درجه").bold()
                }
            }
        }

        Section {
            Button {
                store.place = draft
                placeSaved = true
                store.haptic()
            } label: {
                Label("ذخیره موقعیت و محاسبه", systemImage: "checkmark.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Nour.accent)
            .disabled(!isDraftValid)
            if placeSaved {
                Label("ذخیره شد؛ اوقات و اذان به‌روز شد.", systemImage: "checkmark.circle.fill")
                    .font(.subheadline).foregroundStyle(Nour.accent)
            }
        }
    }

    private var isDraftValid: Bool {
        draft.isValid
            && (-90...90).contains(draft.latitude)
            && (-180...180).contains(draft.longitude)
    }

    private var timeZoneOptions: [String] {
        timeZones.contains(draft.timeZoneID) ? timeZones : [draft.timeZoneID] + timeZones
    }

    private func offsetBinding(_ index: Int) -> Binding<Int> {
        Binding(
            get: { draft.offsets.indices.contains(index) ? draft.offsets[index] : 0 },
            set: { value in
                while draft.offsets.count <= index { draft.offsets.append(0) }
                draft.offsets[index] = value
                placeSaved = false
            })
    }

    private func offsetLabel(_ value: Int) -> String {
        value == 0 ? "بدون اصلاح" : "\(value > 0 ? "+" : "")\(faNum(String(value)))"
    }

    private func adhanBinding(_ name: String) -> Binding<Bool> {
        Binding(
            get: { store.adhanEnabled.contains(name) },
            set: { enabled in
                if enabled { store.adhanEnabled.insert(name) }
                else { store.adhanEnabled.remove(name) }
                if enabled { Notify.request() }
            })
    }

    private func timeLabel(_ date: Date?) -> String {
        guard let date else { return "—" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "fa_IR")
        formatter.timeZone = TimeZone(identifier: draft.timeZoneID) ?? .current
        formatter.dateFormat = "HH:mm"
        return faNum(formatter.string(from: date))
    }
}
