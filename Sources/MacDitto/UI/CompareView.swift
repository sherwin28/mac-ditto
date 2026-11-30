import SwiftUI
import AppKit

/// Ditto's "Compare" feature.
///
/// Ditto writes both clips to temporary files and launches a diff application
/// on them. On macOS we compute the diff in-process and show it side by side,
/// which avoids depending on an external diff tool being installed.
struct CompareView: View {
    let leftClip: Clip
    let rightClip: Clip
    @Environment(\.dismiss) private var dismiss

    private var leftLines: [String] {
        leftClip.searchableText.components(separatedBy: .newlines)
    }

    private var rightLines: [String] {
        rightClip.searchableText.components(separatedBy: .newlines)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(L("compare.title"))
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Button(L("compare.close")) { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(10)

            Divider()

            // Column headers
            HStack(spacing: 0) {
                columnHeader("Left", clip: leftClip)
                Divider()
                columnHeader("Right", clip: rightClip)
            }
            .frame(height: 24)

            Divider()

            // The diff itself.
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(diffRows.enumerated()), id: \.offset) { _, row in
                        HStack(spacing: 0) {
                            diffCell(row.left, kind: row.leftKind)
                            DiffDivider(kind: row.kind)
                            diffCell(row.right, kind: row.rightKind)
                        }
                    }
                }
                .font(.system(size: 11, design: .monospaced))
            }

            Divider()

            HStack {
                Text(L("compare.summary", addedCount, removedCount, changedCount))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                Spacer()
                Button(L("compare.copyDiff")) { copyDiff() }
                    .buttonStyle(.borderless)
                    .font(.system(size: 11))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
        }
        .frame(width: 780, height: 460)
    }

    private func columnHeader(_ title: String, clip: Clip) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
            Text(clip.displayDescription)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor))
    }

    // MARK: - Diff computation

    /// The kind of change a row represents.
    enum RowKind {
        case same, added, removed, changed
    }

    struct DiffRow: Identifiable {
        let id = UUID()
        let left: String
        let right: String
        let kind: RowKind
        let leftKind: RowKind
        let rightKind: RowKind
    }

    private var diffRows: [DiffRow] {
        var rows: [DiffRow] = []

        // A simple longest-common-subsequence diff over lines.
        let lcs = longestCommonSubsequence(leftLines, rightLines)

        var li = 0
        var ri = 0
        var lcsIndex = 0

        while li < leftLines.count || ri < rightLines.count {
            // A matched pair means both sides advance together.
            if lcsIndex < lcs.count,
               li == lcs[lcsIndex].left,
               ri == lcs[lcsIndex].right,
               li < leftLines.count, ri < rightLines.count {
                rows.append(DiffRow(
                    left: leftLines[li],
                    right: rightLines[ri],
                    kind: .same,
                    leftKind: .same,
                    rightKind: .same
                ))
                li += 1
                ri += 1
                lcsIndex += 1
                continue
            }

            // Look ahead in the LCS to decide whether this is an addition or
            // a removal.
            let nextLeftIndex = lcsIndex < lcs.count ? lcs[lcsIndex].left : nil
            let nextRightIndex = lcsIndex < lcs.count ? lcs[lcsIndex].right : nil

            let leftIsPending = li < leftLines.count
                && (nextLeftIndex == nil || li < nextLeftIndex!)
            let rightIsPending = ri < rightLines.count
                && (nextRightIndex == nil || ri < nextRightIndex!)

            if leftIsPending && rightIsPending {
                // Possible replacement pair.
                rows.append(DiffRow(
                    left: leftLines[li],
                    right: rightLines[ri],
                    kind: .changed,
                    leftKind: .removed,
                    rightKind: .added
                ))
                li += 1
                ri += 1
                continue
            }

            if leftIsPending {
                rows.append(DiffRow(
                    left: leftLines[li],
                    right: "",
                    kind: .removed,
                    leftKind: .removed,
                    rightKind: .same
                ))
                li += 1
                continue
            }

            if rightIsPending {
                rows.append(DiffRow(
                    left: "",
                    right: rightLines[ri],
                    kind: .added,
                    leftKind: .same,
                    rightKind: .added
                ))
                ri += 1
                continue
            }

            break
        }

        return rows
    }

    /// Longest common subsequence of two line arrays, returned as matched
    /// index pairs.
    private func longestCommonSubsequence(_ a: [String], _ b: [String]) -> [(left: Int, right: Int)] {
        if a.isEmpty || b.isEmpty { return [] }

        var table = Array(
            repeating: Array(repeating: 0, count: b.count + 1),
            count: a.count + 1
        )

        for i in stride(from: 1, to: a.count + 1, by: 1) {
            for j in stride(from: 1, to: b.count + 1, by: 1) {
                if a[i - 1] == b[j - 1] {
                    table[i][j] = table[i - 1][j - 1] + 1
                } else {
                    table[i][j] = max(table[i - 1][j], table[i][j - 1])
                }
            }
        }

        var result: [(left: Int, right: Int)] = []
        var i = a.count
        var j = b.count
        while i > 0 && j > 0 {
            if a[i - 1] == b[j - 1] {
                result.append((left: i - 1, right: j - 1))
                i -= 1
                j -= 1
            } else if table[i - 1][j] >= table[i][j - 1] {
                i -= 1
            } else {
                j -= 1
            }
        }
        return result.reversed()
    }

    // MARK: - Row rendering

    @ViewBuilder
    private func diffCell(_ text: String, kind: RowKind) -> some View {
        HStack(spacing: 4) {
            Text(marker(for: kind))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 10, alignment: .center)
            Text(text.isEmpty ? " " : text)
                .foregroundStyle(text.isEmpty ? .secondary : .primary)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(background(for: kind))
    }

    private struct DiffDivider: View {
        let kind: RowKind
        var body: some View {
            Rectangle()
                .fill(kind == .same ? Color.clear : Color.orange.opacity(0.5))
                .frame(width: 1)
        }
    }

    private func marker(for kind: RowKind) -> String {
        switch kind {
        case .same: return " "
        case .added: return "+"
        case .removed: return "-"
        case .changed: return "~"
        }
    }

    private func background(for kind: RowKind) -> Color {
        switch kind {
        case .same: return .clear
        case .added: return .green.opacity(0.14)
        case .removed: return .red.opacity(0.14)
        case .changed: return .yellow.opacity(0.14)
        }
    }

    private var addedCount: Int {
        diffRows.filter { $0.kind == .added || $0.kind == .changed }.count
    }

    private var removedCount: Int {
        diffRows.filter { $0.kind == .removed || $0.kind == .changed }.count
    }

    private var changedCount: Int {
        diffRows.filter { $0.kind == .changed }.count
    }

    private func copyDiff() {
        let text = diffRows.map { row in
            switch row.kind {
            case .same: return "  \(row.left)"
            case .added: return "+ \(row.right)"
            case .removed: return "- \(row.left)"
            case .changed: return "- \(row.left)\n+ \(row.right)"
            }
        }.joined(separator: "\n")

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
}
