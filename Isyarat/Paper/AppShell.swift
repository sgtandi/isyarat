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

    @Namespace private var lozenge

    var body: some View {
        HStack(alignment: .center) {
            HStack(spacing: 0) {
                ForEach(AppTab.allCases, id: \.self) { t in
                    Button {
                        withAnimation(.snappy(duration: 0.3)) { tab = t }
                    } label: {
                        Image(systemName: t.icon)
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(tab == t ? Paper.ink : Color(red: 0.557, green: 0.557, blue: 0.576))
                            .frame(width: 62, height: 48)
                            .background {
                                if tab == t {
                                    Capsule().fill(Paper.ink.opacity(0.07))
                                        .matchedGeometryEffect(id: "current", in: lozenge)
                                }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(t.name)
                    .accessibilityAddTraits(tab == t ? .isSelected : [])
                }
            }
            .padding(4)
            .modifier(GlassCapsule())
            Spacer()
            RoundIconButton(systemName: "gearshape", action: onSettings)
                .accessibilityLabel("Pengaturan")
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 4)
        .sensoryFeedback(.selection, trigger: tab)
    }
}

/// Clear Liquid Glass on iOS 26, like the Settings button; a white capsule before that.
private struct GlassCapsule: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular.interactive(), in: Capsule())
        } else {
            content.background(.white, in: Capsule()).modifier(PaperShadow())
        }
    }
}
