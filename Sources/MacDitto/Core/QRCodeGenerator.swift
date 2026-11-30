import Foundation
import CoreGraphics

/// A minimal QR code generator (byte mode, versions 1–10, error correction M).
///
/// Ditto can export a clip as a QR code. Rather than sending the text to a
/// web service — which would leak the clipboard contents — MacDitto generates
/// the code locally.
public enum QRCodeGenerator {

    /// The generated QR code as a bitmap.
    public struct Code {
        /// The module size in pixels.
        public let size: Int
        /// The raw module matrix: `true` means a dark module.
        public let modules: [[Bool]]

        /// Renders the code as an image.
        public func image(scale: Int = 8, quietZone: Int = 4) -> CGImage? {
            let dimension = (size + quietZone * 2) * scale
            let colorSpace = CGColorSpaceCreateDeviceGray()
            guard let context = CGContext(
                data: nil,
                width: dimension,
                height: dimension,
                bitsPerComponent: 8,
                bytesPerRow: dimension,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return nil }

            context.setFillColor(gray: 1, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: dimension, height: dimension))

            context.setFillColor(gray: 0, alpha: 1)
            for y in 0..<size {
                for x in 0..<size where modules[y][x] {
                    context.fill(CGRect(
                        x: CGFloat((x + quietZone) * scale),
                        y: CGFloat((size - 1 - y + quietZone) * scale),
                        width: CGFloat(scale),
                        height: CGFloat(scale)
                    ))
                }
            }
            return context.makeImage()
        }
    }

    /// Generates a QR code for the given text.
    /// - Returns: `nil` if the text is too long for the supported versions.
    public static func generate(_ text: String) -> Code? {
        guard let data = text.data(using: .utf8), !data.isEmpty else { return nil }

        for version in 1...10 {
            let capacity = dataCapacity(version: version)
            guard data.count <= capacity else { continue }

            guard let matrix = buildMatrix(version: version, data: data) else { continue }
            return Code(size: matrix.count, modules: matrix)
        }
        return nil
    }



    // MARK: - Capacity

    /// Byte-mode capacity for error correction level M.
    internal static func dataCapacity(version: Int) -> Int {
        switch version {
        case 1: return 14
        case 2: return 26
        case 3: return 42
        case 4: return 62
        case 5: return 84
        case 6: return 106
        case 7: return 122
        case 8: return 152
        case 9: return 180
        case 10: return 213
        default: return 0
        }
    }

    /// Total codewords for a version at error correction level M.
    internal static func totalCodewords(version: Int) -> Int {
        switch version {
        case 1: return 26
        case 2: return 44
        case 3: return 70
        case 4: return 100
        case 5: return 134
        case 6: return 172
        case 7: return 196
        case 8: return 242
        case 9: return 292
        case 10: return 346
        default: return 0
        }
    }

    /// Error correction codewords per block, and block counts, for level M.
    internal static func ecInfo(version: Int) -> (ecPerBlock: Int, group1Blocks: Int, group1Data: Int, group2Blocks: Int, group2Data: Int) {
        switch version {
        case 1: return (10, 1, 16, 0, 0)
        case 2: return (16, 1, 28, 0, 0)
        case 3: return (26, 1, 44, 0, 0)
        case 4: return (18, 2, 32, 0, 0)
        case 5: return (24, 2, 43, 0, 0)
        case 6: return (16, 4, 27, 0, 0)
        case 7: return (18, 4, 31, 0, 0)
        case 8: return (22, 2, 38, 2, 39)
        case 9: return (22, 3, 36, 2, 37)
        case 10: return (26, 4, 43, 1, 44)
        default: return (0, 0, 0, 0, 0)
        }
    }

    // MARK: - Matrix construction

    internal static func buildMatrix(version: Int, data: Data) -> [[Bool]]? {
        let size = 17 + 4 * version
        var modules = Array(repeating: Array(repeating: false, count: size), count: size)
        var reserved = Array(repeating: Array(repeating: false, count: size), count: size)

        // Finder patterns + separators.
        placeFinder(&modules, &reserved, row: 0, col: 0)
        placeFinder(&modules, &reserved, row: 0, col: size - 7)
        placeFinder(&modules, &reserved, row: size - 7, col: 0)

        // Timing patterns.
        for i in 0..<size {
            let value = i % 2 == 0
            if !reserved[6][i] {
                modules[6][i] = value
                reserved[6][i] = true
            }
            if !reserved[i][6] {
                modules[i][6] = value
                reserved[i][6] = true
            }
        }

        // Alignment patterns.
        let positions = alignmentPositions(version: version, size: size)
        for row in positions {
            for col in positions {
                let isFinderOverlap = (row <= 8 && col <= 8)
                    || (row <= 8 && col >= size - 9)
                    || (row >= size - 9 && col <= 8)
                if isFinderOverlap { continue }
                placeAlignment(&modules, &reserved, row: row, col: col)
            }
        }

        // Reserve the format information areas.
        //
        // First copy: row 8 columns 0...8, and column 8 rows 0...8.
        for i in 0..<9 {
            reserved[8][i] = true
            reserved[i][8] = true
        }
        // Second copy: column 8 rows size-7...size-1, and row 8 columns
        // size-8...size-1.
        for i in 0..<7 {
            reserved[size - 1 - i][8] = true
        }
        for i in 0..<8 {
            reserved[8][size - 8 + i] = true
        }
        // The always-dark module.
        reserved[size - 8][8] = true
        modules[size - 8][8] = true

        // Reserve the version information area (version 7+).
        if version >= 7 {
            for i in 0..<6 {
                for j in 0..<3 {
                    reserved[size - 11 + j][i] = true
                    reserved[i][size - 11 + j] = true
                }
            }
        }

        // Encode the data.
        let bits = makeBitStream(version: version, data: data)
        guard let codewords = interleave(bits: bits, version: version) else { return nil }

        // Place the data bits in the zigzag pattern.
        //
        // Columns are processed in pairs, right to left, alternating upward
        // and downward. Column 6 is the vertical timing pattern and is
        // skipped entirely, which leaves a single column in that step.
        var bitIndex = 0
        var upward = true
        var col = size - 1
        while col > 0 {
            if col == 6 {
                col = 5   // the timing column is skipped; continue with one column
            }

            for i in 0..<size {
                let row = upward ? (size - 1 - i) : i
                for offset in 0..<2 {
                    let c = col - offset
                    if c < 0 { continue }
                    if reserved[row][c] { continue }
                    modules[row][c] = bitIndex < codewords.count * 8
                        ? ((codewords[bitIndex / 8] >> (7 - bitIndex % 8)) & 1) == 1
                        : false
                    bitIndex += 1
                }
            }
            upward.toggle()
            col -= 2
        }

        // Apply the mask with the lowest penalty.
        let mask = bestMask(modules: modules, reserved: reserved, size: size)
        var masked = modules
        applyMask(&masked, reserved: reserved, size: size, mask: mask)

        // Format information.
        let formatBits = formatInformation(mask: mask)
        placeFormat(&masked, size: size, bits: formatBits)

        // Version information.
        if version >= 7 {
            placeVersion(&masked, size: size, version: version)
        }

        return masked
    }

    /// The alignment pattern centre coordinates, from the QR specification's
    /// Table E.1.
    internal static func alignmentPositions(version: Int, size: Int) -> [Int] {
        switch version {
        case 1: return []
        case 2: return [6, 18]
        case 3: return [6, 22]
        case 4: return [6, 26]
        case 5: return [6, 30]
        case 6: return [6, 34]
        case 7: return [6, 22, 38]
        case 8: return [6, 24, 42]
        case 9: return [6, 26, 46]
        case 10: return [6, 28, 50]
        default: return [6, size - 7]
        }
    }

    internal static func placeFinder(_ modules: inout [[Bool]], _ reserved: inout [[Bool]], row: Int, col: Int) {
        let size = modules.count

        for r in 0..<7 {
            for c in 0..<7 {
                let isDark = r == 0 || r == 6 || c == 0 || c == 6
                    || (r >= 2 && r <= 4 && c >= 2 && c <= 4)
                modules[row + r][col + c] = isDark
                reserved[row + r][col + c] = true
            }
        }

        // Separators — the light band around each finder pattern.
        for i in 0..<8 {
            let r = row + i
            if r >= size { continue }
            if col - 1 >= 0 && !reserved[r][col - 1] {
                reserved[r][col - 1] = true
            }
            if col + 7 < size && !reserved[r][col + 7] {
                reserved[r][col + 7] = true
            }
        }
        for i in 0..<8 {
            let c = col + i
            if c >= size { continue }
            if row - 1 >= 0 && !reserved[row - 1][c] {
                reserved[row - 1][c] = true
            }
            if row + 7 < size && !reserved[row + 7][c] {
                reserved[row + 7][c] = true
            }
        }
    }

    internal static func placeAlignment(_ modules: inout [[Bool]], _ reserved: inout [[Bool]], row: Int, col: Int) {
        for r in -2...2 {
            for c in -2...2 {
                let isDark = r == -2 || r == 2 || c == -2 || c == 2 || (r == 0 && c == 0)
                modules[row + r][col + c] = isDark
                reserved[row + r][col + c] = true
            }
        }
    }

    /// Builds the raw bit stream: mode indicator, length, data, terminator.
    internal static func makeBitStream(version: Int, data: Data) -> [Bool] {
        var bits: [Bool] = []

        // Byte mode indicator: 0100.
        bits.append(contentsOf: [false, true, false, false])

        // Character count indicator (8 bits for versions 1-9, 16 for 10).
        let countBits = version < 10 ? 8 : 16
        let count = data.count
        for i in stride(from: countBits - 1, through: 0, by: -1) {
            bits.append(((count >> i) & 1) == 1)
        }

        // Data.
        for byte in data {
            for i in stride(from: 7, through: 0, by: -1) {
                bits.append(((byte >> i) & 1) == 1)
            }
        }

        // Terminator (up to 4 zero bits).
        for _ in 0..<4 { bits.append(false) }

        // Pad to a byte boundary.
        while bits.count % 8 != 0 { bits.append(false) }

        // Pad bytes: 0xEC, 0x11 alternating, up to the data capacity.
        //
        // The data region holds only the data codewords; the error correction
        // codewords are computed later from this region.
        let info = ecInfo(version: version)
        let dataCodewords = info.group1Blocks * info.group1Data
            + info.group2Blocks * info.group2Data

        var padIndex = 0
        while bits.count < dataCodewords * 8 {
            let padByte: UInt8 = padIndex % 2 == 0 ? 0xEC : 0x11
            for i in stride(from: 7, through: 0, by: -1) {
                bits.append(((padByte >> i) & 1) == 1)
            }
            padIndex += 1
        }

        return bits
    }

    /// Splits the data into blocks, computes error correction, and interleaves.
    internal static func interleave(bits: [Bool], version: Int) -> [UInt8]? {
        let info = ecInfo(version: version)
        let totalData = info.group1Blocks * info.group1Data + info.group2Blocks * info.group2Data
        let totalCodewords = totalCodewords(version: version)

        guard bits.count >= totalData * 8 else { return nil }

        // Split into data codewords.
        var dataBytes: [UInt8] = []
        var bitIndex = 0
        for _ in 0..<totalData {
            var byte: UInt8 = 0
            for i in 0..<8 {
                byte = (byte << 1) | (bitIndex < bits.count && bits[bitIndex] ? 1 : 0)
                bitIndex += 1
            }
            dataBytes.append(byte)
        }

        // Split into blocks.
        var blocks: [[UInt8]] = []
        var offset = 0
        for _ in 0..<info.group1Blocks {
            blocks.append(Array(dataBytes[offset..<(offset + info.group1Data)]))
            offset += info.group1Data
        }
        for _ in 0..<info.group2Blocks {
            blocks.append(Array(dataBytes[offset..<(offset + info.group2Data)]))
            offset += info.group2Data
        }

        // Reed-Solomon error correction per block.
        var ecBlocks: [[UInt8]] = []
        for block in blocks {
            ecBlocks.append(reedSolomon(block, ecLength: info.ecPerBlock))
        }

        // Interleave data codewords.
        var result: [UInt8] = []
        let maxData = max(info.group1Data, info.group2Data)
        for i in 0..<maxData {
            for block in blocks where i < block.count {
                result.append(block[i])
            }
        }

        // Interleave error correction codewords.
        for i in 0..<info.ecPerBlock {
            for block in ecBlocks {
                result.append(block[i])
            }
        }

        // Remainder bits are handled by the placement step.
        guard result.count <= totalCodewords else { return nil }
        return result
    }

    /// Computes the Reed-Solomon error correction codewords.
    ///
    /// The generator polynomial is stored highest-power-first with the
    /// implicit leading coefficient of 1 dropped, so the division below uses
    /// `generator[i]` directly for coefficient *i* of the trailing part.
    internal static func reedSolomon(_ data: [UInt8], ecLength: Int) -> [UInt8] {
        let generator = rsGenerator(degree: ecLength)

        var remainder = [UInt8](repeating: 0, count: ecLength)
        for byte in data {
            // Divide the data stream by the generator polynomial.
            let factor = byte ^ remainder[0]
            remainder.removeFirst()
            remainder.append(0)
            if factor != 0 {
                for i in 0..<ecLength {
                    remainder[i] ^= gfMultiply(factor, generator[i])
                }
            }
        }
        return remainder
    }

    /// Multiplies two elements of GF(256) with the QR primitive polynomial.
    internal static func gfMultiply(_ a: UInt8, _ b: UInt8) -> UInt8 {
        var a = Int(a)
        var b = Int(b)
        var result = 0
        while b > 0 {
            if b & 1 == 1 { result ^= a }
            a <<= 1
            if a & 0x100 != 0 { a ^= 0x11D }
            b >>= 1
        }
        return UInt8(result & 0xFF)
    }

    /// Builds the Reed-Solomon generator polynomial of the given degree.
    ///
    /// Returns the `degree` coefficients (excluding the implicit leading 1),
    /// highest power first — the form used by the QR specification's tables.
    internal static func rsGenerator(degree: Int) -> [UInt8] {
        var generator = [UInt8](repeating: 0, count: degree)
        generator[degree - 1] = 1
        var root: UInt8 = 1

        for _ in 0..<degree {
            for j in 0..<degree {
                generator[j] = gfMultiply(generator[j], root)
                if j + 1 < degree {
                    generator[j] ^= generator[j + 1]
                }
            }
            root = gfMultiply(root, 2)
        }
        return generator
    }

    // MARK: - Masking

    internal static func maskCondition(_ row: Int, _ col: Int, _ mask: Int) -> Bool {
        switch mask {
        case 0: return (row + col) % 2 == 0
        case 1: return row % 2 == 0
        case 2: return col % 3 == 0
        case 3: return (row + col) % 3 == 0
        case 4: return (row / 2 + col / 3) % 2 == 0
        case 5: return (row * col) % 2 + (row * col) % 3 == 0
        case 6: return ((row * col) % 2 + (row * col) % 3) % 2 == 0
        case 7: return ((row + col) % 2 + (row * col) % 3) % 2 == 0
        default: return false
        }
    }

    internal static func applyMask(_ modules: inout [[Bool]], reserved: [[Bool]], size: Int, mask: Int) {
        for row in 0..<size {
            for col in 0..<size where !reserved[row][col] {
                if maskCondition(row, col, mask) {
                    modules[row][col].toggle()
                }
            }
        }
    }

    /// Picks the mask with the lowest penalty, as the QR spec requires.
    internal static func bestMask(modules: [[Bool]], reserved: [[Bool]], size: Int) -> Int {
        var best = 0
        var bestPenalty = Int.max

        for mask in 0..<8 {
            var candidate = modules
            applyMask(&candidate, reserved: reserved, size: size, mask: mask)
            let penalty = penaltyScore(candidate, size: size)
            if penalty < bestPenalty {
                bestPenalty = penalty
                best = mask
            }
        }
        return best
    }

    internal static func penaltyScore(_ modules: [[Bool]], size: Int) -> Int {
        var score = 0

        // Rule 1: runs of five or more same-coloured modules.
        for row in 0..<size {
            var runLength = 1
            for col in 1..<size {
                if modules[row][col] == modules[row][col - 1] {
                    runLength += 1
                } else {
                    if runLength >= 5 { score += 3 + (runLength - 5) }
                    runLength = 1
                }
            }
            if runLength >= 5 { score += 3 + (runLength - 5) }
        }
        for col in 0..<size {
            var runLength = 1
            for row in 1..<size {
                if modules[row][col] == modules[row - 1][col] {
                    runLength += 1
                } else {
                    if runLength >= 5 { score += 3 + (runLength - 5) }
                    runLength = 1
                }
            }
            if runLength >= 5 { score += 3 + (runLength - 5) }
        }

        // Rule 2: 2x2 blocks of the same colour.
        for row in 0..<(size - 1) {
            for col in 0..<(size - 1) {
                let value = modules[row][col]
                if value == modules[row][col + 1] && value == modules[row + 1][col]
                    && value == modules[row + 1][col + 1] {
                    score += 3
                }
            }
        }

        // Rule 3: finder-like patterns.
        let pattern: [[Bool]] = [
            [true, false, true, true, true, false, true, false, false, false, false],
            [false, false, false, false, true, false, true, true, true, false, true]
        ]
        for row in 0..<size {
            for col in 0..<(size - 10) {
                var window: [[Bool]] = []
                for offset in 0..<11 { window.append([modules[row][col + offset]]) }
                if window == pattern { score += 40 }
                if window.reversed() == pattern { score += 40 }
            }
        }
        for col in 0..<size {
            for row in 0..<(size - 10) {
                var window: [[Bool]] = []
                for offset in 0..<11 { window.append([modules[row + offset][col]]) }
                if window == pattern { score += 40 }
                if window.reversed() == pattern { score += 40 }
            }
        }

        // Rule 4: dark module balance.
        let dark = modules.flatMap { $0 }.filter { $0 }.count
        let percent = (dark * 100) / (size * size)
        let deviation = abs(percent - 50) / 5
        score += deviation * 10

        return score
    }

    // MARK: - Format and version information

    /// The 15-bit format information for error correction level M.
    ///
    /// The five data bits are the two EC-level bits followed by the three
    /// mask bits. The ten BCH bits are computed with the generator 0b1010011,
    /// and the result is XORed with the standard mask pattern.
    internal static func formatInformation(mask: Int) -> [Bool] {
        // Error correction level M is 0b00.
        let data = (0b00 << 3) | mask
        var rem = data
        for _ in 0..<10 {
            rem = (rem << 1) ^ ((rem >> 9) * 0x537)
        }
        let value = ((data << 10) | rem) ^ 0b101010000010010

        // The format string is placed most-significant-bit first.
        return (0..<15).reversed().map { (value >> $0) & 1 == 1 }
    }

    /// Places the 15-bit format information.
    ///
    /// The format string appears twice: once beside the top-left finder and
    /// once split between the top-right and bottom-left finders. `bits` is
    /// indexed least-significant-bit first.
    internal static func placeFormat(_ modules: inout [[Bool]], size: Int, bits: [Bool]) {
        // First copy, around the top-left finder.
        //
        // Horizontal: row 8, columns 0...5, then column 7 and column 8.
        for i in 0..<6 {
            modules[8][i] = bits[i]
        }
        modules[8][7] = bits[6]
        modules[8][8] = bits[7]

        // Vertical: column 8, rows 0...5, row 7, then rows size-8...size-1.
        for i in 0..<6 {
            modules[i][8] = bits[i]
        }
        modules[7][8] = bits[8]
        for i in 9..<15 {
            modules[size - 15 + i][8] = bits[i]
        }

        // Second copy.
        //
        // Vertical: column 8, rows size-1 down to size-7.
        for i in 0..<8 {
            modules[size - 1 - i][8] = bits[i]
        }
        // Horizontal: row 8, columns size-8...size-1.
        for i in 8..<15 {
            modules[8][size - 15 + i] = bits[i]
        }

        // The always-dark module.
        modules[size - 8][8] = true
    }

    /// The 18-bit version information for versions 7 and up.
    internal static func placeVersion(_ modules: inout [[Bool]], size: Int, version: Int) {
        var rem = version
        for _ in 0..<12 {
            rem = (rem << 1) ^ ((rem >> 11) * 0x1F25)
        }
        let bits = (version << 12) | rem

        for i in 0..<18 {
            let bit = (bits >> i) & 1 == 1
            let row = i / 3
            let col = i % 3
            modules[size - 11 + col][row] = bit
            modules[row][size - 11 + col] = bit
        }
    }
}
