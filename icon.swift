// Draws the 1024px app icon: three overlapping account avatars on a deep
// indigo squircle. Usage: swift icon.swift out.png  (build.sh turns it into .icns)
import AppKit

func rgb(_ v: UInt32) -> CGColor {
    CGColor(srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
}

let size = 1024
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func gradient(_ top: UInt32, _ bottom: UInt32, in rect: CGRect) {
    let g = CGGradient(colorsSpace: space, colors: [rgb(top), rgb(bottom)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(g, start: CGPoint(x: rect.midX, y: rect.maxY), end: CGPoint(x: rect.midX, y: rect.minY), options: [])
}

// Squircle background with the standard macOS icon drop shadow.
let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let tilePath = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: CGColor(gray: 0, alpha: 0.35))
ctx.addPath(tilePath); ctx.setFillColor(rgb(0x1B1A3A)); ctx.fillPath()
ctx.restoreGState()
ctx.saveGState()
ctx.addPath(tilePath); ctx.clip()
gradient(0x3A3A8C, 0x15142E, in: tile)
// soft glow behind the front avatar
let glow = CGGradient(colorsSpace: space, colors: [CGColor(srgbRed: 1, green: 0.55, blue: 0.4, alpha: 0.35), CGColor(srgbRed: 1, green: 0.55, blue: 0.4, alpha: 0)] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 512, y: 440), startRadius: 0, endCenter: CGPoint(x: 512, y: 440), endRadius: 380, options: [])
ctx.restoreGState()

func avatar(x: CGFloat, y: CGFloat, r: CGFloat, top: UInt32, bottom: UInt32) {
    let disc = CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)
    // ring that separates overlapping avatars
    let ring = r * 0.09
    ctx.setFillColor(rgb(0x1B1A3A))
    ctx.fillEllipse(in: disc.insetBy(dx: -ring, dy: -ring))
    ctx.saveGState()
    ctx.addEllipse(in: disc); ctx.clip()
    gradient(top, bottom, in: disc)
    ctx.setFillColor(CGColor(gray: 1, alpha: 0.95))
    let head = r * 0.3
    ctx.fillEllipse(in: CGRect(x: x - head, y: y + r * 0.12 - head, width: 2 * head, height: 2 * head))
    ctx.fillEllipse(in: CGRect(x: x - r * 0.62, y: y - r * 1.12, width: r * 1.24, height: r * 0.98))
    ctx.restoreGState()
}

avatar(x: 368, y: 580, r: 140, top: 0x4FE3D0, bottom: 0x1E9BB5)  // teal, back left
avatar(x: 656, y: 580, r: 140, top: 0xFFD166, bottom: 0xF29E4C)  // amber, back right
avatar(x: 512, y: 430, r: 196, top: 0xFF8A65, bottom: 0xE5484D)  // coral, front

let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
