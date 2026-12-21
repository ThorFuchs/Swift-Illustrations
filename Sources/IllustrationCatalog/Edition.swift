// SPDX-License-Identifier: Apache-2.0
// The catalog model: series, edition, motif, variant and concrete file are separate levels.
//
// A series is a visual direction with a stable ID. An edition is one immutable, versioned
// set of motifs of that series. A motif keeps its ID across editions. A variant is a named
// rendition of a motif (for example a 3:1 banner). A file is one concrete byte sequence of a
// variant: the distributed delivery file, or an original that is only recorded by digest.
//
// Calendar mapping, localized labels and presentation rules are not part of this model.
// They stay with the host.
import Foundation

/// Release status of an edition or a single file. Anything whose rights are not yet
/// reviewed stays a candidate.
public enum ReleaseStatus: String, Codable, Hashable, Sendable {
    case candidate
    case admitted
}

/// A visual direction that editions belong to.
public struct Series: Codable, Hashable, Sendable {
    /// Stable ID, kept from the source catalog.
    public var id: String
    /// What the art is made for, such as `seasonal.header`.
    public var role: String
    /// Name for catalog browsing. Not a localized label.
    public var name: String

    public init(id: String, role: String, name: String) {
        self.id = id
        self.role = role
        self.name = name
    }
}

public struct Rights: Codable, Hashable, Sendable {
    /// SPDX expression of the intended license.
    public var license: String
    /// `approved` once the maintainer has reviewed rights and provenance; otherwise `pending`.
    public var review: String
    public var note: String?
    /// Who or what made the work, as the source records it.
    public var attribution: String?
    /// Third-party notices that must travel with the files, as paths inside the media folder.
    public var notices: [String]?

    public init(
        license: String, review: String, note: String? = nil, attribution: String? = nil, notices: [String]? = nil
    ) {
        self.license = license
        self.review = review
        self.note = note
        self.attribution = attribution
        self.notices = notices
    }

    public var isApproved: Bool { review == "approved" }
}

/// Where the edition comes from, pinned to an exact source revision.
public struct SourceRecord: Codable, Hashable, Sendable {
    public var repository: String
    public var commit: String
    public var path: String
    public var catalogSHA256: String
    public var qualificationSHA256: String?
    public var promptRecord: String?

    public init(
        repository: String, commit: String, path: String, catalogSHA256: String,
        qualificationSHA256: String? = nil, promptRecord: String? = nil
    ) {
        self.repository = repository
        self.commit = commit
        self.path = path
        self.catalogSHA256 = catalogSHA256
        self.qualificationSHA256 = qualificationSHA256
        self.promptRecord = promptRecord
    }
}

public struct Provenance: Codable, Hashable, Sendable {
    public var method: String
    public var generatedOn: String?
    public var deliveryEncoding: String?
    public var originalsDistributed: Bool
    public var source: SourceRecord?
    /// Source fields deliberately left to the host, such as `calendarMapping` or `titles`.
    public var hostOwned: [String]?

    public init(
        method: String, generatedOn: String? = nil, deliveryEncoding: String? = nil, originalsDistributed: Bool,
        source: SourceRecord? = nil, hostOwned: [String]? = nil
    ) {
        self.method = method
        self.generatedOn = generatedOn
        self.deliveryEncoding = deliveryEncoding
        self.originalsDistributed = originalsDistributed
        self.source = source
        self.hostOwned = hostOwned
    }
}

/// How a file relates to its motif.
public enum FileRole: String, Codable, Hashable, Sendable {
    /// The distributed bytes a document shows.
    case delivery
    /// The generated or drawn master the delivery file was encoded from.
    case original
    /// A browsing image such as a contact sheet. Never selectable.
    case preview
    /// An optional overlay drawn on top of a delivery file, such as an inscription plate.
    case layer
}

/// Whether a file's properties were checked against its bytes or only taken from a record.
public enum Evidence: String, Codable, Hashable, Sendable {
    case bytes
    case recorded
}

