import SwiftUI

struct ChecklistView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.colorScheme) var scheme
    @State private var newTask = ""

    private var doneCount: Int {
        dailyChecklist.filter { store.todayChecklist.contains($0.id) }.count
    }
    private var progress: Double {
        dailyChecklist.isEmpty ? 0 : Double(doneCount) / Double(dailyChecklist.count)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                weekStrip
                progressCard
                section(title: "فرائض روزانه",
                        entries: Array(dailyChecklist.prefix(5)))
                section(title: "سنت‌های رواتب",
                        entries: Array(dailyChecklist.dropFirst(5).prefix(5)))
                section(title: "اعمال مستحب روزانه",
                        entries: Array(dailyChecklist.dropFirst(10)))
                personalSection
            }
            .padding(16)
        }
        .background(scheme == .dark ? Nour.darkBG : Nour.lightBG)
        .navigationTitle("چک‌لیست اعمال روزانه")
    }

    // MARK: - Week strip (last 7 days)

    private var weekStrip: some View {
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { offset in
                let date = Date().addingTimeInterval(Double(offset - 6) * 86400)
                dayCell(date: date, isToday: offset == 6)
                    .frame(maxWidth: .infinity)
            }
        }
        .nourCard()
    }

    private func dayCell(date: Date, isToday: Bool) -> some View {
        let key = AppStore.dayKey(date)
        let hasActivity = store.activityDays.contains(key)
            || !(store.checklist[key]?.isEmpty ?? true)
        return VStack(spacing: 5) {
            Text(weekdayLetter(date))
                .font(.caption.bold())
                .foregroundStyle(isToday ? Nour.accent : .secondary)
            ZStack {
                Circle()
                    .fill(isToday ? Nour.accent
                          : (hasActivity ? Nour.primaryContainer : Color.clear))
                    .frame(width: 36, height: 36)
                if hasActivity && !isToday {
                    Image(systemName: "checkmark")
                        .font(.caption.bold())
                        .foregroundStyle(Nour.accent)
                } else {
                    Text(dayNumber(date))
                        .font(.subheadline.bold().monospacedDigit())
                        .foregroundStyle(isToday ? Color.white : .primary)
                }
            }
            Text(isToday ? "امروز" : "")
                .font(.caption2).foregroundStyle(Nour.accent)
                .frame(height: 12)
        }
    }

    private func weekdayLetter(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "fa_IR")
        f.dateFormat = "EEEEE"
        return f.string(from: date)
    }

    private func dayNumber(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "fa_IR")
        f.dateFormat = "d"
        return faNum(f.string(from: date))
    }

    // MARK: - Progress

    private var progressCard: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle().stroke(Nour.sage, lineWidth: 9)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Nour.accent,
                            style: StrokeStyle(lineWidth: 9, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.25), value: progress)
                Text("\(Int(progress * 100).fa)٪")
                    .font(.headline.bold().monospacedDigit())
                    .foregroundStyle(Nour.accent)
            }
            .frame(width: 76, height: 76)

            VStack(alignment: .leading, spacing: 4) {
                Text("پیشرفت امروز").font(.headline)
                Text("\(doneCount.fa) از \(dailyChecklist.count.fa) عمل انجام شده")
                    .font(.subheadline).foregroundStyle(.secondary)
                Text(progress >= 1 ? "ماشاءالله، همه اعمال امروز کامل شد 🌿"
                     : progress >= 0.5 ? "ادامه بده، بیشتر راه را رفته‌ای"
                     : "با یک عمل کوچک شروع کن")
                    .font(.caption).foregroundStyle(Nour.accent)
            }
            Spacer()
        }
        .nourCard()
    }

    // MARK: - Daily sections

    private func section(title: String, entries: [ChecklistEntry]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline)
                .padding(.bottom, 6)
            ForEach(entries) { entry in
                checkRow(title: entry.title,
                         isDone: store.todayChecklist.contains(entry.id)) {
                    store.toggleChecklist(entry.id)
                }
                if entry.id != entries.last?.id {
                    Divider().padding(.leading, 40)
                }
            }
        }
        .nourCard()
    }

    private func checkRow(title: String, isDone: Bool,
                          action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isDone ? Nour.accent : .secondary)
                Text(title)
                    .font(.body)
                    .foregroundStyle(isDone ? .secondary : .primary)
                    .strikethrough(isDone, color: .secondary)
                Spacer()
                Text(isDone ? "انجام شده" : "انجام نشده")
                    .font(.caption2)
                    .foregroundStyle(isDone ? Nour.accent : .secondary)
            }
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Personal tasks

    private var personalSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("کارهای من")
                .font(.headline)
                .padding(.bottom, 6)

            HStack(spacing: 8) {
                TextField("کار جدید", text: $newTask)
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .background(Nour.primaryContainer.opacity(0.5))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .onSubmit { addTask() }
                Button {
                    addTask()
                } label: {
                    Label("افزودن کار", systemImage: "plus")
                        .font(.subheadline.bold())
                        .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .tint(Nour.accent)
                .disabled(newTask.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(.bottom, 8)

            if store.personalTasks.isEmpty {
                Text("هنوز کاری اضافه نکرده‌اید")
                    .font(.subheadline).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }

            ForEach(store.personalTasks, id: \.self) { task in
                HStack(spacing: 0) {
                    checkRow(title: task,
                             isDone: store.todayChecklist.contains(personalID(task))) {
                        store.toggleChecklist(personalID(task))
                    }
                    Button(role: .destructive) {
                        deleteTask(task)
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(.red)
                            .padding(.leading, 8)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("حذف کار")
                }
                if task != store.personalTasks.last {
                    Divider().padding(.leading, 40)
                }
            }
        }
        .nourCard()
    }

    private func personalID(_ task: String) -> String { "personal:\(task)" }

    private func addTask() {
        let task = newTask.trimmingCharacters(in: .whitespaces)
        newTask = ""
        guard !task.isEmpty, !store.personalTasks.contains(task) else { return }
        store.personalTasks.append(task)
        store.haptic()
    }

    private func deleteTask(_ task: String) {
        store.personalTasks.removeAll { $0 == task }
        var today = store.todayChecklist
        today.remove(personalID(task))
        store.checklist[AppStore.dayKey()] = today
    }
}
