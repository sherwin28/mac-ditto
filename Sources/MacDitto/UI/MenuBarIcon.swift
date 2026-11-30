import AppKit

/// The MacDitto menu bar icon.
///
/// Menu bar icons are *template* images: macOS renders them in black or
/// white depending on the menu bar and whether it is highlighted, so only
/// the alpha channel matters. The artwork is therefore a clipboard
/// silhouette with the "history" lines punched out of it.
///
/// The artwork is drawn programmatically rather than shipped as a file, so
/// it stays crisp at any size the menu bar asks for.
enum MenuBarIcon {

    /// Returns the template image for the status bar.
    ///
    /// - Parameter size: The size in points.
    static func image(size: CGFloat = 18) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size))
        image.lockFocus()
        draw(in: NSRect(x: 0, y: 0, width: size, height: size))
        image.unlockFocus()
        image.isTemplate = true
        return image
    }

    /// Draws the clipboard silhouette.
    ///
    /// The shape is composed in an offscreen context: the board is filled in
    /// white, the history lines are erased from it, and the result is used as
    /// the alpha channel of a black image — which is exactly what a template
    /// image needs.
    private static func draw(in rect: NSRect) {
        let width = Int(rect.width.rounded(.up))
        let height = Int(rect.height.rounded(.up))
        guard width > 0, height > 0 else { return }

        let space = CGColorSpaceCreateDeviceRGB()
        guard let mask = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return }

        // Work in a top-left origin space so the layout reads like the
        // design rather than like Core Graphics' flipped coordinates.
        mask.translateBy(x: 0, y: CGFloat(height))
        mask.scaleBy(x: 1, y: -1)

        // The glyph fills the slot with a small margin.
        let m = CGFloat(height) * 0.12
        let w = CGFloat(height) - m * 2
        let h = CGFloat(height) - m * 2

        // The clipboard board.
        mask.setFillColor(CGColor(colorSpace: space, components: [1, 1, 1, 1])!)
        mask.addPath(CGPath(
            roundedRect: CGRect(x: m, y: m, width: w, height: h),
            cornerWidth: w * 0.18, cornerHeight: w * 0.18,
            transform: nil
        ))
        mask.fillPath()

        // The clip tab, raised above the top edge.
        let clipW = w * 0.38
        let clipH = h * 0.15
        mask.addPath(CGPath(
            roundedRect: CGRect(x: m + (w - clipW) / 2, y: m - clipH * 0.30,
                                width: clipW, height: clipH),
            cornerWidth: clipH * 0.3, cornerHeight: clipH * 0.3,
            transform: nil
        ))
        mask.fillPath()

        // The history lines are cut out of the board.
        let lineH = max(h * 0.065, 1.2)
        let lineGap = h * 0.16
        let left = m + w * 0.26
        for (index, widthFactor) in [0.48, 0.34, 0.40].enumerated() {
            let y = m + h * 0.30 + CGFloat(index) * lineGap
            mask.setBlendMode(.clear)
            mask.addPath(CGPath(
                roundedRect: CGRect(x: left, y: y, width: w * widthFactor, height: lineH),
                cornerWidth: lineH / 2, cornerHeight: lineH / 2,
                transform: nil
            ))
            mask.fillPath()
        }

        guard let maskImage = mask.makeImage() else { return }

        // Turn the mask into the alpha channel of a black image.
        guard let out = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return }
        out.setFillColor(CGColor(colorSpace: space, components: [0, 0, 0, 1])!)
        out.fill(CGRect(x: 0, y: 0, width: width, height: height))
        out.setBlendMode(.destinationIn)
        out.draw(maskImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        out.setBlendMode(.normal)

        guard let cgImage = out.makeImage() else { return }
        NSGraphicsContext.current?.cgContext.draw(cgImage, in: rect)
    }
}
