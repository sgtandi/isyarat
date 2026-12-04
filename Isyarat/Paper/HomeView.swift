import SwiftUI

/// 01 Welcome: three lesson sheets stacked, the promise, Mulai.
struct WelcomeView: View {
    let onStart: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                ForEach(Array(["Halo", "Terima kasih", "Sampai jumpa"].enumerated()), id: \.offset) { i, word in
                    PaperCard(kicker: i == 1 ? "Sehari-hari" : "Perkenalan") {
                        HStack(alignment: .top) {
                            Text(word).font(.system(size: 26, weight: .bold)).tracking(-0.5)
                            Spacer()
                            HandSketch(size: 46)
                        }
                        .frame(height: 70, alignment: .top)
                    }
                    .offset(y: CGFloat(i) * 104)
                }
            }
            .frame(width: 280, height: 380, alignment: .top)
            .mask(LinearGradient(colors: [.black, .black, .black.opacity(0)], startPoint: .top, endPoint: .bottom))
            .padding(.top, 36)

            Spacer()

            VStack(alignment: .leading, spacing: 12) {
                Text("Belajar BISINDO, satu kalimat setiap hari.")
                    .font(.system(size: 32, weight: .regular))
                    .tracking(-1)
                Text("Latihan bahasa isyarat untuk Anda yang ingin bercakap dengan keluarga, teman, atau rekan kerja Tuli.")
                    .font(.system(size: 15))
                    .foregroundStyle(Paper.secondary)
            }
            .foregroundStyle(Paper.ink)
            .frame(maxWidth: .infinity, alignment: .leading)

            InkButton(title: "Mulai", action: onStart)
                .padding(.top, 40)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
        .background(Paper.ground.ignoresSafeArea())
    }
}

/// 05 Home: unit picker, streak line, the unit's lessons as stacked paper. The current one is open.
struct HomeView: View {
    @EnvironmentObject private var progress: CourseProgress
    let onOpen: (CourseLesson) -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                unitPicker
                Text(streakLine)
                    .font(.system(size: 12))
                    .foregroundStyle(Paper.secondary)

                VStack(spacing: -12) {
                    ForEach(CourseLesson.all) { lesson in
                        LessonSheet(lesson: lesson,
                                    open: lesson == progress.current,
                                    done: progress.isDone(lesson)) { onOpen(lesson) }
                            .zIndex(lesson == progress.current ? 1 : 0)
                    }
                }
                .padding(.horizontal, 26)
                .padding(.top, 8)
            }
            .padding(.top, 8)
            .padding(.bottom, 120)
        }
        .scrollIndicators(.hidden)
    }

    private var streakLine: String {
        let s = progress.streak
        return s == 0 ? "Belum ada latihan hari ini" : "\(s) hari berturut-turut · terakhir latihan hari ini"
    }

    private var unitPicker: some View {
        Menu {
            Button("Unit 1 · Perkenalan") {}
            Button("Unit 2 · Keluarga") {}
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Unit 2 · Keluarga").font(.system(size: 14)).foregroundStyle(Paper.faint)
                    Text("Unit 1 · Perkenalan").font(.system(size: 22)).foregroundStyle(Paper.ink)
                }
                Spacer()
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Paper.ink)
            }
            .padding(.horizontal, 18)
            .frame(height: 70)
            .background(.white.opacity(0.7), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .modifier(PaperShadow())
        }
        .padding(.horizontal, 20)
    }
}

private struct LessonSheet: View {
    let lesson: CourseLesson
    let open: Bool
    let done: Bool
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            PaperCard(kicker: lesson.kicker) {
                if done { DoneTag() } else {
                    Text("\(lesson.words.count) isyarat").font(.system(size: 12)).foregroundStyle(Paper.secondary)
                }
            } content: {
                VStack(alignment: .leading, spacing: 10) {
                    Text(lesson.sentence)
                        .font(.system(size: 25, weight: .bold))
                        .tracking(-0.5)
                        .lineLimit(open ? nil : 1)
                        .multilineTextAlignment(.leading)
                    if open {
                        SignWords(words: lesson.words)
                        HStack(alignment: .bottom) {
                            InkButton(title: done ? "Ulangi" : "Lanjutkan", fullWidth: false, action: onOpen)
                            Spacer()
                            HandSketch(size: 56)
                        }
                        .padding(.top, 4)
                    }
                }
                .foregroundStyle(Paper.ink)
            }
        }
        .buttonStyle(.plain)
    }
}
