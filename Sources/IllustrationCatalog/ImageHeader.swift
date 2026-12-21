// SPDX-License-Identifier: Apache-2.0
// Reads only the header of a JPEG, PNG or SVG: media type, size and whether an ICC profile is
// embedded. No pixels are decoded, so the check runs the same on every platform. For SVG the
// size is the root viewBox extent rounded to whole units, or the numeric width and height.
import Foundation

public struct ImageHeader: Equatable, Sendable {
    public var mediaType: String
    public var widthPx: Int
    public var heightPx: Int
    public var hasICCProfile: Bool

    public init(mediaType: String, widthPx: Int, heightPx: Int, hasICCProfile: Bool) {
        self.mediaType = mediaType
        self.widthPx = widthPx
        self.heightPx = heightPx
        self.hasICCProfile = hasICCProfile
    }

    /// The header, or `nil` when the bytes are neither a readable JPEG, PNG nor SVG.
    public static func read(_ data: Data) -> ImageHeader? {
        let bytes = [UInt8](data)
        if bytes.starts(with: [0xFF, 0xD8]) { return jpeg(bytes) }
        if bytes.starts(with: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) { return png(bytes) }
        return svg(data)
    }

    /// The exact root viewBox of an SVG document: x, y, width, height.
    public static func svgViewBox(_ data: Data) -> [Double]? {
        guard let attributes = svgRootAttributes(data), let box = attributes["viewBox"] else { return nil }
        let numbers = box.split(whereSeparator: { $0 == " " || $0 == "," || $0.isNewline || $0 == "\t" })
            .compactMap { Double($0) }
        return numbers.count == 4 && numbers[2] > 0 && numbers[3] > 0 ? numbers : nil
    }

    private static func svg(_ data: Data) -> ImageHeader? {
        guard let attributes = svgRootAttributes(data) else { return nil }
        let size: (Double, Double)
        if let box = svgViewBox(data) {
            size = (box[2], box[3])
        } else if let width = attributes["width"].flatMap(length), let height = attributes["height"].flatMap(length) {
            size = (width, height)
        } else {
            return nil
        }
        let width = Int(size.0.rounded())
        let height = Int(size.1.rounded())
        guard width > 0, height > 0 else { return nil }
        return ImageHeader(mediaType: "image/svg+xml", widthPx: width, heightPx: height, hasICCProfile: false)
    }

    private static func length(_ text: String) -> Double? {
        Double(text.hasSuffix("px") ? String(text.dropLast(2)) : text)
    }

    /// Attributes of the root `<svg>` start tag, skipping the XML declaration, comments and
    /// a document type declaration. `nil` when the first element is not `svg`.
    private static func svgRootAttributes(_ data: Data) -> [String: String]? {
        guard let text = String(data: data.prefix(65536), encoding: .utf8) else { return nil }
        var rest = Substring(text)
        while let open = rest.firstIndex(of: "<") {
            rest = rest[open...]
            let skips: [(String, String)] = [("<!--", "-->"), ("<?", "?>"), ("<!", ">")]
            if let (start, end) = skips.first(where: { rest.hasPrefix($0.0) }) {
                guard
                    let close = rest.range(
                        of: end, range: rest.index(rest.startIndex, offsetBy: start.count)..<rest.endIndex)
                else { return nil }
                rest = rest[close.upperBound...]
                continue
            }
            guard rest.hasPrefix("<svg"), let close = rest.firstIndex(of: ">") else { return nil }
            let tag = rest[rest.index(rest.startIndex, offsetBy: 4)..<close]
            guard tag.first.map({ $0.isWhitespace || $0 == "/" }) ?? true else { return nil }
            return attributes(of: tag)
        }
        return nil
    }

    private static func attributes(of tag: Substring) -> [String: String] {
        var result: [String: String] = [:]
        var rest = tag
        while let equals = rest.firstIndex(of: "=") {
            let name = rest[..<equals].split(whereSeparator: { $0.isWhitespace }).last.map(String.init) ?? ""
            var value = rest[rest.index(after: equals)...].drop(while: { $0.isWhitespace })
            guard let quote = value.first, quote == "\"" || quote == "'" else { break }
            value = value.dropFirst()
            guard let end = value.firstIndex(of: quote) else { break }
            result[name] = String(value[..<end])
            rest = value[value.index(after: end)...]
        }
        return result
    }

    private static func be16(_ b: [UInt8], _ i: Int) -> Int { Int(b[i]) << 8 | Int(b[i + 1]) }
    private static func be32(_ b: [UInt8], _ i: Int) -> Int { be16(b, i) << 16 | be16(b, i + 2) }

    private static func jpeg(_ b: [UInt8]) -> ImageHeader? {
        let icc = Array("ICC_PROFILE".utf8) + [0]
        var i = 2
        var size: (Int, Int)?
        var hasICC = false
        while i + 4 <= b.count {
            guard b[i] == 0xFF else { return nil }
            let marker = b[i + 1]
            if marker == 0xD8 || (0xD0...0xD7).contains(marker) || marker == 0x01 || marker == 0xFF {
                i += marker == 0xFF ? 1 : 2
                continue
            }
            if marker == 0xD9 || marker == 0xDA { break }
            let length = be16(b, i + 2)
            let body = i + 4
            guard length >= 2, body + length - 2 <= b.count else { return nil }
            if marker == 0xE2, length - 2 >= icc.count, Array(b[body..<body + icc.count]) == icc { hasICC = true }
            let startOfFrame: Set<UInt8> = [
                0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF,
            ]
            if startOfFrame.contains(marker), size == nil, length >= 7 {
                size = (be16(b, body + 3), be16(b, body + 1))
            }
            i = body + length - 2
        }
        guard let size else { return nil }
        return ImageHeader(mediaType: "image/jpeg", widthPx: size.0, heightPx: size.1, hasICCProfile: hasICC)
    }

    private static func png(_ b: [UInt8]) -> ImageHeader? {
        var i = 8
        var size: (Int, Int)?
        var hasICC = false
        while i + 8 <= b.count {
            let length = be32(b, i)
            let type = String(decoding: b[i + 4..<i + 8], as: UTF8.self)
            let body = i + 8
            guard body + length + 4 <= b.count else { return nil }
            if type == "IHDR", length >= 8 { size = (be32(b, body), be32(b, body + 4)) }
            if type == "iCCP" { hasICC = true }
            if type == "IDAT" || type == "IEND" { break }
            i = body + length + 4
        }
        guard let size else { return nil }
        return ImageHeader(mediaType: "image/png", widthPx: size.0, heightPx: size.1, hasICCProfile: hasICC)
    }
}
