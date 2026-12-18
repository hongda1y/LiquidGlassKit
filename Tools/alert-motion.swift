// alert-motion.swift — per-frame dimming, card width and card-centre brightness of an alert opening
// and closing, from frames extracted out of a simulator recording.
// Build: swiftc -O alert-motion.swift -o alert-motion
// Use:   ./alert-motion <frames dir with 0001.png… and times.txt> <row y in px through the card>
// Frames: ffmpeg -i rec.mov -fps_mode passthrough dir/%04d.png
// Times:  ffprobe -v error -select_streams v -show_entries frame=pts_time -of csv=p=0 rec.mov > dir/times.txt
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
func v(_ d: [UInt8], _ w: Int, _ x: Int, _ y: Int) -> Double { let o = (y*w+x)*4; return (Double(d[o])+Double(d[o+1])+Double(d[o+2]))/3 }
let dir = CommandLine.arguments[1]; let row = Int(CommandLine.arguments[2])!
let times = try! String(contentsOfFile: dir+"/times.txt", encoding: .utf8).split(separator: "\n").map { Double($0) ?? 0 }
let files = try! FileManager.default.contentsOfDirectory(atPath: dir).filter { $0.hasSuffix(".png") }.sorted()
let (b, w) = load(dir+"/"+files[0])
let refs = [(60,400),(1150,250),(600,200)]
for (i, f) in files.enumerated() {
    let (d, _) = load(dir+"/"+f)
    let r = refs.map { v(d,w,$0.0,$0.1)/max(1,v(b,w,$0.0,$0.1)) }.reduce(0,+)/3
    var l = -1, rr = -1
    for x in 20..<1186 where abs(v(d,w,x,row) - v(b,w,x,row)*r) > 18 { if l < 0 { l = x }; rr = x }
    let wpt = l < 0 ? 0 : Double(rr-l)/3
    // centre pixel brightness vs expected (card opacity cue)
    let c = v(d,w,603,row) - v(b,w,603,row)*r
    print(String(format: "%3d t=%.3f dim=%.3f width=%.1f centreΔ=%.0f", i, i < times.count ? times[i] : -1, 1-r, wpt, c))
}
