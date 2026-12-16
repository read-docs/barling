import AppKit
import PetCore
import SwiftUI

/// How the face should be drawn on top of the base sprite.
enum Face: Equatable {
    case normal, blink, asleep, dead, frown
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

private func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
    func ch(_ v: UInt32, _ shift: UInt32) -> Double { Double((v >> shift) & 0xFF) }
    func lerp(_ shift: UInt32) -> UInt32 { UInt32(ch(a, shift) * (1 - t) + ch(b, shift) * t) }
    return (lerp(16) << 16) | (lerp(8) << 8) | lerp(0)
}

private func gray(_ c: UInt32) -> UInt32 {
    let r = Double((c >> 16) & 0xFF), g = Double((c >> 8) & 0xFF), b = Double(c & 0xFF)
    let y = UInt32(0.3 * r + 0.59 * g + 0.11 * b)
    return (y << 16) | (y << 8) | y
}

/// Draws a `Sprite` as crisp square pixels, with the face adjusted for mood.
struct SpriteView: View {
    let sprite: Sprite
    let palette: Palette
    var face: Face = .normal
    var sick = false
    var ghost = false
    var pixel: CGFloat = 8

    var body: some View {
        Canvas { ctx, _ in
            for y in 0..<sprite.height {
                for x in 0..<sprite.width {
                    let c = sprite.cell(x, y)
                    guard c != ".", let base = palette[c] else { continue }
                    let rect = CGRect(x: CGFloat(x) * pixel, y: CGFloat(y) * pixel, width: pixel, height: pixel)
                    draw(c, base: base, in: rect, ctx: &ctx)
                }
            }
        }
        .frame(width: CGFloat(sprite.width) * pixel, height: CGFloat(sprite.height) * pixel)
    }

    private let crisp = FillStyle(antialiased: false)

    private func color(_ hex: UInt32) -> Color {
        var h = hex
        if sick { h = mix(h, 0x9DBB5E, 0.35) }
        if ghost { h = gray(h) }
        return Color(hex: h)
    }

    private func draw(_ c: Character, base: UInt32, in rect: CGRect, ctx: inout GraphicsContext) {
        let skin = palette["b"] ?? base
        switch (c, face) {
        case ("e", .normal), ("e", .frown):
            ctx.fill(Path(rect), with: .color(color(base)), style: crisp)
        case ("w", .normal), ("w", .frown):
            ctx.fill(Path(rect), with: .color(color(base)), style: crisp)
        case ("e", .blink), ("e", .asleep), ("w", .blink), ("w", .asleep):
            // Closed eyes: skin with a thin lid line.
            ctx.fill(Path(rect), with: .color(color(skin)), style: crisp)
            if c == "e" {
                let lid = CGRect(x: rect.minX, y: rect.midY, width: rect.width, height: max(1, rect.height * 0.3))
                ctx.fill(Path(lid), with: .color(color(palette["e"] ?? 0)))
            }
        case ("e", .dead), ("w", .dead):
            ctx.fill(Path(rect), with: .color(color(skin)), style: crisp)
            if c == "e" {
                var x = Path()
                let r = rect.insetBy(dx: rect.width * 0.1, dy: rect.height * 0.1)
                x.move(to: CGPoint(x: r.minX, y: r.minY)); x.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
                x.move(to: CGPoint(x: r.maxX, y: r.minY)); x.addLine(to: CGPoint(x: r.minX, y: r.maxY))
                ctx.stroke(x, with: .color(color(palette["e"] ?? 0)), lineWidth: max(1, rect.width * 0.25))
            }
        case ("m", .frown), ("m", .dead):
            ctx.fill(Path(rect), with: .color(color(skin)), style: crisp)
            let line = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height * 0.35)
            ctx.fill(Path(line), with: .color(color(base)))
        case ("m", .asleep):
            ctx.fill(Path(rect), with: .color(color(skin)), style: crisp)
            let dot = CGRect(x: rect.minX + rect.width * 0.25, y: rect.minY + rect.height * 0.2,
                             width: rect.width * 0.5, height: rect.height * 0.5)
            ctx.fill(Path(ellipseIn: dot), with: .color(color(base)))
        default:
            ctx.fill(Path(rect), with: .color(color(base)), style: crisp)
        }
    }
}

enum MenuBarIcon {
    /// A monochrome template image of the sprite with the eyes punched out, sized for the menu bar.
    static func image(for sprite: Sprite, eyesClosed: Bool) -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: true) { bounds in
            // Trim empty rows/columns so small sprites fill the icon.
            var minX = sprite.width, minY = sprite.height, maxX = 0, maxY = 0
            for y in 0..<sprite.height {
                for x in 0..<sprite.width where sprite.cell(x, y) != "." {
                    minX = min(minX, x); maxX = max(maxX, x)
                    minY = min(minY, y); maxY = max(maxY, y)
                }
            }
            guard maxX >= minX else { return true }
            let w = maxX - minX + 1, h = maxY - minY + 1
            let px = min(bounds.width / CGFloat(w), bounds.height / CGFloat(h))
            let ox = (bounds.width - px * CGFloat(w)) / 2
            let oy = (bounds.height - px * CGFloat(h)) / 2
            NSGraphicsContext.current?.shouldAntialias = false
            NSColor.black.setFill()
            for y in minY...maxY {
                for x in minX...maxX {
                    let c = sprite.cell(x, y)
                    guard c != "." else { continue }
                    let rect = NSRect(x: ox + CGFloat(x - minX) * px, y: oy + CGFloat(y - minY) * px, width: px, height: px)
                    if c == "e" || c == "w" || c == "m" {
                        if eyesClosed && c == "e" {
                            NSRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height * 0.5).fill()
                        }
                        continue
                    }
                    rect.fill()
                }
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
