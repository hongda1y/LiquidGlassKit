// app-icon.swift — draws the example app's 1024 px icon (glass drop on a gradient), opaque PNG.
// Use: swift app-icon.swift Example/LiquidGlassKitExample/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png
import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
let S = 1024
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: S, height: S, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
func c(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> CGColor { CGColor(colorSpace: cs, components: [r, g, b, a])! }
let grad = CGGradient(colorsSpace: cs, colors: [c(0.20,0.45,1.0), c(0.62,0.30,0.95), c(1.0,0.48,0.40)] as CFArray, locations: [0, 0.55, 1])!
ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: 1024), end: CGPoint(x: 1024, y: 0), options: [])
func blob(_ r: Double, _ g: Double, _ b: Double, _ x: Double, _ y: Double, _ rad: Double) {
    let gr = CGGradient(colorsSpace: cs, colors: [c(r,g,b,0.7), c(r,g,b,0)] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(gr, startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: rad, options: [])
}
blob(0.35,0.85,0.95, 260, 760, 360); blob(1.0,0.65,0.2, 800, 260, 380); blob(1.0,0.4,0.6, 760, 820, 260)
let rect = CGRect(x: 212, y: 212, width: 600, height: 600)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -24), blur: 60, color: c(0,0,0,0.25))
ctx.setFillColor(c(1,1,1,0.28)); ctx.fillEllipse(in: rect)
ctx.restoreGState()
ctx.saveGState(); ctx.addEllipse(in: rect); ctx.clip()
let hg = CGGradient(colorsSpace: cs, colors: [c(1,1,1,0.55), c(1,1,1,0)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(hg, start: CGPoint(x: 512, y: 812), end: CGPoint(x: 512, y: 470), options: [])
ctx.restoreGState()
ctx.setStrokeColor(c(1,1,1,0.85)); ctx.setLineWidth(10); ctx.strokeEllipse(in: rect.insetBy(dx: 5, dy: 5))
// drop symbol as a white mask
if let sym = NSImage(systemSymbolName: "drop.fill", accessibilityDescription: nil)?
    .withSymbolConfiguration(.init(pointSize: 300, weight: .semibold)),
   let cg = sym.cgImage(forProposedRect: nil, context: nil, hints: nil) {
    let w = Double(cg.width), h = Double(cg.height)
    let scale = 330.0 / max(w, h)
    let r = CGRect(x: 512 - w*scale/2, y: 512 - h*scale/2, width: w*scale, height: h*scale)
    ctx.saveGState(); ctx.clip(to: r, mask: cg); ctx.setFillColor(c(1,1,1,1)); ctx.fill(r); ctx.restoreGState()
}
let out = ctx.makeImage()!
let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: CommandLine.arguments[1]) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, out, nil); CGImageDestinationFinalize(dest)
print("ok")
