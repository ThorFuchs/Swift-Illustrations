// SPDX-License-Identifier: Apache-2.0
// Media are installed separately from the catalog. A host registers the editions whose
// files it ships; without them the catalog still lists and resolves every motif.
import Foundation

/// The files of one edition, installed offline.
public protocol IllustrationMedia: Sendable {
    var key: EditionKey { get }
    /// The bytes at a path from the edition manifest, unchecked; `nil` when absent.
    func bytes(at path: String) -> Data?
}

/// Media read from a folder laid out like the manifest paths.
public struct DirectoryMedia: IllustrationMedia {
    public let key: EditionKey
    public let directory: URL

    public init(_ key: EditionKey, directory: URL) {
        self.key = key
        self.directory = directory
    }

    public func bytes(at path: String) -> Data? {
        guard isSafeRelativePath(path) else { return nil }
        return try? Data(contentsOf: directory.appendingPathComponent(path))
    }
}

/// The installed media, one entry per edition.
public struct IllustrationMediaSet: Sendable {
    public private(set) var media: [EditionKey: any IllustrationMedia] = [:]

    public init(_ media: [any IllustrationMedia] = []) {
        for item in media { self.media[item.key] = item }
    }

    public mutating func register(_ item: any IllustrationMedia) { media[item.key] = item }

    public subscript(key: EditionKey) -> (any IllustrationMedia)? { media[key] }
}

/// What a file check found.
public enum FileCheck: Equatable, Sendable {
    case verified(Data)
    case missing
    /// Byte count or digest differ from the manifest.
    case changed(actualSHA256: String)
    /// The digest matches but the header does not, or the file is not an image.
    case invalid(String)

    /// Checks bytes against a manifest entry: byte count, SHA-256, then media type and size.
    public static func check(_ data: Data?, against file: IllustrationFile) -> FileCheck {
        guard let data else { return .missing }
        let digest = SHA256Digest.hex(of: data)
        guard data.count == file.byteCount, digest == file.sha256 else { return .changed(actualSHA256: digest) }
        guard let header = ImageHeader.read(data) else { return .invalid("unreadable image header") }
        guard header.mediaType == file.mediaType else { return .invalid("media type \(header.mediaType)") }
        guard header.widthPx == file.widthPx, header.heightPx == file.heightPx else {
            return .invalid("size \(header.widthPx)×\(header.heightPx)")
        }
        if file.colorProfile?.hasPrefix("embedded-icc") == true && !header.hasICCProfile {
            return .invalid("no embedded ICC profile")
        }
        return .verified(data)
    }
}

/// Result of checking every distributed file of an edition against its media.
public struct EditionCheck: Equatable, Sendable {
    public var key: EditionKey
    public var verified: [String]
    public var problems: [String: FileCheck]

    public var isComplete: Bool { problems.isEmpty }
}

extension Edition {
    /// Every distributed file once: delivery files, layers and previews.
    public var distributedFiles: [IllustrationFile] {
        let variants = motifs.flatMap(\.variants)
        let files =
            variants.flatMap { $0.files.filter(\.isDistributed) } + variants.flatMap { ($0.layers ?? []).map(\.file) }
            + previews.map(\.file)
        var seen = Set<String>()
        return files.filter { seen.insert($0.path ?? $0.sha256).inserted }
    }

    /// Checks all distributed files offline, and that every third-party notice is installed.
    public func check(_ media: any IllustrationMedia) -> EditionCheck {
        var result = EditionCheck(key: key, verified: [], problems: [:])
        for file in distributedFiles {
            guard let path = file.path else { continue }
            let check = FileCheck.check(media.bytes(at: path), against: file)
            if case .verified = check { result.verified.append(path) } else { result.problems[path] = check }
        }
        // A third-party notice has no recorded digest, but the files may not ship without it.
        for notice in rights.notices ?? [] where media.bytes(at: notice)?.isEmpty ?? true {
            result.problems[notice] = .missing
        }
        return result
    }
}
