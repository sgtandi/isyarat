import SwiftUI

struct CompletionView: View {
    let lesson: Lesson
    let onRestart: () -> Void
    @State private var appeared = false

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.black.opacity(0.55))
                .background(.ultraThinMaterial)
                .ignoresSafeArea()

            VStack(spacing: 22) {
                ZStack {
                    Circle()
                        .fill(Theme.accent)
                        .frame(width: 132, height: 132)
                        .shadow(color: Theme.accent.opacity(0.5), radius: 30)
                    Image(systemName: "checkmark")
                        .font(.system(size: 60, weight: .bold))
                        .foregroundStyle(.black)
                        .symbolEffect(.bounce, value: appeared)
                }
                .scaleEffect(appeared ? 1 : 0.4)
                .opacity(appeared ? 1 : 0)

                VStack(spacing: 10) {
                    Text("Kalimat selesai!")
                        .font(.title.weight(.bold))
                    Text("Anda baru saja mengisyaratkan:")
                        .font(.subheadline)
                        .foregroundStyle(Theme.dim)
                    Text("“\(lesson.sentence)”")
                        .font(.title3.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Theme.accent)
                }
                .padding(.horizontal, 32)

                Button(action: onRestart) {
                    Label("Ulangi", systemImage: "arrow.counterclockwise")
                        .font(.headline)
                        .frame(maxWidth: 220)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
                .foregroundStyle(.black)
                .padding(.top, 8)
            }
        }
        .sensoryFeedback(.success, trigger: appeared)
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) { appeared = true }
        }
    }
}
