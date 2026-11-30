import AppKit
import CoreGraphics
import Foundation

// Draws the MacDitto app icon.
//
// The design keeps Ditto's clipboard silhouette but follows the macOS icon
// conventions: a squircle "tile" filled with a blue gradient, with a paper
// sheet and a metal clip sitting on top of it.
//
// The artwork is rendered into a premultiplied-RGBA bitmap so the rounded
// corners keep their alpha channel.

let size = CommandLine.arguments.count > 1 ? Int(CommandLine.arguments[1]) ?? 1024 : 1024
let outPath = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "/tmp/icon.png"

let S = CGFloat(size)
let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(
    data: nil,
    width: size,
    height: size,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else {
    FileHandle.standardError.write("cannot create context\n".data(using: .utf8)!)
    exit(1)
}

// Core Graphics draws with the origin at the bottom-left. Flip the context
// once so the rest of the drawing code can use a top-left origin, like
// AppKit and like every coordinate in this file.
ctx.translateBy(x: 0, y: S)
ctx.scaleBy(x: 1, y: -1)

// --- Shape helpers --------------------------------------------------------

/// A macOS-style "squircle": a superellipse rather than a plain rounded rect.
func squirclePath(_ rect: CGRect) -> CGPath {
    let n: CGFloat = 5
    let a = pow(rect.width / 2, 2 / n)
    let b = pow(rect.height / 2, 2 / n)
    let path = CGMutablePath()
    let steps = 360
    for i in 0...steps {
        let t = CGFloat(i) / CGFloat(steps) * 2 * .pi
        let x = a * copysign(pow(abs(cos(t)), 2 / n), cos(t))
        let y = b * copysign(pow(abs(sin(t)), 2 / n), sin(t))
        let p = CGPoint(x: rect.midX + x, y: rect.midY + y)
        if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
    }
    path.closeSubpath()
    return path
}

/// Draws a vertical linear gradient into the given path.
///
/// - Parameter top: The y coordinate of the *top* of the gradient on screen.
///   The context is y-flipped, so this is the larger of the two values.
func fillGradient(_ path: CGPath, colors: [(CGColor, CGFloat)], top: CGFloat, bottom: CGFloat) {
    guard let gradient = CGGradient(
        colorsSpace: colorSpace,
        colors: colors.map { $0.0 } as CFArray,
        locations: colors.map { $0.1 }
    ) else { return }
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    ctx.drawLinearGradient(gradient,
                           start: CGPoint(x: path.boundingBox.midX, y: top),
                           end: CGPoint(x: path.boundingBox.midX, y: bottom),
                           options: [])
    ctx.restoreGState()
}

func roundedRect(_ rect: CGRect, radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: colorSpace, components: [r, g, b, a])!
}

// The squircle tile fills the canvas, as a modern macOS icon does.
let art = S * 0.98
let origin = (S - art) / 2

let tileRect = CGRect(x: origin, y: origin, width: art, height: art)
let tile = squirclePath(tileRect)
fillGradient(tile, colors: [
    (color(0.20, 0.34, 0.86), 0.00),
    (color(0.16, 0.27, 0.72), 1.00),
], top: tileRect.maxY, bottom: tileRect.minY)

// A soft highlight across the top of the tile.
ctx.saveGState()
ctx.addPath(tile)
ctx.clip()
let tileHighlight = CGRect(x: tileRect.minX, y: tileRect.maxY - tileRect.height * 0.55,
                            width: tileRect.width, height: tileRect.height * 0.55)
fillGradient(roundedRect(tileHighlight, radius: art * 0.2), colors: [
    (color(1, 1, 1, 0.26), 0.0),
    (color(1, 1, 1, 0.0), 1.0),
], top: tileHighlight.maxY, bottom: tileHighlight.minY)
ctx.restoreGState()

// A subtle inner rim along the top edge.
ctx.saveGState()
ctx.addPath(tile)
ctx.clip()
ctx.setStrokeColor(color(1, 1, 1, 0.22))
ctx.setLineWidth(S * 0.007)
ctx.addPath(squirclePath(tileRect.insetBy(dx: S * 0.004, dy: S * 0.004)))
ctx.strokePath()
ctx.restoreGState()

// The blue clipboard board is the main body of the icon.

// The board.
let boardRect = CGRect(x: origin + art * 0.245, y: origin + art * 0.225,
                        width: art * 0.51, height: art * 0.60)
