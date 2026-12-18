// pixels.swift — prints pixel colours along a row or column of a PNG (3× simulator screenshot).
// Build: swiftc -O pixels.swift -o pixels
// Use:   ./pixels shot.png row <y> <x0> <x1> [step]    → "x r g b" per line
//        ./pixels shot.png col <x> <y0> <y1> [step]
// Find edges (card, button, text) where the value jumps; divide pixels by 3 for points.
import Foundation
import CoreGraphics
import ImageIO
// usage: px.swift file row|col index from to step   -> prints "pos r g b"
let a = CommandLine.arguments
let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, nil)!
let img = CGImageSourceCreateImageAtIndex(src, 0, nil)!
let w = img.width, h = img.height
var data = [UInt8](repeating: 0, count: w*h*4)
let ctx = CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
let mode = a[2]; let idx = Int(a[3])!; let from = Int(a[4])!; let to = Int(a[5])!; let step = Int(a[6]) ?? 1
var p = from
while p <= to {
    let (x, y) = mode == "row" ? (p, idx) : (idx, p)
    let o = (y*w + x)*4
    print(p, data[o], data[o+1], data[o+2])
    p += step
}
