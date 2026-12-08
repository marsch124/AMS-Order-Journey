import AppKit
import CoreGraphics

// App icon: a flat calm terracotta #C4553E and ONE white hand-drawn symbol — a parcel with a looping arrow
// around it (it goes out, it comes to you, it may go back). 24-point grid, round ends, no fill, opaque (TestFlight
// refuses transparency). Hand-drawn, because Apple's licence does not allow SF Symbols in app icons.
// Run from the repo:  swift Tools/make-icon.swift
let violet = CGColor(red: 0xC4 / 255.0, green: 0x55 / 255.0, blue: 0x3E / 255.0, alpha: 1)
func symbol(_ ctx: CGContext) {
    // The parcel, drawn as a box seen from above at an angle (a flat square reads as a window).
    let box = CGMutablePath()
    box.move(to: CGPoint(x: 4.4, y: 11.2)); box.addLine(to: CGPoint(x: 10.0, y: 8.5)); box.addLine(to: CGPoint(x: 15.6, y: 11.1))
    box.addLine(to: CGPoint(x: 10.1, y: 13.9)); box.closeSubpath()
    box.move(to: CGPoint(x: 4.4, y: 11.2)); box.addLine(to: CGPoint(x: 4.5, y: 17.7)); box.addLine(to: CGPoint(x: 10.0, y: 20.5))
    box.addLine(to: CGPoint(x: 10.1, y: 13.9))
    box.move(to: CGPoint(x: 15.6, y: 11.1)); box.addLine(to: CGPoint(x: 15.5, y: 17.6)); box.addLine(to: CGPoint(x: 10.0, y: 20.5))
    box.move(to: CGPoint(x: 7.3, y: 9.8)); box.addLine(to: CGPoint(x: 12.8, y: 12.5))
    ctx.addPath(box); ctx.setLineWidth(1.9); ctx.strokePath()
    // The journey: an arrow that leaves above the box, loops round to the right and comes back to it.
    let arc = CGMutablePath()
    arc.move(to: CGPoint(x: 8.2, y: 5.7))
    arc.addCurve(to: CGPoint(x: 20.4, y: 7.8), control1: CGPoint(x: 11.2, y: 2.5), control2: CGPoint(x: 18.4, y: 2.8))
    arc.addCurve(to: CGPoint(x: 17.8, y: 17.6), control1: CGPoint(x: 21.9, y: 11.6), control2: CGPoint(x: 20.8, y: 15.5))
    ctx.addPath(arc); ctx.setLineWidth(1.9); ctx.strokePath()
    let head = CGMutablePath()
    head.move(to: CGPoint(x: 18.2, y: 14.6)); head.addLine(to: CGPoint(x: 17.8, y: 17.6)); head.addLine(to: CGPoint(x: 20.8, y: 18.0))
    ctx.addPath(head); ctx.setLineWidth(1.9); ctx.strokePath()
}
func draw(size: Int) -> CGImage {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.setFillColor(violet); ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
    let s = CGFloat(size) * 0.76 / 24, off = (CGFloat(size) - 24 * s) / 2
    ctx.translateBy(x: off, y: CGFloat(size) - off); ctx.scaleBy(x: s, y: -s)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    ctx.setLineCap(.round); ctx.setLineJoin(.round)
    symbol(ctx)
    return ctx.makeImage()!
}
let dir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("App/Resources/Assets.xcassets/AppIcon.appiconset")
try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
try! NSBitmapImageRep(cgImage: draw(size: 1024)).representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent("icon-1024.png"))
print("wrote icon to", dir.path)
