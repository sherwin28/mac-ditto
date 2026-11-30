import SwiftUI
import AppKit

/// Ditto's "View Full Description" window (F3).
///
/// Ditto can render the selected clip as Text, RTF, HTML or Image; we show
/// the richest representation available.
struct ClipDetailView: View {
    let clip: Clip
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(L("detail.fullDescription"))
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Button(L("detail.close")) { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(10)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if let image = imageView {
                        image
                    } else if let richText = clip.richText, let attributed = richTextView(richText) {
                        Text(attributed)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else if let html = clip.html {
                        Text(strippedHTML(html))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Text(clip.searchableText)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(12)
            }

            Divider()

            HStack {
                metadata
                Spacer()
            }
            .padding(10)
        }
        .frame(width: 520, height: 380)
    }

    @ViewBuilder
    private var imageView: some View? {
        if let data = clip.imageData, let image = NSImage(data: data) {
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: 280)
        }
    }

    private func richTextView(_ data: Data) -> AttributedString? {
        guard let attributed = try? NSAttributedString(
            data: data,
            options: [.documentType: NSAttributedString.DocumentType.rtf],
            documentAttributes: nil
        ) else { return nil }
        return try? AttributedString(attributed)
    }

    private func strippedHTML(_ html: String) -> String {
        html.replacingOccurrences(of: "<[^>]+>", with: "\n", options: .regularExpression)
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    private var metadata: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(L("detail.type", clip.kind.localizedName))
            if let app = clip.sourceApp {
                Text(L("detail.from", app))
            }
            Text(L("detail.copied", clip.createdAt.formatted(date: .abbreviated, time: .standard)))
        }
        .font(.system(size: 10))
        .foregroundStyle(.secondary)
    }
}

/// Ditto's "Edit Clip" window — edits the clip's text before pasting.
struct ClipEditorView: View {
    let clip: Clip
    @ObservedObject var store: ClipStore
    @Environment(\.dismiss) private var dismiss

    @State private var text: String = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(L("detail.editClip"))
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Button(L("detail.cancel")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(L("detail.save")) { save() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(10)

            Divider()

            TextEditor(text: $text)
                .font(.system(size: 12))
                .padding(6)

            Divider()

            HStack {
                Toggle(L("detail.wrapText"), isOn: .constant(true))
                    .toggleStyle(.checkbox)
                Spacer()
            }
            .padding(10)
        }
        .frame(width: 520, height: 380)
        .onAppear {
            text = clip.searchableText
        }
    }

    private func save() {
        guard let index = store.clips.firstIndex(where: { $0.id == clip.id }) else { return }
        store.clips[index].text = text
        store.clips[index].description = String(text.prefix(ClipStore.descriptionTextSize))
        store.save()
        dismiss()
    }
}