/// One concrete byte sequence.
public struct IllustrationFile: Codable, Hashable, Sendable {
    public var role: FileRole
    /// Path inside the edition's media folder; `nil` for a file that is not distributed.
    public var path: String?
    public var mediaType: String
    public var widthPx: Int
    public var heightPx: Int
    public var byteCount: Int
    public var sha256: String
    public var colorProfile: String?
    public var evidence: Evidence
    public var status: ReleaseStatus
    /// SHA-256 of the original this file was encoded from.
    public var derivedFrom: String?
    /// `false` for a file that is only recorded by digest.
    public var distributed: Bool?
    /// For a vector file, the exact root viewBox (x, y, width, height). `widthPx` and
    /// `heightPx` then hold its extent rounded to whole units.
    public var viewBox: [Double]?
    /// The ID the source gave this file, such as an upstream asset ID.
    public var sourceID: String?
    /// SHA-256 of the file's normalized path geometry as the source recorded it, to recognize
    /// converted copies of the same drawing.
    public var geometrySHA256: String?

    public init(
        role: FileRole, path: String?, mediaType: String, widthPx: Int, heightPx: Int, byteCount: Int,
        sha256: String, colorProfile: String? = nil, evidence: Evidence, status: ReleaseStatus,
        derivedFrom: String? = nil, distributed: Bool? = nil, viewBox: [Double]? = nil, sourceID: String? = nil,
        geometrySHA256: String? = nil
    ) {
        self.role = role
        self.path = path
        self.mediaType = mediaType
        self.widthPx = widthPx
        self.heightPx = heightPx
        self.byteCount = byteCount
        self.sha256 = sha256
        self.colorProfile = colorProfile
        self.evidence = evidence
        self.status = status
        self.derivedFrom = derivedFrom
        self.distributed = distributed
        self.viewBox = viewBox
        self.sourceID = sourceID
        self.geometrySHA256 = geometrySHA256
    }

    public var isDistributed: Bool { distributed ?? (path != nil) }
}

/// A point in normalized image coordinates: origin top left, y down, 0...1.
public struct NormalizedPoint: Codable, Hashable, Sendable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

/// A rectangle in normalized image coordinates: origin top left, y down, 0...1.
public struct NormalizedRect: Codable, Hashable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public var isInsideUnitSquare: Bool {
        x >= 0 && y >= 0 && width > 0 && height > 0 && x + width <= 1 && y + height <= 1
    }
}

/// A measured area of the artwork, such as the quiet region the source qualified for a title.
///
/// It describes the picture; it is not a placement rule. A host uses it only on explicit
/// opt-in and keeps the semantic heading outside the artwork by default.
public struct SafeArea: Codable, Hashable, Sendable {
    /// What the area was measured for, such as `title`.
    public var role: String
    public var rect: NormalizedRect
    /// `light` or `dark`: the tone of the artwork under the area.
    public var tone: String?
    /// The ink the source measured contrast with. A proof, not a style token.
    public var proofInk: String?
    /// The lowest WCAG contrast of `proofInk` over every pixel of the area.
    public var minContrast: Double?

    public init(
        role: String, rect: NormalizedRect, tone: String? = nil, proofInk: String? = nil, minContrast: Double? = nil
    ) {
        self.role = role
        self.rect = rect
        self.tone = tone
        self.proofInk = proofInk
        self.minContrast = minContrast
    }
}

/// Geometry of a variant's picture: canvas ratio, focal point and measured areas.
public struct Placement: Codable, Hashable, Sendable {
    /// Width and height of the canvas ratio, for example `[3, 1]`.
    public var aspectRatio: [Int]
    public var focalPoint: NormalizedPoint
    public var safeAreas: [SafeArea]

    public init(aspectRatio: [Int], focalPoint: NormalizedPoint, safeAreas: [SafeArea] = []) {
        self.aspectRatio = aspectRatio
        self.focalPoint = focalPoint
        self.safeAreas = safeAreas
    }

    public func safeArea(_ role: String) -> SafeArea? { safeAreas.first { $0.role == role } }
}

