// change-bounds.swift — per frame, the bounding box (in points) of everything that differs from the
// recording's LAST frame (the screen at rest), inside a band of rows. Used for menu open/close motion.
// Build: swiftc -O change-bounds.swift -o change-bounds
// Use:   ./change-bounds <frames dir> <y0 px> <y1 px> [x0 px]
import Foundation
import CoreGraphics
import ImageIO
func load(_ p: String) -> ([UInt8], Int, Int) {
    let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: p) as CFURL, nil)!
    let img = CGImageSourceCreateImageAtIndex(src, 0, nil)!
    let w = img.width, h = img.height
    var d = [UInt8](repeating: 0, count: w*h*4)
    let ctx = CGContext(data: &d, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
    return (d, w, h)
}
let dir = CommandLine.arguments[1]
let y0 = Int(CommandLine.arguments[2])!, y1 = Int(CommandLine.arguments[3])!
let x0 = CommandLine.arguments.count > 4 ? Int(CommandLine.arguments[4])! : 0
let times = try! String(contentsOfFile: dir+"/times.txt", encoding: .utf8).split(separator: "\n").map { Double($0) ?? 0 }
let files = try! FileManager.default.contentsOfDirectory(atPath: dir).filter { $0.hasSuffix(".png") }.sorted()
let (b, w, _) = load(dir+"/"+files[files.count-1])
var prev = ""
for (i, f) in files.enumerated() {
    let (d, _, _) = load(dir+"/"+f)
    var minX = w, maxX = -1, minY = Int.max, maxY = -1, count = 0
    var y = y0
    while y < y1 {
        var x = x0
        while x < w {
            let o = (y*w+x)*4
            let diff = abs(Int(d[o])-Int(b[o])) + abs(Int(d[o+1])-Int(b[o+1])) + abs(Int(d[o+2])-Int(b[o+2]))
            if diff > 60 { count += 1; minX = min(minX,x); maxX = max(maxX,x); minY = min(minY,y); maxY = max(maxY,y) }
            x += 2
        }
        y += 2
    }
    let line = count < 40 ? "none" : String(format: "x %.0f-%.0f y %.0f-%.0f  (%.0fx%.0f pt)", Double(minX)/3, Double(maxX)/3, Double(minY)/3, Double(maxY)/3, Double(maxX-minX)/3, Double(maxY-minY)/3)
    if line != prev { print(String(format: "%3d t=%.3f ", i, i < times.count ? times[i] : -1) + line); prev = line }
}
