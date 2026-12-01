import AppKit

/// 5×7 dot-matrix glyphs for digits and the colon.
enum DotFont {
    static let rows = 7

    private static let table: [Character: [String]] = [
        "0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"],
        "1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
        "2": ["01110", "10001", "00001", "00010", "00100", "01000", "11111"],
        "3": ["11111", "00010", "00100", "00010", "00001", "10001", "01110"],
        "4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
        "5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
        "6": ["00110", "01000", "10000", "11110", "10001", "10001", "01110"],
        "7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
        "8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
        "9": ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
        ":": ["0", "0", "1", "0", "1", "0", "0"],
    ]

    private static let glyphs: [Character: [[Bool]]] = table.mapValues { rows in
        rows.map { $0.map { $0 == "1" } }
    }

    static func glyph(_ c: Character) -> [[Bool]] { glyphs[c] ?? glyphs["0"]! }
}

/// Template images for the menu bar, so macOS tints them for light and dark menu bars.
enum DotImages {
    static func time(_ text: String, alpha: CGFloat = 1) -> NSImage {
        // A whole-point step keeps dots crisp on non-Retina displays.
        let px: CGFloat = 1.6, step: CGFloat = 2, charGap: CGFloat = 2
        let glyphs = text.map(DotFont.glyph)
        let width = glyphs.reduce(0) { $0 + CGFloat($1[0].count) * step + charGap } - charGap - (step - px)
        let height = CGFloat(DotFont.rows) * step - (step - px)
        let image = NSImage(size: NSSize(width: ceil(width), height: ceil(height)), flipped: true) { _ in
            NSColor.black.withAlphaComponent(alpha).setFill()
            var x: CGFloat = 0
            for g in glyphs {
                for (r, row) in g.enumerated() {
                    for (c, on) in row.enumerated() where on {
                        NSBezierPath(ovalIn: NSRect(x: x + CGFloat(c) * step, y: CGFloat(r) * step,
                                                    width: px, height: px)).fill()
                    }
                }
                x += CGFloat(g[0].count) * step + charGap
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    static let idle: NSImage = {
        let image = NSImage(size: NSSize(width: 14, height: 14), flipped: true) { _ in
            for r in 0..<3 {
                for c in 0..<3 {
                    let lit = (r + c) % 2 == 0
                    NSColor.black.withAlphaComponent(lit ? 1 : 0.35).setFill()
                    NSBezierPath(ovalIn: NSRect(x: 0.6 + CGFloat(c) * 4.6, y: 0.6 + CGFloat(r) * 4.6,
                                                width: 3.2, height: 3.2)).fill()
                }
            }
            return true
        }
        image.isTemplate = true
        return image
    }()
}
