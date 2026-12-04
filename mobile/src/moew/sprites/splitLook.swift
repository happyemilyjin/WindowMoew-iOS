// Splits each cat sprite into an eyeless body + a feathered head layer, and writes
// the eye/head geometry so the app and keyboard can redraw the head and eyes at any size.
// usage: swift split.swift <spriteDir> <outDir>
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let inDir = CommandLine.arguments[1], outDir = CommandLine.arguments[2]
try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

func load(_ path: String) -> (Int, Int, [UInt8]) {
    let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil)!
    let img = CGImageSourceCreateImageAtIndex(src, 0, nil)!
    let w = img.width, h = img.height
    var px = [UInt8](repeating: 0, count: w * h * 4)
    let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
    return (w, h, px)
}
func save(_ px: [UInt8], _ w: Int, _ h: Int, _ path: String) {
    var data = px
    let ctx = CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let img = ctx.makeImage()!
    let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, img, nil)
    CGImageDestinationFinalize(dest)
}
func smooth(_ x: Double, _ e0: Double, _ e1: Double) -> Double { // 1 at e1 side... returns 1 when x<=e0? no: fades 1->0 from e0 to e1
    let t = min(1, max(0, (x - e0) / (e1 - e0))); return 1 - t * t * (3 - 2 * t)
}

