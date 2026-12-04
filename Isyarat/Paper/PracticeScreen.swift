import SwiftUI

/// 08 Practice and 10 Lesson complete: the camera on a sheet of paper, the sentence panel below it.
struct PracticeScreen: View {
    let lesson: CourseLesson
    /// Called with the next lesson to open, or nil to go back.
    let onClose: (CourseLesson?) -> Void

    @StateObject private var tracker = HandTracker()
    @StateObject private var model: SessionModel
    @ObservedObject private var library: SignLibrary
    @EnvironmentObject private var progress: CourseProgress
    @Environment(\.scenePhase) private var scenePhase

    init(lesson: CourseLesson, library: SignLibrary, onClose: @escaping (CourseLesson?) -> Void) {
        self.lesson = lesson
        self.onClose = onClose
        self.library = library
        _model = StateObject(wrappedValue: SessionModel(lesson: lesson.lesson ?? .greeting, library: library))
    }

    var body: some View {
        ZStack {
            Paper.ground.ignoresSafeArea()

            VStack(spacing: 0) {
                header
                ZStack(alignment: .bottom) {
                    camera
                    Group {
                        if model.mode == .practice && model.canPractice {
                            practicePanel
                        } else if model.mode == .practice {
                            teachPrompt
                        } else {
                            RecordPanel(model: model, library: library)
                                .environment(\.colorScheme, .dark)
                                .foregroundStyle(.white)
                        }
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                .animation(.snappy, value: model.mode)
            }
            .blur(radius: model.isComplete ? 14 : 0)
            .allowsHitTesting(!model.isComplete)

            if model.isComplete {
                completion.transition(.opacity.combined(with: .scale(scale: 1.04)))
            }
        }
        .animation(.snappy, value: model.isComplete)
        .onAppear { tracker.start() }
        .onDisappear { tracker.stop() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { tracker.start() } else if phase == .background { tracker.stop() }
        }
        .onChange(of: model.isComplete) { _, done in if done { progress.complete(lesson) } }
        .onReceive(tracker.$latest.compactMap { $0 }) { model.ingest($0) }
        .sensoryFeedback(.success, trigger: model.stepIndex) { old, new in new > old }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 12) {
            RoundIconButton(systemName: "xmark") { onClose(nil) }
                .accessibilityLabel("Tutup")
            VStack(alignment: .leading, spacing: 1) {
                Text(model.mode == .record ? "Ajari aplikasi" : lesson.unit).font(.system(size: 17, weight: .semibold))
                Text("Pelajaran \(lesson.number) dari 3").font(.system(size: 13)).foregroundStyle(Paper.secondary)
            }
            .foregroundStyle(Paper.ink)
            Spacer()
            if model.mode == .record {
                InkButton(title: "Selesai", prominent: false, fullWidth: false) { model.mode = .practice }
            } else {
                Button("Ajari") { model.mode = .record }
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Paper.secondary)
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 10)
    }

    // MARK: Camera

    private var camera: some View {
        ZStack {
            #if targetEnvironment(simulator)
            simulatorPlaceholder
            #else
            if tracker.permissionDenied {
                placeholder("video.slash", "Izinkan akses kamera di Pengaturan agar Isyarat bisa membaca gerakan tangan Anda.")
            } else if tracker.cameraUnavailable {
                placeholder("video.slash", "Kamera depan tidak tersedia.")
            } else {
                CameraPreview(session: tracker.session)
            }
            #endif
            HandOverlay(frame: tracker.latest).allowsHitTesting(false)
        }
        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        .padding(6)
        .background(.white, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .modifier(PaperShadow())
        .padding(.horizontal, 20)
    }

    private var simulatorPlaceholder: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.36, green: 0.30, blue: 0.25), Color(red: 0.15, green: 0.13, blue: 0.11)],
                           startPoint: .top, endPoint: .bottom)
            HandSketch(size: 150, bones: .white.opacity(0.8))
                .offset(x: -40, y: -140)
            Text("Kamera tidak tersedia di Simulator")
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.6))
                .padding(.top, 14)
                .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    private func placeholder(_ icon: String, _ text: String) -> some View {
        ZStack {
            Color(white: 0.15)
            VStack(spacing: 12) {
                Image(systemName: icon).font(.system(size: 48, weight: .light))
                Text(text).font(.footnote).multilineTextAlignment(.center).padding(.horizontal, 40)
            }
            .foregroundStyle(.white.opacity(0.6))
            .offset(y: -120)
        }
    }

    // MARK: Practice panel

    private var practicePanel: some View {
        PaperCard(kicker: "\(lesson.kicker)") {
            Text("\(min(model.stepIndex + 1, model.lesson.signs.count)) dari \(model.lesson.signs.count)")
                .font(.system(size: 12))
                .foregroundStyle(Paper.secondary)
                .contentTransition(.numericText())
        } content: {
            VStack(alignment: .leading, spacing: 16) {
                Text(sentence)
                    .font(.system(size: 22, weight: .bold))
                    .tracking(-0.4)
                    .animation(.snappy, value: model.stepIndex)

                if let sign = model.currentSign {
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Isyaratkan").font(.system(size: 15)).foregroundStyle(Paper.secondary)
                            HStack(spacing: 12) {
                                Text(sign.word)
                                    .font(.system(size: 40, weight: .bold))
                                    .tracking(-1)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.6)
                                    .contentTransition(.opacity)
                                InkButton(title: "Contoh", prominent: false, fullWidth: false, compact: true) {}
                            }
                            Text(status).font(.system(size: 13)).foregroundStyle(Paper.secondary)
                        }
                        Spacer(minLength: 8)
                        PaperHoldRing(progress: model.holdProgress)
                    }
                    #if targetEnvironment(simulator)
                    Button("Simulasikan isyarat benar") { withAnimation(.snappy) { model.advance() } }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Paper.deepGreen)
                    #endif
                }

                PaperStepRow(signs: model.lesson.signs, stepIndex: model.stepIndex)
            }
            .foregroundStyle(Paper.ink)
        }
        .padding(.horizontal, 20)
    }

    private var teachPrompt: some View {
        PaperCard(kicker: lesson.kicker) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Ajari aplikasi dulu").font(.system(size: 22, weight: .bold))
                Text("Rekam setiap isyarat minimal \(SignLibrary.minimumSamples)× agar aplikasi bisa mengenalinya. Belum cukup: \(missing.map(\.word).joined(separator: ", ")).")
                    .font(.system(size: 14))
                    .foregroundStyle(Paper.secondary)
                InkButton(title: "Mulai merekam") { model.mode = .record }.padding(.top, 6)
            }
            .foregroundStyle(Paper.ink)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 4)
    }

    private var missing: [Sign] {
        model.lesson.signs.filter { library.count(for: $0.id) < SignLibrary.minimumSamples }
    }

    private var status: String {
        #if targetEnvironment(simulator)
        return "Kamera hanya ada di iPhone"
        #else
        if !model.handsVisible { return "Tunjukkan tangan Anda ke kamera" }
        if model.holdProgress > 0 { return "Bagus, tahan sebentar…" }
        if let seen = model.recognizedWord { return "Terbaca: \(seen)" }
        return "Tangan terdeteksi"
        #endif
    }

    private var sentence: AttributedString {
        var out = AttributedString()
        for (i, token) in model.lesson.tokens.enumerated() {
            if i > 0 { out += AttributedString(" ") }
            var piece = AttributedString(token)
            if i < model.stepIndex {
                piece.foregroundColor = Paper.ink
                piece.backgroundColor = Paper.done.opacity(0.35)
            } else if i == model.stepIndex {
                piece.foregroundColor = Paper.ink
                piece.underlineStyle = .single
            } else {
                piece.foregroundColor = Paper.ink.opacity(0.3)
            }
            out += piece
        }
        return out
    }

    // MARK: Completion (10)

    private var completion: some View {
        VStack(spacing: 18) {
            Spacer()
            PaperCard(kicker: lesson.kicker) { DoneTag() } content: {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Anda baru saja mengisyaratkan").font(.system(size: 13)).foregroundStyle(Paper.secondary)
                    Text(lesson.sentence).font(.system(size: 38, weight: .bold)).tracking(-1)
                    SignWords(words: lesson.words)
                }
                .foregroundStyle(Paper.ink)
            }
            .padding(.horizontal, 10)

            if let next = lesson.next {
                Text("Berikutnya: \(next.sentence)").font(.system(size: 15)).foregroundStyle(Paper.secondary)
            }
            VStack(spacing: 10) {
                InkButton(title: lesson.next == nil ? "Kembali ke beranda" : "Pelajaran berikutnya") { onClose(lesson.next) }
                InkButton(title: "Ulangi", prominent: false, fullWidth: false) {
                    withAnimation(.snappy) { model.restart() }
                }
            }
            Spacer()
        }
        .padding(.horizontal, 20)
        .background(Paper.ground.opacity(0.55).ignoresSafeArea())
        .sensoryFeedback(.success, trigger: model.isComplete)
    }
}

