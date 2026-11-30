import AppKit
import CoreGraphics
import Foundation

// Renders the MacDitto menu bar icon as a PNG with a real alpha channel.
//
// Menu bar icons are template images, so the colour does not matter — only
// the alpha channel does. The shape is a clipboard silhouette with three
// "history" lines punched out of it.

let size = CommandLine.arguments.count > 1 ? Int(CommandLine.arguments[1]) ?? 44 : 44
let outPath = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "/tmp/menubar.png"

let S = CGFloat(size)
let space = CGColorSpaceCreateDeviceRGB()

// The mask: white where the icon is, black where it is not.
guard let mask = CGContext(data: nil, width: size, height: size,
                           bitsPerComponent: 8, bytesPerRow: 0,
                           space: space,
                           bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { exit(1) }
mask.setFillColor(CGColor(colorSpace: space, components: [0, 0, 0, 1])!)
mask.fill(CGRect(x: 0, y: 0, width: S, height: S))
mask.translateBy(x: 0, y: S)
mask.scaleBy(x: 1, y: -1)

let m = S * 0.12
let w = S - m * 2
let h = S - m * 2

func white() { mask.setFillColor(CGColor(colorSpace: space, components: [1, 1, 1, 1])!) }
func black() { mask.setFillColor(CGColor(colorSpace: space, components: [0, 0, 0, 1])!) }

// The clipboard board.
white()
mask.addPath(CGPath(roundedRect: CGRect(x: m, y: m, width: w, height: h),
                     cornerWidth: w * 0.18, cornerHeight: w * 0.18, transform: nil))
mask.fillPath()

// The clip tab.
white()
let clipW = w * 0.38
let clipH = h * 0.15
mask.addPath(CGPath(roundedRect: CGRect(x: m + (w - clipW) / 2, y: m - clipH * 0.30,
                                         width: clipW, height: clipH),
                    cornerWidth: clipH * 0.3, cornerHeight: clipH * 0.3, transform: nil))
mask.fillPath()

// The history lines, cut out of the board.
black()
let lineH = max(h * 0.065, 1.2)
let lineGap = h * 0.16
let left = m + w * 0.26
for (i, widthFactor) in [0.48, 0.34, 0.40].enumerated() {
    let y = m + h * 0.30 + CGFloat(i) * lineGap
    mask.addPath(CGPath(roundedRect: CGRect(x: left, y: y, width: w * widthFactor, height: lineH),
                        cornerWidth: lineH / 2, cornerHeight: lineH / 2, transform: nil))
    mask.fillPath()
}

guard let maskImage = mask.makeImage() else { exit(1) }

// The final image: black, with the mask as its alpha.
guard let out = CGContext(data: nil, width: size, height: size,
                           bitsPerComponent: 8, bytesPerRow: 0,
                           space: space,
                           bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { exit(1) }
out.setFillColor(CGColor(colorSpace: space, components: [0, 0, 0, 1])!)
out.fill(CGRect(x: 0, y: 0, width: S, height: S))
out.setBlendMode(.destinationIn)
out.draw(maskImage, in: CGRect(x: 0, y: 0, width: S, height: S))
out.setBlendMode(.normal)

guard let cgImage = out.makeImage() else { exit(1) }
let rep = NSBitmapImageRep(cgImage: cgImage)
guard let png = rep.representation(using: .png, properties: [:]) else { exit(1) }
try! png.write(to: URL(fileURLWithPath: outPath))
print("wrote \(outPath) \(size)x\(size)")