/// An optional overlay for a variant, such as a typeset inscription plate.
///
/// A layer is decoration, never the semantic heading: `text` says what the plate shows, for
/// review and accessibility, and the host keeps its own heading outside the artwork. Where the
/// plate sits is part of the host's composition, not of the layer.
public struct Layer: Codable, Hashable, Sendable {
    /// What the layer is, such as `inscription`.
    public var role: String
    /// BCP 47 tag of the script the plate is set in, such as `zh-Hant`.
    public var language: String
    /// The characters the plate shows.
    public var text: String
    /// `false`: the host shows it only on explicit opt-in.
    public var defaultVisible: Bool
    public var file: IllustrationFile

    public init(role: String, language: String, text: String, defaultVisible: Bool, file: IllustrationFile) {
        self.role = role
        self.language = language
        self.text = text
        self.defaultVisible = defaultVisible
        self.file = file
    }
}

/// A named rendition of a motif.
public struct Variant: Codable, Hashable, Sendable {
    public var name: String
    public var placement: Placement?
    public var files: [IllustrationFile]
    /// Optional overlays. Two layers may share one file, for example where the Simplified
    /// and Traditional characters agree.
    public var layers: [Layer]?
    /// `currentColor` when the drawing takes its colour from the host, as monochrome icons do.
    /// `nil`: the file's own paint is part of the motif and is never recoloured.
    public var tint: String?

    public init(
        name: String, placement: Placement? = nil, files: [IllustrationFile], layers: [Layer]? = nil,
        tint: String? = nil
    ) {
        self.name = name
        self.placement = placement
        self.files = files
        self.layers = layers
        self.tint = tint
    }

    /// The layers of one role, such as `inscription`, by language.
    public func layers(_ role: String) -> [Layer] { (layers ?? []).filter { $0.role == role } }

    /// The bytes a document shows.
    public var delivery: IllustrationFile? { files.first { $0.role == .delivery && $0.isDistributed } }
    /// The master the delivery file was encoded from, if recorded.
    public var original: IllustrationFile? {
        guard let source = delivery?.derivedFrom else { return files.first { $0.role == .original } }
        return files.first { $0.role == .original && $0.sha256 == source }
    }
}

/// A motif whose picture another motif contributes to, such as the side of a composite.
public struct Component: Codable, Hashable, Sendable {
    /// The contributing motif, possibly in another edition of the library.
    public var motif: String
    /// SHA-256 of that motif's delivery file the composite was built from.
    public var sha256: String
    /// Which part of the composite it supplies, such as `left` or `right`.
    public var region: String

    public init(motif: String, sha256: String, region: String) {
        self.motif = motif
        self.sha256 = sha256
        self.region = region
    }
}

/// A motif with a stable ID across editions.
public struct Motif: Codable, Hashable, Sendable {
    public var id: String
    /// The ID the source used, where it was local to its catalog, such as `01-lichun`.
    public var sourceID: String?
    /// The motifs a composite was built from. A library checks that each exists and still has
    /// the recorded delivery digest.
    public var composedOf: [Component]?
    /// Order inside the edition. It carries no calendar meaning.
    public var ordinal: Int
    /// Editorial titles by BCP 47 language tag, as recorded in the source. The host picks the
    /// language and may use its own text instead.
    public var titles: [String: String]?
    /// Editorial description for a gallery, as recorded in the source.
    public var description: String
    /// The first variant is the default.
    public var variants: [Variant]
    /// Search terms as recorded in the source. Not localized and not a label.
    public var keywords: [String]?
    /// The source's curation tier, such as `core` or `standard`.
    public var tier: String?

    public init(
        id: String, sourceID: String? = nil, composedOf: [Component]? = nil, ordinal: Int,
        titles: [String: String]? = nil, description: String, variants: [Variant], keywords: [String]? = nil,
        tier: String? = nil
    ) {
        self.id = id
        self.sourceID = sourceID
        self.composedOf = composedOf
        self.ordinal = ordinal
        self.titles = titles
        self.description = description
        self.variants = variants
        self.keywords = keywords
        self.tier = tier
    }

    /// The named variant, or the default for `nil`.
    public func variant(_ name: String?) -> Variant? {
        guard let name else { return variants.first }
        return variants.first { $0.name == name }
    }
}

