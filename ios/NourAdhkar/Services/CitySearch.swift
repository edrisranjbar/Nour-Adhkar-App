import Foundation
struct City: Identifiable, Hashable {
    let id: String; let name: String; let country: String
    let latitude: Double; let longitude: Double; let timeZoneID: String
    var place: PrayerPlace { var p = PrayerPlace(); p.name = "\(name)، \(country)"; p.latitude = latitude; p.longitude = longitude; p.timeZoneID = timeZoneID; return p }
}
// Offline city database: same cities.tsv as Android (app/src/main/assets/cities.tsv),
// bundled by Scripts/fetch-cities.sh in CI, else downloaded once and cached.
@MainActor final class CitySearch: ObservableObject {
    @Published var results: [City] = []
    @Published var loading = false
    private var all: [City] = []
    private let cacheURL: URL = {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("cities.tsv")
    }()
    func loadIfNeeded() async {
        guard all.isEmpty, !loading else { return }
        loading = true; defer { loading = false }
        if let bundled = Bundle.main.url(forResource: "cities", withExtension: "tsv"),
           let text = try? String(contentsOf: bundled, encoding: .utf8) { all = Self.parse(text); return }
        if let text = try? String(contentsOf: cacheURL, encoding: .utf8) { all = Self.parse(text); return }
        let url = URL(string: "https://raw.githubusercontent.com/edrisranjbar/Nour-Adhkar-App/main/app/src/main/assets/cities.tsv")!
        if let (data, _) = try? await URLSession.shared.data(from: url),
           let text = String(data: data, encoding: .utf8) {
            try? data.write(to: cacheURL); all = Self.parse(text)
        }
    }
    func search(_ query: String) {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard q.count >= 2 else { results = []; return }
        results = Array(all.filter { $0.name.lowercased().contains(q) || $0.country.lowercased().contains(q) }.prefix(30))
    }
    static func parse(_ text: String) -> [City] {
        // Tolerates header/no-header and column order variants used by GeoNames-style TSV:
        // name, country, latitude, longitude, timezone (extra columns ignored by position scan).
        var out: [City] = []
        for (idx, line) in text.split(separator: "\n").enumerated() {
            let cols = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard cols.count >= 4 else { continue }
            // find first two consecutive numeric columns = lat/lon
            var lat: Double?; var lon: Double?; var numIdx = -1
            for i in 0..<(cols.count - 1) {
                if let a = Double(cols[i]), let b = Double(cols[i + 1]), abs(a) <= 90, abs(b) <= 180 {
                    lat = a; lon = b; numIdx = i; break
                }
            }
            guard let la = lat, let lo = lon, numIdx >= 1 else { continue }
            let name = cols[0]
            if idx == 0 && name.lowercased().contains("name") { continue }
            let country = numIdx >= 2 ? cols[1] : ""
            let tz = cols.last(where: { $0.contains("/") && !$0.contains(" ") }) ?? "Asia/Tehran"
            out.append(City(id: "\(idx)-\(name)", name: name, country: country, latitude: la, longitude: lo, timeZoneID: tz))
        }
        return out
    }
}
