// readme-images.swift — builds Docs/Screenshots/hero.jpg and compare.jpg from simulator screenshots.
// Use: swift readme-images.swift <shots dir> <out dir>
// Expects in <shots dir>: 01-glass, 03-controls, 06-context-menu, 07-alert (iOS 18.6) and
// 26-01-glass, 26-03-controls, 26-07-alert (iOS 26) as PNG.
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

let cs = CGColorSpace(name: CGColorSpace.sRGB)!
func load(_ p: String) -> CGImage {
    let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: p) as CFURL, nil)!
    return CGImageSourceCreateImageAtIndex(src, 0, nil)!
}
func save(_ img: CGImage, _ p: String, quality: Double = 0.86) {
    let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: p) as CFURL, UTType.jpeg.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(d, img, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
    CGImageDestinationFinalize(d)
}
func color(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> CGColor { CGColor(colorSpace: cs, components: [r, g, b, a])! }
func canvas(_ w: Int, _ h: Int) -> CGContext {
    let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    let g = CGGradient(colorsSpace: cs, colors: [color(0.95, 0.96, 1.0), color(0.98, 0.94, 0.97)] as CFArray, locations: [0, 1])!
    c.drawLinearGradient(g, start: .zero, end: CGPoint(x: w, y: h), options: [])
    return c
}
/// Draws a phone screenshot with rounded corners and a soft shadow; `rect` in top-left coordinates.
func phone(_ c: CGContext, _ img: CGImage, _ r: CGRect, canvasHeight h: CGFloat) {
    let flipped = CGRect(x: r.minX, y: h - r.maxY, width: r.width, height: r.height)
    let radius = r.width * 0.125
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -10), blur: 30, color: color(0.1, 0.1, 0.25, 0.22))
    c.addPath(CGPath(roundedRect: flipped, cornerWidth: radius, cornerHeight: radius, transform: nil))
    c.setFillColor(color(1, 1, 1)); c.fillPath()
    c.restoreGState()
    c.saveGState()
    c.addPath(CGPath(roundedRect: flipped, cornerWidth: radius, cornerHeight: radius, transform: nil))
    c.clip(); c.interpolationQuality = .high
    c.draw(img, in: flipped)
    c.restoreGState()
}
func text(_ c: CGContext, _ s: String, centerX: CGFloat, top: CGFloat, size: CGFloat, weight: CGFloat, canvasHeight h: CGFloat, gray: Double = 0.15) {
    let font = CTFontCreateUIFontForLanguage(.system, size, nil)!
    let traits = [kCTFontWeightTrait: weight] as CFDictionary
    let desc = CTFontDescriptorCreateWithAttributes([kCTFontTraitsAttribute: traits] as CFDictionary)
    let f = CTFontCreateCopyWithAttributes(font, size, nil, desc)
    let attr = NSAttributedString(string: s, attributes: [
        NSAttributedString.Key(kCTFontAttributeName as String): f,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): color(gray, gray, gray + 0.05)
    ])
    let line = CTLineCreateWithAttributedString(attr)
    let width = CTLineGetTypographicBounds(line, nil, nil, nil)
    c.textPosition = CGPoint(x: centerX - CGFloat(width) / 2, y: h - top - size)
    CTLineDraw(line, c)
}

let dir = CommandLine.arguments[1], out = CommandLine.arguments[2]
let shots = { (name: String) in load("\(dir)/\(name).png") }

// Hero: four screens side by side.
do {
    let names = ["01-glass", "03-controls", "06-context-menu", "07-alert"]
    let w: CGFloat = 400, ph = w * 2622 / 1206, gap: CGFloat = 32, pad: CGFloat = 48
    let W = Int(pad * 2 + w * 4 + gap * 3), H = Int(pad * 2 + ph)
    let c = canvas(W, H)
    for (i, n) in names.enumerated() {
        phone(c, shots(n), CGRect(x: pad + CGFloat(i) * (w + gap), y: pad, width: w, height: ph), canvasHeight: CGFloat(H))
    }
    save(c.makeImage()!, "\(out)/hero.jpg")
}

// Comparison: the kit on iOS 18.6 next to the system on iOS 26.
do {
    let pairs = [("01-glass", "26-01-glass", "Glass"), ("03-controls", "26-03-controls", "Controls"), ("07-alert", "26-07-alert", "Alert")]
    let w: CGFloat = 340, ph = w * 2622 / 1206, inner: CGFloat = 20, gap: CGFloat = 64, pad: CGFloat = 48, label: CGFloat = 92
    let pairW = w * 2 + inner
    let W = Int(pad * 2 + pairW * 3 + gap * 2), H = Int(pad * 2 + label + ph)
    let c = canvas(W, H)
    for (i, p) in pairs.enumerated() {
        let x = pad + CGFloat(i) * (pairW + gap)
        text(c, p.2, centerX: x + pairW / 2, top: pad - 8, size: 30, weight: 0.4, canvasHeight: CGFloat(H))
        text(c, "iOS 18.6 · LiquidGlassKit", centerX: x + w / 2, top: pad + 44, size: 20, weight: 0.23, canvasHeight: CGFloat(H), gray: 0.4)
        text(c, "iOS 26 · system", centerX: x + w + inner + w / 2, top: pad + 44, size: 20, weight: 0.23, canvasHeight: CGFloat(H), gray: 0.4)
        phone(c, shots(p.0), CGRect(x: x, y: pad + label, width: w, height: ph), canvasHeight: CGFloat(H))
        phone(c, shots(p.1), CGRect(x: x + w + inner, y: pad + label, width: w, height: ph), canvasHeight: CGFloat(H))
    }
    save(c.makeImage()!, "\(out)/compare.jpg")
}
print("ok")
