import Foundation
import QuartzCore

/// Drives both screens: practising the sentence, and recording examples to teach the app.
final class SessionModel: ObservableObject {
    enum Mode: String, CaseIterable, Identifiable {
        case practice = "Latihan"
        case record = "Rekam"
        var id: String { rawValue }
    }

    enum RecordState: Equatable {
        case idle
        case countdown(Int)
        case recording(progress: Double)
        case saved
        case failed(String)
    }

    /// How much recent movement is compared at once. Long enough for a moving sign, short enough to feel live.
    static let window: TimeInterval = 1.5
    /// Consecutive matching checks (about 0.1 s apart) needed before a sign is ticked off.
    static let holdNeeded = 4
    /// Minimum lead of the target sign over the runner-up.
    static let minimumConfidence: Float = 0.08

    let lesson: Lesson
    let library: SignLibrary

    @Published var mode: Mode = .practice {
        didSet { resetLiveState() }
    }
    @Published private(set) var stepIndex = 0
    @Published private(set) var holdProgress: Double = 0
    @Published private(set) var handsVisible = false
    /// The sign the classifier currently sees, for the "Terbaca:" hint.
    @Published private(set) var recognizedWord: String?

    @Published var recordSignID: String
    @Published private(set) var recordState: RecordState = .idle

    private var buffer: [(time: TimeInterval, vector: [Float])] = []
    private var frameCount = 0
    private var streak = 0
    private var recordStart: TimeInterval?

    init(lesson: Lesson, library: SignLibrary) {
        self.lesson = lesson
        self.library = library
        self.recordSignID = lesson.signs[0].id
    }

    var isComplete: Bool { stepIndex >= lesson.signs.count }
    var currentSign: Sign? { isComplete ? nil : lesson.signs[stepIndex] }
    var recordableSigns: [Sign] { lesson.signs + [.neutral] }

    var canPractice: Bool {
        #if targetEnvironment(simulator)
        return true // no camera in the Simulator; the practice UI is driven by the debug button instead
        #else
        return library.isReady(for: lesson)
        #endif
    }

    // MARK: - Frames

    func ingest(_ frame: TrackedFrame) {
        handsVisible = !frame.hands.isEmpty
        buffer.append((frame.time, SignFeatures.vector(for: frame)))
        let keepAfter = frame.time - Self.window
        if let firstKept = buffer.firstIndex(where: { $0.time >= keepAfter }), firstKept > 0 {
            buffer.removeFirst(firstKept)
        }
        frameCount += 1

        switch mode {
        case .practice:
            if frameCount % 3 == 0 { evaluate() }
        case .record:
            captureIfRecording(at: frame.time)
        }
    }

    // MARK: - Practice

    private func evaluate() {
        guard let target = currentSign, library.isReady(for: lesson) else { return }
        guard handsVisible, let first = buffer.first, let last = buffer.last, last.time - first.time > 0.6 else {
            recognizedWord = nil
            decay()
            return
        }

        let prediction = library.classifier.predict(SignFeatures.resample(buffer.map(\.vector)))
        recognizedWord = prediction.signID.flatMap { id in lesson.signs.first { $0.id == id }?.word }

        if prediction.signID == target.id && prediction.confidence >= Self.minimumConfidence {
            streak += 1
            holdProgress = min(1, Double(streak) / Double(Self.holdNeeded))
            if streak >= Self.holdNeeded { advance() }
        } else {
            decay()
        }
    }

    private func decay() {
        streak = max(0, streak - 1)
        holdProgress = Double(streak) / Double(Self.holdNeeded)
    }

    func advance() {
        guard !isComplete else { return }
        stepIndex += 1
        streak = 0
        holdProgress = 0
        recognizedWord = nil
        buffer.removeAll() // the next sign starts from fresh movement, not the tail of this one
    }

    func restart() {
        stepIndex = 0
        resetLiveState()
    }

    // MARK: - Record

    func startRecording() {
        guard recordState == .idle || recordState == .saved || isFailed else { return }
        Task { @MainActor in
            for n in stride(from: 3, through: 1, by: -1) {
                recordState = .countdown(n)
                try? await Task.sleep(for: .seconds(1))
            }
            recordStart = CACurrentMediaTime()
            recordState = .recording(progress: 0)

            // Watchdog: if no camera frames arrive (e.g. Simulator), don't hang on "recording".
            try? await Task.sleep(for: .seconds(Self.window + 1))
            if case .recording = recordState {
                recordStart = nil
                recordState = .failed("Kamera tidak mengirim gambar.")
            }
        }
    }

    private var isFailed: Bool {
        if case .failed = recordState { return true }
        return false
    }

    private func captureIfRecording(at time: TimeInterval) {
        guard let start = recordStart else { return }
        let progress = (time - start) / Self.window
        if progress < 1 {
            recordState = .recording(progress: progress)
            return
        }
        recordStart = nil
        let frames = buffer.filter { $0.time >= start }.map(\.vector)
        guard frames.count >= 8 else {
            recordState = .failed("Terlalu sedikit gambar. Coba lagi.")
            return
        }
        library.add(SignSample(signID: recordSignID, frames: SignFeatures.resample(frames)))
        recordState = .saved
    }

    func deleteSamples(for signID: String) {
        library.removeAll(for: signID)
        objectWillChange.send()
    }

    private func resetLiveState() {
        streak = 0
        holdProgress = 0
        recognizedWord = nil
        buffer.removeAll()
        recordStart = nil
        recordState = .idle
    }
}
