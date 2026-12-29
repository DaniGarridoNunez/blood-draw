// Draws what the window of the disk image shows behind its icons, mac/disk/window.png and window@2x.png: a dotted
// board, on which the app is selected and an arrow leads to the Applications folder.
//
//     swift tools/gen_disk_window.swift
//
// mac/disk/settings.py puts the icons on it. The places here and there belong together.
import AppKit

let size = CGSize(width: 660, height: 420)
let app = CGPoint(x: 180, y: 190)
let folder = CGPoint(x: 480, y: 190)

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let space = CGColorSpace(name: CGColorSpace.sRGB)!
CTFontManagerRegisterFontsForURL(root.appendingPathComponent("assets/fonts/PatrickHand-Regular.ttf") as CFURL, .process, nil)

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: space, components: [
        CGFloat(hex >> 16 & 255) / 255, CGFloat(hex >> 8 & 255) / 255, CGFloat(hex & 255) / 255, alpha,
    ])!
}

/// A stroke as the app draws them: gone over twice, never quite the same way.
func sketch(_ ctx: CGContext, _ color: CGColor, _ width: CGFloat, _ passes: [[CGPoint]]) {
    ctx.setStrokeColor(color)
    ctx.setLineCap(.round)
    ctx.setLineWidth(width)
    for p in passes {
        ctx.move(to: p[0])
        ctx.addCurve(to: p[3], control1: p[1], control2: p[2])
        ctx.strokePath()
    }
}

func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

func draw(_ ctx: CGContext) {
    // Paper, a little warmer towards the bottom, like the icon's.
    let paper = CGGradient(colorsSpace: space, colors: [rgb(0xFFFEFB), rgb(0xF4EEE6)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(paper, start: .zero, end: p(0, size.height), options: [])
    ctx.setFillColor(rgb(0x8B8296, 0.26))
    for x in stride(from: 15, to: size.width, by: 30) {
        for y in stride(from: 10, to: size.height, by: 30) { ctx.fillEllipse(in: CGRect(x: x - 1.1, y: y - 1.1, width: 2.2, height: 2.2)) }
    }

    // The app is selected, with the handles that everything selected has on the board.
    let box = CGRect(x: app.x - 90, y: app.y - 80, width: 180, height: 188)
    let accent = rgb(0x6965DB)
    ctx.addPath(CGPath(roundedRect: box, cornerWidth: 3, cornerHeight: 3, transform: nil))
    ctx.setFillColor(rgb(0x6965DB, 0.05))
    ctx.fillPath()
    ctx.setStrokeColor(accent)
    ctx.setLineWidth(1.5)
    ctx.stroke(box)
    for corner in [p(box.minX, box.minY), p(box.maxX, box.minY), p(box.minX, box.maxY), p(box.maxX, box.maxY)] {
        let handle = CGPath(roundedRect: CGRect(x: corner.x - 4.5, y: corner.y - 4.5, width: 9, height: 9), cornerWidth: 2.5, cornerHeight: 2.5, transform: nil)
        ctx.addPath(handle)
        ctx.setFillColor(rgb(0xFFFFFF))
        ctx.fillPath()
        ctx.addPath(handle)
        ctx.strokePath()
    }

    // The arrow, in the red of the icon.
    let red = rgb(0xE5102F)
    sketch(ctx, red, 4.2, [
        [p(290, 200), p(318, 168), p(358, 166), p(394, 189)],
        [p(291, 201.5), p(322, 172), p(355, 164), p(393, 187.5)],
    ])
    sketch(ctx, red, 4.2, [
        [p(395, 190), p(390, 183), p(385, 174), p(382, 166)],
        [p(394, 189), p(388, 181), p(384, 173), p(380.5, 167)],
        [p(395, 190), p(386, 191), p(376, 193), p(368, 196.5)],
        [p(394, 191), p(385, 191), p(377, 194), p(369, 198)],
    ])

    let text = NSAttributedString(string: "Drag Blood Draw into Applications", attributes: [
        .font: NSFont(name: "PatrickHand-Regular", size: 21)!, .foregroundColor: NSColor(cgColor: rgb(0x4A4553))!,
    ])
    // At the top, because a Finder that shows its tab bar cuts off the lowest 70 points.
    text.draw(at: p((size.width - text.size().width) / 2, 48))
}

for (scale, name) in [(1, "window.png"), (2, "window@2x.png")] {
    let ctx = CGContext(data: nil, width: Int(size.width) * scale, height: Int(size.height) * scale, bitsPerComponent: 8, bytesPerRow: 0,
                        space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    // From the top down, as the Finder counts.
    ctx.translateBy(x: 0, y: size.height * CGFloat(scale))
    ctx.scaleBy(x: CGFloat(scale), y: -CGFloat(scale))
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
    draw(ctx)
    let png = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    // In points, so that both are the same size on a screen.
    png.size = size
    try png.representation(using: .png, properties: [:])!.write(to: root.appendingPathComponent("mac/disk/\(name)"))
}
