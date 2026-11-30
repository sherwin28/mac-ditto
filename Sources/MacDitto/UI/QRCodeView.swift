import SwiftUI
import AppKit

/// Displays a clip as a locally generated QR code.
struct QRCodeView: View {
    let code: QRCodeGenerator.Code
    let text: String

    @State private var image: NSImage?

    var body: some View {
        VStack(spacing: 12) {
            if let image {
                Image(nsImage: image)
                    .interpolation(.none)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 280, height: 280)
                    .padding(8)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            } else {
                ProgressView()
                    .frame(width: 280, height: 280)
            }

            Text(text)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(3)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)

            HStack {
                Button(L("qr.copyImage")) { copyImage() }
                Button(L("qr.saveAsPNG")) { savePNG() }
            }
            .padding(.bottom, 8)
        }
        .frame(width: 360, height: 420)
        .onAppear {
            render()
        }
    }

    private func render() {
        guard let cgImage = code.image(scale: 10, quietZone: 4) else { return }
        image = NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
    }

    private func copyImage() {
        guard let image else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        if let tiff = image.tiffRepresentation {
            pasteboard.setData(tiff, forType: .tiff)
        }
    }

    private func savePNG() {
        guard let image,
              let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else { return }

        let savePanel = NSSavePanel()
        savePanel.nameFieldStringValue = "qrcode.png"
        savePanel.allowedContentTypes = [.png]
        guard savePanel.runModal() == .OK, let url = savePanel.url else { return }
        try? png.write(to: url)
    }
}
