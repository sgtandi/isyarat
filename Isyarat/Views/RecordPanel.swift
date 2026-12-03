import SwiftUI

struct RecordPanel: View {
    @ObservedObject var model: SessionModel
    @ObservedObject var library: SignLibrary
    @State private var confirmDelete = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Rekam contoh isyarat")
                    .font(.headline)
                Text("Pilih kata, tekan rekam, lalu peragakan isyaratnya setelah hitungan mundur (1,5 detik). Rekam \(SignLibrary.recommendedSamples)× per kata, sedikit bervariasi. Rekam juga \"Netral\": tangan diam atau bergerak biasa.")
                    .font(.footnote)
                    .foregroundStyle(Theme.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(model.recordableSigns) { sign in
                        SignChip(sign: sign,
                                 count: library.count(for: sign.id),
                                 selected: sign.id == model.recordSignID) {
                            model.recordSignID = sign.id
                        }
                    }
                }
                .padding(.vertical, 2)
                .padding(.horizontal, 22)
            }
            .padding(.horizontal, -22) // let the chips scroll to the panel's edge instead of its padding
            .disabled(isBusy)

            HStack {
                Button(role: .destructive) { confirmDelete = true } label: {
                    Label("Hapus", systemImage: "trash")
                        .font(.subheadline)
                }
                .disabled(library.count(for: model.recordSignID) == 0 || isBusy)
                .confirmationDialog("Hapus semua contoh \"\(selectedWord)\"?", isPresented: $confirmDelete, titleVisibility: .visible) {
                    Button("Hapus \(library.count(for: model.recordSignID)) contoh", role: .destructive) {
                        model.deleteSamples(for: model.recordSignID)
                    }
                }

                Spacer()
                Text(stateText)
                    .font(.footnote)
                    .foregroundStyle(Theme.dim)
                    .multilineTextAlignment(.trailing)
                RecordButton(state: model.recordState) { model.startRecording() }
            }
        }
        .padding(22)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: Theme.panelCorner, style: .continuous))
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .sensoryFeedback(.success, trigger: model.recordState) { _, new in new == .saved }
    }

    private var selectedWord: String {
        model.recordableSigns.first { $0.id == model.recordSignID }?.word ?? ""
    }

    private var isBusy: Bool {
        switch model.recordState {
        case .countdown, .recording: return true
        default: return false
        }
    }

    private var stateText: String {
        switch model.recordState {
        case .idle: return "Siap merekam \"\(selectedWord)\""
        case .countdown: return "Bersiap…"
        case .recording: return "Peragakan sekarang"
        case .saved: return "Tersimpan ✓"
        case .failed(let reason): return reason
        }
    }
}

private struct SignChip: View {
    let sign: Sign
    let count: Int
    let selected: Bool
    let action: () -> Void

    private var enough: Bool { count >= SignLibrary.minimumSamples }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(sign.word)
                    .font(.subheadline.weight(.semibold))
                Text("\(count)")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(enough ? Theme.accent : .white.opacity(0.15), in: Capsule())
                    .foregroundStyle(enough ? .black : .white)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(selected ? .white.opacity(0.2) : .white.opacity(0.06), in: Capsule())
            .overlay(Capsule().strokeBorder(selected ? .white.opacity(0.6) : .clear, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(sign.word), \(count) contoh")
    }
}

private struct RecordButton: View {
    let state: SessionModel.RecordState
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().strokeBorder(.white.opacity(0.8), lineWidth: 3)
                switch state {
                case .countdown(let n):
                    Text("\(n)")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .contentTransition(.numericText(countsDown: true))
                case .recording(let progress):
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(.red, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .padding(2)
                    RoundedRectangle(cornerRadius: 5).fill(.red).frame(width: 22, height: 22)
                default:
                    Circle().fill(.red).padding(7)
                }
            }
            .frame(width: 64, height: 64)
            .animation(.snappy, value: state)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Rekam")
    }
}
