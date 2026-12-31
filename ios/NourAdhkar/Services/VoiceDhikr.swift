import AVFoundation
import Foundation
import Speech
import SwiftUI

// Voice tasbih: counts complete repetitions of the target dhikr in the
// speech transcript. Port of the Android VoiceDhikrRecognizer/Matcher:
// partial results are scanned continuously, only the delta above the highest
// count seen in the current session is reported, and the recognition session
// restarts itself after each final result or no-speech error so counting can
// run hands-free. Recognition is on-device when the locale supports it.
//
// Needs in the app Info.plist (parent to add — not edited here):
//   NSMicrophoneUsageDescription, NSSpeechRecognitionUsageDescription
// Parent call site: present VoiceDhikrView from TasbihView (sheet or push);
// it reads/writes AppStore.tasbihDhikr / tasbihCount via @EnvironmentObject.
@MainActor
final class VoiceDhikrController: ObservableObject {
    enum Language: String, CaseIterable, Identifiable {
        case arabic = "ar_SA"
        case persian = "fa_IR"
        var id: String { rawValue }
        var title: String { self == .arabic ? "العربية" : "فارسی" }
    }

    @Published private(set) var isListening = false
    @Published private(set) var status = "برای شروع، دکمه میکروفون را بزنید"
    @Published private(set) var transcript = ""
    @Published private(set) var sessionCount = 0

    /// Phrase being counted; set before start() and whenever the dhikr changes.
    var targetDhikr = ""
    /// Called on the main actor with the number of *new* complete repetitions.
    var onNewMatches: ((Int) -> Void)?

    private let audioEngine = AVAudioEngine()
    private var recognizer: SFSpeechRecognizer?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var highestMatchCount = 0
    private var generation = 0 // invalidates callbacks from torn-down sessions
    private var language: Language = .arabic

    func start(language: Language) {
        guard !isListening else { return }
        self.language = language
        status = "در حال آماده‌سازی میکروفون…"
        Task {
            guard await requestPermissions() else { return }
            isListening = true
            sessionCount = 0
            beginSession()
        }
    }

    func stop() {
        guard isListening else { return }
        isListening = false
        generation += 1
        teardownSession()
        status = "شمارش صوتی متوقف شد"
    }

    // MARK: - Permissions

    private func requestPermissions() async -> Bool {
        let speechStatus = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
        guard speechStatus == .authorized else {
            status = "دسترسی تشخیص گفتار داده نشده است؛ از تنظیمات فعالش کنید"
            return false
        }
        let micGranted = await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { continuation.resume(returning: $0) }
        }
        guard micGranted else {
            status = "دسترسی میکروفون داده نشده است؛ از تنظیمات فعالش کنید"
            return false
        }
        return true
    }

    // MARK: - Recognition session

    private func makeRecognizer() -> SFSpeechRecognizer? {
        // Requested locale first, then the other: a device may have an Arabic
        // model but no Persian one (or vice versa).
        let order: [Language] = language == .arabic ? [.arabic, .persian] : [.persian, .arabic]
        for candidate in order {
            if let recognizer = SFSpeechRecognizer(locale: Locale(identifier: candidate.rawValue)),
               recognizer.isAvailable {
                return recognizer
            }
        }
        return nil
    }

    private func beginSession() {
        guard isListening else { return }
        teardownSession()
        guard let recognizer = makeRecognizer() else {
            isListening = false
            status = "تشخیص گفتار عربی/فارسی در این دستگاه آماده نیست"
            return
        }
        self.recognizer = recognizer
        highestMatchCount = 0
        generation += 1
        let session = generation

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true // offline + private
        }
        // Bias the recognizer toward the dhikr being counted.
        if !targetDhikr.isEmpty { request.contextualStrings = [targetDhikr] }
        self.request = request

        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            isListening = false
            status = "شروع شنیدن ممکن نشد؛ دوباره تلاش کنید"
            return
        }

        let input = audioEngine.inputNode
        input.removeTap(onBus: 0)
        let format = input.outputFormat(forBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            isListening = false
            status = "شروع شنیدن ممکن نشد؛ دوباره تلاش کنید"
            return
        }

        status = "در حال گوش دادن؛ ذکر را با صدای بلند بخوانید"
        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor [weak self] in
                guard let self, self.isListening, session == self.generation else { return }
                if let result {
                    self.transcript = result.bestTranscription.formattedString
                    self.process(transcript: self.transcript)
                    if result.isFinal { self.restart(after: 0.7) }
                } else if error != nil {
                    // No-speech / timeout errors are routine while counting:
                    // quietly start a fresh session, like the Android version.
                    self.status = "در حال گوش دادن؛ ذکر را دوباره بخوانید"
                    self.restart(after: 0.9)
                }
            }
        }
    }

    private func restart(after delay: TimeInterval) {
        generation += 1 // silence the finishing session's callbacks
        let token = generation
        teardownSession()
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard let self, self.isListening, token == self.generation else { return }
            self.beginSession()
        }
    }

    private func teardownSession() {
        if audioEngine.isRunning { audioEngine.stop() }
        audioEngine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
        recognizer = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func process(transcript: String) {
        let count = Self.countCompleteDhikr(hypothesis: transcript, dhikr: targetDhikr)
        let delta = max(0, count - highestMatchCount)
        if delta > 0 {
            sessionCount += delta
            status = "ذکر شنیده شد؛ شمارش ادامه دارد"
            onNewMatches?(delta)
        }
        highestMatchCount = max(highestMatchCount, count)
    }

    // MARK: - Matching (port of Android VoiceDhikrMatcher, + fa/ar letter folding)

    static func normalizeDhikr(_ text: String) -> String {
        var scalars: [UnicodeScalar] = []
        for scalar in text.unicodeScalars {
            let v = scalar.value
            // Strip Arabic diacritics / Quranic marks and tatweel.
            if (0x0610...0x061A).contains(v) || (0x064B...0x065F).contains(v)
                || v == 0x0670 || (0x06D6...0x06ED).contains(v) || v == 0x0640 {
                continue
            }
            switch scalar {
            case "أ", "إ", "آ", "ٱ": scalars.append("ا")
            case "ى", "ی": scalars.append("ي")   // Persian ی -> Arabic ي
            case "ک": scalars.append("ك")          // Persian ک -> Arabic ك
            case "ۀ", "ة": scalars.append("ه")
            case "ؤ": scalars.append("و")
            case "ئ": scalars.append("ي")
            default: scalars.append(scalar)
            }
        }
        let folded = String(String.UnicodeScalarView(scalars))
        let words = folded.split { !$0.isLetter && !$0.isNumber }
        return words.joined(separator: " ")
    }

    static func countCompleteDhikr(hypothesis: String, dhikr: String) -> Int {
        let spoken = normalizeDhikr(hypothesis).split(separator: " ").map(String.init)
        let target = normalizeDhikr(dhikr).split(separator: " ").map(String.init)
        guard !target.isEmpty, spoken.count >= target.count else { return 0 }
        var matches = 0
        var index = 0
        while index <= spoken.count - target.count {
            if Array(spoken[index..<(index + target.count)]) == target {
                matches += 1
                index += target.count
            } else {
                index += 1
            }
        }
        return matches
    }
}

