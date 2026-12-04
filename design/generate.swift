// Builds html-figma layer trees (JSON) for the Isyarat screens, mirroring the SwiftUI views.
// Run: swift design/generate.swift   → writes design/screen-*.json
import AppKit

typealias Node = [String: Any]

// MARK: - Tokens (from Theme.swift / AccentColor / SwiftUI defaults in dark mode)

struct RGB { let r, g, b: Double }
let accent = RGB(r: 0.20, g: 0.85, b: 0.62)
let white = RGB(r: 1, g: 1, b: 1)
let black = RGB(r: 0, g: 0, b: 0)
let systemRed = RGB(r: 1.0, g: 0.271, b: 0.227)
let dimOpacity = 0.45
let accentHex = "#33D99E"

// Theme: v1 renders dark; v2 ("paper") renders the app screens light. Camera screens are always built dark.
let paper = RGB(r: 0.953, g: 0.953, b: 0.945)   // #F3F3F1
let ink = RGB(r: 0.067, g: 0.067, b: 0.067)      // #111111
var fg = RGB(r: 1, g: 1, b: 1)
var fgHex = "#FFFFFF"
var bg = RGB(r: 0, g: 0, b: 0)
var surfaceC = RGB(r: 0.11, g: 0.11, b: 0.118)
var primaryFill = RGB(r: 0.20, g: 0.85, b: 0.62)
var primaryInk = RGB(r: 0, g: 0, b: 0)
var lightMode = false
var headingWeight: Weight = .bold
func setLight() { fg = ink; fgHex = "#111111"; bg = paper; surfaceC = RGB(r: 1, g: 1, b: 1); primaryFill = ink; primaryInk = RGB(r: 1, g: 1, b: 1); lightMode = true; headingWeight = .regular }
func setDark() { fg = RGB(r: 1, g: 1, b: 1); fgHex = "#FFFFFF"; bg = RGB(r: 0, g: 0, b: 0); surfaceC = RGB(r: 0.11, g: 0.11, b: 0.118); primaryFill = RGB(r: 0.20, g: 0.85, b: 0.62); primaryInk = RGB(r: 0, g: 0, b: 0); lightMode = false; headingWeight = .bold }
func dark<T>(_ f: () -> T) -> T { let was = lightMode; setDark(); let r = f(); if was { setLight() }; return r }

let W = 402.0, H = 874.0
let panelX = 12.0, panelW = 378.0, pad = 22.0
let inner = panelW - pad * 2 // 334
let panelBottom = H - 34 - 8   // above the home-indicator safe area, minus .padding(.bottom, 8)

func solid(_ c: RGB, _ a: Double = 1) -> [[String: Any]] {
    [["type": "SOLID", "color": ["r": c.r, "g": c.g, "b": c.b], "opacity": a]]
}

// MARK: - Type

enum Weight: String { case light = "Light", regular = "Regular", medium = "Medium", semibold = "Semibold", bold = "Bold" }
let weightNumber: [Weight: Int] = [.light: 300, .regular: 400, .medium: 510, .semibold: 590, .bold: 700]

// Paper (v2) screens are set in Inter. The font files live in design/fonts (Inter 4.1, OFL) and are registered
// for this process only, so text is measured with the same face Figma renders.
var interMode = false
for f in (try? FileManager.default.contentsOfDirectory(at: URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("fonts"),
                                                     includingPropertiesForKeys: nil)) ?? [] where f.pathExtension == "ttf" {
    CTFontManagerRegisterFontsForURL(f as CFURL, .process, nil)
}

struct Style {
    let size: Double, weight: Weight, lineHeight: Double, tracking: Double, rounded: Bool
    var serif = false
    var sfPro = false
    /// System glyphs (SF Symbols, the status bar clock) keep Apple's font in every theme.
    var system = false
    var inter: Bool { interMode && !system }
    var family: String { inter ? "Inter" : serif ? "PT Serif" : sfPro ? "SF Pro" : rounded ? "SF Pro Rounded" : (size >= 20 ? "SF Pro Display" : "SF Pro Text") }
    var nsFont: NSFont {
        let ps = family.replacingOccurrences(of: " ", with: "") + "-" + (inter && weight == .semibold ? "SemiBold" : weight.rawValue)
        guard let f = NSFont(name: ps, size: size) else { fatalError("missing font \(ps)") }
        return f
    }
    func with(_ w: Weight) -> Style { Style(size: size, weight: w, lineHeight: lineHeight, tracking: tracking, rounded: rounded, serif: serif, sfPro: sfPro, system: system) }
    /// Figma's style name: Inter spells it "Semi Bold".
    var figmaStyle: String { inter && weight == .semibold ? "Semi Bold" : weight.rawValue }
    /// Inter's own size-dependent tracking (rsms.me/inter/dynmetrics); Apple's table for SF.
    var kern: Double { inter ? (size * (-0.0223 + 0.185 * exp(-0.1745 * size)) * 100).rounded() / 100 : tracking }
}
// iOS Dynamic Type at the default size, with Apple's tracking table.
let caption2 = Style(size: 11, weight: .regular, lineHeight: 13, tracking: 0.06, rounded: false)
let caption = Style(size: 12, weight: .regular, lineHeight: 16, tracking: 0, rounded: false)
let footnote = Style(size: 13, weight: .regular, lineHeight: 18, tracking: -0.08, rounded: false)
let subheadline = Style(size: 15, weight: .regular, lineHeight: 20, tracking: -0.23, rounded: false)
let headline = Style(size: 17, weight: .semibold, lineHeight: 22, tracking: -0.43, rounded: false)
let title3 = Style(size: 20, weight: .regular, lineHeight: 25, tracking: -0.45, rounded: false)
let title2 = Style(size: 22, weight: .regular, lineHeight: 28, tracking: -0.26, rounded: false)
let title1 = Style(size: 28, weight: .regular, lineHeight: 34, tracking: 0.38, rounded: false)
let signWord = Style(size: 40, weight: .bold, lineHeight: 48, tracking: 0.37, rounded: true)
let stepNumber = Style(size: 16, weight: .semibold, lineHeight: 21, tracking: 0, rounded: true)

func measure(_ s: String, _ st: Style) -> Double {
    let a = NSAttributedString(string: s, attributes: [.font: st.nsFont, .kern: st.kern])
    return ceil(a.size().width)
}

func wrapLines(_ s: String, _ st: Style, width: Double) -> [String] {
    var lines: [String] = [], cur = ""
    for word in s.split(separator: " ").map(String.init) {
        let next = cur.isEmpty ? word : cur + " " + word
        if measure(next, st) <= width || cur.isEmpty { cur = next } else { lines.append(cur); cur = word }
    }
    if !cur.isEmpty { lines.append(cur) }
    return lines
}

// MARK: - Node builders

func frame(_ name: String, _ x: Double, _ y: Double, _ w: Double, _ h: Double,
           fill: [[String: Any]] = [], radius: Double = 0, clip: Bool = false,
           effects: [[String: Any]] = [], strokes: [[String: Any]] = [], strokeWeight: Double = 0,
           _ children: [Node] = []) -> Node {
    var n: Node = ["type": "FRAME", "name": name, "x": x, "y": y, "width": w, "height": h,
                   "fills": fill, "clipsContent": clip, "children": children]
    if radius > 0 { for k in ["topLeftRadius", "topRightRadius", "bottomLeftRadius", "bottomRightRadius"] { n[k] = radius } }
    if !effects.isEmpty { n["effects"] = effects }
    if !strokes.isEmpty { n["strokes"] = strokes; n["strokeWeight"] = strokeWeight; n["strokeAlign"] = "INSIDE" }
    return n
}

func rect(_ name: String, _ x: Double, _ y: Double, _ w: Double, _ h: Double, fill: [[String: Any]], radius: Double = 0,
          strokes: [[String: Any]] = [], strokeWeight: Double = 0, effects: [[String: Any]] = []) -> Node {
    var n = frame(name, x, y, w, h, fill: fill, radius: radius, effects: effects, strokes: strokes, strokeWeight: strokeWeight)
    n["type"] = "RECTANGLE"; n.removeValue(forKey: "children"); n.removeValue(forKey: "clipsContent")
    return n
}

enum Align: String { case left = "LEFT", center = "CENTER", right = "RIGHT" }

/// Single-line text when width is nil; wrapping text at a fixed width otherwise.
func text(_ s: String, _ st: Style, x: Double, y: Double, color: RGB? = nil, opacity: Double = 1,
          width: Double? = nil, align: Align = .left, underline: Bool = false, name: String? = nil) -> Node {
    let w = width ?? measure(s, st) + 1
    let lines = width == nil ? 1 : wrapLines(s, st, width: w).count
    return ["type": "TEXT", "name": name ?? String(s.prefix(40)), "x": x, "y": y, "width": w,
            "height": st.lineHeight * Double(lines), "characters": s,
            "fontFamily": st.family, "fontWeight": String(weightNumber[st.weight]!),
            "fontName": ["family": st.family, "style": st.figmaStyle],
            "fontSize": st.size, "lineHeight": ["unit": "PIXELS", "value": st.lineHeight],
            "letterSpacing": ["unit": "PIXELS", "value": st.kern],
            "textAlignHorizontal": align.rawValue, "textAlignVertical": "TOP",
            "textAutoResize": width == nil ? "WIDTH_AND_HEIGHT" : "HEIGHT",
            "textDecoration": underline ? "UNDERLINE" : "NONE",
            "fills": solid(color ?? fg, opacity)]
}

func svg(_ name: String, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ body: String) -> Node {
    ["type": "SVG", "name": name, "x": x, "y": y, "width": w, "height": h,
     "svg": "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"\(w)\" height=\"\(h)\" viewBox=\"0 0 \(w) \(h)\" fill=\"none\">\(body)</svg>"]
}

// MARK: - Icons (stand-ins for the SF Symbols the app uses)

func checkmarkIcon(_ name: String, _ x: Double, _ y: Double, size: Double, stroke: Double, color: String) -> Node {
    let s = size
    return svg(name, x, y, s, s, "<path d=\"M\(s * 0.16) \(s * 0.54) L\(s * 0.40) \(s * 0.77) L\(s * 0.84) \(s * 0.23)\" stroke=\"\(color)\" stroke-width=\"\(stroke)\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/>")
}

func handRaisedIcon(_ x: Double, _ y: Double, color: String) -> Node {
    // hand.raised.fill, 22pt: four fingers, thumb and palm.
    svg("hand.raised.fill", x, y, 20, 24, """
    <rect x="3.6" y="3.2" width="3.2" height="12" rx="1.6" fill="\(color)"/>
    <rect x="7.4" y="0.6" width="3.2" height="14" rx="1.6" fill="\(color)"/>
    <rect x="11.2" y="1.6" width="3.2" height="13" rx="1.6" fill="\(color)"/>
    <rect x="15" y="4.6" width="3.2" height="11" rx="1.6" fill="\(color)"/>
    <path d="M3.6 12 H18.2 V16.5 C18.2 20.6 15.2 23.6 11.2 23.6 H9.6 C7.4 23.6 5.6 22.6 4.4 20.8 L0.7 15.2 C0.1 14.3 0.4 13.1 1.3 12.6 C2.1 12.1 3.1 12.3 3.6 13 Z" fill="\(color)"/>
    """)
}

func sparklesIcon(_ x: Double, _ y: Double) -> Node {
    svg("sparkles", x, y, 20, 20, """
    <path d="M8 3 C8.5 7.6 10.4 9.5 15 10 C10.4 10.5 8.5 12.4 8 17 C7.5 12.4 5.6 10.5 1 10 C5.6 9.5 7.5 7.6 8 3 Z" fill="#FFFFFF"/>
    <path d="M15.5 0.5 C15.7 2.4 16.6 3.3 18.5 3.5 C16.6 3.7 15.7 4.6 15.5 6.5 C15.3 4.6 14.4 3.7 12.5 3.5 C14.4 3.3 15.3 2.4 15.5 0.5 Z" fill="#FFFFFF"/>
    <path d="M16 13.5 C16.15 14.9 16.8 15.55 18.2 15.7 C16.8 15.85 16.15 16.5 16 17.9 C15.85 16.5 15.2 15.85 13.8 15.7 C15.2 15.55 15.85 14.9 16 13.5 Z" fill="#FFFFFF"/>
    """)
}

func trashIcon(_ x: Double, _ y: Double) -> Node {
    svg("trash", x, y, 18, 20, """
    <path d="M2 4.5 H16 M6.5 4.5 V2.6 C6.5 2 7 1.5 7.6 1.5 H10.4 C11 1.5 11.5 2 11.5 2.6 V4.5 M3.8 4.5 L4.8 17 C4.9 17.9 5.6 18.5 6.4 18.5 H11.6 C12.4 18.5 13.1 17.9 13.2 17 L14.2 4.5 M7.3 8 V15 M10.7 8 V15" stroke="#FF453A" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
    """)
}

func restartIcon(_ x: Double, _ y: Double) -> Node {
    svg("arrow.counterclockwise", x, y, 20, 20, """
    <path d="M5.2 6.2 A7.3 7.3 0 1 1 3.2 11.6" stroke="#000000" stroke-width="2.2" stroke-linecap="round"/>
    <path d="M2.2 3.6 L7.4 3.2 L6.4 8.4 Z" fill="#000000" stroke="#000000" stroke-width="1" stroke-linejoin="round"/>
    """)
}

// MARK: - Shared screen chrome

func cameraFeed() -> Node {
    // Front-camera stand-in: dim room, warm key light, a person's silhouette.
    svg("Camera feed", 0, 0, W, H, """
    <defs>
      <linearGradient id="room" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3A332D"/><stop offset="1" stop-color="#121010"/></linearGradient>
      <radialGradient id="key" cx="0.25" cy="0.22" r="0.6"><stop offset="0" stop-color="#8C6B4E" stop-opacity="0.55"/><stop offset="1" stop-color="#8C6B4E" stop-opacity="0"/></radialGradient>
      <radialGradient id="body" cx="0.5" cy="0.3" r="0.7"><stop offset="0" stop-color="#4A3C33"/><stop offset="1" stop-color="#1B1715"/></radialGradient>
    </defs>
    <rect width="\(W)" height="\(H)" fill="url(#room)"/>
    <rect width="\(W)" height="\(H)" fill="url(#key)"/>
    <ellipse cx="236" cy="330" rx="74" ry="92" fill="url(#body)"/>
    <path d="M60 874 C60 640 130 520 236 512 C342 520 412 640 412 874 Z" fill="url(#body)"/>
    """)
}

func handSkeleton() -> Node {
    // HandOverlay: white 0.75 bones (3pt, round), accent joints (8pt). An open palm, raised.
    let raw: [String: (Double, Double)] = [
        "w": (120, 560),
        "t1": (88, 530), "t2": (66, 500), "t3": (54, 474), "t4": (46, 448),
        "i1": (98, 468), "i2": (92, 420), "i3": (89, 390), "i4": (87, 362),
        "m1": (121, 462), "m2": (121, 410), "m3": (122, 378), "m4": (123, 348),
        "r1": (143, 467), "r2": (150, 420), "r3": (154, 392), "r4": (157, 366),
        "l1": (162, 480), "l2": (174, 442), "l3": (181, 420), "l4": (187, 399),
    ]
    let j = raw.mapValues { ($0.0 + 10, $0.1 - 140) }
    let chains = [["w", "t1", "t2", "t3", "t4"], ["w", "i1", "i2", "i3", "i4"], ["w", "m1", "m2", "m3", "m4"],
                  ["w", "r1", "r2", "r3", "r4"], ["w", "l1", "l2", "l3", "l4"], ["i1", "m1", "r1", "l1"]]
    var body = ""
    for c in chains {
        let d = c.enumerated().map { i, k in "\(i == 0 ? "M" : "L")\(j[k]!.0) \(j[k]!.1)" }.joined(separator: " ")
        body += "<path d=\"\(d)\" stroke=\"#FFFFFF\" stroke-opacity=\"0.75\" stroke-width=\"3\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/>"
    }
    for (_, p) in j.sorted(by: { $0.key < $1.key }) { body += "<circle cx=\"\(p.0)\" cy=\"\(p.1)\" r=\"4\" fill=\"\(accentHex)\"/>" }
    return svg("Hand skeleton", 0, 0, W, H, body)
}

func scrim() -> Node {
    svg("Readability scrim", 0, 0, W, H, """
    <defs><linearGradient id="s" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#000000" stop-opacity="0.55"/><stop offset="0.333" stop-color="#000000" stop-opacity="0"/>
      <stop offset="0.667" stop-color="#000000" stop-opacity="0"/><stop offset="1" stop-color="#000000" stop-opacity="0.6"/>
    </linearGradient></defs>
    <rect width="\(W)" height="\(H)" fill="url(#s)"/>
    """)
}

func statusBar() -> Node {
    let time = Style(size: 17, weight: .semibold, lineHeight: 22, tracking: -0.43, rounded: false, system: true)
    let tw = measure("9:41", time) + 1
    return frame("Status bar", 0, 0, W, 62, [
        text("9:41", time, x: 80.75 - tw / 2, y: 21.5, name: "Time"),
        rect("Dynamic Island", 138.5, 11, 125, 37, fill: solid(black), radius: 18.5),
        svg("Levels", 278.75, 25, 116, 15, """
        <rect x="0" y="8.67" width="3.33" height="6.33" rx="1" fill="\(fgHex)"/>
        <rect x="5.67" y="6.33" width="3.33" height="8.67" rx="1" fill="\(fgHex)"/>
        <rect x="11.33" y="4" width="3.33" height="11" rx="1" fill="\(fgHex)"/>
        <rect x="17" y="1.33" width="3.33" height="13.67" rx="1" fill="\(fgHex)"/>
        <g transform="translate(28.33 0.33)">
          <path d="M4 7.94 A8 8 0 0 1 15.33 7.94" stroke="\(fgHex)" stroke-width="2.3" stroke-linecap="round"/>
          <path d="M0.99 4.9 A12.3 12.3 0 0 1 18.34 4.9" stroke="\(fgHex)" stroke-width="2.3" stroke-linecap="round"/>
          <path d="M9.67 13.6 L7.2 11.13 A3.5 3.5 0 0 1 12.14 11.13 Z" fill="\(fgHex)"/>
        </g>
        <rect x="55.67" y="0.67" width="26.33" height="13.67" rx="4" fill="\(fgHex)"/>
        <path d="M83 5 C84.1 5.3 85 6.2 85 7.5 C85 8.8 84.1 9.7 83 10 Z" fill="\(fgHex)" fill-opacity="0.4"/>
        """),
    ])
}

func homeIndicator() -> Node { rect("Home indicator", (W - 134) / 2, H - 13, 134, 5, fill: solid(fg), radius: 2.5) }

enum Mode { case practice, record }

func topBar(_ mode: Mode) -> Node {
    let title = title3.with(.bold)
    let segW = 170.0, segH = 32.0, segX = 362 - segW, segY = 5.5
    let half = segW / 2
    var children: [Node] = [
        text("Isyarat", title, x: 0, y: 0),
        text("Belajar BISINDO", caption, x: 0, y: 27, opacity: dimOpacity),
    ]
    let thumbX = mode == .practice ? 2.0 : half + 2
    let label = Style(size: 13, weight: .regular, lineHeight: 18, tracking: -0.08, rounded: false)
    var seg: [Node] = [rect("Selected segment", thumbX, 2, half - 4, segH - 4, fill: solid(RGB(r: 0.39, g: 0.39, b: 0.4)), radius: (segH - 4) / 2,
                            effects: [["type": "DROP_SHADOW", "color": ["r": 0, "g": 0, "b": 0, "a": 0.12], "offset": ["x": 0, "y": 3], "radius": 8, "spread": 0, "visible": true, "blendMode": "NORMAL"]])]
    for (i, name) in ["Latihan", "Rekam"].enumerated() {
        let selected = (i == 0) == (mode == .practice)
        seg.append(text(name, label.with(selected ? .semibold : .medium), x: Double(i) * half, y: (segH - 18) / 2, width: half, align: .center))
    }
    children.append(frame("Mode picker", segX, segY, segW, segH, fill: solid(RGB(r: 0.46, g: 0.46, b: 0.5), 0.24), radius: segH / 2, seg))
    return frame("Top bar", 20, 70, 362, 43, children)
}

func glassPanel(_ name: String, height: Double, _ children: [Node]) -> Node {
    frame(name, panelX, panelBottom - height, panelW, height,
          fill: solid(RGB(r: 0.12, g: 0.12, b: 0.13), 0.6), radius: 30, clip: true,
          effects: [["type": "BACKGROUND_BLUR", "radius": 30, "visible": true]],
          strokes: solid(white, 0.08), strokeWeight: 1, children)
}

// MARK: - Practice panel pieces

let signs = ["Halo", "Saya", "Senang", "Bertemu", "Kamu"]
let tokens = ["Halo,", "saya", "senang", "bertemu", "kamu."]

/// The lesson sentence: done words in accent, the current word white and underlined, the rest faint.
func sentence(step: Int, y: Double) -> (Node, Double) {
    let st = title2.with(.semibold)
    let space = measure("a a", st) - measure("aa", st)
    var x = 0.0, line = 0.0
    var nodes: [Node] = []
    for (i, t) in tokens.enumerated() {
        let w = measure(t, st)
        if x > 0 && x + w > inner { x = 0; line += 1 }
        let color = i < step ? accent : white
        let op = i < step ? 1 : (i == step ? 1 : 0.35)
        nodes.append(text(t, st, x: x, y: line * st.lineHeight, color: color, opacity: op, underline: i == step))
        x += w + space
    }
    let h = (line + 1) * st.lineHeight
    return (frame("Sentence", 0, y, inner, h, nodes), h)
}

func header(step: Int) -> Node {
    let st = caption.with(.semibold)
    let label = "PERKENALAN"
    let tracked = Style(size: 12, weight: .semibold, lineHeight: 16, tracking: 1.4, rounded: false)
    let count = "\(min(step, 5)) dari 5"
    return frame("Header", 0, 0, inner, 16, [
        text(label, tracked, x: 0, y: 0, opacity: dimOpacity),
        text(count, st, x: inner - measure(count, st) - 1, y: 0, opacity: dimOpacity),
    ])
}

