import SwiftUI

/// 06 Lesson detail: the lesson's signs as paper cards in a carousel, then start.
struct LessonDetailView: View {
    let lesson: CourseLesson
    let onStart: () -> Void
    @EnvironmentObject private var library: SignLibrary
    @EnvironmentObject private var progress: CourseProgress
    @Environment(\.dismiss) private var dismiss
    @State private var page: Int? = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RoundIconButton(systemName: "chevron.left") { dismiss() }
                .accessibilityLabel("Kembali")
                .padding(.top, 4)

            HStack {
                Text(lesson.sentence).font(.system(size: 17, weight: .semibold))
                Spacer()
                Text("\(lesson.unit)  # \(lesson.number)").font(.system(size: 15)).foregroundStyle(Paper.secondary)
                Image(systemName: progress.isDone(lesson) ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(progress.isDone(lesson) ? Paper.deepGreen : Paper.faint)
            }
            .foregroundStyle(Paper.ink)
            .padding(.top, 18)

            carousel
                .padding(.horizontal, -20)
                .padding(.top, 40)

            VStack(spacing: 4) {
                Text("“\(word)” — isyarat \(index + 1) dari \(lesson.words.count)")
                    .font(.system(size: 17, weight: .semibold))
                Text(taught(index) ? "sudah diajarkan · ketuk untuk melihat videonya" : "belum diajarkan · ketuk untuk melihat videonya")
                    .font(.system(size: 14))
                    .foregroundStyle(Paper.secondary)
            }
            .foregroundStyle(Paper.ink)
            .frame(maxWidth: .infinity)
            .padding(.top, 24)

            InkButton(title: "Lihat contoh", prominent: false, fullWidth: false) {}
                .frame(maxWidth: .infinity)
                .padding(.top, 14)

            Spacer()

            InkButton(title: primaryTitle, action: onStart)
                .disabled(lesson.lesson == nil)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
        .background(Paper.ground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    private var index: Int { min(page ?? 0, lesson.words.count - 1) }
    private var word: String { lesson.words[index] }

    private func taught(_ i: Int) -> Bool {
        guard let sign = lesson.lesson?.signs[i] else { return false }
        return library.count(for: sign.id) >= SignLibrary.minimumSamples
    }

    private var primaryTitle: String {
        #if targetEnvironment(simulator)
        return "Mulai latihan"
        #else
        let missing = lesson.words.indices.filter { !taught($0) }.count
        return missing == 0 ? "Mulai latihan" : "Ajarkan \(missing) isyarat"
        #endif
    }

    private var carousel: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 16) {
                ForEach(Array(lesson.words.enumerated()), id: \.offset) { i, w in
                    SignPocket(word: w, kicker: "Isyarat \(i + 1) dari \(lesson.words.count)")
                        .containerRelativeFrame(.horizontal) { len, _ in len * 0.68 }
                        .scrollTransition { v, phase in
                            v.scaleEffect(phase.isIdentity ? 1 : 0.9).opacity(phase.isIdentity ? 1 : 0.6)
                        }
                        .id(i)
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, 64, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $page)
        .scrollIndicators(.hidden)
        .frame(height: 360)
    }
}

/// A sign card tucked into a frosted sleeve (reference 3).
private struct SignPocket: View {
    let word: String
    let kicker: String

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 6) {
                Text(kicker).font(.system(size: 12, weight: .semibold)).foregroundStyle(Paper.secondary)
                Text(word).font(.system(size: 40, weight: .bold)).tracking(-0.8).foregroundStyle(Paper.ink)
                    .lineLimit(1).minimumScaleFactor(0.6)
                HandSketch(size: 120).frame(maxWidth: .infinity).padding(.top, 8)
                Spacer(minLength: 0)
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(alignment: .top) {
                VStack(spacing: 0) { Paper.ink.frame(height: 6); Color.white }
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 60)

            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(.white.opacity(0.8), lineWidth: 1))
                .frame(height: 220)
                .modifier(PaperShadow())
        }
    }
}
