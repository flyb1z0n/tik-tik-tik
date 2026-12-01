// Draws the 1024px app icon: a dot-matrix hourglass on a black rounded square.
// usage: swift scripts/make-icon.swift out.png
import AppKit

let size = 1024
let pattern = [
    "1111111",
    "0100010",
    "0010100",
    "0001000",
    "0011100",
    "0111110",
    "1111111",
]

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

let tile = NSRect(x: 100, y: 100, width: 824, height: 824)
let shape = NSBezierPath(roundedRect: tile, xRadius: 185, yRadius: 185)
NSGradient(starting: NSColor(white: 0.09, alpha: 1), ending: NSColor(white: 0.03, alpha: 1))!.draw(in: shape, angle: -90)
NSColor(white: 1, alpha: 0.08).setStroke()
shape.lineWidth = 4
shape.stroke()

let dot: CGFloat = 70, gap: CGFloat = 26, step = dot + gap
let grid = CGFloat(pattern.count) * step - gap
let origin = NSPoint(x: tile.midX - grid / 2, y: tile.midY - grid / 2)
for (r, row) in pattern.enumerated() {
    for (c, bit) in row.enumerated() {
        let rect = NSRect(x: origin.x + CGFloat(c) * step,
                          y: origin.y + CGFloat(pattern.count - 1 - r) * step, width: dot, height: dot)
        if bit == "1" {
            NSGraphicsContext.saveGraphicsState()
            let glow = NSShadow()
            glow.shadowColor = NSColor(white: 1, alpha: 0.45)
            glow.shadowBlurRadius = 22
            glow.set()
            NSColor(white: 0.95, alpha: 1).setFill()
            NSBezierPath(ovalIn: rect).fill()
            NSGraphicsContext.restoreGraphicsState()
        } else {
            NSColor(white: 0.13, alpha: 1).setFill()
            NSBezierPath(ovalIn: rect).fill()
        }
    }
}

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
