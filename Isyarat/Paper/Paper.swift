import SwiftUI

/// The "paper" design (design/v2-*): light paper ground, ink type, paper cards, one green accent for "done".
enum Paper {
    static let ground = Color(red: 0.953, green: 0.953, blue: 0.945)   // #F3F3F1
    static let ink = Color(red: 0.067, green: 0.067, blue: 0.067)      // #111111
    static let card = Color.white
    static let done = Color(red: 0.20, green: 0.85, blue: 0.62)        // joints, done marks
    static let deepGreen = Color(red: 0.078, green: 0.627, blue: 0.435)
    static let secondary = ink.opacity(0.5)
    static let faint = ink.opacity(0.3)
    static let miss = Color(red: 0.75, green: 0.16, blue: 0.13)
    static let missTint = Color(red: 0.98, green: 0.88, blue: 0.86)
}

// MARK: - Paper card

/// A sheet of paper: kicker line, double rule, then content.
struct PaperCard<Content: View, Trailing: View>: View {
    let kicker: String
    @ViewBuilder var trailing: Trailing
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(kicker)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Paper.ink.opacity(0.55))
                Spacer()
                trailing
            }
            .frame(height: 24)
            DoubleRule().padding(.top, 6)
            content.padding(.top, 14)
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Paper.card, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .modifier(PaperShadow())
    }
}

extension PaperCard where Trailing == EmptyView {
    init(kicker: String, @ViewBuilder content: () -> Content) {
        self.kicker = kicker
        self.trailing = EmptyView()
        self.content = content()
    }
}

struct PaperShadow: ViewModifier {
    func body(content: Content) -> some View {
        content.shadow(color: .black.opacity(0.08), radius: 9, y: 6)
            .shadow(color: .black.opacity(0.05), radius: 1, y: 1)
    }
}

struct DoubleRule: View {
    var body: some View {
        VStack(spacing: 2) {
            Rectangle().frame(height: 1.2)
            Rectangle().frame(height: 0.6)
        }
        .foregroundStyle(Paper.ink.opacity(0.85))
    }
}

struct DoneTag: View {
    var body: some View {
        Label("Selesai", systemImage: "checkmark")
            .font(.system(size: 12, weight: .semibold))
            .labelStyle(TightLabel())
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Paper.done, in: Capsule())
            .foregroundStyle(Paper.ink)
    }
}

private struct TightLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) { configuration.icon.fontWeight(.bold); configuration.title }
    }
}

/// "Halo · Saya · Kamu"
struct SignWords: View {
    let words: [String]
    var body: some View {
        Text(words.joined(separator: "  ·  "))
            .font(.system(size: 13))
            .foregroundStyle(Paper.secondary)
    }
}

// MARK: - Buttons

/// Liquid Glass on iOS 26, an ink capsule before that. Matches the kit buttons in the Figma screens.
struct InkButton: View {
    let title: String
    var prominent = true
    var fullWidth = true
    var compact = false
    let action: () -> Void

    var body: some View {
        let label = Text(title)
            .font(.system(size: compact ? 15 : 17, weight: .medium))
            .lineLimit(1)
            .fixedSize(horizontal: !fullWidth, vertical: false)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .padding(.horizontal, fullWidth ? 0 : 10)
            .padding(.vertical, fullWidth ? 6 : 2)
        if #available(iOS 26.0, *) {
            if prominent {
                Button(action: action) { label.foregroundStyle(.white) }
                    .buttonStyle(.glassProminent)
                    .tint(Paper.ink)
                    .controlSize(compact ? .regular : .large)
            } else {
                Button(action: action) { label.foregroundStyle(Paper.ink) }
                    .buttonStyle(.glass)
                    .controlSize(compact ? .regular : .large)
            }
        } else {
            Button(action: action) {
                label
                    .padding(.vertical, 6)
                    .padding(.horizontal, 12)
                    .foregroundStyle(prominent ? .white : Paper.ink)
                    .background(prominent ? AnyShapeStyle(Paper.ink) : AnyShapeStyle(.white), in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }
}

struct RoundIconButton: View {
    let systemName: String
    let action: () -> Void
    var body: some View {
        if #available(iOS 26.0, *) {
            Button(action: action) {
                Image(systemName: systemName).font(.system(size: 20, weight: .medium)).frame(width: 30, height: 30)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .tint(Paper.ink)
            .foregroundStyle(Paper.ink)
            .controlSize(.large)
        } else {
            Button(action: action) {
                Image(systemName: systemName).font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Paper.ink)
                    .frame(width: 48, height: 48)
                    .background(.white, in: Circle())
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Hand drawing

/// The open-hand skeleton used as the app's illustration: ink bones, green joints.
struct HandSketch: View {
    var size: CGFloat = 80
    var joints: Color = Paper.done
    var bones: Color = Paper.ink.opacity(0.85)

    // Points in a 100×120 box: wrist, then 5 fingers × 4 joints.
    private static let wrist = CGPoint(x: 50, y: 112)
    private static let fingers: [[CGPoint]] = [
        [CGPoint(x: 26, y: 88), CGPoint(x: 15, y: 72), CGPoint(x: 8, y: 58), CGPoint(x: 3, y: 46)],
        [CGPoint(x: 36, y: 68), CGPoint(x: 33, y: 44), CGPoint(x: 31, y: 28), CGPoint(x: 30, y: 14)],
        [CGPoint(x: 50, y: 66), CGPoint(x: 50, y: 40), CGPoint(x: 50, y: 22), CGPoint(x: 50, y: 6)],
        [CGPoint(x: 63, y: 68), CGPoint(x: 66, y: 45), CGPoint(x: 68, y: 30), CGPoint(x: 69, y: 17)],
        [CGPoint(x: 74, y: 74), CGPoint(x: 82, y: 58), CGPoint(x: 87, y: 46), CGPoint(x: 91, y: 36)],
    ]

    var body: some View {
        Canvas { ctx, sz in
            let s = sz.width / 100
            func p(_ q: CGPoint) -> CGPoint { CGPoint(x: q.x * s, y: q.y * s) }
            var path = Path()
            for f in Self.fingers {
                path.move(to: p(Self.wrist))
                for q in f { path.addLine(to: p(q)) }
            }
            var knuckles = Path()
            knuckles.addLines(Self.fingers.map { p($0[0]) })
            ctx.stroke(path, with: .color(bones), style: StrokeStyle(lineWidth: 1.6 * s, lineCap: .round, lineJoin: .round))
            ctx.stroke(knuckles, with: .color(bones), style: StrokeStyle(lineWidth: 1.6 * s, lineCap: .round))
            let r = 2.8 * s
            for q in [Self.wrist] + Self.fingers.flatMap({ $0 }) {
                let c = p(q)
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(joints))
            }
        }
        .frame(width: size, height: size * 1.2)
        .accessibilityHidden(true)
    }
}

// MARK: - Screen header

struct ScreenTitle: View {
    let title: String
    let subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 34, weight: .regular))
                .tracking(-1)
            Text(subtitle)
                .font(.system(size: 15))
                .foregroundStyle(Paper.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(Paper.ink)
    }
}
