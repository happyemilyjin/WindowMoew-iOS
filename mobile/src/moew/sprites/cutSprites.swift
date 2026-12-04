// Usage: swift cut.swift sheet.png outDir prefix
// Keys out the flat green background, splits the 3x2 grid and trims each pose.
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let args = CommandLine.arguments
let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: args[1]) as CFURL, nil)!
let img = CGImageSourceCreateImageAtIndex(src, 0, nil)!
let W = img.width, H = img.height
let cs = CGColorSpaceCreateDeviceRGB()
let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W*4, space: cs,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.draw(img, in: CGRect(x: 0, y: 0, width: W, height: H))
let px = ctx.data!.assumingMemoryBound(to: UInt8.self)
// Chroma key with soft edge + green despill.
for i in stride(from: 0, to: W*H*4, by: 4) {
    let r = Int(px[i]), g = Int(px[i+1]), b = Int(px[i+2])
    let spill = g - max(r, b)
    var a = 255
    if spill > 110 { a = 0 } else if spill > 40 { a = 255 * (110 - spill) / 70 }
    let ng = min(g, max(r, b))
    // premultiplied
    px[i] = UInt8(r * a / 255); px[i+1] = UInt8(ng * a / 255); px[i+2] = UInt8(b * a / 255); px[i+3] = UInt8(a)
}
let names = ["walk1", "walk2", "sit", "proud", "loaf", "paw"]
let scale = 0.5
var meta: [String] = []
for (n, name) in names.enumerated() {
    let cx = (n % 3) * W / 3, cy = (n / 3) * H / 2   // cy in top-down coords
    var minX = Int.max, minY = Int.max, maxX = -1, maxY = -1
    for y in cy..<(cy + H/2) { for x in cx..<(cx + W/3) {
        // CGContext memory is top-down for bitmap contexts.
        if px[(y*W + x)*4 + 3] > 24 { minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y) }
    } }
    minX -= 4; minY -= 4; maxX += 4; maxY += 4
    let full = ctx.makeImage()!
    let crop = full.cropping(to: CGRect(x: minX, y: minY, width: maxX-minX+1, height: maxY-minY+1))!
    let ow = Int(Double(crop.width) * scale), oh = Int(Double(crop.height) * scale)
    let out = CGContext(data: nil, width: ow, height: oh, bitsPerComponent: 8, bytesPerRow: ow*4, space: cs,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    out.interpolationQuality = .high
    out.draw(crop, in: CGRect(x: 0, y: 0, width: ow, height: oh))
    let url = URL(fileURLWithPath: "\(args[2])/\(args[3])-\(name).png")
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, out.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(dest))
    meta.append("\(name) \(ow)x\(oh)")
}
print(meta.joined(separator: "\n"))
