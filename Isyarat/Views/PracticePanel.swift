import SwiftUI

struct PracticePanel: View {
    @ObservedObject var model: SessionModel
    @ObservedObject var library: SignLibrary

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text(model.lesson.title.uppercased())
                    .font(.caption.weight(.semibold))
                    .tracking(1.4)
                    .foregroundStyle(Theme.dim)
                Spacer()
                Text("\(min(model.stepIndex, model.lesson.signs.count)) dari \(model.lesson.signs.count)")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Theme.dim)
                    .contentTransition(.numericText())
            }

            Text(sentence)
                .font(.title2.weight(.semibold))
                .animation(.snappy, value: model.stepIndex)

            if model.canPractice {
                prompt
            } else {
                NeedsTrainingCard(missing: missingSigns) { model.mode = .record }
            }

            StepRow(signs: model.lesson.signs, stepIndex: model.stepIndex)
        }
        .padding(22)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: Theme.panelCorner, style: .continuous))
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .sensoryFeedback(.success, trigger: model.stepIndex) { old, new in new > old }
    }

    @ViewBuilder
    private var prompt: some View {
        if let sign = model.currentSign {
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Isyaratkan")
                        .font(.subheadline)
                        .foregroundStyle(Theme.dim)
                    Text(sign.word)
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .contentTransition(.opacity)
                    Text(status)
                        .font(.footnote)
                        .foregroundStyle(Theme.dim)
                }
                Spacer()
                HoldRing(progress: model.holdProgress)
            }
            #if targetEnvironment(simulator)
            Button("Simulasikan isyarat benar") { withAnimation(.snappy) { model.advance() } }
                .buttonStyle(.bordered)
                .font(.footnote)
            #endif
        }
    }

    private var status: String {
        if !model.handsVisible { return "Tunjukkan tangan Anda ke kamera" }
        if model.holdProgress > 0 { return "Bagus, tahan sebentar…" }
        if let seen = model.recognizedWord { return "Terbaca: \(seen)" }
        return "Tangan terdeteksi"
    }

    private var sentence: AttributedString {
        var out = AttributedString()
        for (i, token) in model.lesson.tokens.enumerated() {
            if i > 0 { out += AttributedString(" ") } // kept outside the word so the underline doesn't cover it
            var piece = AttributedString(token)
            if i < model.stepIndex {
                piece.foregroundColor = Theme.accent
            } else if i == model.stepIndex {
                piece.foregroundColor = .white
                piece.underlineStyle = .single
            } else {
                piece.foregroundColor = .white.opacity(0.35)
            }
            out += piece
        }
        return out
    }

    private var missingSigns: [Sign] {
        model.lesson.signs.filter { library.count(for: $0.id) < SignLibrary.minimumSamples }
    }
}

/// Five circles: ticked when done, ringed when current, faint when still to come.
struct StepRow: View {
    let signs: [Sign]
    let stepIndex: Int

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(signs.enumerated()), id: \.element.id) { i, sign in
                VStack(spacing: 6) {
                    ZStack {
                        Circle()
                            .fill(i < stepIndex ? Theme.accent : .white.opacity(i == stepIndex ? 0.12 : 0.06))
                        Circle()
                            .strokeBorder(i == stepIndex ? Theme.accent : .white.opacity(0.15), lineWidth: i == stepIndex ? 2.5 : 1)
                        if i < stepIndex {
                            Image(systemName: "checkmark")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(.black)
                                .transition(.scale.combined(with: .opacity))
                        } else {
                            Text("\(i + 1)")
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                .foregroundStyle(i == stepIndex ? .white : Theme.dim)
                        }
                    }
                    .frame(width: 44, height: 44)
                    .scaleEffect(i == stepIndex ? 1.08 : 1)

                    Text(sign.word)
                        .font(.caption2.weight(i == stepIndex ? .semibold : .regular))
                        .foregroundStyle(i <= stepIndex ? .white : Theme.dim)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(sign.word), \(i < stepIndex ? "selesai" : i == stepIndex ? "sekarang" : "belum")")
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: stepIndex)
    }
}

/// Fills up while the correct sign is held.
struct HoldRing: View {
    let progress: Double

    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.12), lineWidth: 7)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Theme.accent, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 22))
                .foregroundStyle(progress > 0 ? Theme.accent : .white.opacity(0.5))
        }
        .frame(width: 68, height: 68)
        .animation(.easeOut(duration: 0.15), value: progress)
        .accessibilityHidden(true)
    }
}

private struct NeedsTrainingCard: View {
    let missing: [Sign]
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Ajari aplikasi dulu", systemImage: "sparkles")
                .font(.headline)
            Text("Rekam setiap isyarat minimal \(SignLibrary.minimumSamples)× agar aplikasi bisa mengenalinya. Belum cukup: \(missing.map(\.word).joined(separator: ", ")).")
                .font(.footnote)
                .foregroundStyle(Theme.dim)
            Button(action: action) {
                Text("Mulai merekam")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accent)
            .foregroundStyle(.black)
        }
        .padding(14)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}