func stepRow(step: Int, y: Double) -> Node {
    let col = inner / 5
    var cols: [Node] = []
    for i in 0..<5 {
        let current = i == step, done = i < step
        let d = current ? 44 * 1.08 : 44
        let cx = (col - d) / 2, cy = (44 - d) / 2
        var circle: [Node] = []
        let fill = done ? solid(accent) : solid(white, current ? 0.12 : 0.06)
        let stroke = current ? solid(accent) : solid(white, 0.15)
        circle.append(rect("Circle", 0, 0, d, d, fill: fill, radius: d / 2, strokes: stroke, strokeWeight: current ? 2.5 * 1.08 : 1))
        if done {
            circle.append(checkmarkIcon("checkmark", (d - 22) / 2, (d - 22) / 2, size: 22, stroke: 3, color: "#000000"))
        } else {
            let n = "\(i + 1)"
            circle.append(text(n, stepNumber, x: 0, y: (d - 21) / 2, opacity: current ? 1 : dimOpacity, width: d, align: .center))
        }
        let labelStyle = caption2.with(current ? .semibold : .regular)
        cols.append(frame("Step \(i + 1) – \(signs[i])", Double(i) * col, 0, col, 63, [
            frame("Badge", cx, cy, d, d, circle),
            text(signs[i], labelStyle, x: 0, y: 50, opacity: i <= step ? 1 : dimOpacity, width: col, align: .center),
        ]))
    }
    return frame("Step row", 0, y, inner, 63, cols)
}

func holdRing(progress: Double, x: Double, y: Double) -> Node {
    let c = 34.0, r = 30.5
    let end = (-90 + 360 * progress) * .pi / 180
    let ex = c + r * cos(end), ey = c + r * sin(end)
    let large = progress > 0.5 ? 1 : 0
    return frame("Hold ring", x, y, 68, 68, [
        svg("Ring", 0, 0, 68, 68, """
        <circle cx="34" cy="34" r="30.5" stroke="\(fgHex)" stroke-opacity="0.12" stroke-width="7"/>
        <path d="M34 3.5 A30.5 30.5 0 \(large) 1 \(String(format: "%.2f", ex)) \(String(format: "%.2f", ey))" stroke="\(accentHex)" stroke-width="7" stroke-linecap="round"/>
        """),
        handRaisedIcon(24, 22, color: progress > 0 ? accentHex : "#808080"),
    ])
}

// MARK: - Screens

func practiceScreen(name: String, step: Int, progress: Double, status: String, v1: Bool = false) -> Node {
    let (sent, sentH) = sentence(step: step, y: 16 + 18)
    var y = 16 + 18 + sentH + 18
    let promptH = 20 + 4 + 48 + 4 + 18.0
    let prompt = frame("Prompt", 0, y, inner, promptH, [
        text("Isyaratkan", subheadline, x: 0, y: 0, opacity: dimOpacity),
        text(signs[step], signWord, x: 0, y: 24),
        text(status, footnote, x: 0, y: 76, opacity: dimOpacity),
        holdRing(progress: progress, x: inner - 68, y: (promptH - 68) / 2),
    ] + (v1 ? [referenceButton(x: measure(signs[step], signWord) + 12, y: 24 + 9)] : []))
    y += promptH + 18
    let row = stepRow(step: step, y: y)
    y += 63
    let content = frame("Content", pad, pad, inner, y, [header(step: step), sent, prompt, row])
    return frame(name, 0, 0, W, H, fill: solid(black), clip: true, [
        cameraFeed(), handSkeleton(), scrim(), statusBar(), v1 ? lessonTopBar("Perkenalan", "Pelajaran 1 dari 3") : topBar(.practice),
        glassPanel("Practice panel", height: y + pad * 2, [content]),
        homeIndicator(),
    ])
}

/// PRD: a button on the current word opens Sign reference without leaving the lesson.
func referenceButton(x: Double, y: Double) -> Node {
    let lbl = footnote.with(.semibold)
    let w = 12 + 12 + 6 + measure("Contoh", lbl) + 12
    return frame("Button – Contoh", x, y, w, 30, fill: solid(white, 0.16), radius: 15, [
        placed(playIcon(12), 12, 9),
        text("Contoh", lbl, x: 30, y: 6),
    ])
}

func needsTrainingScreen(v1: Bool = false) -> Node {
    let (sent, sentH) = sentence(step: 0, y: 34)
    var y = 34 + sentH + 18
    let cardW = inner, cardPad = 14.0, cw = cardW - cardPad * 2
    let body = "Rekam setiap isyarat minimal 3× agar aplikasi bisa mengenalinya. Belum cukup: \(signs.joined(separator: ", "))."
    let bodyH = Double(wrapLines(body, footnote, width: cw).count) * footnote.lineHeight
    let btnH = 44.0
    let cardH = cardPad + 22 + 10 + bodyH + 10 + btnH + cardPad
    let btnLabel = subheadline.with(.semibold)
    let card = frame("Needs training card", 0, y, cardW, cardH, fill: solid(white, 0.06), radius: 18, [
        v1 ? placed(recordIcon(), cardPad, cardPad + 1) : sparklesIcon(cardPad, cardPad + 1),
        text("Ajari aplikasi dulu", headline, x: cardPad + 26, y: cardPad),
        text(body, footnote, x: cardPad, y: cardPad + 32, opacity: dimOpacity, width: cw),
        frame("Button – Mulai merekam", cardPad, cardPad + 32 + bodyH + 10, cw, btnH, fill: solid(accent), radius: btnH / 2, [
            text(v1 ? "Ajarkan 5 isyarat" : "Mulai merekam", btnLabel, x: 0, y: (btnH - 20) / 2, color: black, width: cw, align: .center),
        ]),
    ])
    y += cardH + 18
    let row = stepRow(step: 0, y: y)
    y += 63
    let content = frame("Content", pad, pad, inner, y, [header(step: 0), sent, card, row])
    return frame(v1 ? "08b Practice – not yet taught" : "Isyarat – Latihan (belum dilatih)", 0, 0, W, H, fill: solid(black), clip: true, [
        cameraFeed(), handSkeleton(), scrim(), statusBar(), v1 ? lessonTopBar("Perkenalan", "Pelajaran 1 dari 3") : topBar(.practice),
        glassPanel("Practice panel", height: y + pad * 2, [content]),
        homeIndicator(),
    ])
}

func recordScreen(v1: Bool = false) -> Node {
    let desc = "Pilih kata, tekan rekam, lalu peragakan isyaratnya setelah hitungan mundur (1,5 detik). Rekam 5× per kata, sedikit bervariasi. Rekam juga \"Netral\": tangan diam atau bergerak biasa."
    let descH = Double(wrapLines(desc, footnote, width: inner).count) * footnote.lineHeight
    var y = 0.0
    var kids: [Node] = [
        text("Rekam contoh isyarat", headline, x: 0, y: 0),
        text(desc, footnote, x: 0, y: 26, opacity: dimOpacity, width: inner),
    ]
    y = 26 + descH + 16

    // Chips scroll to the panel's edge, so they live in panel coordinates.
    let counts: [(String, Int)] = [("Halo", 8), ("Saya", 6), ("Senang", 2), ("Bertemu", 0), ("Kamu", 0), ("Netral", 5)]
    let selected = "Senang"
    let chipLabel = subheadline.with(.semibold)
    let badgeStyle = Style(size: 12, weight: .bold, lineHeight: 16, tracking: 0, rounded: false)
    var chips: [Node] = []
    var cx = pad
    let chipH = 36.0
    for (word, n) in counts {
        let enough = n >= 3, isSel = word == selected
        let lw = measure(word, chipLabel), bw = max(measure("\(n)", badgeStyle) + 12, 20)
        let w = 12 + lw + 6 + bw + 12
        chips.append(frame("Chip – \(word)", cx, 0, w, chipH, fill: solid(white, isSel ? 0.2 : 0.06), radius: chipH / 2,
                           strokes: isSel ? solid(white, 0.6) : [], strokeWeight: isSel ? 1 : 0, [
            text(word, chipLabel, x: 12, y: 8),
            frame("Count", 12 + lw + 6, 8, bw, 20, fill: enough ? solid(accent) : solid(white, 0.15), radius: 10, [
                text("\(n)", badgeStyle, x: 0, y: 2, color: enough ? black : white, width: bw, align: .center),
            ]),
        ]))
        cx += w + 8
    }
    let chipRow = frame("Sign chips", -pad, y, panelW, chipH, clip: true, chips)
    kids.append(chipRow)
    y += chipH + 16

    let stateText = "Siap merekam \"\(selected)\""
    let stateW = measure(stateText, footnote)
    let controls = frame("Controls", 0, y, inner, 64, [
        trashIcon(0, 22),
        text("Hapus", subheadline, x: 24, y: 22, color: systemRed),
        text(stateText, footnote, x: inner - 64 - 8 - stateW - 1, y: 23, opacity: dimOpacity, align: .right),
        frame("Record button", inner - 64, 0, 64, 64, [
            svg("Ring", 0, 0, 64, 64, "<circle cx=\"32\" cy=\"32\" r=\"30.5\" stroke=\"#FFFFFF\" stroke-opacity=\"0.8\" stroke-width=\"3\"/><circle cx=\"32\" cy=\"32\" r=\"25\" fill=\"#FF453A\"/>"),
        ]),
    ])
    kids.append(controls)
    y += 64
    let content = frame("Content", pad, pad, inner, y, kids)
    // R10 self-check: the reference plays beside the camera so the learner compares before saving.
    let pip: [Node] = v1 ? [frame("Reference (self-check)", W - 16 - 112, 122, 112, 150, radius: 16, clip: true, strokes: solid(white, 0.2), strokeWeight: 1, [
        signerStill("Video", x: 0, y: 0, w: 112, h: 150, radius: 16),
        frame("Label", 8, 118, 96, 24, fill: solid(black, 0.55), radius: 12, [text("Contoh: \(selected)", caption.with(.semibold), x: 0, y: 4, width: 96, align: .center)]),
    ])] : []
    return frame(v1 ? "09 Teach the app" : "Isyarat – Rekam", 0, 0, W, H, fill: solid(black), clip: true, [
        cameraFeed(), handSkeleton(), scrim(), statusBar(), v1 ? lessonTopBar("Ajarkan isyarat", "Perkenalan · Pelajaran 1") : topBar(.record),
    ] + pip + [
        glassPanel("Record panel", height: y + pad * 2, [content]),
        homeIndicator(),
    ])
}

func completionScreen(v1: Bool = false) -> Node {
    // Underneath: the finished practice panel, blurred by the overlay.
    let (sent, sentH) = sentence(step: 5, y: 34)
    let rowY = 34 + sentH + 18
    let contentH = rowY + 63
    let under = frame("Content", pad, pad, inner, contentH, [header(step: 5), sent, stepRow(step: 5, y: rowY)])

    let titleSt = title1.with(.bold), quoteSt = title3.with(.semibold)
    let quote = "“Halo, saya senang bertemu kamu.”"
    let quoteW = W - 64
    let quoteH = Double(wrapLines(quote, quoteSt, width: quoteW).count) * quoteSt.lineHeight
    let textsH = 34 + 10 + 20 + 10 + quoteH
    let btnW = 248.0, btnH = 52.0
    let total = 132 + 22 + textsH + 22 + 8 + btnH + (v1 ? 30 + 60 : 0)
    var y = (H - total) / 2
    let glow: [[String: Any]] = [["type": "DROP_SHADOW", "color": ["r": accent.r, "g": accent.g, "b": accent.b, "a": 0.5],
                                  "offset": ["x": 0, "y": 0], "radius": 30, "spread": 0, "visible": true, "blendMode": "NORMAL"]]
    var stack: [Node] = [
        rect("Badge", (W - 132) / 2, y, 132, 132, fill: solid(accent), radius: 66, effects: glow),
        checkmarkIcon("checkmark", (W - 76) / 2, y + 28, size: 76, stroke: 10, color: "#000000"),
    ]
    y += 132 + 22
    stack.append(text("Kalimat selesai!", titleSt, x: 0, y: y, width: W, align: .center))
    stack.append(text("Anda baru saja mengisyaratkan:", subheadline, x: 0, y: y + 44, opacity: dimOpacity, width: W, align: .center))
    stack.append(text(quote, quoteSt, x: 32, y: y + 74, color: accent, width: quoteW, align: .center))
    y += textsH + 22 + 8
    let lbl = headline
    let lw = measure("Ulangi", lbl)
    let groupW = 20 + 6 + lw
    if v1 {
        // PRD: next lesson leads; repeating is the quieter choice.
        stack.append(text("Berikutnya: Siapa nama kamu?", subheadline, x: 0, y: y, opacity: 0.7, width: W, align: .center))
        y += 30
        stack.append(capsuleButton("Pelajaran berikutnya", x: side, y: y, w: contentW, h: btnH))
        y += btnH + 12
        stack.append(capsuleButton("Ulangi", x: (W - 160) / 2, y: y, w: 160, h: 48, primary: false, icon: restartIconColored("#FFFFFF")))
    } else {
    stack.append(frame("Button – Ulangi", (W - btnW) / 2, y, btnW, btnH, fill: solid(accent), radius: btnH / 2, [
        restartIcon((btnW - groupW) / 2, (btnH - 20) / 2),
        text("Ulangi", lbl, x: (btnW - groupW) / 2 + 26, y: (btnH - 22) / 2, color: black),
    ]))
    }

    return frame(v1 ? "10 Lesson complete" : "Isyarat – Selesai", 0, 0, W, H, fill: solid(black), clip: true, [
        cameraFeed(), scrim(), statusBar(), v1 ? lessonTopBar("Perkenalan", "Pelajaran 1 dari 3") : topBar(.practice),
        glassPanel("Practice panel", height: contentH + pad * 2, [under]),
        rect("Dimming + blur", 0, 0, W, H, fill: solid(black, 0.55), effects: [["type": "BACKGROUND_BLUR", "radius": 24, "visible": true]]),
        frame("Completion", 0, 0, W, H, stack),
        homeIndicator(),
    ])
}

// MARK: - v1 tokens (PRD screens)
// Dark throughout: the lesson screens are a live camera feed, and the learner moves between them and Home
// every session, so the rest of the app stays dark to avoid a white flash between the two.
// Accent (#33D99E) keeps one meaning everywhere: "done / go". It marks the primary action and finished work only.

let surface = RGB(r: 0.11, g: 0.11, b: 0.118)      // #1C1C1E, grouped rows and cards
let secondaryOpacity = 0.6                           // secondary text on black: 7:1, passes for small text
var largeTitle = Style(size: 34, weight: .bold, lineHeight: 41, tracking: 0.4, rounded: false)
let body = Style(size: 17, weight: .regular, lineHeight: 22, tracking: -0.43, rounded: false)
let callout = Style(size: 16, weight: .regular, lineHeight: 21, tracking: -0.31, rounded: false)
let tabLabel = Style(size: 11, weight: .semibold, lineHeight: 13, tracking: 0.06, rounded: false)
let rowH = 50.0
let side = 20.0
let contentW = W - side * 2

func textBlock(_ s: String, _ st: Style, x: Double, y: Double, width: Double, color: RGB? = nil, opacity: Double = 1, align: Align = .left) -> (Node, Double) {
    let h = Double(wrapLines(s, st, width: width).count) * st.lineHeight
    return (text(s, st, x: x, y: y, color: color, opacity: opacity, width: width, align: align), h)
}

func capsuleButton(_ label: String, x: Double, y: Double, w: Double, h: Double = 52, primary: Bool = true, icon: Node? = nil) -> Node {
    if lightMode { return glassButton(label, x: x, y: y, w: w, h: h, tint: primary ? .prominent : .clear) }
    let lbl = headline
    let lw = measure(label, lbl)
    let iconW = icon == nil ? 0.0 : 26
    let gx = (w - lw - iconW) / 2
    var kids: [Node] = []
    if var ic = icon { ic["x"] = gx; ic["y"] = (h - 20) / 2; kids.append(ic) }
    kids.append(text(label, lbl, x: gx + iconW, y: (h - 22) / 2, color: primary ? primaryInk : fg))
    return frame("Button – \(label)", x, y, w, h, fill: primary ? solid(primaryFill) : solid(fg, lightMode ? 0.07 : 0.14), radius: h / 2, kids)
}

func circleButton(_ name: String, x: Double, y: Double, d: Double = 44, glyph: Node) -> Node {
    var g = glyph
    let gw = g["width"] as! Double, gh = g["height"] as! Double
    g["x"] = (d - gw) / 2; g["y"] = (d - gh) / 2
    return frame(name, x, y, d, d, fill: lightMode ? solid(white) : solid(fg, 0.14), radius: d / 2, effects: lightMode ? softShadow() : [], [g])
}

// MARK: - Liquid Glass buttons (paper screens)
// Rebuilds the iOS 26 kit's "Button - Liquid Glass - Text" and "- Symbol" with the same layer names, so the
// imported layers read like the kit. The kit's tint uses LINEAR_BURN over a 94% white backing; over white that
// resolves to the tint colour itself, so the tint is drawn as a plain fill here. After import, these can be
// swapped for real kit instances: each paper screen gets a <screen>.buttons.json listing its glass buttons.

enum GlassTint { case prominent, clear, grey
    var hex: String? { switch self { case .prominent: return "#111111"; case .clear: return nil; case .grey: return "#E6E6EA" } }
    var label: RGB { self == .prominent ? white : ink }
}
let glassLabel = Style(size: 17, weight: .medium, lineHeight: 18, tracking: 0, rounded: false, sfPro: true)
let glassSymbolStyle = Style(size: 19, weight: .semibold, lineHeight: 22, tracking: 0, rounded: false, sfPro: true, system: true)
/// SF Symbols code points (SF Pro private use area), checked by rendering them.
enum SFSymbol: String { case xmark = "\u{100184}", chevronLeft = "\u{100189}", gearshape = "\u{1008CB}", pauseFill = "\u{100286}" }

private func glassBG(_ w: Double, _ h: Double, tint: GlassTint) -> Node {
    let r = min(w, h) / 2
    func ds(_ c: Double, _ a: Double, x: Double, y: Double, r: Double, s: Double) -> [String: Any] {
        ["type": "DROP_SHADOW", "color": ["r": c, "g": c, "b": c, "a": a], "offset": ["x": x, "y": y], "radius": r, "spread": s, "visible": true, "blendMode": "NORMAL"]
    }
    func ins(_ c: Double, _ a: Double, y: Double, r: Double) -> [String: Any] {
        ["type": "INNER_SHADOW", "color": ["r": c, "g": c, "b": c, "a": a], "offset": ["x": 0, "y": y], "radius": r, "spread": 0, "visible": true, "blendMode": "NORMAL"]
    }
    var kids: [Node] = [
        frame("Fill + Shadow", 0, 0, w, h, radius: r, clip: true, effects: [ds(0, 0.02, x: 0, y: 8, r: 15, s: 0), ds(0.9, 1, x: -1.25, y: 0, r: 0, s: -0.75), ds(0.9, 1, x: 1.25, y: 0, r: 0, s: -0.75)]),
        frame("White Backing", -0.5, -0.5, w + 1, h + 1, fill: solid(white, 0.94), radius: r, clip: true),
    ]
    if let hex = tint.hex {
        let v = Int(hex.dropFirst(), radix: 16)!
        let c = RGB(r: Double((v >> 16) & 255) / 255, g: Double((v >> 8) & 255) / 255, b: Double(v & 255) / 255)
        kids.append(frame("Tint", -0.5, -0.5, w + 1, h + 1, fill: solid(c), radius: r, clip: true))
    }
    kids.append(frame("Glass Effect", 0, 0, w, h, radius: r, clip: true,
                      effects: [ins(1, tint == .prominent ? 0.28 : 0.9, y: 1, r: 1.5), ins(0, tint == .prominent ? 0.25 : 0.05, y: -1.5, r: 3)]))
    return frame("BG", 0, 0, w, h, kids)
}

/// Text button. Height is the kit's 50 unless the layout needs another.
func glassButton(_ label: String, x: Double, y: Double, w: Double, h: Double = 50, tint: GlassTint = .prominent) -> Node {
    return frame("Button - Liquid Glass - Text", x, y, w, h, radius: h / 2, [
        glassBG(w, h, tint: tint),
        text(label, glassLabel, x: 0, y: (h - 18) / 2, color: tint.label, width: w, align: .center, name: "Label"),
    ])
}

func glassSymbol(_ name: String, _ symbol: SFSymbol, x: Double, y: Double, d: Double = 44, tint: GlassTint = .clear) -> Node {
    return frame("Button - Liquid Glass - Symbol – \(name)", x, y, d, d, radius: d / 2, [
        glassBG(d, d, tint: tint),
        text(symbol.rawValue, glassSymbolStyle, x: 0, y: (d - 22) / 2, color: tint.label, width: d, align: .center, name: "Symbol"),
    ])
}

// MARK: - v1 icons (drawn to read like SF Symbols at their sizes)

