// SPDX-License-Identifier: Apache-2.0
// Reads only the header of a JPEG or PNG: media type, pixel size and whether an ICC profile
// is embedded. No pixels are decoded, so the check runs the same on every platform.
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

    /// The header, or `nil` when the bytes are neither a readable JPEG nor PNG.
    public static func read(_ data: Data) -> ImageHeader? {
        let bytes = [UInt8](data)
        if bytes.starts(with: [0xFF, 0xD8]) { return jpeg(bytes) }
        if bytes.starts(with: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) { return png(bytes) }
        return nil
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