/// An image for browsing an edition. It is never selectable.
public struct EditionPreview: Codable, Hashable, Sendable {
    public var role: String
    public var selectable: Bool
    /// The motifs the preview shows, in its reading order.
    public var covers: [String]
    /// `pixel-compare` when each tile was matched to its delivery file.
    public var coversEvidence: String
    /// The preview carries its own captions; do not show it as artwork.
    public var embeddedText: Bool
    public var file: IllustrationFile

    public init(
        role: String, selectable: Bool, covers: [String], coversEvidence: String, embeddedText: Bool,
        file: IllustrationFile
    ) {
        self.role = role
        self.selectable = selectable
        self.covers = covers
        self.coversEvidence = coversEvidence
        self.embeddedText = embeddedText
        self.file = file
    }
}

/// One immutable, versioned set of motifs of a series.
public struct Edition: Codable, Hashable, Sendable {
    public static let format = "swift-illustrations.edition/1"

    public var format: String
    public var series: Series
    /// Edition version, for example `1.0.0`. A document stores it as the revision it chose.
    public var edition: String
    public var status: ReleaseStatus
    public var rights: Rights
    public var provenance: Provenance
    /// Browsing images such as a contact sheet or a title specimen. Never selectable.
    public var previews: [EditionPreview]
    public var motifs: [Motif]

    public init(
        series: Series, edition: String, status: ReleaseStatus, rights: Rights, provenance: Provenance,
        previews: [EditionPreview] = [], motifs: [Motif]
    ) {
        format = Self.format
        self.series = series
        self.edition = edition
        self.status = status
        self.rights = rights
        self.provenance = provenance
        self.previews = previews
        self.motifs = motifs
    }

    public var key: EditionKey { EditionKey(series: series.id, edition: edition) }

    public func motif(_ id: String) -> Motif? { motifs.first { $0.id == id } }

    /// Decodes and checks an edition manifest.
    public static func decode(_ data: Data) throws -> Edition {
        let edition: Edition
        do {
            edition = try JSONDecoder().decode(Edition.self, from: data)
        } catch {
            throw CatalogError.unreadable("\(error)")
        }
        try edition.validate()
        return edition
    }

    /// Checks identity, paths, digests and the rights rule for admitted content.
    public func validate() throws {
        guard format == Self.format else { throw CatalogError.invalidFormat(format) }
        guard !series.id.isEmpty, !edition.isEmpty else { throw CatalogError.invalid("empty series ID or edition") }
        guard !motifs.isEmpty else { throw CatalogError.invalid("\(key): no motifs") }
        var ids = Set<String>()
        var ordinals = Set<Int>()
        var paths: [String: IllustrationFile] = [:]
        for motif in motifs {
            guard !motif.id.isEmpty else { throw CatalogError.invalid("\(key): empty motif ID") }
            guard ids.insert(motif.id).inserted else { throw CatalogError.duplicateID(motif.id) }
            guard ordinals.insert(motif.ordinal).inserted else {
                throw CatalogError.invalid("\(motif.id): ordinal \(motif.ordinal) used twice")
            }
            guard !motif.variants.isEmpty else { throw CatalogError.invalid("\(motif.id): no variants") }
            guard Set(motif.variants.map(\.name)).count == motif.variants.count else {
                throw CatalogError.duplicateID("\(motif.id)#variant")
            }
            for variant in motif.variants {
                let deliveries = variant.files.filter { $0.role == .delivery && $0.isDistributed }
                guard deliveries.count == 1 else {
                    throw CatalogError.invalid("\(motif.id)/\(variant.name): needs exactly one delivery file")
                }
                for file in variant.files {
                    try Self.check(file, in: "\(motif.id)/\(variant.name)", status: status, paths: &paths)
                }
                for layer in variant.layers ?? [] {
                    let context = "\(motif.id)/\(variant.name) \(layer.role) \(layer.language)"
                    guard layer.file.role == .layer, layer.file.isDistributed, !layer.text.isEmpty else {
                        throw CatalogError.invalid("\(context): a layer needs a distributed layer file and its text")
                    }
                    try Self.check(layer.file, in: context, status: status, paths: &paths)
                }
                if let placement = variant.placement, let delivery = deliveries.first {
                    try Self.check(placement, of: delivery, in: "\(motif.id)/\(variant.name)")
                }
            }
        }
        for preview in previews {
            guard !preview.selectable, preview.file.role == .preview else {
                throw CatalogError.invalid("\(key): a preview is never selectable")
            }
            try Self.check(preview.file, in: "\(key) preview", status: status, paths: &paths)
            for id in preview.covers where !ids.contains(id) {
                throw CatalogError.invalid("\(key) preview covers unknown motif \(id)")
            }
            guard Set(preview.covers).count == preview.covers.count else {
                throw CatalogError.invalid("\(key) preview covers a motif twice")
            }
        }
        for notice in rights.notices ?? [] where !isSafeRelativePath(notice) {
            throw CatalogError.invalid("\(key): unsafe notice path \(notice)")
        }
        if status == .admitted && !rights.isApproved {
            throw CatalogError.invalid("\(key): admitted without approved rights review")
        }
    }

