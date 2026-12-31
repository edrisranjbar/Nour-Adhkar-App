import SwiftUI

struct TasbihView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.colorScheme) var scheme
    @State private var target = 33
    @State private var showCustomAlert = false
    @State private var customText = ""
    @State private var confirmReset = false
    @State private var confirmClearHistory = false
    @State private var showVoice = false

    private let presets = [
        "سُبْحَانَ اللَّهِ",
        "الْحَمْدُ لِلَّهِ",
        "اللَّهُ أَكْبَرُ",
        "لَا إِلَهَ إِلَّا اللَّهُ",
        "أَسْتَغْفِرُ اللَّهَ",
        "اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ",
    ]
    private let targets = [33, 100, 500, 1000]

    private var ringProgress: Double {
        guard target > 0 else { return 0 }
        if store.tasbihCount > 0 && store.tasbihCount % target == 0 { return 1 }
        return Double(store.tasbihCount % target) / Double(target)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                pickerSection
                Button{ showVoice=true } label:{ Label("شمارش ذکر با صدا",systemImage:"mic.fill").font(.headline) }.buttonStyle(.borderedProminent).tint(Nour.accent)
                counterSection
                historySection
            }
            .padding(16)
        }
        .background(scheme == .dark ? Nour.darkBG : Nour.lightBG)
        .navigationTitle("تسبیح")
        .sheet(isPresented:$showVoice){ NavigationStack{ VoiceDhikrView().environmentObject(store) } }
        .alert("افزودن ذکر دلخواه", isPresented: $showCustomAlert) {
            TextField("متن ذکر", text: $customText)
            Button("افزودن") { addCustom() }
            Button("انصراف", role: .cancel) { customText = "" }
        }
        .confirmationDialog("شمارنده بازنشانی شود؟",
                            isPresented: $confirmReset, titleVisibility: .visible) {
            Button("بازنشانی", role: .destructive) { store.tasbihCount = 0 }
            Button("انصراف", role: .cancel) {}
        }
        .confirmationDialog("همه تاریخچه پاک شود؟",
                            isPresented: $confirmClearHistory, titleVisibility: .visible) {
            Button("پاک کردن تاریخچه", role: .destructive) { store.tasbihHistory = [] }
            Button("انصراف", role: .cancel) {}
        }
    }

    // MARK: - Dhikr picker (presets + custom)

    private var pickerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("انتخاب ذکر:").font(.headline)
            FlowChips(items: presets + store.customDhikrs,
                      selected: store.tasbihDhikr,
                      onSelect: { dhikr in select(dhikr) },
                      onDeleteCustom: { dhikr in
                          store.customDhikrs.removeAll { $0 == dhikr }
                          if store.tasbihDhikr == dhikr { store.tasbihDhikr = presets[0] }
                      },
                      customItems: store.customDhikrs)

            Button {
                customText = ""
                showCustomAlert = true
            } label: {
                Label("افزودن ذکر دلخواه", systemImage: "plus.circle.fill")
                    .font(.subheadline.bold())
                    .foregroundStyle(Nour.accent)
            }
            .buttonStyle(.plain)
        }
        .nourCard()
    }

    private func select(_ dhikr: String) {
        guard dhikr != store.tasbihDhikr else { return }
        store.tasbihDhikr = dhikr
        store.tasbihCount = 0
        store.haptic()
    }

    private func addCustom() {
        let text = customText.trimmingCharacters(in: .whitespaces)
        customText = ""
        guard !text.isEmpty else { return }
        if !presets.contains(text) && !store.customDhikrs.contains(text) {
            store.customDhikrs.append(text)
        }
        select(text)
    }

    // MARK: - Big counter

    private var counterSection: some View {
        VStack(spacing: 16) {
            Text(store.tasbihDhikr)
                .font(.system(size: 28 * store.fontScale, weight: .semibold, design: .serif))
                .multilineTextAlignment(.center)
                .lineSpacing(8)

            // Target selector
            HStack(spacing: 8) {
                Text("هدف:").font(.caption).foregroundStyle(.secondary)
                ForEach(targets, id: \.self) { value in
                    Button {
                        target = value
                        store.haptic()
                    } label: {
                        Text(value.fa)
                            .font(.subheadline.bold().monospacedDigit())
                            .foregroundStyle(target == value ? Color.white : Nour.accent)
                            .padding(.horizontal, 14).padding(.vertical, 6)
                            .background(target == value ? Nour.accent : Nour.primaryContainer)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            Button {
                increment()
            } label: {
                ZStack {
                    Circle()
                        .stroke(Nour.sage, lineWidth: 14)
                    Circle()
                        .trim(from: 0, to: ringProgress)
                        .stroke(Nour.accent,
                                style: StrokeStyle(lineWidth: 14, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.easeOut(duration: 0.2), value: ringProgress)
                    VStack(spacing: 4) {
                        Text(store.tasbihCount.fa)
                            .font(.system(size: 64, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(Nour.accent)
                        Text("برای شمارش لمس کنید")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .frame(width: 250, height: 250)
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("شمارش ذکر، تعداد فعلی \(store.tasbihCount.fa)")

            HStack(spacing: 12) {
                Button {
                    store.tasbihCount = max(0, store.tasbihCount - 1)
                } label: {
                    Label("یک شماره کم کن", systemImage: "minus.circle")
                        .font(.subheadline)
                }
                .buttonStyle(.bordered)
                .tint(Nour.accent)
                .disabled(store.tasbihCount == 0)

                Button(role: .destructive) {
                    confirmReset = true
                } label: {
                    Label("بازنشانی", systemImage: "arrow.counterclockwise")
                        .font(.subheadline)
                }
                .buttonStyle(.bordered)
                .disabled(store.tasbihCount == 0)
            }

            Button {
                saveToHistory()
            } label: {
                Label("ثبت در تاریخچه", systemImage: "checkmark.circle.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(Nour.accent)
            .disabled(store.tasbihCount == 0)
        }
        .frame(maxWidth: .infinity)
        .nourCard()
    }

    private func increment() {
        store.tasbihCount += 1
        store.markActivity()
        if target > 0 && store.tasbihCount % target == 0 {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } else {
            store.haptic()
        }
    }

    private func saveToHistory() {
        guard store.tasbihCount > 0 else { return }
        let session = TasbihSession(dhikr: store.tasbihDhikr,
                                    count: store.tasbihCount,
                                    date: Date())
        store.tasbihHistory.insert(session, at: 0)
        store.tasbihCount = 0
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    // MARK: - History

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("تاریخچه ذکرهای ثبت‌شده").font(.headline)
                Spacer()
                if !store.tasbihHistory.isEmpty {
                    Button("پاک کردن تاریخچه", role: .destructive) {
                        confirmClearHistory = true
                    }
                    .font(.caption.bold())
                }
            }

            if store.tasbihHistory.isEmpty {
                Text("اطلاعات موجود نیست")
                    .font(.subheadline).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            } else {
                ForEach(store.tasbihHistory) { session in
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(session.dhikr)
                                .font(.system(size: 17, design: .serif))
                                .lineLimit(1)
                            Text(historyDateText(session.date))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(session.count.fa)
                            .font(.title3.bold().monospacedDigit())
                            .foregroundStyle(Nour.accent)
                        Button(role: .destructive) {
                            store.tasbihHistory.removeAll { $0.id == session.id }
                        } label: {
                            Image(systemName: "trash")
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("حذف این ثبت")
                    }
                    .padding(.vertical, 6)
                    if session.id != store.tasbihHistory.last?.id {
                        Divider()
                    }
                }
            }
        }
        .nourCard()
    }

    private func historyDateText(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "fa_IR")
        f.dateFormat = "d MMMM yyyy - HH:mm"
        return faNum(f.string(from: date))
    }
}

/// Simple wrapping chip row (no external layout dependency).
struct FlowChips: View {
    let items: [String]
    let selected: String
    var onSelect: (String) -> Void
    var onDeleteCustom: (String) -> Void = { _ in }
    var customItems: [String] = []

    var body: some View {
        // Two-column grid keeps layout predictable in RTL for long Arabic phrases.
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            ForEach(items, id: \.self) { item in
                Button {
                    onSelect(item)
                } label: {
                    Text(item)
                        .font(.system(size: 16, design: .serif))
                        .lineLimit(1)
                        .foregroundStyle(selected == item ? Color.white : .primary)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 10).padding(.vertical, 10)
                        .background(selected == item ? Nour.accent : Nour.primaryContainer.opacity(0.6))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .contextMenu {
                    if customItems.contains(item) {
                        Button(role: .destructive) {
                            onDeleteCustom(item)
                        } label: {
                            Label("حذف ذکر دلخواه", systemImage: "trash")
                        }
                    }
                }
            }
        }
    }
}