let board = roundedRect(boardRect, radius: art * 0.085)
fillGradient(board, colors: [
    (color(0.40, 0.68, 1.00), 0.00),
    (color(0.27, 0.49, 0.96), 0.50),
    (color(0.17, 0.31, 0.80), 1.00),
], top: boardRect.maxY, bottom: boardRect.minY)

// A soft highlight along the top of the board.
ctx.saveGState()
ctx.addPath(board)
ctx.clip()
let highlightRect = CGRect(x: boardRect.minX, y: boardRect.maxY - boardRect.height * 0.55,
                           width: boardRect.width, height: boardRect.height * 0.55)
fillGradient(roundedRect(highlightRect, radius: art * 0.085), colors: [
    (color(1, 1, 1, 0.28), 0.0),
    (color(1, 1, 1, 0.0), 1.0),
], top: highlightRect.maxY, bottom: highlightRect.minY)
ctx.restoreGState()

// A subtle inner rim along the top edge.
ctx.saveGState()
ctx.addPath(board)
ctx.clip()
ctx.setStrokeColor(color(1, 1, 1, 0.20))
ctx.setLineWidth(S * 0.006)
ctx.addPath(roundedRect(boardRect.insetBy(dx: S * 0.003, dy: S * 0.003),
                         radius: art * 0.085))
ctx.strokePath()
ctx.restoreGState()

// --- The paper sheet ------------------------------------------------------
// A white sheet tucked under the clip, in front of the board.
let sheetRect = CGRect(x: origin + art * 0.310, y: origin + art * 0.285,
                        width: art * 0.38, height: art * 0.435)
let sheet = roundedRect(sheetRect, radius: art * 0.04)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: S * 0.005),
               blur: S * 0.014,
               color: color(0, 0, 0, 0.26))
ctx.setFillColor(color(1, 1, 1))
ctx.addPath(sheet)
ctx.fillPath()
ctx.restoreGState()

// --- History lines on the paper -------------------------------------------
let lineColor = color(0.66, 0.73, 0.85, 0.80)
let activeColor = color(0.20, 0.46, 0.96)

// The newest entry, highlighted.
let newest = roundedRect(
    CGRect(x: sheetRect.minX + sheetRect.width * 0.17,
           y: sheetRect.minY + sheetRect.height * 0.24,
           width: sheetRect.width * 0.58,
           height: sheetRect.height * 0.11),
    radius: art * 0.020)
ctx.setFillColor(activeColor)
ctx.addPath(newest)
ctx.fillPath()

// Two older entries.
for (index, widthFactor) in [0.42, 0.52].enumerated() {
    let rect = CGRect(x: sheetRect.minX + sheetRect.width * 0.17,
                      y: sheetRect.minY + sheetRect.height * (0.44 + CGFloat(index) * 0.19),
                      width: sheetRect.width * widthFactor,
                      height: sheetRect.height * 0.10)
    ctx.setFillColor(lineColor)
    ctx.addPath(roundedRect(rect, radius: art * 0.018))
    ctx.fillPath()
}

// --- The clip -------------------------------------------------------------
// A metal clip that grips the top of the sheet and the board.
let clipRect = CGRect(x: origin + art * 0.415, y: origin + art * 0.195,
                       width: art * 0.17, height: art * 0.145)
let clip = roundedRect(clipRect, radius: art * 0.042)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: S * 0.004),
               blur: S * 0.010,
               color: color(0, 0, 0, 0.28))
fillGradient(clip, colors: [
    (color(0.94, 0.96, 0.99), 0.0),
    (color(0.68, 0.73, 0.81), 0.55),
    (color(0.46, 0.51, 0.61), 1.0),
], top: clipRect.maxY, bottom: clipRect.minY)
ctx.restoreGState()

// A small notch in the middle of the clip.
ctx.setFillColor(color(0.38, 0.43, 0.54, 0.85))
ctx.addPath(roundedRect(
    CGRect(x: clipRect.midX - art * 0.024,
           y: clipRect.maxY - art * 0.075,
           width: art * 0.048, height: art * 0.044),
    radius: art * 0.013))
ctx.fillPath()

// --- Write out ------------------------------------------------------------
guard let cgImage = ctx.makeImage() else {
    FileHandle.standardError.write("cannot make image\n".data(using: .utf8)!)
    exit(1)
}
let rep = NSBitmapImageRep(cgImage: cgImage)
guard let png = rep.representation(using: .png, properties: [:]) else {
    FileHandle.standardError.write("cannot encode png\n".data(using: .utf8)!)
    exit(1)
}
try! png.write(to: URL(fileURLWithPath: outPath))
print("wrote \(outPath) \(size)x\(size)")