    private static func check(_ placement: Placement, of file: IllustrationFile, in context: String) throws {
        let ratio = placement.aspectRatio
        guard ratio.count == 2, ratio[0] > 0, ratio[1] > 0, file.widthPx * ratio[1] == file.heightPx * ratio[0] else {
            throw CatalogError.invalid(
                "\(context): aspect ratio \(ratio) does not match \(file.widthPx)×\(file.heightPx)")
        }
        let focus = placement.focalPoint
        guard (0...1).contains(focus.x), (0...1).contains(focus.y) else {
            throw CatalogError.invalid("\(context): focal point outside the image")
        }
        for area in placement.safeAreas where !area.rect.isInsideUnitSquare {
            throw CatalogError.invalid("\(context): \(area.role) area outside the image")
        }
    }

    private static func check(
        _ file: IllustrationFile, in context: String, status: ReleaseStatus, paths: inout [String: IllustrationFile]
    ) throws {
        guard file.sha256.count == 64, file.sha256.allSatisfy({ $0.isHexDigit && !$0.isUppercase }) else {
            throw CatalogError.invalid("\(context): SHA-256 must be 64 lowercase hex digits")
        }
        guard file.widthPx > 0, file.heightPx > 0, file.byteCount > 0 else {
            throw CatalogError.invalid("\(context): size and byte count must be positive")
        }
        if file.status == .admitted && status != .admitted {
            throw CatalogError.invalid("\(context): admitted file in a candidate edition")
        }
        if let box = file.viewBox {
            guard box.count == 4, box[2] > 0, box[3] > 0,
                Int(box[2].rounded()) == file.widthPx, Int(box[3].rounded()) == file.heightPx
            else { throw CatalogError.invalid("\(context): viewBox does not match \(file.widthPx)×\(file.heightPx)") }
        }
        guard file.isDistributed else { return }
        guard let path = file.path, isSafeRelativePath(path) else {
            throw CatalogError.invalid("\(context): unsafe path \(file.path ?? "nil")")
        }
        if let earlier = paths[path] {
            // Two records may share a file only when they describe the same file and it is either a
            // layer or an upstream asset with its own ID, such as one icon drawing under two names.
            guard earlier == file, file.role == .layer || file.sourceID != nil else {
                throw CatalogError.duplicateID(path)
            }
        }
        paths[path] = file
    }
}

/// Series ID plus edition version: what a document pins.
public struct EditionKey: Codable, Hashable, Sendable, CustomStringConvertible {
    public var series: String
    public var edition: String

    public init(series: String, edition: String) {
        self.series = series
        self.edition = edition
    }

    public var description: String { "\(series)@\(edition)" }
}

public enum CatalogError: Error, Equatable, Sendable {
    case unreadable(String)
    case invalidFormat(String)
    case invalid(String)
    /// An ID used twice: a motif inside an edition, an edition inside a library, a motif
    /// claimed by two series, or a file path.
    case duplicateID(String)
}

func isSafeRelativePath(_ path: String) -> Bool {
    guard !path.isEmpty, !path.hasPrefix("/"), !path.contains("\\") else { return false }
    return !path.split(separator: "/", omittingEmptySubsequences: false).contains {
        $0.isEmpty || $0 == "." || $0 == ".."
    }
}
