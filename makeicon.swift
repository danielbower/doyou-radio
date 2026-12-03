// Draws the app icon (a banana sticker on pink) as an .iconset folder.
// build.sh runs this and turns the folder into AppIcon.icns, so there are no image files to keep.
// Usage:  makeicon path/to/AppIcon.iconset

import AppKit

let pink = CGColor(red: 0xF0 / 255, green: 0x7A / 255, blue: 0xAE / 255, alpha: 1)
let yellow = CGColor(red: 0xFF / 255, green: 0xD2 / 255, blue: 0x3F / 255, alpha: 1)
let outline = CGColor(red: 0x3A / 255, green: 0x2A / 255, blue: 0x12 / 255, alpha: 1)
let brown = CGColor(red: 0x5A / 255, green: 0x3D / 255, blue: 0x1E / 255, alpha: 1)
let white = CGColor(red: 1, green: 1, blue: 1, alpha: 1)

// The same banana as the menu bar icon in main.swift, on a 24×24 grid.
func bananaPath() -> CGPath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: 3, y: 13))
    p.addCurve(to: CGPoint(x: 20, y: 8), control1: CGPoint(x: 6, y: 20.5), control2: CGPoint(x: 16.5, y: 20))
    p.addLine(to: CGPoint(x: 21, y: 5.5))
    p.addLine(to: CGPoint(x: 19.5, y: 5))
    p.addLine(to: CGPoint(x: 18.7, y: 8.2))
    p.addCurve(to: CGPoint(x: 5, y: 10.5), control1: CGPoint(x: 15.5, y: 12), control2: CGPoint(x: 9, y: 13.5))
    p.closeSubpath()
    return p
}

func drawIcon(pixels: Int) -> CGImage {
    let size = CGFloat(pixels)
    let ctx = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!

    // Draw top-down, like the design, on a 100×100 grid placed where macOS
    // expects an icon's body: 824 of 1024 pixels, with a 100-pixel margin.
    ctx.translateBy(x: 0, y: size)
    ctx.scaleBy(x: 1, y: -1)
    let unit = size / 1024
    ctx.translateBy(x: 100 * unit, y: 100 * unit)
    ctx.scaleBy(x: 8.24 * unit, y: 8.24 * unit)

    // Pink rounded square.
    ctx.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: 100, height: 100),
                       cornerWidth: 22, cornerHeight: 22, transform: nil))
    ctx.setFillColor(pink)
    ctx.fillPath()

    // Tilt the banana a little, then scale it up from its 24×24 grid.
    ctx.translateBy(x: 50, y: 50)
    ctx.rotate(by: -14 * .pi / 180)
    ctx.translateBy(x: -50, y: -50)
    ctx.translateBy(x: 10, y: 10)
    ctx.scaleBy(x: 3.3, y: 3.3)
    ctx.setLineJoin(.round)

    // White sticker edge.
    ctx.addPath(bananaPath())
    ctx.setFillColor(white)
    ctx.setStrokeColor(white)
    ctx.setLineWidth(2.4)
    ctx.drawPath(using: .fillStroke)

    // The banana itself.
    ctx.addPath(bananaPath())
    ctx.setFillColor(yellow)
    ctx.setStrokeColor(outline)
    ctx.setLineWidth(0.7)
    ctx.drawPath(using: .fillStroke)

    // Brown stem end and tip.
    ctx.setFillColor(brown)
    ctx.move(to: CGPoint(x: 19.5, y: 5))
    ctx.addLine(to: CGPoint(x: 21, y: 5.5))
    ctx.addLine(to: CGPoint(x: 20.6, y: 6.6))
    ctx.addLine(to: CGPoint(x: 19.2, y: 6.2))
    ctx.closePath()
    ctx.fillPath()
    ctx.fillEllipse(in: CGRect(x: 2.7, y: 12.2, width: 1.4, height: 1.4))

    return ctx.makeImage()!
}

guard CommandLine.arguments.count == 2 else {
    print("Usage: makeicon path/to/AppIcon.iconset")
    exit(1)
}
let folder = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

// The sizes an .iconset needs: each in normal and Retina (@2x) versions.
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = scale == 1 ? "icon_\(points)x\(points).png" : "icon_\(points)x\(points)@2x.png"
        let png = NSBitmapImageRep(cgImage: drawIcon(pixels: points * scale))
            .representation(using: .png, properties: [:])!
        try png.write(to: folder.appendingPathComponent(name))
    }
}
