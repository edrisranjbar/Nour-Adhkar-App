import Foundation; import SwiftUI
// Tafsir: same 9 collections as Android assets/quran/tafsir/<id>/<surah>.txt
// Bundled by Scripts/fetch-quran.sh, else downloaded per surah and cached.
struct TafsirInfo: Identifiable, Hashable { let id: String; let title: String }
let tafsirCatalog: [TafsirInfo] = [
    .init(id: "fa_mokhtasar", title: "المختصر (فارسی)"),
    .init(id: "fa_saadi", title: "تفسیر سعدی (فارسی)"),
    .init(id: "ar_mokhtasar", title: "المختصر (عربی)"),
    .init(id: "ar_saadi", title: "تفسير السعدي"),
    .init(id: "ar_ibn_kathir", title: "تفسير ابن كثير"),
    .init(id: "ar_jalalayn", title: "تفسير الجلالين"),
    .init(id: "ar_baghawi", title: "تفسير البغوي"),
    .init(id: "ar_qurtubi", title: "تفسير القرطبي"),
    .init(id: "ar_tabari", title: "تفسير الطبري"),
]
@MainActor final class TafsirStore: ObservableObject {
    @Published var text = ""; @Published var loading = false; @Published var error: String?
    func load(tafsir: String, surah: Int) async {
        loading = true; error = nil; defer { loading = false }
        let rel = "quran/tafsir/\(tafsir)/\(surah)"
        if let url = Bundle.main.url(forResource: rel, withExtension: "txt") ?? Bundle.main.url(forResource: "\(surah)", withExtension: "txt", subdirectory: rel),
           let s = try? String(contentsOf: url, encoding: .utf8) { text = s; return }
        let cache = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("tafsir/\(tafsir)/\(surah).txt")
        if let s = try? String(contentsOf: cache, encoding: .utf8), !s.isEmpty { text = s; return }
        let url = URL(string: "https://raw.githubusercontent.com/edrisranjbar/Nour-Adhkar-App/main/app/src/main/assets/quran/tafsir/\(tafsir)/\(surah).txt")!
        do {
            let (data, resp) = try await URLSession.shared.data(from: url)
            guard (resp as? HTTPURLResponse)?.statusCode == 200, let s = String(data: data, encoding: .utf8), !s.isEmpty
            else { error = "تفسیر این سوره دریافت نشد."; return }
            try? FileManager.default.createDirectory(at: cache.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: cache); text = s
        } catch { self.error = "اتصال برقرار نشد؛ تفسیر پس از نخستین دانلود آفلاین در دسترس است." }
    }
}
struct TafsirView: View {
    @StateObject private var store = TafsirStore()
    @State private var tafsir = "fa_mokhtasar"; @State private var surah = 1; @State private var query = ""
    var body: some View {
        VStack(spacing: 0) {
            Form {
                Picker("تفسیر", selection: $tafsir) { ForEach(tafsirCatalog) { Text($0.title).tag($0.id) } }
                Picker("سوره", selection: $surah) { ForEach(1...114, id: \.self) { Text("سوره \($0.fa)").tag($0) } }
            }.frame(height: 130)
            if store.loading { ProgressView().padding() }
            else if let e = store.error { Text(e).foregroundStyle(.secondary).padding() }
            else {
                ScrollView {
                    Text(query.isEmpty ? store.text : store.text.components(separatedBy: "\n").filter { $0.contains(query) }.joined(separator: "\n\n"))
                        .font(.body).lineSpacing(8).frame(maxWidth: .infinity, alignment: .leading).padding()
                        .textSelection(.enabled)
                }
            }
        }
        .navigationTitle("تفسیر قرآن")
        .searchable(text: $query, prompt: "جست‌وجو در تفسیر")
        .task(id: "\(tafsir)-\(surah)") { await store.load(tafsir: tafsir, surah: surah) }
    }
}
