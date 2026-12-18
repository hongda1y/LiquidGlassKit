// frame-strip.swift — puts the same crop of several frames side by side, to look at a motion.
// Build: swiftc -O frame-strip.swift -o frame-strip
// Use:   ./frame-strip <frames dir> out.png <x> <y> <w> <h> <scale> 0001 0005 0009 …   (crop in px, top-left)
import AppKit
// strip.swift dir out x y w h scale frame...
let a = CommandLine.arguments
let dir = a[1], outPath = a[2]
let x = CGFloat(Double(a[3])!), y = CGFloat(Double(a[4])!), w = CGFloat(Double(a[5])!), h = CGFloat(Double(a[6])!)
let sc = CGFloat(Double(a[7])!)
let names = Array(a[8...])
let tw = w*sc, th = h*sc
let out = NSImage(size: NSSize(width: (tw+8)*CGFloat(names.count), height: th))
out.lockFocus()
for (i,n) in names.enumerated() {
    let im = NSImage(contentsOfFile: "\(dir)/\(n).png")!
    let H = im.size.height
    im.draw(in: NSRect(x: CGFloat(i)*(tw+8), y: 0, width: tw, height: th), from: NSRect(x: x, y: H-y-h, width: w, height: h), operation: .copy, fraction: 1)
}
out.unlockFocus()
try! NSBitmapImageRep(data: out.tiffRepresentation!)!.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: outPath))