func strokeIcon(_ name: String, _ w: Double, _ h: Double, color: String = "\(fgHex)", width: Double = 2, _ d: String) -> Node {
    svg(name, 0, 0, w, h, "<path d=\"\(d)\" stroke=\"\(color)\" stroke-width=\"\(width)\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/>")
}
func chevronRight(_ color: String = "\(fgHex)", opacity: Double = 0.35) -> Node {
    svg("chevron.right", 0, 0, 8, 14, "<path d=\"M1.5 1.5 L6.5 7 L1.5 12.5\" stroke=\"\(color)\" stroke-opacity=\"\(opacity)\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/>")
}
func chevronLeft() -> Node { strokeIcon("chevron.left", 12, 20, width: 2.6, "M9.5 2 L2.5 10 L9.5 18") }
func xmark() -> Node { strokeIcon("xmark", 14, 14, width: 2.4, "M2 2 L12 12 M12 2 L2 12") }
func gearIcon() -> Node {
    var teeth = ""
    for i in 0..<8 {
        let a = Double(i) * .pi / 4
        let x1 = 11 + 7.2 * cos(a), y1 = 11 + 7.2 * sin(a), x2 = 11 + 9.6 * cos(a), y2 = 11 + 9.6 * sin(a)
        teeth += "<path d=\"M\(x1) \(y1) L\(x2) \(y2)\" stroke=\"\(fgHex)\" stroke-width=\"3.4\" stroke-linecap=\"round\"/>"
    }
    return svg("gearshape", 0, 0, 22, 22, teeth + "<circle cx=\"11\" cy=\"11\" r=\"6.4\" stroke=\"\(fgHex)\" stroke-width=\"2.4\"/><circle cx=\"11\" cy=\"11\" r=\"2.4\" fill=\"\(fgHex)\"/>")
}
func playIcon(_ size: Double = 14, color: String = "#FFFFFF") -> Node {
    svg("play.fill", 0, 0, size, size, "<path d=\"M\(size * 0.2) \(size * 0.1) L\(size * 0.9) \(size * 0.5) L\(size * 0.2) \(size * 0.9) Z\" fill=\"\(color)\" stroke=\"\(color)\" stroke-width=\"1.5\" stroke-linejoin=\"round\"/>")
}
func cameraIcon(slash: Bool = false, size: Double = 30) -> Node {
    let s = size / 30
    var b = "<path d=\"M\(3*s) \(9*s) C\(3*s) \(7.3*s) \(4.3*s) \(6*s) \(6*s) \(6*s) H\(9.5*s) L\(11.5*s) \(3.5*s) H\(18.5*s) L\(20.5*s) \(6*s) H\(24*s) C\(25.7*s) \(6*s) \(27*s) \(7.3*s) \(27*s) \(9*s) V\(21*s) C\(27*s) \(22.7*s) \(25.7*s) \(24*s) \(24*s) \(24*s) H\(6*s) C\(4.3*s) \(24*s) \(3*s) \(22.7*s) \(3*s) \(21*s) Z\" stroke=\"\(fgHex)\" stroke-width=\"\(2*s)\" stroke-linejoin=\"round\"/><circle cx=\"\(15*s)\" cy=\"\(14.5*s)\" r=\"\(5*s)\" stroke=\"\(fgHex)\" stroke-width=\"\(2*s)\"/>"
    if slash { b += "<path d=\"M\(3*s) \(2*s) L\(27*s) \(27*s)\" stroke=\"\(lightMode ? "#FFFFFF" : "#000000")\" stroke-width=\"\(5*s)\" stroke-linecap=\"round\"/><path d=\"M\(3*s) \(2*s) L\(27*s) \(27*s)\" stroke=\"\(fgHex)\" stroke-width=\"\(2*s)\" stroke-linecap=\"round\"/>" }
    return svg(slash ? "video.slash" : "camera", 0, 0, size, size, b)
}
func phoneLockIcon() -> Node {
    svg("lock.iphone", 0, 0, 24, 24, """
    <rect x="5" y="1.5" width="14" height="21" rx="3" stroke="\(fgHex)" stroke-width="1.8"/>
    <rect x="8.5" y="11" width="7" height="5.5" rx="1.2" fill="\(fgHex)"/>
    <path d="M10 11 V9.4 C10 8.3 10.9 7.4 12 7.4 C13.1 7.4 14 8.3 14 9.4 V11" stroke="\(fgHex)" stroke-width="1.6"/>
    """)
}
func handPointsIcon() -> Node {
    // A few landmark dots joined by bones: what the camera actually reads.
    svg("hand.points", 0, 0, 24, 24, """
    <path d="M12 21 L7 15 L5 9 M12 21 L10 12 L9.5 5 M12 21 L13 11.5 L14 4 M12 21 L16 13 L18.5 7" stroke="\(fgHex)" stroke-opacity="0.8" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>
    <circle cx="12" cy="21" r="2" fill="\(fgHex)"/><circle cx="5" cy="9" r="1.8" fill="\(fgHex)"/><circle cx="9.5" cy="5" r="1.8" fill="\(fgHex)"/>
    <circle cx="14" cy="4" r="1.8" fill="\(fgHex)"/><circle cx="18.5" cy="7" r="1.8" fill="\(fgHex)"/>
    """)
}
func sunIcon() -> Node {
    var rays = ""
    for i in 0..<8 {
        let a = Double(i) * .pi / 4
        rays += "<path d=\"M\(12 + 7.5 * cos(a)) \(12 + 7.5 * sin(a)) L\(12 + 10 * cos(a)) \(12 + 10 * sin(a))\" stroke=\"\(fgHex)\" stroke-width=\"1.8\" stroke-linecap=\"round\"/>"
    }
    return svg("sun.max", 0, 0, 24, 24, rays + "<circle cx=\"12\" cy=\"12\" r=\"4.6\" stroke=\"\(fgHex)\" stroke-width=\"1.8\"/>")
}
func recordIcon(_ size: Double = 20) -> Node {
    svg("record.circle", 0, 0, size, size, "<circle cx=\"\(size/2)\" cy=\"\(size/2)\" r=\"\(size/2 - 1)\" stroke=\"\(fgHex)\" stroke-width=\"1.8\"/><circle cx=\"\(size/2)\" cy=\"\(size/2)\" r=\"\(size/2 - 5)\" fill=\"#FF453A\"/>")
}
func calendarIcon(_ color: String) -> Node {
    svg("calendar", 0, 0, 26, 24, """
    <rect x="2" y="4" width="22" height="18" rx="4" stroke="\(color)" stroke-width="2"/>
    <path d="M2 9.5 H24 M8 1.5 V5.5 M18 1.5 V5.5" stroke="\(color)" stroke-width="2" stroke-linecap="round"/>
    <circle cx="8" cy="14" r="1.5" fill="\(color)"/><circle cx="13" cy="14" r="1.5" fill="\(color)"/><circle cx="18" cy="14" r="1.5" fill="\(color)"/>
    <circle cx="8" cy="18.5" r="1.5" fill="\(color)"/><circle cx="13" cy="18.5" r="1.5" fill="\(color)"/>
    """)
}
func restartIconColored(_ color: String) -> Node {
    svg("arrow.counterclockwise", 0, 0, 20, 20, """
    <path d="M5.2 6.2 A7.3 7.3 0 1 1 3.2 11.6" stroke="\(color)" stroke-width="2.2" stroke-linecap="round"/>
    <path d="M2.2 3.6 L7.4 3.2 L6.4 8.4 Z" fill="\(color)" stroke="\(color)" stroke-width="1" stroke-linejoin="round"/>
    """)
}
func placed(_ n: Node, _ x: Double, _ y: Double) -> Node { var n = n; n["x"] = x; n["y"] = y; return n }

// MARK: - v1 shared pieces

/// The hand landmarks the app draws over the camera: the product's own visual, reused as its illustration.
func handMotif(_ name: String, x: Double, y: Double, scale: Double, joint: Double = 4, bone: Double = 3, boneOpacity: Double = 0.75) -> Node {
    let raw: [String: (Double, Double)] = [
        "w": (120, 560), "t1": (88, 530), "t2": (66, 500), "t3": (54, 474), "t4": (46, 448),
        "i1": (98, 468), "i2": (92, 420), "i3": (89, 390), "i4": (87, 362),
        "m1": (121, 462), "m2": (121, 410), "m3": (122, 378), "m4": (123, 348),
        "r1": (143, 467), "r2": (150, 420), "r3": (154, 392), "r4": (157, 366),
        "l1": (162, 480), "l2": (174, 442), "l3": (181, 420), "l4": (187, 399),
    ]
    let j = raw.mapValues { (($0.0 - 40) * scale, ($0.1 - 342) * scale) }
    let chains = [["w", "t1", "t2", "t3", "t4"], ["w", "i1", "i2", "i3", "i4"], ["w", "m1", "m2", "m3", "m4"],
                  ["w", "r1", "r2", "r3", "r4"], ["w", "l1", "l2", "l3", "l4"], ["i1", "m1", "r1", "l1"]]
    var b = ""
    for c in chains {
        let d = c.enumerated().map { i, k in "\(i == 0 ? "M" : "L")\(j[k]!.0) \(j[k]!.1)" }.joined(separator: " ")
        b += "<path d=\"\(d)\" stroke=\"\(fgHex)\" stroke-opacity=\"\(boneOpacity)\" stroke-width=\"\(bone)\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/>"
    }
    for (_, p) in j.sorted(by: { $0.key < $1.key }) { b += "<circle cx=\"\(p.0)\" cy=\"\(p.1)\" r=\"\(joint)\" fill=\"\(accentHex)\"/>" }
    return svg(name, x, y, 155 * scale, 225 * scale, b)
}

/// Still frame of a reference video: a signer against a plain studio wall. Placeholder until partner footage exists (R1).
func signerStill(_ name: String, x: Double, y: Double, w: Double, h: Double, radius: Double) -> Node {
    let cx = w / 2
    let headR = h * 0.13
    return frame(name, x, y, w, h, fill: solid(RGB(r: 0.17, g: 0.18, b: 0.2)), radius: radius, clip: true, [
        svg("Signer", 0, 0, w, h, """
        <defs><radialGradient id="wall" cx="0.5" cy="0.35" r="0.8"><stop offset="0" stop-color="#3A3F47"/><stop offset="1" stop-color="#1E2126"/></radialGradient></defs>
        <rect width="\(w)" height="\(h)" fill="url(#wall)"/>
        <ellipse cx="\(cx)" cy="\(h * 0.36)" rx="\(headR * 0.82)" ry="\(headR)" fill="#14161A"/>
        <path d="M\(cx - w * 0.36) \(h) C\(cx - w * 0.34) \(h * 0.68) \(cx - w * 0.2) \(h * 0.56) \(cx) \(h * 0.55) C\(cx + w * 0.2) \(h * 0.56) \(cx + w * 0.34) \(h * 0.68) \(cx + w * 0.36) \(h) Z" fill="#14161A"/>
        <ellipse cx="\(cx - w * 0.16)" cy="\(h * 0.62)" rx="\(h * 0.06)" ry="\(h * 0.08)" fill="#14161A"/>
        <ellipse cx="\(cx + w * 0.17)" cy="\(h * 0.6)" rx="\(h * 0.06)" ry="\(h * 0.08)" fill="#14161A"/>
        """),
    ])
}

func pageDots(_ current: Int, count: Int, y: Double) -> Node {
    let gap = 8.0, d = 8.0, active = 22.0
    let total = Double(count - 1) * (d + gap) + active
    var x = 0.0
    var kids: [Node] = []
    for i in 0..<count {
        let w = i == current ? active : d
        kids.append(rect("Dot \(i + 1)", x, 0, w, d, fill: solid(fg, i == current ? 1 : 0.3), radius: d / 2))
        x += w + gap
    }
    return frame("Page indicator", (W - total) / 2, y, total, d, kids)
}

/// iOS 26 floating tab bar, after the "Examples/Tab Bar" frame in this file. The only glass outside the camera screens.
func tabBar(selected: Int) -> Node {
    let barW = 246.0, barH = 62.0, half = (barW - 8) / 2
    var kids: [Node] = [rect("Selected tab", 4 + Double(selected) * half, 4, half, barH - 8, fill: solid(fg, 0.14), radius: (barH - 8) / 2)]
    let items: [(String, Node)] = [
        ("Belajar", handRaisedIcon(0, 0, color: selected == 0 ? "#FFFFFF" : "#8E8E93")),
        ("Kemajuan", calendarIcon(selected == 1 ? "#FFFFFF" : "#8E8E93")),
    ]
    for (i, (label, icon)) in items.enumerated() {
        let colX = 4 + Double(i) * half
        let iw = icon["width"] as! Double
        kids.append(placed(icon, colX + (half - iw) / 2, 9))
        kids.append(text(label, tabLabel, x: colX, y: 37, opacity: i == selected ? 1 : 0.55, width: half, align: .center))
    }
    return frame("Tab bar", 20, H - 34 - barH + 12, barW, barH, fill: solid(RGB(r: 0.16, g: 0.16, b: 0.17), 0.72), radius: barH / 2,
                 effects: [["type": "BACKGROUND_BLUR", "radius": 24, "visible": true]], strokes: solid(fg, 0.1), strokeWeight: 1, kids)
}

func screen(_ name: String, _ children: [Node]) -> Node {
    frame(name, 0, 0, W, H, fill: solid(bg), clip: true, (lightMode ? [paperDots()] : []) + children + [statusBar(), homeIndicator()])
}

/// Grouped list section: optional header, rows on a surface, optional footer. Returns the node and its height.
struct Row { let title: String; var value: String? = nil; var toggle: Bool? = nil; var chevron = false; var subtitle: String? = nil }
func groupedSection(_ name: String, y: Double, header: String?, rows: [Row], footer: String? = nil) -> (Node, Double) {
    var kids: [Node] = []
    var cy = 0.0
    if let h = header { kids.append(text(h, footnote.with(.semibold), x: 16, y: 0, opacity: secondaryOpacity)); cy = 26 }
    var rowNodes: [Node] = []
    var ry = 0.0
    for (i, r) in rows.enumerated() {
        let h = r.subtitle == nil ? rowH : 64
        var rk: [Node] = []
        if let sub = r.subtitle {
            rk.append(text(r.title, body, x: 16, y: 10))
            rk.append(text(sub, footnote, x: 16, y: 34, opacity: secondaryOpacity))
        } else {
            rk.append(text(r.title, body, x: 16, y: (h - 22) / 2))
        }
        var right = contentW - 16
        if r.chevron { right -= 8; rk.append(placed(chevronRight(), right, (h - 14) / 2)); right -= 10 }
        if let v = r.value { let vw = measure(v, body); rk.append(text(v, body, x: right - vw - 1, y: (h - 22) / 2, opacity: secondaryOpacity)) }
        if let on = r.toggle {
            let tw = 51.0, th = 31.0
            rk.append(frame("Toggle \(on ? "on" : "off")", right - tw, (h - th) / 2, tw, th, fill: on ? solid(accent) : solid(RGB(r: 0.47, g: 0.47, b: 0.5), 0.32), radius: th / 2, [
                rect("Knob", on ? tw - 29 : 2, 2, 27, 27, fill: solid(white), radius: 13.5,
                     effects: [["type": "DROP_SHADOW", "color": ["r": 0, "g": 0, "b": 0, "a": 0.15], "offset": ["x": 0, "y": 3], "radius": 8, "spread": 0, "visible": true, "blendMode": "NORMAL"]]),
            ]))
        }
        if i < rows.count - 1 { rk.append(rect("Separator", 16, h - 0.5, contentW - 16, 0.5, fill: solid(fg, 0.12))) }
        rowNodes.append(frame("Row – \(r.title)", 0, ry, contentW, h, rk))
        ry += h
    }
    kids.append(frame("Rows", 0, cy, contentW, ry, fill: solid(surfaceC), radius: 18, clip: true, rowNodes))
    cy += ry
    if let f = footer {
        let (fn, fh) = textBlock(f, footnote, x: 16, y: cy + 8, width: contentW - 32, opacity: secondaryOpacity)
        kids.append(fn); cy += 8 + fh
    }
    return (frame(name, side, y, contentW, cy, kids), cy)
}

func navBack(_ label: String) -> Node {
    if lightMode { return glassSymbol("Back – \(label)", .chevronLeft, x: 16, y: 60) }
    return frame("Back – \(label)", 8, 62, 120, 44, [
        placed(chevronLeft(), 10, 12),
        text(label, body, x: 28, y: 11),
    ])
}

// MARK: - 1 Welcome

func welcomeScreen() -> Node {
    let (headlineNode, hh) = textBlock("Belajar BISINDO, satu kalimat setiap hari.", largeTitle, x: side, y: 520, width: contentW)
    let (bodyNode, _) = textBlock("Latihan bahasa isyarat untuk Anda yang ingin bercakap dengan keluarga, teman, atau rekan kerja Tuli.", body, x: side, y: 520 + hh + 12, width: contentW, opacity: secondaryOpacity)
    return screen("01 Welcome", [
        handMotif("Hand landmarks", x: (W - 155 * 1.7) / 2 + 6, y: 100, scale: 1.7, joint: 6, bone: 4, boneOpacity: 0.85),
        headlineNode, bodyNode,
        pageDots(0, count: 3, y: 752),
        capsuleButton("Mulai", x: side, y: 782, w: contentW),
    ])
}

// MARK: - 2 How it works

func howItWorksScreen() -> Node {
    var kids: [Node] = [text("Cara kerjanya", title1.with(headingWeight), x: side, y: 82)]
    // The real loop has four steps, teaching included; the visuals are the app's own controls.
    let steps: [(String, String, Node)] = [
        ("Lihat contohnya", "Video dari pengisyarat Tuli, bisa diputar lambat.",
         frame("Visual", 0, 0, 64, 64, [signerStill("Video still", x: 0, y: 0, w: 64, h: 64, radius: 14), placed(playIcon(16), 24, 24)])),
        ("Ajari aplikasinya", "Rekam isyarat itu 3 sampai 5 kali, cukup sekali per isyarat.",
         frame("Visual", 0, 0, 64, 64, fill: solid(surfaceC), radius: 14, [
            svg("Record", 12, 12, 40, 40, "<circle cx=\"20\" cy=\"20\" r=\"18.5\" stroke=\"\(fgHex)\" stroke-opacity=\"0.8\" stroke-width=\"2.5\"/><circle cx=\"20\" cy=\"20\" r=\"14\" fill=\"#FF453A\"/>")])),
        ("Peragakan di depan kamera", "Isyarat ditandai satu per satu, urut sesuai kalimat.",
         frame("Visual", 0, 0, 64, 64, fill: solid(surfaceC), radius: 14, [handMotif("Hand", x: 13, y: 6, scale: 0.24, joint: 1.6, bone: 1.4)])),
        ("Tahan sampai tercentang", "Sekitar setengah detik, lalu lanjut ke kata berikutnya.",
         frame("Visual", 0, 0, 64, 64, [placed(holdRing(progress: 0.65, x: 0, y: 0), -2, -2)])),
    ]
    var y = 150.0
    for (i, (t, d, visual)) in steps.enumerated() {
        let tx = 64 + 16.0, tw = contentW - tx
        let (dn, dh) = textBlock(d, subheadline, x: tx, y: 24, width: tw, opacity: secondaryOpacity)
        let h = max(64, 24 + dh)
        kids.append(frame("Step \(i + 1) – \(t)", side, y, contentW, h, [visual, text(t, headline, x: tx, y: 0), dn]))
        if i < steps.count - 1 { kids.append(rect("Connector", side + 31, y + 68, 2, 20, fill: solid(fg, 0.16), radius: 1)) }
        y += 92
    }
    // A different shape for a different kind of fact: what the app does not do.
    y += 8
    let (p1, p1h) = textBlock("Semua diproses di iPhone ini. Video kamera tidak pernah disimpan atau dikirim.", subheadline, x: 40, y: 0, width: contentW - 40)
    let (p2, p2h) = textBlock("Isyarat memeriksa apakah gerakan Anda konsisten dengan rekaman Anda sendiri, bukan menilai benar atau salah. Tetap belajar dari orang Tuli.", footnote, x: 40, y: p1h + 8, width: contentW - 40, opacity: secondaryOpacity)
    kids.append(rect("Divider", side, y, contentW, 0.5, fill: solid(fg, 0.16)))
    kids.append(frame("Privacy and limits", side, y + 20, contentW, p1h + 8 + p2h, [placed(phoneLockIcon(), 0, 0), p1, p2]))
    kids.append(pageDots(1, count: 3, y: 752))
    kids.append(capsuleButton("Lanjut", x: side, y: 782, w: contentW))
    return screen("02 How it works", kids)
}

// MARK: - 3 Camera access

func cameraAccessScreen() -> Node {
    var kids: [Node] = [
        frame("Camera mark", side, 104, 64, 64, fill: solid(surfaceC), radius: 18, [placed(cameraIcon(size: 34), 15, 15)]),
    ]
    let (t, th) = textBlock("Isyarat perlu kamera depan", title1.with(headingWeight), x: side, y: 192, width: contentW)
    let (b, bh) = textBlock("Kamera dipakai untuk melihat posisi tangan Anda saat berisyarat. Izinkan sekali, lalu Anda bisa langsung latihan.", body, x: side, y: 192 + th + 10, width: contentW, opacity: secondaryOpacity)
    kids += [t, b]
    var y = 192 + th + 10 + bh + 36
    let facts: [(Node, String, String)] = [
        (phoneLockIcon(), "Tetap di iPhone ini", "Video tidak direkam, tidak disimpan, dan tidak dikirim ke mana pun."),
        (handPointsIcon(), "Hanya titik tangan dan wajah", "Yang dibaca: 21 titik di tiap tangan dan letak wajah Anda."),
        (sunIcon(), "Cari tempat yang terang", "Tangan lebih mudah terbaca dengan cahaya dari depan, bukan dari belakang."),
    ]
    for (icon, title, desc) in facts {
        let (dn, dh) = textBlock(desc, subheadline, x: 40, y: 24, width: contentW - 40, opacity: secondaryOpacity)
        kids.append(frame("Fact – \(title)", side, y, contentW, 24 + dh, [placed(icon, 0, 0), text(title, headline, x: 40, y: 0), dn]))
        y += 24 + dh + 24
    }
    kids.append(pageDots(2, count: 3, y: 700))
    kids.append(capsuleButton("Izinkan kamera", x: side, y: 730, w: contentW))
    kids.append(lightMode ? glassButton("Nanti saja", x: (W - 140) / 2, y: 792, w: 140, h: 44, tint: .clear)
                          : text("Nanti saja", headline.with(.regular), x: 0, y: 794, opacity: 0.8, width: W, align: .center))
    return screen("03 Camera access", kids)
}

// MARK: - Lesson top bar (Practice, Teach, Complete, Camera blocked): close, then where you are

func lessonTopBar(_ title: String, _ subtitle: String) -> Node {
    frame("Lesson bar", 20, 66, 362, 44, [
        lightMode ? glassSymbol("Close", .xmark, x: 0, y: 0)
                  : frame("Close", 0, 0, 44, 44, fill: solid(black, 0.4), radius: 22, strokes: solid(fg, 0.12), strokeWeight: 1, [placed(xmark(), 15, 15)]),
        text(title, headline, x: 56, y: 2),
        text(subtitle, footnote, x: 56, y: 24, opacity: 0.7),
    ])
}

// MARK: - 4 Camera blocked

func cameraBlockedScreen() -> Node {
    var kids: [Node] = [lessonTopBar("Perkenalan", "Pelajaran 1 dari 3")]
    let midY = 250.0
    kids.append(frame("Mark", (W - 80) / 2, midY, 80, 80, fill: solid(surfaceC), radius: 40, [placed(cameraIcon(slash: true, size: 36), 22, 22)]))
    var y = midY + 80 + 24
    let (t, th) = textBlock("Kamera belum diizinkan", title2.with(headingWeight), x: side, y: y, width: contentW, align: .center)
    y += th + 8
    let (b, bh) = textBlock("Tanpa kamera, Isyarat tidak bisa melihat tangan Anda. Izinkan akses di Pengaturan, lalu kembali ke sini.", body, x: side + 8, y: y, width: contentW - 16, opacity: secondaryOpacity, align: .center)
    y += bh + 24
    kids += [t, b]
    let path = "Pengaturan  ›  Isyarat  ›  Kamera"
    kids.append(frame("Settings path", side, y, contentW, 48, fill: solid(surfaceC), radius: 14, [
        text(path, subheadline.with(.medium), x: 0, y: 14, width: contentW, align: .center),
    ]))
    kids.append(text("Halaman ini memeriksa lagi saat Anda kembali.", footnote, x: 0, y: 722, opacity: secondaryOpacity, width: W, align: .center))
    kids.append(capsuleButton("Buka Pengaturan", x: side, y: 750, w: contentW))
    return screen("04 Camera blocked", kids)
}

// MARK: - Course content (draft until reviewed with the Deaf-led partner)

struct LessonInfo { let title: String; let signs: Int; let done: Bool }
let unitPerkenalan: [LessonInfo] = [
    LessonInfo(title: "Halo, saya senang bertemu kamu.", signs: 5, done: true),
    LessonInfo(title: "Siapa nama kamu?", signs: 3, done: false),
    LessonInfo(title: "Sampai jumpa besok.", signs: 3, done: false),
]
let otherUnits: [(String, Int)] = [("Keluarga", 3), ("Angka 1–10", 3), ("Sehari-hari", 3)]

// MARK: - 5 Home

func homeScreen() -> Node {
    var kids: [Node] = [
        text("Belajar", largeTitle, x: side, y: 108),
        circleButton("Settings", x: W - side - 44, y: 62, glyph: gearIcon()),
    ]
    // The one decision on this screen: keep going. So the next lesson leads, with the only accent button.
    let cardY = 166.0, cp = 18.0, cw = contentW - cp * 2
    let (lt, lth) = textBlock("Siapa nama kamu?", title2.with(headingWeight), x: cp, y: cp + 22, width: cw)
    var cy = cp + 22 + lth + 4
    let meta = text("Perkenalan · Pelajaran 2 · 3 isyarat, 2 baru", footnote, x: cp, y: cy, opacity: secondaryOpacity)
    cy += 18 + 16
    let btn = capsuleButton("Lanjutkan", x: cp, y: cy, w: cw, h: 48)
    cy += 48 + cp
    kids.append(frame("Continue card", side, cardY, contentW, cy, fill: solid(surfaceC), radius: 22, [
        text("Berikutnya", footnote.with(.semibold), x: cp, y: cp, opacity: secondaryOpacity),
        lt, meta, btn,
    ]))
    var y = cardY + cy + 28

    // Streak: this week's practice days, read at a glance.
    let days = ["Sen", "Sel", "Rab", "Kam", "Jum", "Sab", "Min"]
    let practised: Set<Int> = [2, 3, 4], today = 4
    var dayNodes: [Node] = []
    let colW = contentW / 7
    for (i, d) in days.enumerated() {
        let done = practised.contains(i)
        var dot: [Node] = [rect("Day", 0, 0, 30, 30, fill: done ? solid(fg, 0.9) : solid(fg, 0.08), radius: 15,
                                strokes: i == today ? solid(white) : [], strokeWeight: i == today ? 2 : 0)]
        if done { dot.append(placed(checkmarkIcon("checkmark", 0, 0, size: 18, stroke: 2.6, color: "#000000"), 6, 6)) }
        dayNodes.append(frame("\(d)\(done ? " – practised" : "")", Double(i) * colW, 24, colW, 52, [
            frame("Mark", (colW - 30) / 2, 0, 30, 30, dot),
            text(d, caption2, x: 0, y: 36, opacity: i == today ? 1 : secondaryOpacity, width: colW, align: .center),
        ]))
    }
    kids.append(frame("This week", side, y, contentW, 76, [
        text("Minggu ini", headline, x: 0, y: 0),
        text("3 hari berturut-turut", subheadline, x: contentW - measure("3 hari berturut-turut", subheadline) - 1, y: 1, opacity: secondaryOpacity),
    ] + dayNodes))
    y += 76 + 28

    // Units: the current one open with its lessons, the rest closed.
    kids.append(text("Unit", headline, x: side, y: y))
    y += 30
    var rows: [Node] = []
    var ry = 0.0
    rows.append(frame("Unit 1 – Perkenalan", 0, 0, contentW, 56, [
        text("Perkenalan", headline, x: 16, y: 9),
        text("1 dari 3 pelajaran", footnote, x: 16, y: 31, opacity: secondaryOpacity),
        frame("Progress", contentW - 16 - 64, 25, 64, 5, fill: solid(fg, 0.12), radius: 2.5, [rect("Done", 0, 0, 64 / 3, 5, fill: solid(accent), radius: 2.5)]),
    ]))
    ry = 56
    for (i, l) in unitPerkenalan.enumerated() {
        let current = i == 1
        var lk: [Node] = [rect("Separator", 16, 0, contentW - 16, 0.5, fill: solid(fg, 0.1))]
        let mark: Node = l.done
            ? frame("Done", 16, 13, 24, 24, fill: solid(accent), radius: 12, [placed(checkmarkIcon("checkmark", 0, 0, size: 16, stroke: 2.4, color: "#000000"), 4, 4)])
            : frame("Number", 16, 13, 24, 24, fill: solid(fg, current ? 0.9 : 0.1), radius: 12, [
                text("\(i + 1)", Style(size: 13, weight: .semibold, lineHeight: 18, tracking: 0, rounded: true), x: 0, y: 3, color: current ? black : white, opacity: current ? 1 : secondaryOpacity, width: 24, align: .center)])
        lk.append(mark)
        lk.append(text(l.title, subheadline.with(current ? .semibold : .regular), x: 52, y: 15, opacity: l.done || current ? 1 : 0.75))
        lk.append(placed(chevronRight(), contentW - 24, 18))
        rows.append(frame("Lesson \(i + 1)", 0, ry, contentW, 50, lk))
        ry += 50
    }
    kids.append(frame("Unit Perkenalan", side, y, contentW, ry, fill: solid(surfaceC), radius: 18, clip: true, rows))
    y += ry + 10
    for (n, (name, count)) in otherUnits.enumerated() {
        kids.append(frame("Unit \(n + 2) – \(name)", side, y, contentW, 56, fill: solid(surfaceC), radius: 18, [
            text(name, headline, x: 16, y: 9),
            text("\(count) pelajaran", footnote, x: 16, y: 31, opacity: secondaryOpacity),
            placed(chevronRight(), contentW - 24, 21),
        ]))
        y += 56 + 10
    }
    // Content scrolls under the floating tab bar; this fade keeps the bar legible over it.
    kids.append(svg("Tab bar fade", 0, H - 150, W, 150, "<defs><linearGradient id=\"f\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\"><stop offset=\"0\" stop-color=\"#000\" stop-opacity=\"0\"/><stop offset=\"0.6\" stop-color=\"#000\" stop-opacity=\"0.9\"/></linearGradient></defs><rect width=\"\(W)\" height=\"150\" fill=\"url(#f)\"/>"))
    kids.append(tabBar(selected: 0))
    return screen("05 Home", kids)
}

// MARK: - 6 Lesson detail

func lessonDetailScreen() -> Node {
    var kids: [Node] = [navBack("Belajar")]
    kids.append(text("Perkenalan · Pelajaran 2 dari 3", footnote.with(.semibold), x: side, y: 118, opacity: secondaryOpacity))
    let (t, th) = textBlock("Siapa nama kamu?", largeTitle, x: side, y: 140, width: contentW)
    kids.append(t)
    var y = 140 + th + 10
    let (s, sh) = textBlock("Dua isyarat baru perlu diajarkan dulu. Isyarat Kamu sudah Anda rekam di Pelajaran 1.", subheadline, x: side, y: y, width: contentW, opacity: secondaryOpacity)
    kids.append(s)
    y += sh + 28
    kids.append(text("Isyarat dalam kalimat ini", footnote.with(.semibold), x: side + 16, y: y, opacity: secondaryOpacity))
    y += 26
    let signs: [(String, Int)] = [("Siapa", 0), ("Nama", 0), ("Kamu", 5)]
    var rows: [Node] = []
    for (i, (w, n)) in signs.enumerated() {
        let taught = n >= 3
        var rk: [Node] = [signerStill("Thumbnail", x: 12, y: 12, w: 56, h: 56, radius: 12), placed(playIcon(12), 34, 34)]
        rk.append(text(w, headline, x: 84, y: 17))
        if taught {
            rk.append(placed(checkmarkIcon("checkmark", 0, 0, size: 16, stroke: 2.4, color: accentHex), 84, 41))
            rk.append(text("Sudah diajarkan · \(n) rekaman", footnote, x: 104, y: 41, opacity: secondaryOpacity))
        } else {
            rk.append(text("Belum diajarkan · 0 dari 3 rekaman", footnote, x: 84, y: 41, opacity: secondaryOpacity))
        }
        rk.append(placed(chevronRight(), contentW - 24, 33))
        if i < signs.count - 1 { rk.append(rect("Separator", 84, 79.5, contentW - 84, 0.5, fill: solid(fg, 0.12))) }
        rows.append(frame("Sign \(i + 1) – \(w)", 0, Double(i) * 80, contentW, 80, rk))
    }
    kids.append(frame("Signs", side, y, contentW, 240, fill: solid(surfaceC), radius: 18, clip: true, rows))
    y += 240 + 10
    kids.append(text("Ketuk isyarat untuk melihat videonya.", footnote, x: side + 16, y: y, opacity: secondaryOpacity))
    kids.append(text("Sekitar 1 menit, lalu latihan terbuka.", footnote, x: 0, y: 756, opacity: secondaryOpacity, width: W, align: .center))
    kids.append(capsuleButton("Ajarkan 2 isyarat", x: side, y: 782, w: contentW))
    return screen("06 Lesson detail", kids)
}

// MARK: - 7 Sign reference (sheet over Practice)

func signReferenceScreen() -> Node {
    let under = dark { practiceScreen(name: "Practice (behind)", step: 2, progress: 0, status: "Terbaca: Saya", v1: true) }
    let sheetY = 64.0, sp = 20.0, sw = W - sp * 2
    var sk: [Node] = [rect("Grabber", (W - 36) / 2, 6, 36, 5, fill: solid(fg, 0.3), radius: 2.5)]
    sk.append(text("Senang", title1.with(headingWeight), x: sp, y: 26))
    sk.append(text("Isyarat 3 dari 5 · Perkenalan", footnote, x: sp, y: 62, opacity: secondaryOpacity))
    sk.append(lightMode ? glassSymbol("Close", .xmark, x: W - sp - 44, y: 20)
                        : circleButton("Close", x: W - sp - 32, y: 26, d: 32, glyph: placed(xmark(), 0, 0)))
    var y = 96.0
    let vh = 300.0
    sk.append(frame("Reference video", sp, y, sw, vh, [
        signerStill("Video", x: 0, y: 0, w: sw, h: vh, radius: 18),
        frame("Scrubber", 14, vh - 18, sw - 28, 4, fill: solid(white, 0.25), radius: 2, [rect("Played", 0, 0, (sw - 28) * 0.4, 4, fill: solid(white), radius: 2)]),
        lightMode ? glassSymbol("Pause", .pauseFill, x: 10, y: vh - 66, d: 40) : dark { circleButton("Pause", x: 12, y: vh - 62, d: 36, glyph: svg("pause.fill", 0, 0, 12, 14, "<rect x=\"0\" y=\"0\" width=\"4\" height=\"14\" rx=\"1\" fill=\"#FFFFFF\"/><rect x=\"8\" y=\"0\" width=\"4\" height=\"14\" rx=\"1\" fill=\"#FFFFFF\"/>")) },
    ]))
    y += vh + 12
    // Speed: normal or half speed.
    let segW = sw, segH = 34.0, half = (segW - 4) / 2
    sk.append(frame("Speed", sp, y, segW, segH, fill: lightMode ? solid(ink, 0.06) : solid(RGB(r: 0.46, g: 0.46, b: 0.5), 0.24), radius: segH / 2, [
        rect("Selected", 2, 2, half, segH - 4, fill: lightMode ? solid(white) : solid(RGB(r: 0.39, g: 0.39, b: 0.4)), radius: (segH - 4) / 2),
        text("Normal", footnote.with(.semibold), x: 2, y: 8, width: half, align: .center),
        text("Lambat 0,5×", footnote.with(.medium), x: 2 + half, y: 8, width: half, align: .center),
    ]))
    y += segH + 10
    sk.append(text("Diperagakan oleh [nama pengisyarat Tuli]", caption, x: sp, y: y, opacity: secondaryOpacity))
    y += 16 + 22
    // Tips (R11). Bracketed copy is a placeholder: the wording comes from the Deaf-led partner, not from us.
    let tips = [("Bentuk tangan", "[Satu kalimat tentang bentuk tangan, dari mitra Tuli]"),
                ("Letak", "[Di mana tangan berada terhadap tubuh]"),
                ("Gerakan", "[Arah dan jumlah gerakan]")]
    for (label, tip) in tips {
        sk.append(text(label, footnote.with(.semibold), x: sp, y: y, opacity: secondaryOpacity))
        let (tn, th) = textBlock(tip, subheadline, x: sp + 112, y: y - 1, width: sw - 112, opacity: 0.85)
        sk.append(tn)
        y += th + 14
    }
    sk.append(capsuleButton("Rekam ulang isyarat ini", x: sp, y: H - sheetY - 34 - 52 - 8, w: sw, primary: false, icon: recordIcon()))
    return frame("07 Sign reference", 0, 0, W, H, fill: solid(black), clip: true, [
        under,
        rect("Dimming", 0, 0, W, H, fill: solid(black, 0.5)),
        frame("Sheet", 0, sheetY, W, H - sheetY + 40, fill: solid(lightMode ? paper : surface), radius: 38, clip: true, sk),
        dark { statusBar() }, homeIndicator(),
    ])
}

// MARK: - 11 Progress

func progressScreen() -> Node {
    var kids: [Node] = [text("Kemajuan", largeTitle, x: side, y: 108)]
    var y = 166.0
    kids.append(text("3 hari berturut-turut", title2.with(headingWeight), x: side, y: y))
    kids.append(text("Terakhir latihan hari ini, 4 Desember", subheadline, x: side, y: y + 32, opacity: secondaryOpacity))
    y += 72
    // December 2026 starts on a Tuesday; weeks start on Monday (Senin).
    let cp = 14.0, cw = contentW - cp * 2, col = cw / 7, cellH = 40.0
    var ck: [Node] = [text("Desember 2026", headline, x: cp, y: cp)]
    for (i, d) in ["Sen", "Sel", "Rab", "Kam", "Jum", "Sab", "Min"].enumerated() {
        ck.append(text(d, caption2.with(.semibold), x: cp + Double(i) * col, y: cp + 34, opacity: secondaryOpacity, width: col, align: .center))
    }
    let practised: Set<Int> = [2, 3, 4], today = 4
    let numStyle = Style(size: 15, weight: .regular, lineHeight: 20, tracking: -0.23, rounded: false)
    for day in 1...31 {
        let idx = day + 0 // Dec 1 sits in column 1 (Tuesday)
        let c = idx % 7, r = idx / 7
        let x = cp + Double(c) * col, cy = cp + 56 + Double(r) * cellH
        let done = practised.contains(day), future = day > today
        var cell: [Node] = []
        if done { cell.append(rect("Practised", (col - 34) / 2, 3, 34, 34, fill: solid(accent), radius: 17)) }
        cell.append(text("\(day)", numStyle.with(done ? .semibold : .regular), x: 0, y: 10, color: done ? black : white, opacity: future ? 0.3 : (done ? 1 : 0.8), width: col, align: .center))
        ck.append(frame("\(day) Des\(done ? " – practised" : "")", x, cy, col, cellH, cell))
    }
    let calH = cp + 56 + 5 * cellH + cp
    kids.append(frame("Calendar", side, y, contentW, calH, fill: solid(surfaceC), radius: 22, ck))
    y += calH + 28
    // Totals as rows, not tiles: two have a target to grow toward, one is a plain count.
    var rows: [Node] = []
    let stats: [(String, String, Double?)] = [("Pelajaran selesai", "1 dari 12", 1.0 / 12), ("Isyarat dipelajari", "5 dari 50", 5.0 / 50), ("Waktu latihan minggu ini", "24 menit", nil)]
    var ry = 0.0
    for (i, (label, value, frac)) in stats.enumerated() {
        let h = frac == nil ? 50.0 : 64
        var rk: [Node] = [text(label, body, x: 16, y: 14), text(value, body.with(.semibold), x: contentW - 16 - measure(value, body.with(.semibold)) - 1, y: 14)]
        if let f = frac {
            rk.append(frame("Bar", 16, 46, contentW - 32, 4, fill: solid(fg, 0.12), radius: 2, [rect("Filled", 0, 0, max(6, (contentW - 32) * f), 4, fill: solid(fg, 0.85), radius: 2)]))
        }
        if i < stats.count - 1 { rk.append(rect("Separator", 16, h - 0.5, contentW - 16, 0.5, fill: solid(fg, 0.12))) }
        rows.append(frame(label, 0, ry, contentW, h, rk))
        ry += h
    }
    kids.append(frame("Totals", side, y, contentW, ry, fill: solid(surfaceC), radius: 18, clip: true, rows))
    kids.append(tabBar(selected: 1))
    return screen("11 Progress", kids)
}

// MARK: - 12 Settings

func settingsScreen() -> Node {
    var kids: [Node] = [navBack("Belajar"), text("Pengaturan", largeTitle, x: side, y: 108)]
    var y = 166.0
    let sections: [(String?, [Row], String?)] = [
        ("Latihan", [Row(title: "Kerangka tangan", toggle: true), Row(title: "Getaran saat tercentang", toggle: true),
                     Row(title: "Lama tahan", value: "Normal", chevron: true)],
         "Kerangka tangan menampilkan titik yang dibaca kamera."),
        (nil, [Row(title: "Pengingat harian", toggle: false)], nil),
        ("Rekaman", [Row(title: "Kelola rekaman", chevron: true, subtitle: "6 isyarat · 30 rekaman")],
         "Rekaman dan video kamera tidak pernah meninggalkan iPhone ini."),
        ("Tentang", [Row(title: "Tentang BISINDO", chevron: true), Row(title: "Pengisyarat dan kredit video", chevron: true),
                     Row(title: "Versi", value: "1.0")], nil),
    ]
    for (i, (h, rows, f)) in sections.enumerated() {
        let (n, nh) = groupedSection("Section \(i + 1)", y: y, header: h, rows: rows, footer: f)
        kids.append(n)
        y += nh + 24
    }
    return screen("12 Settings", kids)
}

// MARK: - v2 "paper" direction (after the user's three references)
// 1. Newspaper stack: light paper ground with a faint dot grid, content as physical paper objects stacked
//    down the screen, a pill picker on top, a dark pill tab bar bottom-left and a white round button bottom-right.
// 2. Bubble wrap: the streak is a sheet of bubbles, one per day; a practised day is a popped bubble.
// 3. Frosted pocket: sign cards tucked into frosted sleeves in a carousel (Lesson detail).
// Accent stays "done": the joints of the hand drawing and the done mark. Primary buttons are ink.

let serifTitle = Style(size: 27, weight: .bold, lineHeight: 31, tracking: -0.2, rounded: false, serif: true)
let serifWord = Style(size: 40, weight: .bold, lineHeight: 44, tracking: -0.4, rounded: false, serif: true)
let displayLight = Style(size: 24, weight: .regular, lineHeight: 30, tracking: -0.7, rounded: false)
let titleRegular = Style(size: 34, weight: .regular, lineHeight: 40, tracking: -1.0, rounded: false)

func softShadow(_ a: Double = 0.08, y: Double = 6, r: Double = 18) -> [[String: Any]] {
    [["type": "DROP_SHADOW", "color": ["r": 0, "g": 0, "b": 0, "a": a], "offset": ["x": 0, "y": y], "radius": r, "spread": 0, "visible": true, "blendMode": "NORMAL"],
     ["type": "DROP_SHADOW", "color": ["r": 0, "g": 0, "b": 0, "a": a * 0.6], "offset": ["x": 0, "y": 1], "radius": 2, "spread": 0, "visible": true, "blendMode": "NORMAL"]]
}

/// The faint dot grid of reference 1, as one path so it stays one layer.
func paperDots() -> Node {
    var d = ""
    var y = 9.0
    while y < H { var x = 9.0; while x < W { d += "M\(x - 0.8) \(y) a0.8 0.8 0 1 0 1.6 0 a0.8 0.8 0 1 0 -1.6 0 "; x += 18 }; y += 18 }
    return svg("Dot grid", 0, 0, W, H, "<path d=\"\(d)\" fill=\"#000000\" fill-opacity=\"0.07\"/>")
}

func bubblesIcon(_ color: String) -> Node {
    var b = ""
    for r in 0..<3 { for c in 0..<3 { b += "<circle cx=\"\(5 + Double(c) * 7)\" cy=\"\(5 + Double(r) * 7)\" r=\"2.4\" fill=\"\(color)\"/>" } }
    return svg("bubbles", 0, 0, 24, 24, b)
}

/// Dark pill with the two tabs (dot under the current one), and a white round Settings button: reference 1's bottom bar.
func tabBarV2(selected: Int) -> Node {
    let pillW = 198.0, h = 56.0, y = H - 34 - h - 6
    var kids: [Node] = []
    func c(_ i: Int) -> String { selected == i ? "#FFFFFF" : "#7C7C7C" }
    let icons: [Node] = [handRaisedIcon(0, 0, color: c(0)), placed(restartIconColored(c(1)), 0, 0), bubblesIcon(c(2))]
    for (i, ic) in icons.enumerated() {
        let cx = 22 + Double(i) * 66
        let iw = ic["width"] as! Double, ih = ic["height"] as! Double
        kids.append(placed(ic, cx + (22 - iw) / 2, (h - ih) / 2 - 3))
        if i == selected { kids.append(rect("Current", cx + 9, h - 12, 4, 4, fill: solid(white), radius: 2)) }
    }
    return frame("Bottom bar", 0, y, W, h, [
        frame("Tabs – \(["Belajar", "Ulang", "Kemajuan"][selected])", 20, 0, pillW, h, fill: solid(ink), radius: h / 2, effects: softShadow(0.18, y: 8, r: 20), kids),
        glassSymbol("Settings", .gearshape, x: W - 20 - h, y: 0, d: h),
    ])
}

/// A printed lesson card: one sheet of the stack on Home.
func lessonCard(_ n: Int, unit: String, sentence: String, signs: [String], state: String, x: Double, y: Double, w: Double = 310) -> Node {
    let p = 18.0, cw = w - p * 2
    var kids: [Node] = [
        text("\(unit) · Pelajaran \(n)", caption.with(.semibold), x: p, y: 16, opacity: 0.55),
    ]
    switch state {
    case "done":
        kids.append(frame("Done", w - p - 74, 12, 74, 24, fill: solid(accent), radius: 12, [
            placed(checkmarkIcon("checkmark", 0, 0, size: 14, stroke: 2.4, color: "#000000"), 9, 5),
            text("Selesai", caption.with(.semibold), x: 26, y: 4, color: black)]))
    default:
        let t = "\(signs.count) isyarat"
        kids.append(text(t, caption, x: w - p - measure(t, caption) - 1, y: 16, opacity: 0.55))
    }
    kids.append(rect("Rule", p, 42, cw, 1, fill: solid(ink, 0.85)))
    kids.append(rect("Rule thin", p, 45, cw, 0.5, fill: solid(ink, 0.5)))
    let (sn, sh) = textBlock(sentence, serifTitle, x: p, y: 56, width: cw - (state == "current" ? 0 : 0))
    kids.append(sn)
    var y = 56 + sh + 10
    kids.append(text(signs.joined(separator: "  ·  "), footnote, x: p, y: y, opacity: 0.55))
    y += 18 + 14
    if state == "current" {
        kids.append(glassButton("Lanjutkan", x: p, y: y - 2, w: 132, h: 44))
        kids.append(handMotif("Hand", x: w - p - 155 * 0.38, y: y - 34, scale: 0.38, joint: 2.6, bone: 1.8, boneOpacity: 0.9))
        y += 40 + 18
    } else {
        y += 6
    }
    return frame("Lesson card \(n) – \(state)", x, 0, w, y, fill: solid(white), radius: 6, effects: softShadow(0.09, y: 10, r: 26), kids)
}

func placedAt(_ n: Node, y: Double) -> Node { var n = n; n["y"] = y; return n }

// MARK: - v2 Home

func homeV2() -> Node {
    var kids: [Node] = []
    // Unit picker: a wheel in a pill, the previous unit rolling off the top (reference 1's date pill).
    kids.append(frame("Unit picker", 20, 64, W - 40, 72, fill: solid(white, 0.7), radius: 26, clip: true, effects: softShadow(0.05, y: 4, r: 14), strokes: solid(ink, 0.06), strokeWeight: 1, [
        text("Unit 2 · Keluarga", subheadline, x: 18, y: 9, opacity: 0.25),
        text("Unit 1 · Perkenalan", displayLight, x: 18, y: 31),
        placed(strokeIcon("chevron.up.chevron.down", 12, 18, width: 1.8, "M2 6 L6 2 L10 6 M2 12 L6 16 L10 12"), W - 40 - 30, 27),
    ]))
    kids.append(text("3 hari berturut-turut · terakhir latihan hari ini", caption, x: 0, y: 148, opacity: 0.5, width: W, align: .center))
    // The stack: done lesson tucked under, the next lesson fully out, later ones peeking below.
    let cx = (W - 310) / 2
    let c1 = lessonCard(1, unit: "Perkenalan", sentence: "Halo, saya senang bertemu kamu.", signs: ["Halo", "Saya", "Senang", "Bertemu", "Kamu"], state: "done", x: cx, y: 0)
    let c2 = lessonCard(2, unit: "Perkenalan", sentence: "Siapa nama kamu?", signs: ["Siapa", "Nama", "Kamu"], state: "current", x: cx, y: 0)
    let c3 = lessonCard(3, unit: "Perkenalan", sentence: "Sampai jumpa besok.", signs: ["Sampai", "Jumpa", "Besok"], state: "next", x: cx, y: 0)
    let c4 = lessonCard(1, unit: "Keluarga", sentence: "Ini ibu saya.", signs: ["Ini", "Ibu", "Saya"], state: "next", x: cx, y: 0)
    var y = 180.0
    kids.append(placedAt(c1, y: y)); y += 90
    kids.append(placedAt(c2, y: y)); y += (c2["height"] as! Double) + 12
    kids.append(placedAt(c3, y: y)); y += 92
    kids.append(placedAt(c4, y: y))
    kids.append(svg("Fade", 0, H - 190, W, 190, "<defs><linearGradient id=\"f\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\"><stop offset=\"0\" stop-color=\"#F3F3F1\" stop-opacity=\"0\"/><stop offset=\"0.55\" stop-color=\"#F3F3F1\" stop-opacity=\"0.95\"/></linearGradient></defs><rect width=\"\(W)\" height=\"190\" fill=\"url(#f)\"/>"))
    kids.append(tabBarV2(selected: 0))
    return screen("05 Home – paper", kids)
}

// MARK: - v2 Progress: bubble-wrap streak

func bubble(_ name: String, x: Double, y: Double, d: Double, popped: Bool, label: String?, faint: Bool) -> Node {
    let r = d / 2
    var body: String
    if popped {
        // Flattened, crinkled plastic: an uneven outline with creases.
        let pts = (0..<14).map { i -> String in
            let a = Double(i) / 14 * 2 * .pi
            let rr = r * (0.86 + 0.09 * sin(Double(i) * 2.7) + 0.05 * cos(Double(i) * 5.3))
            return "\(r + rr * cos(a)) \(r + rr * sin(a))"
        }
        body = """
        <path d="M\(pts.joined(separator: " L")) Z" fill="#E6E6E8" stroke="#C8C8CD" stroke-width="0.8" stroke-linejoin="round"/>
        <path d="M\(r * 0.45) \(r * 0.7) L\(r * 0.95) \(r * 1.05) L\(r * 1.5) \(r * 0.6) M\(r * 0.9) \(r * 1.05) L\(r * 0.8) \(r * 1.6) M\(r * 1.2) \(r * 1.25) L\(r * 1.6) \(r * 1.4)" stroke="#FFFFFF" stroke-width="1.2" stroke-linecap="round"/>
        <path d="M\(r * 0.5) \(r * 0.75) L\(r * 0.98) \(r * 1.1) L\(r * 1.52) \(r * 0.66)" stroke="#B9B9BF" stroke-width="0.6" stroke-linecap="round"/>
        """
    } else {
        body = """
        <defs>
          <radialGradient id="b\(name)" cx="0.42" cy="0.36" r="0.7"><stop offset="0" stop-color="#FFFFFF"/><stop offset="0.7" stop-color="#ECECEE"/><stop offset="1" stop-color="#D3D3D8"/></radialGradient>
        </defs>
        <circle cx="\(r)" cy="\(r + 1.5)" r="\(r - 1)" fill="#000000" fill-opacity="0.06"/>
        <circle cx="\(r)" cy="\(r)" r="\(r - 1)" fill="url(#b\(name))" stroke="#FFFFFF" stroke-width="1.4"/>
        <ellipse cx="\(r * 0.68)" cy="\(r * 0.56)" rx="\(r * 0.3)" ry="\(r * 0.16)" transform="rotate(-35 \(r * 0.68) \(r * 0.56))" fill="#FFFFFF" fill-opacity="0.95"/>
        <path d="M\(r * 1.55) \(r * 1.15) A\(r * 0.62) \(r * 0.62) 0 0 1 \(r * 1.05) \(r * 1.62)" stroke="#FFFFFF" stroke-opacity="0.8" stroke-width="1.6" stroke-linecap="round"/>
        """
    }
    var kids: [Node] = [svg("Bubble", 0, 0, d, d, body)]
    if let l = label {
        kids.append(text(l, Style(size: 13, weight: popped ? .semibold : .regular, lineHeight: 18, tracking: -0.08, rounded: true), x: 0, y: (d - 18) / 2, opacity: popped ? 0.85 : 0.35, width: d, align: .center))
    }
    var n = frame(name, x, y, d, d, kids)
    if faint { n["opacity"] = 0.45 }
    return n
}

func progressV2() -> Node {
    var kids: [Node] = [
        text("Kemajuan", titleRegular, x: side, y: 72),
        text("Satu gelembung pecah untuk tiap hari Anda berlatih.", subheadline, x: side, y: 116, opacity: 0.55),
    ]
    let col = W / 7, d = 50.0
    for (i, dname) in ["Sen", "Sel", "Rab", "Kam", "Jum", "Sab", "Min"].enumerated() {
        kids.append(text(dname, caption2.with(.semibold), x: Double(i) * col, y: 158, opacity: 0.5, width: col, align: .center))
    }
    // December 2026: Dec 1 is a Tuesday. Practised on the 2nd, 3rd and 4th (today).
    let practised: Set<Int> = [2, 3, 4]
    var cells: [Node] = []
    for idx in 0..<35 {
        let day = idx // column 0 of row 0 is Mon 30 Nov
        let c = idx % 7, r = idx / 7
        let inMonth = day >= 1 && day <= 31
        cells.append(bubble("Day \(inMonth ? "\(day)" : "–")", x: Double(c) * col + (col - d) / 2, y: 8 + Double(r) * col, d: d,
                            popped: inMonth && practised.contains(day), label: inMonth ? "\(day)" : nil, faint: !inMonth))
    }
    let sheetH = 8 + 5 * col + 30
    kids.append(frame("Bubble wrap – Desember 2026", 0, 178, W, sheetH, fill: solid(RGB(r: 0.925, g: 0.925, b: 0.93)), [
        svg("Sheet sheen", 0, 0, W, sheetH, "<defs><linearGradient id=\"sh\" x1=\"0\" y1=\"0\" x2=\"1\" y2=\"1\"><stop offset=\"0\" stop-color=\"#FFFFFF\" stop-opacity=\"0.5\"/><stop offset=\"0.5\" stop-color=\"#FFFFFF\" stop-opacity=\"0\"/><stop offset=\"1\" stop-color=\"#FFFFFF\" stop-opacity=\"0.35\"/></linearGradient></defs><rect width=\"\(W)\" height=\"\(sheetH)\" fill=\"url(#sh)\"/>"),
    ] + cells))
    // Streak card floating over the bottom edge of the sheet (reference 2's counter card).
    let cardY = 178 + sheetH - 44, cw = W - 40
    kids.append(frame("Streak card", 20, cardY, cw, 80, fill: solid(white), radius: 24, effects: softShadow(0.1, y: 10, r: 28), [
        frame("Icon tile", 16, 16, 48, 48, fill: solid(accent, 0.2), radius: 24, [placed(bubblesIcon("#127A55"), 12, 12)]),
        text("3", title2.with(.semibold), x: 78, y: 14, color: ink),
        text("hari berturut-turut", footnote, x: 78, y: 44, opacity: 0.55),
        glassButton("Latihan", x: cw - 16 - 118, y: 18, w: 118, h: 44, tint: .grey),
    ]))
    var y = cardY + 80 + 22
    let stats: [(String, String)] = [("Pelajaran selesai", "1 dari 12"), ("Isyarat dipelajari", "5 dari 50"), ("Latihan minggu ini", "24 menit")]
    for (i, (l, v)) in stats.enumerated() {
        kids.append(frame(l, side, y, contentW, 44, [
            text(l, subheadline, x: 0, y: 12),
            text(v, subheadline.with(.semibold), x: contentW - measure(v, subheadline.with(.semibold)) - 1, y: 12),
        ] + (i < stats.count - 1 ? [rect("Rule", 0, 43.5, contentW, 0.5, fill: solid(ink, 0.12))] : [])))
        y += 44
    }
    kids.append(tabBarV2(selected: 2))
    return screen("11 Progress – bubble wrap", kids)
}

// MARK: - v2 Lesson detail: sign cards in frosted pockets (reference 3)

func signCard(_ word: String, index: Int, x: Double, y: Double, w: Double, h: Double) -> Node {
    frame("Sign card – \(word)", x, y, w, h, fill: solid(white), radius: 10, clip: true, effects: softShadow(0.08, y: 4, r: 12), [
        rect("Ink band", 0, 0, w, 6, fill: solid(ink)),
        text("Isyarat \(index) dari 3", caption.with(.semibold), x: 16, y: 18, opacity: 0.5),
        text(word, serifWord, x: 16, y: 38),
        handMotif("Hand", x: (w - 155 * 0.9) / 2 + 10, y: 104, scale: 0.9, joint: 4.5, bone: 3.4, boneOpacity: 0.9),
    ])
}

func pocket(x: Double, y: Double, w: Double, h: Double) -> Node {
    frame("Frosted pocket", x, y, w, h, fill: solid(white, 0.42), radius: 16,
          effects: [["type": "BACKGROUND_BLUR", "radius": 18, "visible": true]] + softShadow(0.07, y: 14, r: 30),
          strokes: solid(white, 0.9), strokeWeight: 1.5, [
            svg("Sheen", 0, 0, w, h, "<defs><linearGradient id=\"p\" x1=\"0\" y1=\"0\" x2=\"1\" y2=\"1\"><stop offset=\"0\" stop-color=\"#FFFFFF\" stop-opacity=\"0.55\"/><stop offset=\"0.45\" stop-color=\"#FFFFFF\" stop-opacity=\"0.05\"/><stop offset=\"1\" stop-color=\"#FFFFFF\" stop-opacity=\"0.3\"/></linearGradient></defs><rect width=\"\(w)\" height=\"\(h)\" rx=\"16\" fill=\"url(#p)\"/>"),
          ])
}

func lessonDetailV2() -> Node {
    var kids: [Node] = [glassSymbol("Back", .chevronLeft, x: 16, y: 62)]
    kids.append(text("Siapa nama kamu?", headline, x: side, y: 124))
    let right = "Perkenalan   # 2"
    let rw = measure(right, subheadline)
    kids.append(text(right, subheadline, x: W - side - 22 - 14 - rw, y: 125, opacity: 0.55))
    kids.append(rect("Divider", W - side - 22 - 6, 124, 1, 22, fill: solid(ink, 0.15)))
    // Empty ring: this lesson is not ready to practise yet.
    kids.append(svg("Ready state", W - side - 18, 126, 18, 18, "<circle cx=\"9\" cy=\"9\" r=\"8\" stroke=\"#111111\" stroke-opacity=\"0.4\" stroke-width=\"1.6\"/>"))
    // Carousel: Nama in the middle, Siapa and Kamu peeking from the edges.
    let cw = 236.0, ch = 330.0, cy = 218.0
    let pw = 272.0, ph = 226.0, py = cy + 138
    let cx = (W - cw) / 2, px = (W - pw) / 2, gap = pw + 28
    for (i, (word, idx)) in [("Siapa", 1), ("Nama", 2), ("Kamu", 3)].enumerated() {
        let dx = Double(i - 1) * gap
        let lift = i == 1 ? 0.0 : 30.0
        kids.append(signCard(word, index: idx, x: cx + dx, y: cy + lift, w: cw, h: ch))
        kids.append(pocket(x: px + dx, y: py, w: pw, h: ph))
    }
    var y = py + ph + 36
    let (q, qh) = textBlock("“Nama” — isyarat 2 dari 3", headline.with(.semibold), x: side, y: y, width: contentW, align: .center)
    kids.append(q); y += qh + 2
    kids.append(text("(belum diajarkan · ketuk untuk melihat videonya)", subheadline, x: 0, y: y, opacity: 0.5, width: W, align: .center))
    y += 34
    let ow = 150.0
    kids.append(glassButton("Lihat contoh", x: (W - ow) / 2, y: y, w: ow, h: 44, tint: .clear))
    kids.append(capsuleButton("Ajarkan 2 isyarat", x: side, y: 782, w: contentW))
    return screen("06 Lesson detail – pockets", kids)
}

// MARK: - v2 Welcome: a small stack of sign cards

func welcomeV2() -> Node {
    var kids: [Node] = []
    let words = [("Halo", "Perkenalan"), ("Terima kasih", "Sehari-hari"), ("Sampai jumpa", "Perkenalan")]
    let w = 280.0, x = (W - w) / 2
    for (i, (word, unit)) in words.enumerated() {
        let y = 92 + Double(i) * 104
        kids.append(frame("Card – \(word)", x, y, w, 178, fill: solid(white), radius: 6, effects: softShadow(0.09, y: 10, r: 26), [
            text(unit, caption.with(.semibold), x: 16, y: 14, opacity: 0.5),
            rect("Rule", 16, 36, w - 32, 1, fill: solid(ink, 0.85)),
            rect("Rule thin", 16, 39, w - 32, 0.5, fill: solid(ink, 0.5)),
            text(word, serifTitle, x: 16, y: 50),
            handMotif("Hand", x: w - 16 - 155 * 0.42, y: 44, scale: 0.42, joint: 2.6, bone: 1.8, boneOpacity: 0.9),
        ]))
    }
    kids.append(svg("Fade", 0, 360, W, 160, "<defs><linearGradient id=\"f\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\"><stop offset=\"0\" stop-color=\"#F3F3F1\" stop-opacity=\"0\"/><stop offset=\"0.75\" stop-color=\"#F3F3F1\" stop-opacity=\"1\"/></linearGradient></defs><rect width=\"\(W)\" height=\"160\" fill=\"url(#f)\"/>"))
    let (h, hh) = textBlock("Belajar BISINDO, satu kalimat setiap hari.", titleRegular, x: side, y: 540, width: contentW)
    let (b, _) = textBlock("Latihan bahasa isyarat untuk Anda yang ingin bercakap dengan keluarga, teman, atau rekan kerja Tuli.", body, x: side, y: 540 + hh + 12, width: contentW, opacity: 0.55)
    kids += [h, b, pageDots(0, count: 3, y: 752), capsuleButton("Mulai", x: side, y: 782, w: contentW)]
    return screen("01 Welcome – paper", kids)
}

// MARK: - v2 camera screens: the live camera as a print on the paper, the lesson as a sheet laid over its bottom edge.
// The camera itself stays a photo (it is the learner's own image); only the chrome around it becomes paper.
// The accent is too light to read on white, so on paper the "done" green for strokes and highlights uses a deeper
// tint (3.3:1 for the ring) and done text sits on an accent highlighter instead of being coloured.

let accentDeepHex = "#14A06F"
let redOnPaper = RGB(r: 0.77, g: 0.15, b: 0.11)   // #C4271C, 5:1 on white for the "Hapus" label
let sentenceSerif = Style(size: 24, weight: .bold, lineHeight: 30, tracking: -0.3, rounded: false, serif: true)
let sheetW = 362.0, sheetP = 18.0
let sheetInner = sheetW - sheetP * 2

func cameraPrint(y: Double, h: Double, skeleton: Bool = true, _ extra: [Node] = []) -> Node {
    let fw = sheetW - 12, fh = h - 12
    return frame("Camera print", 20, y, sheetW, h, fill: solid(white), radius: 8, effects: softShadow(0.1, y: 10, r: 26), [
        frame("Live camera", 6, 6, fw, fh, fill: solid(black), radius: 4, clip: true,
              [placed(cameraFeed(), -26, -150)] + (skeleton ? [placed(handSkeleton(), -26, -150)] : []) + extra),
    ])
}

func sheetHeader(step: Int) -> [Node] {
    let count = "\(min(step, 5)) dari 5"
    return [
        text("Perkenalan · Pelajaran 1", caption.with(.semibold), x: sheetP, y: 16, opacity: 0.55),
        text(count, caption, x: sheetW - sheetP - measure(count, caption) - 1, y: 16, opacity: 0.55),
        rect("Rule", sheetP, 40, sheetInner, 1, fill: solid(ink, 0.85)),
        rect("Rule thin", sheetP, 43, sheetInner, 0.5, fill: solid(ink, 0.5)),
    ]
}

/// The sentence in print: signed words get a highlighter stroke, the current word is underlined, the rest is faint.
func sentenceV2(step: Int, y: Double) -> (Node, Double) {
    let st = sentenceSerif
    let space = measure("a a", st) - measure("aa", st)
    var x = 0.0, line = 0.0
    var marks: [Node] = [], words: [Node] = []
    for (i, t) in tokens.enumerated() {
        let w = measure(t, st)
        if x > 0 && x + w > sheetInner { x = 0; line += 1 }
        let ty = line * st.lineHeight
        if i < step { marks.append(rect("Highlight – \(t)", x - 2, ty + 14, w + 4, 13, fill: solid(accent, 0.45), radius: 2)) }
        words.append(text(t, st, x: x, y: ty, opacity: i <= step ? 1 : 0.3, underline: i == step))
        x += w + space
    }
    let h = (line + 1) * st.lineHeight
    return (frame("Sentence", sheetP, y, sheetInner, h, marks + words), h)
}

func holdRingV2(progress: Double, x: Double, y: Double) -> Node {
    let c = 34.0, r = 30.5
    let end = (-90 + 360 * progress) * .pi / 180
    let ex = c + r * cos(end), ey = c + r * sin(end)
    let large = progress > 0.5 ? 1 : 0
    return frame("Hold ring", x, y, 68, 68, [
        svg("Ring", 0, 0, 68, 68, """
        <circle cx="34" cy="34" r="30.5" stroke="#111111" stroke-opacity="0.08" stroke-width="7"/>
        <path d="M34 3.5 A30.5 30.5 0 \(large) 1 \(String(format: "%.2f", ex)) \(String(format: "%.2f", ey))" stroke="\(accentDeepHex)" stroke-width="7" stroke-linecap="round"/>
        """),
        handRaisedIcon(24, 22, color: "#111111"),
    ])
}

func stepRowV2(step: Int, y: Double) -> Node {
    let col = sheetInner / 5
    var cols: [Node] = []
    for i in 0..<5 {
        let current = i == step, done = i < step
        let d = 42.0, cx = (col - d) / 2
        var circle: [Node] = []
        let fill = done ? solid(accent) : (current ? solid(white) : solid(ink, 0.05))
        let stroke = current ? solid(ink) : solid(ink, done ? 0 : 0.1)
        circle.append(rect("Circle", 0, 0, d, d, fill: fill, radius: d / 2, strokes: stroke, strokeWeight: current ? 2.5 : 1))
        if done {
            circle.append(checkmarkIcon("checkmark", (d - 20) / 2, (d - 20) / 2, size: 20, stroke: 2.8, color: "#111111"))
        } else {
            circle.append(text("\(i + 1)", stepNumber, x: 0, y: (d - 21) / 2, opacity: current ? 1 : 0.45, width: d, align: .center))
        }
        cols.append(frame("Step \(i + 1) – \(signs[i])", Double(i) * col, 0, col, 62, [
            frame("Badge", cx, 0, d, d, circle),
            text(signs[i], caption2.with(current ? .semibold : .regular), x: 0, y: 49, opacity: i <= step ? 1 : 0.45, width: col, align: .center),
        ]))
    }
    return frame("Step row", sheetP, y, sheetInner, 62, cols)
}

/// Sheet laid over the bottom of the camera print; returns the sheet and where the camera should end.
func sheet(_ name: String, height: Double, _ kids: [Node]) -> Node {
    frame(name, 20, H - 30 - height, sheetW, height, fill: solid(white), radius: 8, effects: softShadow(0.12, y: -2, r: 28), kids)
}

func practiceV2(step: Int = 2, progress: Double = 0.65, status: String = "Bagus, tahan sebentar…") -> Node {
    var kids = sheetHeader(step: step)
    let (sent, sh) = sentenceV2(step: step, y: 56)
    kids.append(sent)
    var y = 56 + sh + 16
    let word = signs[min(step, 4)]
    kids.append(frame("Prompt", sheetP, y, sheetInner, 86, [
        text("Isyaratkan", subheadline, x: 0, y: 0, opacity: 0.55),
        text(word, serifWord, x: 0, y: 20),
        glassButton("Contoh", x: measure(word, serifWord) + 12, y: 27, w: 96, h: 34, tint: .grey),
        text(status, footnote, x: 0, y: 68, opacity: 0.6),
        holdRingV2(progress: progress, x: sheetInner - 68, y: 9),
    ]))
    y += 86 + 18
    kids.append(stepRowV2(step: step, y: y))
    y += 62 + 18
    let s = sheet("Lesson sheet", height: y, kids)
    let sheetY = s["y"] as! Double
    return screen("08 Practice – paper", [
        lessonTopBar("Perkenalan", "Pelajaran 1 dari 3"),
        cameraPrint(y: 120, h: sheetY + 44 - 120),
        s,
    ])
}

func notTaughtV2() -> Node {
    var kids = sheetHeader(step: 0)
    let (sent, sh) = sentenceV2(step: 0, y: 56)
    kids.append(sent)
    var y = 56 + sh + 16
    let bp = 14.0, bw = sheetInner - bp * 2
    let bodyS = "Rekam setiap isyarat minimal 3× agar aplikasi bisa mengenalinya. Belum cukup: \(signs.joined(separator: ", "))."
    let (bodyN, bodyH) = textBlock(bodyS, footnote, x: bp, y: bp + 30, width: bw, opacity: 0.65)
    let boxH = bp + 30 + bodyH + 12 + 44 + bp
    kids.append(frame("Needs training", sheetP, y, sheetInner, boxH, fill: solid(ink, 0.04), radius: 6, strokes: solid(ink, 0.08), strokeWeight: 1, [
        placed(recordIcon(), bp, bp + 1),
        text("Ajari aplikasi dulu", headline, x: bp + 28, y: bp),
        bodyN,
        capsuleButton("Ajarkan 5 isyarat", x: bp, y: bp + 30 + bodyH + 12, w: bw, h: 44),
    ]))
    y += boxH + 18
    kids.append(stepRowV2(step: 0, y: y))
    y += 62 + 18
    let s = sheet("Lesson sheet", height: y, kids)
    let sheetY = s["y"] as! Double
    return screen("08b Practice – not yet taught – paper", [
        lessonTopBar("Perkenalan", "Pelajaran 1 dari 3"),
        cameraPrint(y: 120, h: sheetY + 44 - 120, skeleton: false),
        s,
    ])
}

func teachV2() -> Node {
    let selected = "Senang"
    var kids: [Node] = [
        text("Perkenalan · Pelajaran 1", caption.with(.semibold), x: sheetP, y: 16, opacity: 0.55),
        rect("Rule", sheetP, 40, sheetInner, 1, fill: solid(ink, 0.85)),
        rect("Rule thin", sheetP, 43, sheetInner, 0.5, fill: solid(ink, 0.5)),
        text("Rekam contoh isyarat", serifTitle, x: sheetP, y: 56),
    ]
    let desc = "Pilih kata, tekan rekam, lalu peragakan isyaratnya setelah hitungan mundur. Rekam 5× per kata, sedikit bervariasi. Rekam juga \"Netral\": tangan diam."
    let (dn, dh) = textBlock(desc, footnote, x: sheetP, y: 56 + 31 + 6, width: sheetInner, opacity: 0.65)
    kids.append(dn)
    var y = 56 + 31 + 6 + dh + 16
    let counts: [(String, Int)] = [("Halo", 8), ("Saya", 6), ("Senang", 2), ("Bertemu", 0), ("Kamu", 0), ("Netral", 5)]
    let chipLabel = subheadline.with(.semibold)
    let badgeStyle = Style(size: 12, weight: .bold, lineHeight: 16, tracking: 0, rounded: false)
    var chips: [Node] = []
    var cx = sheetP
    let chipH = 36.0
    for (word, n) in counts {
        let enough = n >= 3, isSel = word == selected
        let lw = measure(word, chipLabel), bw = max(measure("\(n)", badgeStyle) + 12, 20)
        let w = 12 + lw + 6 + bw + 12
        let badgeFill = enough ? solid(accent) : solid(isSel ? white : ink, isSel ? 0.22 : 0.08)
        chips.append(frame("Chip – \(word)", cx, 0, w, chipH, fill: solid(isSel ? ink : white), radius: chipH / 2,
                           strokes: solid(ink, isSel ? 1 : 0.14), strokeWeight: 1, [
            text(word, chipLabel, x: 12, y: 8, color: isSel ? white : ink),
            frame("Count", 12 + lw + 6, 8, bw, 20, fill: badgeFill, radius: 10, [
                text("\(n)", badgeStyle, x: 0, y: 2, color: enough ? ink : (isSel ? white : ink), width: bw, align: .center),
            ]),
        ]))
        cx += w + 8
    }
    kids.append(frame("Sign chips", 0, y, sheetW, chipH, clip: true, chips))
    y += chipH + 16
    let stateText = "Siap merekam \"\(selected)\""
    let stateW = measure(stateText, footnote)
    kids.append(frame("Controls", sheetP, y, sheetInner, 64, [
        svg("trash", 0, 22, 18, 20, "<path d=\"M2 5 H16 M7 5 V2.5 H11 V5 M4 5 L5 18 H13 L14 5\" stroke=\"#C4271C\" stroke-width=\"1.8\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/>"),
        text("Hapus", subheadline, x: 24, y: 22, color: redOnPaper),
        text(stateText, footnote, x: sheetInner - 64 - 10 - stateW - 1, y: 23, opacity: 0.6),
        svg("Record button", sheetInner - 64, 0, 64, 64, "<circle cx=\"32\" cy=\"32\" r=\"30.5\" stroke=\"#111111\" stroke-width=\"3\"/><circle cx=\"32\" cy=\"32\" r=\"25\" fill=\"#FF3B30\"/>"),
    ]))
    y += 64 + 18
    let s = sheet("Teach sheet", height: y, kids)
    let sheetY = s["y"] as! Double
    // R10 self-check: the reference plays beside the camera, here as a small print clipped to the big one.
    let pip = frame("Reference (self-check)", W - 20 - 118, 136, 112, 160, fill: solid(white), radius: 6, effects: softShadow(0.18, y: 6, r: 16), [
        signerStill("Video", x: 5, y: 5, w: 102, h: 124, radius: 3),
        text("Contoh: \(selected)", caption.with(.semibold), x: 0, y: 136, width: 112, align: .center),
    ])
    return screen("09 Teach the app – paper", [
        lessonTopBar("Ajarkan isyarat", "Perkenalan · Pelajaran 1"),
        cameraPrint(y: 120, h: sheetY + 44 - 120),
        pip,
        s,
    ])
}

func completeV2() -> Node {
    let under = practiceV2(step: 5, progress: 1, status: "")
    var all = under["children"] as! [Node]
    let chrome = Array(all.suffix(2))   // status bar and home indicator stay above the veil
    all.removeLast(2)
    var kids = all
    kids.append(rect("Paper veil", 0, 0, W, H, fill: solid(paper, 0.82), effects: [["type": "BACKGROUND_BLUR", "radius": 18, "visible": true]]))
    // The finished lesson as a clipping: the same sheet, now stamped done.
    let cw = 342.0, p = 20.0, ci = cw - p * 2
    var c: [Node] = [
        text("Perkenalan · Pelajaran 1", caption.with(.semibold), x: p, y: 18, opacity: 0.55),
        frame("Done", cw - p - 74, 14, 74, 24, fill: solid(accent), radius: 12, [
            placed(checkmarkIcon("checkmark", 0, 0, size: 14, stroke: 2.4, color: "#111111"), 9, 5),
            text("Selesai", caption.with(.semibold), x: 26, y: 4, color: ink)]),
        rect("Rule", p, 46, ci, 1, fill: solid(ink, 0.85)),
        rect("Rule thin", p, 49, ci, 0.5, fill: solid(ink, 0.5)),
        text("Anda baru saja mengisyaratkan", footnote, x: p, y: 64, opacity: 0.6),
    ]
    let (q, qh) = textBlock("Halo, saya senang bertemu kamu.", serifWord.with(.bold), x: p, y: 88, width: ci)
    c.append(q)
    var y = 88 + qh + 14
    c.append(text(signs.joined(separator: "  ·  "), footnote, x: p, y: y, opacity: 0.55))
    y += 18 + 22
    let cardH = y
    let next = "Berikutnya: Siapa nama kamu?"
    let blockH = cardH + 28 + 20 + 14 + 52 + 12 + 48
    var top = (H - blockH) / 2 + 20
    kids.append(frame("Completed lesson", (W - cw) / 2, top, cw, cardH, fill: solid(white), radius: 8, effects: softShadow(0.12, y: 14, r: 32), c))
    top += cardH + 28
    kids.append(text(next, subheadline, x: 0, y: top, opacity: 0.7, width: W, align: .center))
    top += 20 + 14
    kids.append(capsuleButton("Pelajaran berikutnya", x: side, y: top, w: contentW, h: 52))
    top += 52 + 12
    kids.append(capsuleButton("Ulangi", x: (W - 160) / 2, y: top, w: 160, h: 48, primary: false, icon: restartIconColored("#111111")))
    var n = under; n["name"] = "10 Lesson complete – paper"; n["children"] = kids + chrome
    return n
}

// MARK: - v2 onboarding questions (after Mobbin's Vocabulary onboarding)
// The flow asks a few questions before the first lesson and shows the plan they add up to. Only the questions whose
// answers change something in the app are kept: the name greets on Home, the reason and level pick the first unit,
// the daily target and reminder feed the streak. Vocabulary's icon, theme, bundle, trial and widget steps have no
// counterpart here. Each answer can be changed later in Settings.

let questionTitle = Style(size: 30, weight: .regular, lineHeight: 36, tracking: -0.8, rounded: false)
let onboardingSteps = 6

/// Back, a progress line for the six questions, and an optional skip.
func onboardingTop(step: Int, skip: Bool = false) -> Node {
    // Ends short of the skip button so the line keeps one length on every question.
    let tx = 76.0, tw = W - tx - 16 - 84 - 16
    var kids: [Node] = [
        glassSymbol("Back", .chevronLeft, x: 16, y: 60),
        frame("Progress – \(step) dari \(onboardingSteps)", tx, 80, tw, 4, fill: solid(ink, 0.1), radius: 2, clip: true, [
            rect("Done", 0, 0, tw * Double(step) / Double(onboardingSteps), 4, fill: solid(ink), radius: 2),
        ]),
    ]
    if skip { kids.append(glassButton("Lewati", x: W - 16 - 84, y: 60, w: 84, h: 44, tint: .clear)) }
    return frame("Top bar", 0, 0, W, 110, kids)
}

/// Title and helper line under the top bar. Returns the nodes and the y below them.
func question(_ title: String, _ helper: String, y: Double = 132) -> ([Node], Double) {
    let (t, th) = textBlock(title, questionTitle, x: side, y: y, width: contentW)
    let (h, hh) = textBlock(helper, subheadline, x: side, y: y + th + 10, width: contentW, opacity: 0.55)
    return ([t, h], y + th + 10 + hh)
}

/// Check mark in a filled ink box (multi) or circle (single); an empty outline when not chosen.
func choiceMark(selected: Bool, multi: Bool, x: Double, y: Double) -> Node {
    let r = multi ? 7.0 : 12.0
    if selected {
        return frame("Mark – chosen", x, y, 24, 24, fill: solid(ink), radius: r, [checkmarkIcon("checkmark", 4, 4, size: 16, stroke: 2.4, color: "#FFFFFF")])
    }
    return frame("Mark – empty", x, y, 24, 24, radius: r, strokes: solid(ink, 0.25), strokeWeight: 1.5)
}

/// A printed answer row: white, a hairline edge, an ink edge once chosen.
func optionRow(_ title: String, subtitle: String? = nil, selected: Bool, multi: Bool, y: Double, leading: Node? = nil) -> (Node, Double) {
    let lx = leading == nil ? 18.0 : 64.0
    let tw = contentW - lx - 18 - 24 - 12
    var kids: [Node] = []
    var h = 60.0
    if let s = subtitle {
        let (sn, sh) = textBlock(s, footnote, x: lx, y: 38, width: tw, opacity: 0.55)
        kids += [text(title, headline, x: lx, y: 14), sn]
        h = 38 + sh + 14
    } else {
        kids.append(text(title, body, x: lx, y: 19))
    }
    if let l = leading { kids.insert(placed(l, 18, (h - (l["height"] as! Double)) / 2), at: 0) }
    kids.append(choiceMark(selected: selected, multi: multi, x: contentW - 18 - 24, y: (h - 24) / 2))
    return (frame("Option – \(title)\(selected ? " (chosen)" : "")", side, y, contentW, h, fill: solid(white), radius: 14,
                  effects: softShadow(selected ? 0.08 : 0.04, y: 3, r: 10),
                  strokes: solid(ink, selected ? 1 : 0.08), strokeWeight: selected ? 1.5 : 1, kids), h)
}

// MARK: 02a Name (with the keyboard up)

/// The light iOS keyboard, drawn flat: letters, the suggestion bar and the bottom row.
func keyboard() -> Node {
    let kbH = 291.0, y0 = H - kbH
    let keyStyle = Style(size: 22, weight: .regular, lineHeight: 28, tracking: 0, rounded: false, sfPro: true, system: true)
    let small = Style(size: 16, weight: .regular, lineHeight: 21, tracking: 0, rounded: false, sfPro: true, system: true)
    let keyShadow: [[String: Any]] = [["type": "DROP_SHADOW", "color": ["r": 0.54, "g": 0.54, "b": 0.56, "a": 1.0], "offset": ["x": 0, "y": 1], "radius": 0, "spread": 0, "visible": true, "blendMode": "NORMAL"]]
    let kw = (W - 6 - 9 * 6) / 10, kh = 42.0
    var kids: [Node] = []
    // Suggestions
    let sugg = ["“Andi”", "Andika", "Andini"]
    let sw = W / 3
    for (i, s) in sugg.enumerated() {
        kids.append(text(s, small, x: Double(i) * sw, y: 12, opacity: 0.9, width: sw, align: .center))
        if i > 0 { kids.append(rect("Divider", Double(i) * sw, 10, 0.5, 26, fill: solid(ink, 0.2))) }
    }
    func key(_ l: String, x: Double, y: Double, w: Double, fill: RGB = white, st: Style? = nil, glyph: Node? = nil) -> Node {
        var k: [Node] = []
        if let g = glyph { k.append(placed(g, (w - (g["width"] as! Double)) / 2, (kh - (g["height"] as! Double)) / 2)) }
        else { let s = st ?? keyStyle; k.append(text(l, s, x: 0, y: (kh - s.lineHeight) / 2 - (s.size > 20 ? 1 : 0), color: ink, width: w, align: .center)) }
        return frame("Key \(l)", x, y, w, kh, fill: solid(fill), radius: 6, effects: keyShadow, k)
    }
    let grey = RGB(r: 0.67, g: 0.69, b: 0.73)
    let rows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
    var y = 46.0
    for (r, row) in rows.enumerated() {
        let n = Double(row.count)
        var x = r == 1 ? (W - n * kw - (n - 1) * 6) / 2 : 3
        if r == 2 {
            kids.append(key("shift", x: 3, y: y, w: 44, fill: grey, glyph: svg("shift", 0, 0, 20, 18, "<path d=\"M10 1.5 L18.5 10 H13.5 V16.5 H6.5 V10 H1.5 Z\" stroke=\"#111111\" stroke-width=\"1.6\" stroke-linejoin=\"round\"/>")))
            x = (W - n * kw - (n - 1) * 6) / 2
        }
        for ch in row { kids.append(key(String(ch), x: x, y: y, w: kw)); x += kw + 6 }
        if r == 2 {
            kids.append(key("delete", x: W - 3 - 44, y: y, w: 44, fill: grey, glyph: svg("delete", 0, 0, 24, 18, "<path d=\"M7.5 1.5 H21 A1.5 1.5 0 0 1 22.5 3 V15 A1.5 1.5 0 0 1 21 16.5 H7.5 L1.5 9 Z M11 6 L17 12 M17 6 L11 12\" stroke=\"#111111\" stroke-width=\"1.6\" stroke-linejoin=\"round\" stroke-linecap=\"round\"/>")))
        }
        y += kh + 12
    }
    kids.append(key("123", x: 3, y: y, w: 92, fill: grey, st: small))
    kids.append(key("spasi", x: 101, y: y, w: W - 101 - 101, st: small))
    kids.append(key("selesai", x: W - 3 - 92, y: y, w: 92, fill: RGB(r: 0.0, g: 0.48, b: 1.0), st: small))
    var done = kids.removeLast()
    var dk = done["children"] as! [Node]; dk[0]["fills"] = solid(white); done["children"] = dk
    kids.append(done)
    return frame("Keyboard", 0, y0, W, kbH, fill: solid(RGB(r: 0.82, g: 0.83, b: 0.86)), kids)
}

func nameV2() -> Node {
    var kids: [Node] = [onboardingTop(step: 1, skip: true)]
    let (q, y) = question("Siapa nama Anda?", "Dipakai untuk menyapa Anda di Beranda. Tetap di iPhone ini.")
    kids += q
    let entered = "Andi"
    let tw = measure(entered, body)
    kids.append(frame("Name field (focused)", side, y + 24, contentW, 56, fill: solid(white), radius: 14,
                      strokes: solid(ink), strokeWeight: 1.5, [
        text(entered, body, x: 18, y: 17),
        rect("Caret", 18 + tw + 1, 16, 2, 24, fill: solid(ink), radius: 1),
    ]))
    kids.append(capsuleButton("Lanjut", x: side, y: H - 291 - 16 - 52, w: contentW))
    kids.append(keyboard())
    return screen("02a Name – paper", kids)
}

// MARK: 02b Why are you learning (multi)

func reasonV2() -> Node {
    var kids: [Node] = [onboardingTop(step: 2)]
    let (q, top) = question("Kenapa Anda belajar BISINDO?", "Pilih satu atau lebih. Contoh kalimat akan mengikuti jawaban ini.")
    kids += q
    let options: [(String, Bool)] = [
        ("Bercakap dengan keluarga Tuli", true),
        ("Teman atau rekan kerja Tuli", true),
        ("Melayani pelanggan Tuli", false),
        ("Tugas sekolah atau kuliah", false),
        ("Ingin tahu saja", false),
    ]
    var y = top + 28
    for (t, s) in options {
        let (n, h) = optionRow(t, selected: s, multi: true, y: y)
        kids.append(n); y += h + 10
    }
    kids.append(capsuleButton("Lanjut", x: side, y: 782, w: contentW))
    return screen("02b Reason – paper", kids)
}

// MARK: 02c Level (single, with a bar glyph)

func levelBars(_ n: Int) -> Node {
    var b = ""
    for i in 0..<3 {
        let h = 10.0 + Double(i) * 7, x = 6.0 + Double(i) * 10
        b += "<rect x=\"\(x)\" y=\"\(34 - h)\" width=\"6\" height=\"\(h)\" rx=\"2\" fill=\"#111111\" fill-opacity=\"\(i < n ? 1 : 0.15)\"/>"
    }
    return frame("Level \(n)", 0, 0, 34, 40, fill: solid(paper), radius: 10, [svg("Bars", 0, 2, 40, 36, b)])
}

func levelV2() -> Node {
    var kids: [Node] = [onboardingTop(step: 3)]
    let (q, top) = question("Seberapa kenal Anda dengan BISINDO?", "Kami mulai dari pelajaran yang pas. Anda bisa pindah unit kapan saja.")
    kids += q
    let options: [(String, String, Bool)] = [
        ("Baru mulai", "Belum tahu isyarat apa pun.", true),
        ("Tahu beberapa isyarat", "Sapaan, angka, atau huruf jari.", false),
        ("Bisa bercakap sederhana", "Ingin melatih kelancaran dan kalimat yang lebih panjang.", false),
    ]
    var y = top + 28
    for (i, (t, s, sel)) in options.enumerated() {
        let (n, h) = optionRow(t, subtitle: s, selected: sel, multi: false, y: y, leading: levelBars(i + 1))
        kids.append(n); y += h + 12
    }
    kids.append(capsuleButton("Lanjut", x: side, y: 782, w: contentW))
    return screen("02c Level – paper", kids)
}

// MARK: 02d First unit (single, a 2×2 of the real units)

func unitTile(_ n: Int, _ title: String, signs: String, lessons: Int, selected: Bool, tag: String?, x: Double, y: Double, w: Double, h: Double) -> Node {
    let p = 14.0, cw = w - p * 2
    var kids: [Node] = [
        text("Unit \(n)", caption.with(.semibold), x: p, y: 18, opacity: 0.55),
        rect("Rule", p, 44, cw, 1, fill: solid(ink, 0.85)),
        rect("Rule thin", p, 47, cw, 0.5, fill: solid(ink, 0.5)),
    ]
    let (t, th) = textBlock(title, title3.with(.semibold), x: p, y: 58, width: cw)
    kids.append(t)
    let (s, _) = textBlock(signs, footnote, x: p, y: 50 + th + 6, width: cw, opacity: 0.55)
    kids.append(s)
    kids.append(text("\(lessons) pelajaran", caption, x: p, y: h - 14 - 16, opacity: 0.55))
    kids.append(choiceMark(selected: selected, multi: false, x: w - p - 24, y: 12))
    if let tg = tag {
        let tgw = measure(tg, caption.with(.semibold)) + 16
        kids.append(frame("Tag – \(tg)", w - p - tgw, h - 14 - 20, tgw, 20, fill: solid(accent, 0.45), radius: 4, [
            text(tg, caption.with(.semibold), x: 8, y: 2, color: ink)]))
    }
    return frame("Unit \(n) – \(title)\(selected ? " (chosen)" : "")", x, y, w, h, fill: solid(white), radius: 6,
                 effects: softShadow(selected ? 0.1 : 0.05, y: 6, r: 18),
                 strokes: solid(ink, selected ? 1 : 0.06), strokeWeight: selected ? 2 : 1, kids)
}

func unitV2() -> Node {
    var kids: [Node] = [onboardingTop(step: 4)]
    let (q, top) = question("Mulai dari unit mana?", "Untuk yang baru mulai, Perkenalan paling pas. Unit lain tetap terbuka.")
    kids += q
    let units: [(String, String)] = [("Perkenalan", "Halo · Saya · Nama"), ("Keluarga", "Ibu · Ayah · Adik"), ("Angka 1–10", "Satu · Dua · Tiga"), ("Sehari-hari", "Makan · Minum · Tidur")]
    let gap = 12.0, tw = (contentW - gap) / 2, th = 176.0
    for (i, (t, s)) in units.enumerated() {
        let c = Double(i % 2), r = Double(i / 2)
        kids.append(unitTile(i + 1, t, signs: s, lessons: 3, selected: i == 0, tag: i == 0 ? "Disarankan" : nil,
                             x: side + c * (tw + gap), y: top + 28 + r * (th + gap), w: tw, h: th))
    }
    kids.append(capsuleButton("Lanjut", x: side, y: 782, w: contentW))
    return screen("02d First unit – paper", kids)
}

// MARK: 02e Daily target, with the week as a strip of bubble wrap (the streak from Progress)

func routineV2() -> Node {
    var kids: [Node] = [onboardingTop(step: 5)]
    let (q, top) = question("Berapa lama latihan tiap hari?", "Satu gelembung pecah untuk tiap hari Anda mencapai target.")
    kids += q
    // This week, Mon–Sun; today is Friday 4 December and nothing is popped yet.
    let col = W / 7, d = 44.0
    var cells: [Node] = []
    for (i, dn) in ["Sen", "Sel", "Rab", "Kam", "Jum", "Sab", "Min"].enumerated() {
        let isToday = i == 4
        cells.append(text(dn, caption2.with(.semibold), x: Double(i) * col, y: 12, opacity: isToday ? 1 : 0.5, width: col, align: .center))
        cells.append(bubble("Day \(dn)", x: Double(i) * col + (col - d) / 2, y: 32, d: d, popped: false, label: nil, faint: i < 4))
        if isToday { cells.append(rect("Today", Double(i) * col + col / 2 - 2, 82, 4, 4, fill: solid(ink), radius: 2)) }
    }
    let stripY = top + 24
    kids.append(frame("Bubble wrap – minggu ini", 0, stripY, W, 98, fill: solid(RGB(r: 0.925, g: 0.925, b: 0.93)), [
        svg("Sheet sheen", 0, 0, W, 98, "<defs><linearGradient id=\"sh2\" x1=\"0\" y1=\"0\" x2=\"1\" y2=\"1\"><stop offset=\"0\" stop-color=\"#FFFFFF\" stop-opacity=\"0.5\"/><stop offset=\"0.5\" stop-color=\"#FFFFFF\" stop-opacity=\"0\"/><stop offset=\"1\" stop-color=\"#FFFFFF\" stop-opacity=\"0.35\"/></linearGradient></defs><rect width=\"\(W)\" height=\"98\" fill=\"url(#sh2)\"/>"),
    ] + cells))
    let options: [(String, String, Bool)] = [
        ("3 menit sehari", "Satu kalimat. Cukup untuk menjaga kebiasaan.", false),
        ("5 menit sehari", "Satu kalimat, lalu ulang yang kemarin.", true),
        ("10 menit sehari", "Dua kalimat baru dan satu ulangan.", false),
    ]
    var y = stripY + 98 + 24
    for (t, s, sel) in options {
        let (n, h) = optionRow(t, subtitle: s, selected: sel, multi: false, y: y)
        kids.append(n); y += h + 12
    }
    kids.append(capsuleButton("Lanjut", x: side, y: 782, w: contentW))
    return screen("02e Daily target – paper", kids)
}

// MARK: 02f Reminder (then the system notification prompt)

func appIcon(_ d: Double) -> Node {
    frame("App icon", 0, 0, d, d, fill: solid(paper), radius: d * 0.225, strokes: solid(ink, 0.08), strokeWeight: 0.5, [
        handMotif("Hand", x: (d - 155 * d / 260) / 2 + d * 0.02, y: d * 0.08, scale: d / 260, joint: d / 22, bone: d / 30, boneOpacity: 0.9),
    ])
}

func reminderV2() -> Node {
    var kids: [Node] = [onboardingTop(step: 6)]
    let (q, top) = question("Ingatkan Anda berlatih?", "Satu notifikasi sehari, di jam yang Anda pilih. Tidak lebih.")
    kids += q
    // The notification as it will arrive.
    let nw = contentW, nh = 86.0
    var y = top + 28
    let (msg, _) = textBlock("Waktunya latihan, Andi. Pelajaran 2: “Siapa nama kamu?”", subheadline, x: 64, y: 38, width: nw - 64 - 16)
    kids.append(frame("Notification preview", side, y, nw, nh, fill: solid(white, 0.9), radius: 24, effects: softShadow(0.1, y: 10, r: 26), strokes: solid(white), strokeWeight: 1, [
        placed(appIcon(38), 14, 16),
        text("Isyarat", subheadline.with(.semibold), x: 64, y: 16),
        text("19.00", footnote, x: nw - 16 - measure("19.00", footnote) - 1, y: 17, opacity: 0.5),
        msg,
    ]))
    y += nh + 28
    // Settings for it: the time, and which days.
    let rowW = contentW
    var rows: [Node] = [
        text("Jam", body, x: 18, y: 19),
        frame("Time", rowW - 18 - 78, 12, 78, 36, fill: solid(ink, 0.06), radius: 8, [text("19.00", body, x: 0, y: 7, width: 78, align: .center)]),
        rect("Rule", 18, 60, rowW - 18, 0.5, fill: solid(ink, 0.12)),
        text("Hari", body, x: 18, y: 79),
    ]
    let days = ["S", "S", "R", "K", "J", "S", "M"], dd = 34.0, dg = (rowW - 36 - 7 * dd) / 6
    for (i, dl) in days.enumerated() {
        let on = i < 5
        rows.append(frame("Day \(i + 1)\(on ? " (on)" : "")", 18 + Double(i) * (dd + dg), 112, dd, dd, fill: on ? solid(ink) : [], radius: dd / 2,
                          strokes: on ? [] : solid(ink, 0.2), strokeWeight: on ? 0 : 1.5, [
            text(dl, footnote.with(.semibold), x: 0, y: 8, color: on ? white : ink, opacity: on ? 1 : 0.6, width: dd, align: .center)]))
    }
    kids.append(frame("Reminder settings", side, y, rowW, 162, fill: solid(white), radius: 14, effects: softShadow(0.04, y: 3, r: 10), strokes: solid(ink, 0.08), strokeWeight: 1, rows))
    y += 162 + 12
    kids.append(text("Senin sampai Jumat. Bisa diubah di Pengaturan.", footnote, x: side, y: y, opacity: 0.55))
    kids.append(capsuleButton("Izinkan notifikasi", x: side, y: 730, w: contentW))
    kids.append(glassButton("Nanti saja", x: (W - 140) / 2, y: 792, w: 140, h: 44, tint: .clear))
    return screen("02f Reminder – paper", kids)
}

// MARK: 02g Plan ready: the answers as one printed slip, the first lesson under it

func planV2() -> Node {
    var kids: [Node] = []
    let (t, th) = textBlock("Rencana Anda siap, Andi.", titleRegular, x: side, y: 92, width: contentW)
    kids.append(t)
    var y = 92 + th + 8
    kids.append(text("Semua bisa diubah di Pengaturan.", subheadline, x: side, y: y, opacity: 0.55))
    y += 20 + 24
    let cw = contentW, p = 18.0, ci = cw - p * 2
    var slip: [Node] = [
        text("Rencana belajar", caption.with(.semibold), x: p, y: 16, opacity: 0.55),
        text("4 Des 2026", caption, x: cw - p - measure("4 Des 2026", caption) - 1, y: 16, opacity: 0.55),
        rect("Rule", p, 40, ci, 1, fill: solid(ink, 0.85)),
        rect("Rule thin", p, 43, ci, 0.5, fill: solid(ink, 0.5)),
    ]
    let lines: [(String, String)] = [
        ("Tujuan", "Keluarga dan teman Tuli"),
        ("Tingkat", "Baru mulai"),
        ("Mulai dari", "Unit 1 · Perkenalan"),
        ("Target", "5 menit sehari"),
        ("Pengingat", "19.00, Senin–Jumat"),
    ]
    var ly = 54.0
    for (i, (k, v)) in lines.enumerated() {
        let vs = subheadline.with(.semibold)
        slip.append(text(k, subheadline, x: p, y: ly + 12, opacity: 0.6))
        slip.append(text(v, vs, x: cw - p - measure(v, vs) - 1, y: ly + 12))
        if i < lines.count - 1 { slip.append(rect("Rule \(i + 1)", p, ly + 43.5, ci, 0.5, fill: solid(ink, 0.12))) }
        ly += 44
    }
    let slipH = ly + 10
    kids.append(frame("Plan slip", side, y, cw, slipH, fill: solid(white), radius: 6, effects: softShadow(0.09, y: 10, r: 26), slip))
    y += slipH + 28
    kids.append(text("Pelajaran pertama", caption.with(.semibold), x: side, y: y, opacity: 0.55))
    y += 16 + 10
    var first = lessonCard(1, unit: "Perkenalan", sentence: "Halo, saya senang bertemu kamu.", signs: ["Halo", "Saya", "Senang", "Bertemu", "Kamu"], state: "next", x: side, y: y, w: contentW)
    first["y"] = y
    kids.append(first)
    kids.append(capsuleButton("Lanjut", x: side, y: 782, w: contentW))
    return screen("02g Plan ready – paper", kids)
}

// MARK: - v2 Review tab "Ulang" (after Mobbin's Mimo practice flow)
// A third tab for going back over what is already learned: locked until the first lesson is done, a one-time
// explainer, then a daily review on top, review by lesson, the review stats, and free practice at the bottom.
// Everything here only uses signs the learner has already taught the app, so nothing needs recording first.

let learned = ["Halo", "Saya", "Senang", "Bertemu", "Kamu"]
let reviewOrder = ["Senang", "Saya", "Kamu", "Halo", "Bertemu"]   // shuffled, never the sentence order

func tabHeader(_ title: String, _ helper: String) -> [Node] {
    [text(title, titleRegular, x: side, y: 72),
     text(helper, subheadline, x: side, y: 116, opacity: 0.55)]
}

/// Section label with an optional action on the right.
func sectionLabel(_ s: String, y: Double, action: String? = nil) -> Node {
    var kids: [Node] = [text(s, headline, x: 0, y: 0)]
    if let a = action { kids.append(text(a, subheadline, x: contentW - measure(a, subheadline) - 1, y: 1, opacity: 0.55)) }
    return frame("Section – \(s)", side, y, contentW, 22, kids)
}

func bottomFade() -> Node {
    svg("Fade", 0, H - 190, W, 190, "<defs><linearGradient id=\"f\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\"><stop offset=\"0\" stop-color=\"#F3F3F1\" stop-opacity=\"0\"/><stop offset=\"0.55\" stop-color=\"#F3F3F1\" stop-opacity=\"0.95\"/></linearGradient></defs><rect width=\"\(W)\" height=\"190\" fill=\"url(#f)\"/>")
}

/// Today's review as a printed card: the five learned signs, shuffled; or stamped done.
func dailyReviewCard(y: Double, done: Bool) -> Node {
    let w = contentW, p = 18.0, cw = w - p * 2
    var kids: [Node] = [
        text("Ulangan harian · Jumat, 4 Des", caption.with(.semibold), x: p, y: 16, opacity: 0.55),
        rect("Rule", p, 40, cw, 1, fill: solid(ink, 0.85)),
        rect("Rule thin", p, 43, cw, 0.5, fill: solid(ink, 0.5)),
    ]
    if done {
        kids.append(frame("Done", w - p - 74, 12, 74, 24, fill: solid(accent), radius: 12, [
            placed(checkmarkIcon("checkmark", 0, 0, size: 14, stroke: 2.4, color: "#111111"), 9, 5),
            text("Selesai", caption.with(.semibold), x: 26, y: 4, color: ink)]))
        let (t, th) = textBlock("Semua 5 isyarat masih terbaca.", serifTitle, x: p, y: 56, width: cw)
        kids.append(t)
        var ty = 56 + th + 10
        kids.append(text("Yang paling lama tertahan: Bertemu (1,4 detik)", footnote, x: p, y: ty, opacity: 0.6))
        ty += 18 + 18
        kids.append(text("Ulangan berikutnya besok, dengan isyarat dari Pelajaran 2 bila sudah selesai.", footnote, x: p, y: ty, opacity: 0.55, width: cw))
        ty += 36 + 18
        return frame("Daily review – done", side, y, w, ty, fill: solid(white), radius: 6, effects: softShadow(0.09, y: 10, r: 26), kids)
    }
    let meta = "5 isyarat · ±3 menit"
    kids.append(text(meta, caption, x: w - p - measure(meta, caption) - 1, y: 16, opacity: 0.55))
    let (t, th) = textBlock("Isyarat dari Perkenalan, diacak.", serifTitle, x: p, y: 56, width: cw - 80)
    kids.append(t)
    var ty = 56 + th + 10
    kids.append(text(reviewOrder.joined(separator: "  ·  "), footnote, x: p, y: ty, opacity: 0.55))
    ty += 18 + 16
    kids.append(glassButton("Mulai", x: p, y: ty, w: 112, h: 44))
    kids.append(handMotif("Hand", x: w - p - 155 * 0.4, y: 50, scale: 0.4, joint: 2.6, bone: 1.8, boneOpacity: 0.9))
    ty += 44 + 18
    return frame("Daily review", side, y, w, ty, fill: solid(white), radius: 6, effects: softShadow(0.09, y: 10, r: 26), kids)
}

/// One lesson in the "by lesson" row: done lessons can be reviewed, later ones wait.
func lessonReviewTile(_ n: Int, _ sentence: String, state: String, x: Double, y: Double) -> Node {
    let w = 206.0, h = 128.0, p = 14.0
    var kids: [Node] = [
        text("Perkenalan · Pelajaran \(n)", caption.with(.semibold), x: p, y: 14, opacity: 0.55),
    ]
    let (s, _) = textBlock(sentence, headline, x: p, y: 38, width: w - p * 2)
    kids.append(s)
    switch state {
    case "reviewed":
        kids.append(text("Diulang hari ini", footnote, x: p, y: h - 14 - 18, opacity: 0.6))
        kids.append(choiceMark(selected: true, multi: false, x: w - p - 24, y: h - 14 - 21))
    case "ready":
        kids.append(text("Siap diulang", footnote, x: p, y: h - 14 - 18, opacity: 0.6))
        kids.append(frame("Go", w - p - 28, h - 14 - 26, 28, 28, fill: solid(ink, 0.06), radius: 14, [
            placed(strokeIcon("chevron.right", 8, 12, width: 2, "M2 1.5 L6.5 6 L2 10.5"), 11, 8)]))
    default:
        kids.append(text("Selesaikan dulu", footnote, x: p, y: h - 14 - 18, opacity: 0.45))
    }
    var f = frame("Lesson \(n) – \(state)", x, y, w, h, fill: solid(white), radius: 10,
                  effects: state == "locked" ? [] : softShadow(0.05, y: 4, r: 12),
                  strokes: solid(ink, state == "locked" ? 0.1 : 0.06), strokeWeight: 1, kids)
    if state == "locked" { f["opacity"] = 0.55 }
    return f
}

func statTile(_ value: String, _ label: String, x: Double, y: Double, w: Double) -> Node {
    frame("Stat – \(label)", x, y, w, 76, fill: solid(white), radius: 10, strokes: solid(ink, 0.06), strokeWeight: 1, [
        text(value, title2.with(.semibold), x: 14, y: 12),
        text(label, footnote, x: 14, y: 46, opacity: 0.55),
    ])
}

func freePracticeCard(y: Double) -> Node {
    let w = contentW
    let (d, dh) = textBlock("Peragakan isyarat apa saja yang sudah diajarkan. Aplikasi menebak yang mana.", subheadline, x: 18, y: 44, width: w - 36 - 70, opacity: 0.6)
    return frame("Free practice", side, y, w, 44 + dh + 16 + 44 + 18, fill: solid(white), radius: 10, strokes: solid(ink, 0.06), strokeWeight: 1, [
        text("Latihan bebas", headline, x: 18, y: 16),
        d,
        handMotif("Hand", x: w - 18 - 155 * 0.28, y: 18, scale: 0.28, joint: 2, bone: 1.4, boneOpacity: 0.9),
        glassButton("Buka kamera", x: 18, y: 44 + dh + 16, w: 140, h: 44, tint: .grey),
    ])
}

/// The filled tab: before (13c) and after (13e) today's review.
func reviewTab(done: Bool) -> Node {
    var kids = tabHeader("Ulang", "Supaya isyarat yang sudah dipelajari tetap teringat.")
    var y = 156.0
    let card = dailyReviewCard(y: y, done: done)
    kids.append(card)
    y += (card["height"] as! Double) + 28
    kids.append(sectionLabel("Ulang per pelajaran", y: y, action: "Lihat semua"))
    y += 22 + 12
    kids.append(frame("Lessons row", 0, y, W, 128, clip: true, [
        lessonReviewTile(1, "Halo, saya senang bertemu kamu.", state: done ? "reviewed" : "ready", x: side, y: 0),
        lessonReviewTile(2, "Siapa nama kamu?", state: "locked", x: side + 218, y: 0),
    ]))
    y += 128 + 28
    kids.append(sectionLabel("Kemajuan ulangan", y: y))
    y += 22 + 12
    let tw = (contentW - 12) / 2
    kids.append(statTile(done ? "3" : "2", "Ulangan selesai", x: side, y: y, w: tw))
    kids.append(statTile(done ? "9 menit" : "6 menit", "Waktu mengulang", x: side + tw + 12, y: y, w: tw))
    y += 76 + 28
    kids.append(freePracticeCard(y: y))
    kids.append(bottomFade())
    kids.append(tabBarV2(selected: 1))
    return screen(done ? "13e Review – done today" : "13c Review", kids)
}

// MARK: 13a Locked: nothing learned yet

func reviewLockedV2() -> Node {
    var kids = tabHeader("Ulang", "Supaya isyarat yang sudah dipelajari tetap teringat.")
    // Three blank cards, waiting to be filled: the review stack before there is anything in it.
    let w = 250.0, x = (W - w) / 2
    for i in 0..<3 {
        let cy = 196 + Double(i) * 26
        let ww = w - Double(2 - i) * 24
        kids.append(frame("Blank card \(i + 1)", x + Double(2 - i) * 12, cy, ww, 150, fill: solid(white, i == 2 ? 1 : 0.7), radius: 6,
                          effects: softShadow(0.06, y: 6, r: 16), strokes: solid(ink, 0.06), strokeWeight: 1,
                          i == 2 ? [rect("Rule", 16, 36, ww - 32, 1, fill: solid(ink, 0.2)), rect("Rule thin", 16, 39, ww - 32, 0.5, fill: solid(ink, 0.15)),
                                    rect("Line", 16, 58, ww * 0.55, 10, fill: solid(ink, 0.07), radius: 5),
                                    rect("Line", 16, 78, ww * 0.35, 10, fill: solid(ink, 0.07), radius: 5)] : []))
    }
    let (t, th) = textBlock("Belum ada yang bisa diulang", title3.with(.semibold), x: side, y: 430, width: contentW, align: .center)
    kids.append(t)
    let (b, bh) = textBlock("Selesaikan Pelajaran 1. Isyarat yang sudah Anda ajarkan ke aplikasi akan muncul di sini untuk diulang tiap hari.", subheadline, x: 44, y: 430 + th + 8, width: W - 88, opacity: 0.6, align: .center)
    kids.append(b)
    kids.append(glassButton("Lanjutkan Pelajaran 1", x: (W - 230) / 2, y: 430 + th + 8 + bh + 24, w: 230, h: 50))
    kids.append(tabBarV2(selected: 1))
    return screen("13a Review – locked", kids)
}

// MARK: 13b First visit: what this tab is for, as a sheet over the filled tab

func reviewIntroV2() -> Node {
    let under = reviewTab(done: false)
    var all = under["children"] as! [Node]
    let chrome = Array(all.suffix(2))
    all.removeLast(2)
    var kids = all
    kids.append(rect("Dim", 0, 0, W, H, fill: solid(black, 0.3)))
    let p = 24.0, sw = W - 16, iw = sw - p * 2
    var s: [Node] = [
        rect("Grabber", (sw - 36) / 2, 8, 36, 5, fill: solid(ink, 0.18), radius: 2.5),
        handMotif("Hand", x: (sw - 155 * 0.62) / 2 + 6, y: 30, scale: 0.62, joint: 3.4, bone: 2.4, boneOpacity: 0.9),
    ]
    var y = 30 + 225 * 0.62 + 14
    s.append(text("Ulang", title2.with(.semibold), x: 0, y: y, width: sw, align: .center))
    y += 28 + 6
    let (lead, lh) = textBlock("Isyarat yang jarang dipakai cepat terlupa. Beberapa menit sehari cukup untuk menjaganya.", subheadline, x: p, y: y, width: iw, opacity: 0.6, align: .center)
    s.append(lead); y += lh + 22
    let points: [(Node, String, String)] = [
        (calendarIcon("#111111"), "Ulangan harian", "Lima isyarat dari pelajaran yang sudah selesai, diacak. Sekitar 3 menit."),
        (restartIconColored("#111111"), "Ulang per pelajaran", "Peragakan lagi kalimat dari pelajaran mana pun yang sudah selesai."),
        (handPointsIcon(), "Latihan bebas", "Peragakan isyarat apa saja; aplikasi menebak isyarat yang mana."),
    ]
    for (icon, t, d) in points {
        let (dn, dh) = textBlock(d, footnote, x: 40, y: 22, width: iw - 40, opacity: 0.6)
        s.append(frame("Point – \(t)", p, y, iw, 22 + dh, [placed(icon, 0, 0), text(t, headline, x: 40, y: 0), dn]))
        y += 22 + dh + 18
    }
    y += 6
    s.append(glassButton("Mengerti", x: p, y: y, w: iw, h: 52))
    y += 52 + 34 + 8
    kids.append(frame("Intro sheet", 8, H - 8 - y, sw, y, fill: solid(white), radius: 34, effects: softShadow(0.15, y: -4, r: 30), s))
    var n = under; n["name"] = "13b Review – first visit"; n["children"] = kids + chrome
    return n
}

// MARK: 13d The daily review itself: one sign at a time, no sentence around it

func reviewSessionV2(step: Int = 1, progress: Double = 0.55) -> Node {
    let count = "\(step + 1) dari 5"
    var kids: [Node] = [
        text("Ulangan harian", caption.with(.semibold), x: sheetP, y: 16, opacity: 0.55),
        text(count, caption, x: sheetW - sheetP - measure(count, caption) - 1, y: 16, opacity: 0.55),
        rect("Rule", sheetP, 40, sheetInner, 1, fill: solid(ink, 0.85)),
        rect("Rule thin", sheetP, 43, sheetInner, 0.5, fill: solid(ink, 0.5)),
    ]
    var y = 58.0
    let word = reviewOrder[step]
    kids.append(frame("Prompt", sheetP, y, sheetInner, 86, [
        text("Isyaratkan", subheadline, x: 0, y: 0, opacity: 0.55),
        text(word, serifWord, x: 0, y: 20),
        glassButton("Contoh", x: measure(word, serifWord) + 12, y: 27, w: 96, h: 34, tint: .grey),
        text("Tahan sebentar…", footnote, x: 0, y: 68, opacity: 0.6),
        holdRingV2(progress: progress, x: sheetInner - 68, y: 9),
    ]))
    y += 86 + 22
    // Five segments: done in deep green, current in ink, the rest faint. Words stay hidden until reached.
    let gap = 6.0, segW = (sheetInner - gap * 4) / 5
    var segs: [Node] = []
    for i in 0..<5 {
        let fill: [[String: Any]] = i < step ? solid(RGB(r: 0.078, g: 0.627, b: 0.435)) : (i == step ? solid(ink) : solid(ink, 0.1))
        segs.append(rect("Segment \(i + 1)", Double(i) * (segW + gap), 0, segW, 6, fill: fill, radius: 3))
        segs.append(text(i < step ? reviewOrder[i] : (i == step ? "Sekarang" : "?"), caption, x: Double(i) * (segW + gap), y: 14,
                         opacity: i <= step ? 0.7 : 0.35, width: segW, align: .center))
    }
    kids.append(frame("Review progress", sheetP, y, sheetInner, 30, segs))
    y += 30 + 20
    let s = sheet("Review sheet", height: y, kids)
    let sheetY = s["y"] as! Double
    return screen("13d Review – session", [
        lessonTopBar("Ulangan harian", "Perkenalan · 5 isyarat"),
        cameraPrint(y: 120, h: sheetY + 44 - 120),
        s,
    ])
}

// MARK: - v2 lesson flow additions (after Mobbin's Mimo "Completing a lesson")
// Mimo opens a lesson with an intro, checks understanding with tap-to-answer questions that end in a feedback panel
// ("That's right" / "Almost there" with Skip and Try again), and closes with stats, the streak, and a widget prompt.
// Isyarat keeps that rhythm around its own camera loop: an intro that lays out the lesson's three steps, a "what does
// this sign mean?" check before the learner records anything, a feedback state for a camera miss, then stats,
// the first popped bubble, and the widget. Mimo's leaderboard has no counterpart: Isyarat has no social features.

let deepGreen = RGB(r: 0.078, g: 0.627, b: 0.435)   // accentDeepHex
let missTint = RGB(r: 0.98, g: 0.88, b: 0.86)

/// Round mark for feedback: a check on the accent, or an x on a pale red.
func feedbackMark(correct: Bool) -> Node {
    if correct {
        return frame("Mark – correct", 0, 0, 36, 36, fill: solid(accent), radius: 18, [checkmarkIcon("checkmark", 9, 9, size: 18, stroke: 2.6, color: "#111111")])
    }
    return frame("Mark – miss", 0, 0, 36, 36, fill: solid(missTint), radius: 18, [
        svg("xmark", 12, 12, 12, 12, "<path d=\"M1.5 1.5 L10.5 10.5 M10.5 1.5 L1.5 10.5\" stroke=\"#C4271C\" stroke-width=\"2.4\" stroke-linecap=\"round\"/>")])
}

/// The panel that slides up after an answer: mark, verdict, one line, then the next action(s).
func feedbackPanel(correct: Bool, title: String, body: String, primary: String, secondary: String? = nil, width: Double = sheetW, inset: Double = sheetP) -> (Node, Double) {
    let iw = width - inset * 2
    let (b, bh) = textBlock(body, subheadline, x: 48, y: 24, width: iw - 48, opacity: 0.65)
    var kids: [Node] = [
        feedbackMark(correct: correct),
        text(title, headline, x: 48, y: 0, color: correct ? ink : redOnPaper),
        b,
    ]
    let by = max(36, 24 + bh) + 16
    if let s = secondary {
        let bw = (iw - 10) / 2
        kids.append(glassButton(s, x: 0, y: by, w: bw, h: 50, tint: .grey))
        kids.append(glassButton(primary, x: bw + 10, y: by, w: bw, h: 50))
    } else {
        kids.append(glassButton(primary, x: 0, y: by, w: iw, h: 50))
    }
    let h = by + 50
    return (frame("Feedback – \(correct ? "correct" : "miss")", inset, 0, iw, h, kids), h)
}

// MARK: 07a Lesson intro: what the sentence is for and the three steps ahead

func lessonIntroV2() -> Node {
    var kids: [Node] = [lessonTopBar("Perkenalan", "Pelajaran 1 dari 3")]
    var card = lessonCard(1, unit: "Perkenalan", sentence: "Halo, saya senang bertemu kamu.", signs: learned, state: "next", x: side, y: 0, w: contentW)
    card["y"] = 132.0
    kids.append(card)
    var y = 132 + (card["height"] as! Double) + 26
    let (u, uh) = textBlock("Dipakai saat pertama kali bertemu seseorang. Ekspresi wajah ikut membawa arti: tersenyum saat mengisyaratkan “senang”.", body, x: side, y: y, width: contentW, opacity: 0.7)
    kids.append(u); y += uh + 28
    kids.append(sectionLabel("Langkah pelajaran ini", y: y)); y += 22 + 14
    let steps: [(String, String)] = [
        ("Kenali", "Tonton tiap isyarat, lalu tebak artinya."),
        ("Ajari aplikasi", "Rekam tiap isyarat 3 kali dengan kamera depan."),
        ("Peragakan", "Isyaratkan kalimatnya dari awal sampai akhir."),
    ]
    for (i, (t, d)) in steps.enumerated() {
        let (dn, dh) = textBlock(d, subheadline, x: 44, y: 22, width: contentW - 44, opacity: 0.6)
        kids.append(frame("Step \(i + 1) – \(t)", side, y, contentW, 22 + dh, [
            frame("Number", 0, 0, 28, 28, fill: i == 0 ? solid(ink) : [], radius: 14, strokes: i == 0 ? [] : solid(ink, 0.25), strokeWeight: 1.5, [
                text("\(i + 1)", footnote.with(.semibold), x: 0, y: 5, color: i == 0 ? white : ink, width: 28, align: .center)]),
            text(t, headline, x: 44, y: 0),
            dn,
        ]))
        if i < steps.count - 1 { kids.append(rect("Connector", side + 13, y + 32, 2, 10 + dh - 4, fill: solid(ink, 0.12), radius: 1)) }
        y += 22 + dh + 18
    }
    kids.append(capsuleButton("Mulai", x: side, y: 782, w: contentW))
    return screen("07a Lesson intro – paper", kids)
}

// MARK: 07b–d Recognise: watch a sign, pick its meaning

/// state: "picked" (answer chosen, not checked), "correct", "miss".
func recogniseV2(state: String) -> Node {
    var kids: [Node] = [lessonTopBar("Kenali isyarat", "Perkenalan · 3 dari 5")]
    let (q, qh) = textBlock("Apa arti isyarat ini?", questionTitle, x: side, y: 128, width: contentW)
    kids.append(q)
    let vy = 128 + qh + 18, vh = 236.0
    kids.append(frame("Video print", side, vy, contentW, vh, fill: solid(white), radius: 8, effects: softShadow(0.1, y: 10, r: 26), [
        signerStill("Video", x: 6, y: 6, w: contentW - 12, h: vh - 12, radius: 4),
        frame("Speed", contentW - 6 - 12 - 58, 18, 58, 28, fill: solid(black, 0.5), radius: 14, [text("0,5×", footnote.with(.semibold), x: 0, y: 5, color: white, width: 58, align: .center)]),
        frame("Replay", 18, vh - 6 - 12 - 40, 40, 40, fill: solid(black, 0.5), radius: 20, [placed(restartIconColored("#FFFFFF"), 10, 10)]),
    ]))
    var y = vy + vh + 22
    let answer = "Senang", wrong = "Bertemu"
    for opt in ["Bertemu", "Senang", "Halo"] {
        let picked = state == "miss" ? opt == wrong : opt == answer
        var (n, h) = optionRow(opt, selected: picked, multi: false, y: y)
        if picked && state == "correct" { n["strokes"] = solid(deepGreen); n["strokeWeight"] = 2.0 }
        if picked && state == "miss" { n["strokes"] = solid(redOnPaper); n["strokeWeight"] = 2.0 }
        if state != "picked" && !picked { n["opacity"] = 0.5 }
        kids.append(n); y += h + 10
    }
    switch state {
    case "picked":
        kids.append(capsuleButton("Periksa", x: side, y: 782, w: contentW))
        return screen("07b Recognise – answer picked", kids)
    case "correct":
        let (p, ph) = feedbackPanel(correct: true, title: "Benar, itu “Senang”.", body: "Berikutnya: Bertemu.", primary: "Lanjut")
        kids.append(sheet("Feedback sheet", height: ph + 40, [placed(p, sheetP, 20)]))
        return screen("07c Recognise – correct", kids)
    default:
        let (p, ph) = feedbackPanel(correct: false, title: "Belum tepat", body: "Itu isyarat “Bertemu”. Tonton sekali lagi dengan kecepatan 0,5×.", primary: "Coba lagi", secondary: "Lewati")
        kids.append(sheet("Feedback sheet", height: ph + 40, [placed(p, sheetP, 20)]))
        return screen("07d Recognise – miss", kids)
    }
}

// MARK: 08c Practice – the camera did not read the sign

func practiceMissV2() -> Node {
    var kids = sheetHeader(step: 2)
    let (sent, sh) = sentenceV2(step: 2, y: 56)
    kids.append(sent)
    var y = 56 + sh + 18
    let (p, ph) = feedbackPanel(correct: false, title: "Belum terbaca", body: "Tangan kanan keluar dari bingkai. Mundur sedikit sampai kedua tangan terlihat.", primary: "Coba lagi", secondary: "Lewati")
    kids.append(placed(p, sheetP, y))
    y += ph + 18
    kids.append(stepRowV2(step: 2, y: y))
    y += 62 + 18
    let s = sheet("Lesson sheet", height: y, kids)
    let sheetY = s["y"] as! Double
    return screen("08c Practice – not read – paper", [
        lessonTopBar("Perkenalan", "Pelajaran 1 dari 3"),
        cameraPrint(y: 120, h: sheetY + 44 - 120, skeleton: false),
        s,
    ])
}

// MARK: 10b Lesson stats

func lessonStatsV2() -> Node {
    var kids: [Node] = []
    kids.append(frame("Done badge", (W - 96) / 2, 132, 96, 96, fill: solid(accent), radius: 48, effects: softShadow(0.1, y: 10, r: 24), [
        checkmarkIcon("checkmark", 24, 24, size: 48, stroke: 5, color: "#111111")]))
    kids.append(text("Pelajaran 1 selesai", titleRegular, x: 0, y: 256, width: W, align: .center))
    kids.append(text("Anda bisa memperkenalkan diri dalam BISINDO.", subheadline, x: 0, y: 304, opacity: 0.6, width: W, align: .center))
    let tw = (contentW - 20) / 3
    let stats: [(String, String)] = [("5", "isyarat diajarkan"), ("4 dari 5", "terbaca sekali coba"), ("3 menit", "waktu latihan")]
    for (i, (v, l)) in stats.enumerated() {
        kids.append(frame("Stat – \(l)", side + Double(i) * (tw + 10), 360, tw, 84, fill: solid(white), radius: 10, strokes: solid(ink, 0.06), strokeWeight: 1, [
            text(v, headline, x: 12, y: 14),
            text(l, caption, x: 12, y: 40, opacity: 0.55, width: tw - 24),
        ]))
    }
    var y = 360.0 + 84 + 26
    kids.append(frame("Daily target", side, y, contentW, 70, fill: solid(white), radius: 10, strokes: solid(ink, 0.06), strokeWeight: 1, [
        text("Target harian", subheadline, x: 16, y: 14),
        text("3 dari 5 menit", subheadline.with(.semibold), x: contentW - 16 - measure("3 dari 5 menit", subheadline.with(.semibold)) - 1, y: 14),
        rect("Track", 16, 46, contentW - 32, 8, fill: solid(ink, 0.08), radius: 4),
        rect("Done", 16, 46, (contentW - 32) * 0.6, 8, fill: solid(deepGreen), radius: 4),
    ]))
    y += 70 + 14
    kids.append(text("Dua menit lagi untuk memecahkan gelembung hari ini.", footnote, x: side, y: y, opacity: 0.55))
    kids.append(capsuleButton("Lanjut", x: side, y: 782, w: contentW))
    return screen("10b Lesson stats – paper", kids)
}

// MARK: 10c First bubble popped (the streak starts)

func streakStartV2() -> Node {
    var kids: [Node] = []
    kids.append(glassButton("Bagikan", x: W - 16 - 100, y: 60, w: 100, h: 44, tint: .clear))
    // One big bubble, popped.
    var big = bubble("Today – big", x: (W - 170) / 2, y: 150, d: 170, popped: true, label: nil, faint: false)
    big["name"] = "Bubble – hari ini"
    kids.append(big)
    kids.append(text("1", Style(size: 56, weight: .semibold, lineHeight: 64, tracking: -1.5, rounded: false), x: 0, y: 150 + 53, width: W, align: .center))
    let (t, th) = textBlock("Gelembung pertama pecah", titleRegular, x: side, y: 348, width: contentW, align: .center)
    kids.append(t)
    let (b, bh) = textBlock("Satu gelembung pecah untuk tiap hari Anda mencapai target. Besok, gelembung kedua.", subheadline, x: 44, y: 348 + th + 10, width: W - 88, opacity: 0.6, align: .center)
    kids.append(b)
    let stripY = 348 + th + 10 + bh + 30
    let col = W / 7, d = 44.0
    var cells: [Node] = []
    for (i, dn) in ["Sen", "Sel", "Rab", "Kam", "Jum", "Sab", "Min"].enumerated() {
        let isToday = i == 4
        cells.append(text(dn, caption2.with(.semibold), x: Double(i) * col, y: 12, opacity: isToday ? 1 : 0.5, width: col, align: .center))
        cells.append(bubble("Day \(dn)", x: Double(i) * col + (col - d) / 2, y: 32, d: d, popped: isToday, label: nil, faint: i < 4))
    }
    kids.append(frame("Bubble wrap – minggu ini", 0, stripY, W, 90, fill: solid(RGB(r: 0.925, g: 0.925, b: 0.93)), cells))
    kids.append(capsuleButton("Lanjut", x: side, y: 782, w: contentW))
    return screen("10c Streak started – paper", kids)
}

// MARK: 10d Widget offer

func widgetOfferV2() -> Node {
    var kids: [Node] = []
    // A Home Screen in miniature: app icons as blanks, the Isyarat widget filled in.
    let pw = 284.0, ph = 360.0, px = (W - pw) / 2, py = 92.0
    var phone: [Node] = []
    let g = 18.0, cell = (pw - g * 5) / 4
    for r in 0..<5 { for c in 0..<4 {
        if r < 2 && c < 2 { continue }
        phone.append(rect("App", g + Double(c) * (cell + g), 40 + Double(r) * (cell + 22), cell, cell, fill: solid(ink, 0.07), radius: cell * 0.225))
    } }
    let ww = cell * 2 + g, wh = cell * 2 + 22
    var w: [Node] = [
        text("Isyarat", caption2.with(.semibold), x: 10, y: 9, opacity: 0.55),
        text("1 hari", Style(size: 20, weight: .semibold, lineHeight: 24, tracking: -0.4, rounded: false), x: 10, y: 24),
    ]
    let bd = (ww - 20 - 6 * 2) / 7
    for i in 0..<7 {
        w.append(frame("Dot \(i + 1)", 10 + Double(i) * (bd + 2), 56, bd, bd, fill: i == 4 ? solid(ink) : solid(ink, i < 4 ? 0.06 : 0.12), radius: bd / 2))
    }
    w.append(text("Berikutnya", caption2, x: 10, y: wh - 36, opacity: 0.55))
    w.append(text("Pelajaran 2", caption2.with(.semibold), x: 10, y: wh - 22))
    phone.append(frame("Isyarat widget", g, 40, ww, wh, fill: solid(white), radius: 18, effects: softShadow(0.08, y: 4, r: 12), w))
    kids.append(frame("Home Screen", px, py, pw, ph, fill: solid(RGB(r: 0.9, g: 0.9, b: 0.89)), radius: 38, clip: true,
                      strokes: solid(ink, 0.12), strokeWeight: 6, [rect("Island", (pw - 70) / 2, 12, 70, 20, fill: solid(black), radius: 10)] + phone))
    kids.append(svg("Fade", 0, py + ph - 120, W, 122, "<defs><linearGradient id=\"wf\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\"><stop offset=\"0\" stop-color=\"#F3F3F1\" stop-opacity=\"0\"/><stop offset=\"0.8\" stop-color=\"#F3F3F1\" stop-opacity=\"1\"/></linearGradient></defs><rect width=\"\(W)\" height=\"122\" fill=\"url(#wf)\"/>"))
    let (t, th) = textBlock("Pasang widget Isyarat", titleRegular, x: side, y: 478, width: contentW, align: .center)
    kids.append(t)
    let (b, _) = textBlock("Gelembung minggu ini dan pelajaran berikutnya, langsung di Layar Utama. Ketuk untuk mulai latihan.", subheadline, x: 40, y: 478 + th + 10, width: W - 80, opacity: 0.6, align: .center)
    kids.append(b)
    kids.append(capsuleButton("Tambahkan widget", x: side, y: 730, w: contentW))
    kids.append(glassButton("Nanti saja", x: (W - 140) / 2, y: 792, w: 140, h: 44, tint: .clear))
    return screen("10d Widget – paper", kids)
}

// MARK: - Write

let dir = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "design")
let screens: [(String, Node)] = [
    ("screen-1-practice", practiceScreen(name: "Isyarat – Latihan", step: 2, progress: 0.65, status: "Bagus, tahan sebentar…")),
    ("screen-2-needs-training", needsTrainingScreen()),
    ("screen-3-record", recordScreen()),
    ("screen-4-complete", completionScreen()),
    ("v1-01-welcome", welcomeScreen()),
    ("v1-02-how-it-works", howItWorksScreen()),
    ("v1-03-camera-access", cameraAccessScreen()),
    ("v1-04-camera-blocked", cameraBlockedScreen()),
    ("v1-05-home", homeScreen()),
    ("v1-06-lesson-detail", lessonDetailScreen()),
    ("v1-07-sign-reference", signReferenceScreen()),
    ("v1-08-practice", practiceScreen(name: "08 Practice", step: 2, progress: 0.65, status: "Bagus, tahan sebentar…", v1: true)),
    ("v1-08b-practice-not-taught", needsTrainingScreen(v1: true)),
    ("v1-09-teach", recordScreen(v1: true)),
    ("v1-10-complete", completionScreen(v1: true)),
    ("v1-11-progress", progressScreen()),
    ("v1-12-settings", settingsScreen()),
]
setLight()
interMode = true
largeTitle = titleRegular
let screensV2: [(String, Node)] = [
    ("v2-01-welcome", welcomeV2()),
    ("v2-02-how-it-works", howItWorksScreen()),
    ("v2-02a-name", nameV2()),
    ("v2-02b-reason", reasonV2()),
    ("v2-02c-level", levelV2()),
    ("v2-02d-first-unit", unitV2()),
    ("v2-02e-daily-target", routineV2()),
    ("v2-02f-reminder", reminderV2()),
    ("v2-02g-plan", planV2()),
    ("v2-03-camera-access", cameraAccessScreen()),
    ("v2-04-camera-blocked", cameraBlockedScreen()),
    ("v2-05-home", homeV2()),
    ("v2-06-lesson-detail", lessonDetailV2()),
    ("v2-07-sign-reference", signReferenceScreen()),
    ("v2-07a-lesson-intro", lessonIntroV2()),
    ("v2-07b-recognise", recogniseV2(state: "picked")),
    ("v2-07c-recognise-correct", recogniseV2(state: "correct")),
    ("v2-07d-recognise-miss", recogniseV2(state: "miss")),
    ("v2-08-practice", practiceV2()),
    ("v2-08b-practice-not-taught", notTaughtV2()),
    ("v2-08c-practice-miss", practiceMissV2()),
    ("v2-09-teach", teachV2()),
    ("v2-10-complete", completeV2()),
    ("v2-10b-lesson-stats", lessonStatsV2()),
    ("v2-10c-streak-start", streakStartV2()),
    ("v2-10d-widget", widgetOfferV2()),
    ("v2-11-progress", progressV2()),
    ("v2-13a-review-locked", reviewLockedV2()),
    ("v2-13b-review-intro", reviewIntroV2()),
    ("v2-13c-review", reviewTab(done: false)),
    ("v2-13d-review-session", reviewSessionV2()),
    ("v2-13e-review-done", reviewTab(done: true)),
    ("v2-12-settings", settingsScreen()),
]
interMode = false
setDark()
let allScreens = screens + screensV2
/// The bridge's importer stacks children in reverse, so flip every child list to keep the SwiftUI z-order.
func reversedForImport(_ n: Node) -> Node {
    var n = n
    if let kids = n["children"] as? [Node] { n["children"] = kids.reversed().map(reversedForImport) }
    return n
}
/// Text nodes whose weight the importer drops: path of names under the screen root → font style.
func weightFixes(_ n: Node, path: [String] = []) -> [[String: String]] {
    let here = path + [n["name"] as? String ?? ""]
    var out: [[String: String]] = []
    if n["type"] as? String == "TEXT", let fn = n["fontName"] as? [String: String], fn["style"] != "Regular" {
        out.append(["path": here.dropFirst().joined(separator: "/"), "family": fn["family"]!, "style": fn["style"]!])
    }
    for k in n["children"] as? [Node] ?? [] { out += weightFixes(k, path: here) }
    return out
}
/// Glass buttons in a screen: where each sits and what it says, so an import can swap them for real kit instances.
func glassButtons(_ n: Node, path: [String] = []) -> [[String: Any]] {
    let name = n["name"] as? String ?? ""
    let here = path + [name]
    let kids = n["children"] as? [Node] ?? []
    if name.hasPrefix("Button - Liquid Glass") {
        let label = kids.first { ($0["name"] as? String) == "Label" || ($0["name"] as? String) == "Symbol" }?["characters"] as? String ?? ""
        let bg = kids.first { ($0["name"] as? String) == "BG" }?["children"] as? [Node] ?? []
        let tint = bg.first { ($0["name"] as? String) == "Tint" }
        let c = ((tint?["fills"] as? [[String: Any]])?.first?["color"] as? [String: Double])
        let hex = c.map { String(format: "#%02X%02X%02X", Int(round($0["r"]! * 255)), Int(round($0["g"]! * 255)), Int(round($0["b"]! * 255))) }
        return [["path": here.dropFirst().joined(separator: "/"), "component": name.hasPrefix("Button - Liquid Glass - Symbol") ? "Symbol" : "Text",
                 "label": label, "tint": hex ?? "clear", "x": n["x"]!, "y": n["y"]!, "width": n["width"]!, "height": n["height"]!]]
    }
    return kids.flatMap { glassButtons($0, path: here) }
}
for (file, node) in screensV2 {
    let data = try! JSONSerialization.data(withJSONObject: glassButtons(node), options: [.prettyPrinted, .sortedKeys])
    try! data.write(to: dir.appendingPathComponent("\(file).buttons.json"))
}
for (file, node) in allScreens {
    let data = try! JSONSerialization.data(withJSONObject: weightFixes(node), options: [.prettyPrinted])
    try! data.write(to: dir.appendingPathComponent("\(file).weights.json"))
}
for (file, node) in allScreens.map({ ($0.0, reversedForImport($0.1)) }) {
    let data = try! JSONSerialization.data(withJSONObject: node, options: [.prettyPrinted, .sortedKeys])
    try! data.write(to: dir.appendingPathComponent("\(file).json"))
    print("wrote \(file).json")
}
