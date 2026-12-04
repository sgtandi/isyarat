import SwiftUI

enum AppTab: Int, CaseIterable {
    case learn, review, progress

    var icon: String {
        switch self {
        case .learn: "hand.raised.fill"
        case .review: "arrow.counterclockwise"
        case .progress: "circle.grid.3x3.fill"
        }
    }

    var name: String {
        switch self {
        case .learn: "Belajar"
        case .review: "Ulang"
        case .progress: "Kemajuan"
        }
    }
}

/// Welcome on first launch, then the three tabs with the paper tab bar.
struct AppShell: View {
    @AppStorage("seenWelcome") private var seenWelcome = false
    @StateObject private var progress = CourseProgress()
    @StateObject private var library = SignLibrary()
    @State private var tab: AppTab = .learn
    @State private var path: [CourseLesson] = []
    @State private var practising: CourseLesson?
    @State private var showSettings = false

    var body: some View {
        Group {
            if seenWelcome {
                main
            } else {
                WelcomeView { withAnimation(.snappy) { seenWelcome = true } }
                    .transition(.opacity)
            }
        }
        .environmentObject(progress)
        .environmentObject(library)
        .tint(Paper.ink)
    }

    private var main: some View {
        NavigationStack(path: $path) {
            ZStack(alignment: .bottom) {
                Paper.ground.ignoresSafeArea()
                Group {
                    switch tab {
                    case .learn: HomeView { path.append($0) }
                    case .review: ReviewView { practising = $0 }
                    case .progress: ProgressScreen { practising = progress.current }
                    }
                }
                .transition(.opacity)

                TabBar(tab: $tab) { showSettings = true }
            }
            .animation(.snappy(duration: 0.25), value: tab)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: CourseLesson.self) { lesson in
                LessonDetailView(lesson: lesson) { practising = lesson }
            }
        }
        .fullScreenCover(item: $practising) { lesson in
            PracticeScreen(lesson: lesson, library: library) { next in
                practising = nil
                path.removeAll()
                if let next { DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { path = [next] } }
            }
            .environmentObject(progress)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView { seenWelcome = false }
                .environmentObject(progress)
                .presentationDetents([.large])
        }
    }
}

private struct TabBar: View {
    @Binding var tab: AppTab
    let onSettings: () -> Void

    var body: some View {
        HStack(alignment: .bottom) {
            HStack(spacing: 0) {
                ForEach(AppTab.allCases, id: \.self) { t in
                    Button {
                        tab = t
                    } label: {
                        VStack(spacing: 5) {
                            Image(systemName: t.icon)
                                .font(.system(size: 19, weight: .semibold))
                            Circle().frame(width: 4, height: 4).opacity(tab == t ? 1 : 0)
                        }
                        .foregroundStyle(.white.opacity(tab == t ? 1 : 0.45))
                        .frame(width: 66, height: 56)
                        .padding(.top, 8)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(t.name)
                    .accessibilityAddTraits(tab == t ? .isSelected : [])
                }
            }
            .background(Paper.ink, in: Capsule())
            Spacer()
            RoundIconButton(systemName: "gearshape", action: onSettings)
                .accessibilityLabel("Pengaturan")
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 4)
        .sensoryFeedback(.selection, trigger: tab)
    }
}
