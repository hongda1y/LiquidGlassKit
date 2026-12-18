// context-menu-motion.swift — per frame: background change (blur/dim strength), panel-area change,
// and the x of the first strongly blue pixel on a row (tracks the lifted view's growth).
// Build: swiftc -O context-menu-motion.swift -o context-menu-motion
// Use:   ./context-menu-motion <frames dir> bgX0 bgY0 bgX1 bgY1  menuX0 menuY0 menuX1 menuY1  iconRow iconX0 iconX1
import Foundation
import CoreGraphics
import ImageIO
func load(_ p: String) -> ([UInt8], Int) {
    let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: p) as CFURL, nil)!
    let img = CGImageSourceCreateImageAtIndex(src, 0, nil)!
    let w = img.width, h = img.height
    var d = [UInt8](repeating: 0, count: w*h*4)
    let ctx = CGContext(data: &d, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
    return (d, w)
}
// args: dir  bgRect(x0 y0 x1 y1)  menuRect(x0 y0 x1 y1)  iconRow iconX0 iconX1
let a = CommandLine.arguments
let dir = a[1]
let bg = (Int(a[2])!, Int(a[3])!, Int(a[4])!, Int(a[5])!)
let mr = (Int(a[6])!, Int(a[7])!, Int(a[8])!, Int(a[9])!)
let iconRow = Int(a[10])!, ix0 = Int(a[11])!, ix1 = Int(a[12])!
let times = try! String(contentsOfFile: dir+"/times.txt", encoding: .utf8).split(separator: "\n").map { Double($0) ?? 0 }
let files = try! FileManager.default.contentsOfDirectory(atPath: dir).filter { $0.hasSuffix(".png") }.sorted()
let (b, w) = load(dir+"/"+files[0])
func meanDiff(_ d: [UInt8], _ r: (Int,Int,Int,Int)) -> Double {
    var s = 0.0, n = 0.0
    var y = r.1; while y < r.3 { var x = r.0; while x < r.2 { let o=(y*w+x)*4; s += Double(abs(Int(d[o])-Int(b[o]))+abs(Int(d[o+1])-Int(b[o+1]))+abs(Int(d[o+2])-Int(b[o+2])))/3; n += 1; x += 4 }; y += 4 }
    return s/n
}
var prev = ""
for (i,f) in files.enumerated() {
    let (d,_) = load(dir+"/"+f)
    // icon: first strongly blue pixel on the row
    var icon = -1
    for x in ix0..<ix1 { let o=(iconRow*w+x)*4; if Int(d[o+2]) > 200 && Int(d[o]) < 120 { icon = x; break } }
    let line = String(format: "bg %.1f  menu %.1f  iconX %d", meanDiff(d,bg), meanDiff(d,mr), icon)
    if line != prev { print(String(format: "%3d t=%.3f ", i, i<times.count ? times[i] : -1) + line); prev = line }
}