// MARK: - View

struct VoiceDhikrView: View {
    @EnvironmentObject private var store: AppStore
    @StateObject private var controller = VoiceDhikrController()
    @State private var language: VoiceDhikrController.Language = .arabic
    @State private var target = 33

    var body: some View {
        VStack(spacing: 20) {
            Text(store.tasbihDhikr)
                .font(.title2.bold())
                .multilineTextAlignment(.center)

            ZStack {
                Circle().stroke(Nour.sage, lineWidth: 12)
                Circle()
                    .trim(from: 0, to: ringProgress)
                    .stroke(Nour.accent, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.25), value: store.tasbihCount)
                VStack(spacing: 2) {
                    Text(store.tasbihCount.fa).font(.largeTitle.bold()).monospacedDigit()
                    Text("هدف \(target.fa)").font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(width: 190, height: 190)

            Picker("زبان تشخیص", selection: $language) {
                ForEach(VoiceDhikrController.Language.allCases) { lang in
                    Text(lang.title).tag(lang)
                }
            }
            .pickerStyle(.segmented)
            .disabled(controller.isListening)

            Picker("هدف", selection: $target) {
                ForEach([33, 100, 500, 1000], id: \.self) { Text($0.fa).tag($0) }
            }
            .pickerStyle(.segmented)

            Text(controller.status)
                .font(.subheadline).foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if !controller.transcript.isEmpty {
                Text(controller.transcript)
                    .font(.caption).foregroundStyle(.tertiary)
                    .lineLimit(2).multilineTextAlignment(.center)
            }

            Button {
                if controller.isListening {
                    controller.stop()
                } else {
                    controller.targetDhikr = store.tasbihDhikr
                    controller.start(language: language)
                }
            } label: {
                Label(controller.isListening ? "توقف" : "شروع شمارش صوتی",
                      systemImage: controller.isListening ? "stop.circle.fill" : "mic.circle.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(controller.isListening ? .red : Nour.accent)

            if store.tasbihCount > 0 {
                Button("بازنشانی شمارنده", role: .destructive) { store.tasbihCount = 0 }
                    .font(.subheadline)
            }
            Spacer()
        }
        .padding(20)
        .navigationTitle("تسبیح صوتی")
        .onAppear {
            controller.targetDhikr = store.tasbihDhikr
            controller.onNewMatches = { [weak store] delta in
                guard let store else { return }
                store.tasbihCount += delta
                store.haptic()
                WidgetBridge.syncTasbih(dhikr: store.tasbihDhikr, count: store.tasbihCount)
            }
        }
        .onChange(of: store.tasbihDhikr) { _, newValue in
            controller.targetDhikr = newValue
        }
        .onDisappear { controller.stop() }
    }

    private var ringProgress: Double {
        guard target > 0 else { return 0 }
        if store.tasbihCount > 0 && store.tasbihCount % target == 0 { return 1 }
        return Double(store.tasbihCount % target) / Double(target)
    }
}