private struct PaperHoldRing: View {
    let progress: Double
    var body: some View {
        ZStack {
            Circle().stroke(Paper.ink.opacity(0.08), lineWidth: 7)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Paper.deepGreen, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: "hand.raised.fill").font(.system(size: 22)).foregroundStyle(Paper.ink)
        }
        .frame(width: 64, height: 64)
        .animation(.easeOut(duration: 0.15), value: progress)
        .accessibilityHidden(true)
    }
}

private struct PaperStepRow: View {
    let signs: [Sign]
    let stepIndex: Int

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(signs.enumerated()), id: \.element.id) { i, sign in
                VStack(spacing: 6) {
                    ZStack {
                        Circle().fill(i < stepIndex ? Paper.done : (i == stepIndex ? .white : Paper.ink.opacity(0.05)))
                        Circle().strokeBorder(i == stepIndex ? Paper.ink : Paper.ink.opacity(0.1), lineWidth: i == stepIndex ? 2 : 1)
                        if i < stepIndex {
                            Image(systemName: "checkmark").font(.system(size: 17, weight: .bold))
                        } else {
                            Text("\(i + 1)").font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(i == stepIndex ? Paper.ink : Paper.faint)
                        }
                    }
                    .frame(width: 42, height: 42)
                    Text(sign.word)
                        .font(.system(size: 11, weight: i == stepIndex ? .semibold : .regular))
                        .foregroundStyle(i <= stepIndex ? Paper.ink : Paper.faint)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(sign.word), \(i < stepIndex ? "selesai" : i == stepIndex ? "sekarang" : "belum")")
            }
        }
        .foregroundStyle(Paper.ink)
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: stepIndex)
    }
}
