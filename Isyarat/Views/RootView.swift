import SwiftUI

struct RootView: View {
    @StateObject private var tracker = HandTracker()
    @StateObject private var library: SignLibrary
    @StateObject private var model: SessionModel
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let library = SignLibrary()
        _library = StateObject(wrappedValue: library)
        _model = StateObject(wrappedValue: SessionModel(lesson: .greeting, library: library))
    }

    var body: some View {
        ZStack {
            CameraBackground(tracker: tracker)
                .ignoresSafeArea()

            HandOverlay(frame: tracker.latest)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            // Darken top and bottom so the glass panels stay readable over any background.
            LinearGradient(colors: [.black.opacity(0.55), .clear, .clear, .black.opacity(0.6)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            VStack(spacing: 0) {
                TopBar(model: model)
                Spacer()
                Group {
                    switch model.mode {
                    case .practice: PracticePanel(model: model, library: library)
                    case .record: RecordPanel(model: model, library: library)
                    }
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            .animation(.snappy, value: model.mode)

            if model.mode == .practice && model.isComplete {
                CompletionView(lesson: model.lesson) {
                    withAnimation(.snappy) { model.restart() }
                }
                .transition(.opacity.combined(with: .scale(scale: 1.05)))
            }
        }
        .animation(.snappy, value: model.isComplete)
        .onAppear { tracker.start() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { tracker.start() } else if phase == .background { tracker.stop() }
        }
        .onReceive(tracker.$latest.compactMap { $0 }) { model.ingest($0) }
    }
}

private struct TopBar: View {
    @ObservedObject var model: SessionModel

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Isyarat")
                    .font(.title3.weight(.bold))
                Text("Belajar BISINDO")
                    .font(.caption)
                    .foregroundStyle(Theme.dim)
            }
            Spacer()
            Picker("Mode", selection: $model.mode) {
                ForEach(SessionModel.Mode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .frame(width: 170)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }
}

private struct CameraBackground: View {
    @ObservedObject var tracker: HandTracker

    var body: some View {
        #if targetEnvironment(simulator)
        placeholder(icon: "hand.raised.fingers.spread", text: "Kamera tidak tersedia di Simulator.\nJalankan di iPhone untuk mendeteksi tangan.")
        #else
        if tracker.permissionDenied {
            placeholder(icon: "video.slash", text: "Izinkan akses kamera di Pengaturan agar Isyarat bisa membaca gerakan tangan Anda.")
        } else if tracker.cameraUnavailable {
            placeholder(icon: "video.slash", text: "Kamera depan tidak tersedia.")
        } else {
            CameraPreview(session: tracker.session)
        }
        #endif
    }

    private func placeholder(icon: String, text: String) -> some View {
        ZStack {
            LinearGradient(colors: [Color(white: 0.16), Color(white: 0.06)], startPoint: .top, endPoint: .bottom)
            VStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 64, weight: .light))
                    .foregroundStyle(.white.opacity(0.35))
                Text(text)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Theme.dim)
                    .padding(.horizontal, 48)
            }
            .offset(y: -120)
        }
    }
}
