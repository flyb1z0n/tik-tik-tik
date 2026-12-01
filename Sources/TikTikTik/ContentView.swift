import SwiftUI

private enum Palette {
    static let background = Color(white: 0.04)
    static let dotOff = Color(white: 0.105)
    static let dotOn = Color(white: 0.95)
    static let dotPaused = Color(white: 0.4)
    static let barOn = Color(white: 0.74)
    static let barOff = Color(white: 0.12)
    static let text = Color(white: 0.29)
    static let textHover = Color(white: 0.67)
    static let footer = Color(white: 0.23)
    static let footerHover = Color(white: 0.6)
    static let primary = Color(white: 0.55)
    static let primaryHover = Color(white: 0.9)
}

struct ContentView: View {
    @ObservedObject var model: TimerModel
    var onHover: (Bool) -> Void

    var body: some View {
        VStack(spacing: 0) {
            matrix
                .contentShape(Rectangle())
                .onTapGesture { model.toggle() }
                .help("Click to start or pause")
            ProgressDots(fraction: model.fractionLeft)
                .padding(.top, 20)
            HStack(spacing: 0) {
                ForEach(Array(TimerModel.presets.enumerated()), id: \.element) { i, m in
                    if i > 0 { Spacer(minLength: 0) }
                    PresetButton(minutes: m, selected: m == model.minutes, enabled: !model.isLocked) { model.select(minutes: m) }
                }
            }
            .padding(.top, 16)
            HStack(spacing: 6) {
                FooterButton(title: primaryTitle, emphasized: true) { model.toggle() }
                Text("·")
                FooterButton(title: "reset", flashing: model.resetFlash) { model.reset() }
            }
            .font(.system(size: 9.5, design: .monospaced))
            .foregroundStyle(Palette.footer)
            .padding(.top, 12)
        }
        .padding(EdgeInsets(top: 34, leading: 22, bottom: 16, trailing: 22))
        .frame(width: 252)
        .background(Palette.background)
        .onHover(perform: onHover)
    }

    private var primaryTitle: String {
        switch model.state {
        case .running: "pause"
        case .done: "dismiss"
        case .idle, .paused: "start"
        }
    }

    @ViewBuilder private var matrix: some View {
        let paused = model.state == .paused
        let colonOn = model.state != .running || model.remaining.truncatingRemainder(dividingBy: 1) >= 0.5
        let view = DotMatrix(text: model.timeString, colonOn: colonOn,
                             lit: paused ? Palette.dotPaused : Palette.dotOn, glow: !paused)
        if model.state == .done {
            TimelineView(.animation) { ctx in
                let phase = ctx.date.timeIntervalSinceReferenceDate * 2 * .pi / 1.2
                view.opacity(0.25 + 0.75 * (0.5 + 0.5 * cos(phase)))
            }
        } else {
            view
        }
    }
}

struct DotMatrix: View {
    let text: String
    let colonOn: Bool
    let lit: Color
    let glow: Bool

    private let dot: CGFloat = 6, gap: CGFloat = 2, charGap: CGFloat = 7

    var body: some View {
        let glyphs = text.map(DotFont.glyph)
        let step = dot + gap
        let width = glyphs.reduce(0) { $0 + CGFloat($1[0].count) * step - gap + charGap } - charGap
        Canvas { ctx, _ in
            var on = Path(), off = Path()
            var x: CGFloat = 0
            for (g, ch) in zip(glyphs, text) {
                for (r, row) in g.enumerated() {
                    for (c, bit) in row.enumerated() {
                        let rect = CGRect(x: x + CGFloat(c) * step, y: CGFloat(r) * step, width: dot, height: dot)
                        if bit && (ch != ":" || colonOn) { on.addEllipse(in: rect) } else { off.addEllipse(in: rect) }
                    }
                }
                x += CGFloat(g[0].count) * step - gap + charGap
            }
            ctx.fill(off, with: .color(Palette.dotOff))
            ctx.drawLayer { layer in
                if glow { layer.addFilter(.shadow(color: .white.opacity(0.25), radius: 2)) }
                layer.fill(on, with: .color(lit))
            }
        }
        .frame(width: width, height: CGFloat(DotFont.rows) * step - gap)
    }
}

struct ProgressDots: View {
    let fraction: Double
    private let count = 30, size: CGFloat = 4

    var body: some View {
        Canvas { ctx, canvas in
            let lit = Int((fraction * Double(count)).rounded(.up))
            let spacing = (canvas.width - size) / CGFloat(count - 1)
            for i in 0..<count {
                let rect = CGRect(x: CGFloat(i) * spacing, y: 0, width: size, height: size)
                ctx.fill(Path(ellipseIn: rect), with: .color(i < lit ? Palette.barOn : Palette.barOff))
            }
        }
        .frame(height: size)
    }
}

/// Hover flag held in an object: the Command Line Tools SDK ships SwiftUI without the macro plugin `@State` needs.
final class HoverState: ObservableObject {
    @Published var on = false
}

struct PresetButton: View {
    let minutes: Int
    let selected: Bool
    let enabled: Bool
    let action: () -> Void
    @StateObject private var hover = HoverState()

    var body: some View {
        Text(String(format: "%02d", minutes))
            .font(.system(size: 10.5, design: .monospaced))
            .foregroundStyle(selected ? Color.white : hover.on && enabled ? Palette.textHover : Palette.text)
            .overlay(alignment: .top) {
                if selected {
                    Circle().fill(.white).frame(width: 3, height: 3).offset(y: -7)
                }
            }
            .padding(4)
            .contentShape(Rectangle())
            .padding(-4)
            .onHover { hover.on = $0 }
            .onTapGesture(perform: action)
    }
}

struct FooterButton: View {
    let title: String
    var emphasized = false
    var flashing = false
    let action: () -> Void
    @StateObject private var hover = HoverState()

    var body: some View {
        Text(title)
            .foregroundStyle(flashing ? Color.white
                : emphasized ? (hover.on ? Palette.primaryHover : Palette.primary)
                : (hover.on ? Palette.footerHover : Palette.footer))
            .contentShape(Rectangle())
            .onHover { hover.on = $0 }
            .onTapGesture(perform: action)
    }
}