var geo: [String: [String: Any]] = [:]
let files = try FileManager.default.contentsOfDirectory(atPath: inDir).filter { $0.range(of: #"^(black|white)-[a-z0-9]+\.png$"#, options: .regularExpression) != nil }.sorted()
for file in files {
    let parts = file.replacingOccurrences(of: ".png", with: "").split(separator: "-").map(String.init)
    let skin = parts[0], pose = parts[1]
    let white = skin == "white"
    var (w, h, px) = load(inDir + "/" + file)
    // CoreGraphics bitmaps are bottom-up when drawn; our context draws top-down rows in memory with y=0 at top.
    func ink(_ i: Int) -> Bool {
        if px[i*4+3] < 200 { return false }
        let r = Int(px[i*4]), g = Int(px[i*4+1]), b = Int(px[i*4+2])
        let mx = max(r, g, b), mn = min(r, g, b)
        return white ? mx < 70 : (mn > 190 && mx - mn < 40)
    }
    var label = [Int](repeating: -1, count: w * h)
    var comps: [(n: Int, x0: Int, y0: Int, x1: Int, y1: Int)] = []
    for s in 0..<(w*h) where label[s] < 0 && ink(s) {
        var stack = [s]; label[s] = comps.count
        var n = 0, x0 = w, y0 = h, x1 = 0, y1 = 0
        while let p = stack.popLast() {
            n += 1; let x = p % w, y = p / w
            x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y)
            for (dx, dy) in [(1,0),(-1,0),(0,1),(0,-1)] {
                let nx = x+dx, ny = y+dy
                if nx >= 0, ny >= 0, nx < w, ny < h { let q = ny*w+nx; if label[q] < 0 && ink(q) { label[q] = comps.count; stack.append(q) } }
            }
        }
        comps.append((n, x0, y0, x1, y1))
    }
    let eyeComps = comps.sorted { $0.n > $1.n }.prefix(2).sorted { $0.x0 < $1.x0 }
    var eyes: [[Double]] = []
    var closed = false, thick = 0.0
    for c in eyeComps {
        let cw = Double(c.x1 - c.x0 + 1), ch = Double(c.y1 - c.y0 + 1)
        let ex = Double(c.x0 + c.x1) / 2, ey = Double(c.y0 + c.y1) / 2
        eyes.append([ex, ey, cw / 2, ch / 2])
        if cw / ch > 1.7 { closed = true; thick += Double(c.n) / (1.25 * cw) }
        else { thick += Double(c.n) / (Double.pi * (cw + ch) / 2) }
    }
    thick /= Double(eyeComps.count)
    // Drop stray specks left over from cutting the sheet.
    do {
        var seen = [Bool](repeating: false, count: w * h)
        for s in 0..<(w*h) where !seen[s] && px[s*4+3] > 16 {
            var stack = [s], comp: [Int] = []; seen[s] = true
            while let p = stack.popLast() {
                comp.append(p); let x = p % w, y = p / w
                for (dx, dy) in [(1,0),(-1,0),(0,1),(0,-1)] {
                    let nx = x+dx, ny = y+dy
                    if nx >= 0, ny >= 0, nx < w, ny < h { let q = ny*w+nx; if !seen[q] && px[q*4+3] > 16 { seen[q] = true; stack.append(q) } }
                }
            }
            if comp.count < 400 { for p in comp { for k in 0..<4 { px[p*4+k] = 0 } } }
        }
    }
    // Paint the eyes out with fur so the drawn eyes can be any size.
    for e in eyes {
        let (ex, ey, rx, ry) = (e[0], e[1], e[2], e[3])
        var sum = [0.0, 0.0, 0.0], cnt = 0.0
        for y in max(0, Int(ey - ry - 12))...min(h - 1, Int(ey + ry + 12)) {
            for x in max(0, Int(ex - rx - 12))...min(w - 1, Int(ex + rx + 12)) {
                let d = pow((Double(x) - ex) / (rx + 5), 2) + pow((Double(y) - ey) / (ry + 5), 2)
                let i = y * w + x
                if d > 1, d < 2.2, px[i*4+3] > 220, !ink(i) {
                    sum[0] += Double(px[i*4]); sum[1] += Double(px[i*4+1]); sum[2] += Double(px[i*4+2]); cnt += 1
                }
            }
        }
        let fur = cnt > 0 ? sum.map { $0 / cnt } : (white ? [240, 234, 226] : [22, 22, 22])
        for y in max(0, Int(ey - ry - 5))...min(h - 1, Int(ey + ry + 5)) {
            for x in max(0, Int(ex - rx - 5))...min(w - 1, Int(ex + rx + 5)) {
                let d = pow((Double(x) - ex) / (rx + 4), 2) + pow((Double(y) - ey) / (ry + 4), 2)
                guard d <= 1 else { continue }
                let i = y * w + x
                let a = Double(px[i*4+3]) / 255
                let n = Double.random(in: -7...7)
                for k in 0..<3 { px[i*4+k] = UInt8(max(0, min(255, (fur[k] + n) * a))) }
            }
        }
    }
    let mx = (eyes[0][0] + eyes[1][0]) / 2, my = (eyes[0][1] + eyes[1][1]) / 2
    let d = hypot(eyes[1][0] - eyes[0][0], eyes[1][1] - eyes[0][1])
    let r = d * (pose == "loaf" ? 1.05 : 1.32)
    let cx = mx, cy = my + d * 0.1
    let pivotY = min(Double(h - 4), cy + r * 0.75)
    save(px, w, h, "\(outDir)/\(skin)-\(pose).png")
    var head = px
    for y in 0..<h {
        for x in 0..<w {
            // soft oval: tall enough above for the ears, stopping at the neck below
            let dx = Double(x) - cx, dy = Double(y) - cy
            let nx = dx / (r * 1.2), ny = dy <= 0 ? dy / (r * 1.7) : dy / max(10, pivotY - cy)
            let m = smooth(hypot(nx, ny), 0.84, 1.0)
            let i = (y * w + x) * 4
            for k in 0..<4 { head[i + k] = UInt8(Double(head[i + k]) * m) }
        }
    }
    save(head, w, h, "\(outDir)/\(skin)-\(pose)-head.png")
    func r1(_ v: Double) -> Double { (v * 10).rounded() / 10 }
    geo[skin, default: [:]][pose] = [
        "w": w, "h": h, "cx": r1(cx), "cy": r1(cy), "r": r1(r), "px": r1(cx), "py": r1(pivotY),
        "closed": closed, "t": r1(thick), "eyes": eyes.map { $0.map(r1) },
    ]
    print(skin, pose, "eyes", eyes.map { $0.map(r1) }, "closed", closed, "t", r1(thick))
}
let json = try JSONSerialization.data(withJSONObject: geo, options: [.sortedKeys])
try json.write(to: URL(fileURLWithPath: outDir + "/look.json"))
