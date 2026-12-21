// SPDX-License-Identifier: Apache-2.0
// The catalog library: every installed edition manifest, without image data.
import Foundation

/// Which content a picker may offer and a resolver may show.
public enum SelectionPolicy: Sendable {
    /// Only admitted editions and files.
    case admittedOnly
    /// Candidates too, for review builds and tests. The host opts in explicitly.
    case includingCandidates
}

/// What a document stores for one illustration.
public struct IllustrationReference: Codable, Hashable, Sendable {
    public var series: String
    /// The edition version the motif was chosen at.
    public var edition: String
    public var motif: String
    /// The variant name; `nil` is the edition's default.
    public var variant: String?
    /// SHA-256 of the delivery file at selection.
    public var sha256: String?

    public init(series: String, edition: String, motif: String, variant: String? = nil, sha256: String? = nil) {
        self.series = series
        self.edition = edition
        self.motif = motif
        self.variant = variant
        self.sha256 = sha256
    }

    public var key: EditionKey { EditionKey(series: series, edition: edition) }
}

/// Whether a stored reference can be shown, and if not, why. The reference itself is never
/// changed, so a document keeps it through open and save.
public enum IllustrationAvailability: Equatable, Hashable, Sendable {
    case available
    /// No installed edition of the series.
    case seriesMissing
    /// The series is installed, but not the stored edition.
    case editionMissing
    case motifMissing
    case variantMissing(String)
    /// The catalog lists other bytes for the same edition than the document pinned.
    case digestMismatch(catalog: String)
    /// The policy excludes candidates and this file is one.
    case candidate
    /// The catalog knows the motif, but the edition's media are not installed.
    case mediaNotInstalled
    case fileMissing(String)
    case fileChanged(String)
    case fileInvalid(String, String)
}

public struct IllustrationResolution: Equatable, Sendable {
    /// Exactly as stored, whatever the availability.
    public var reference: IllustrationReference
    public var availability: IllustrationAvailability
    public var motif: Motif?
    public var variant: Variant?
    public var file: IllustrationFile?
    /// Other installed editions of the same series. The reference keeps its own until the
    /// person chooses again.
    public var otherEditions: [String] = []
    /// Verified bytes, never altered.
    public var data: Data?
}

public enum SelectionError: Error, Equatable, Sendable {
    case notFound(String)
    case candidate(String)
}

/// Installed edition manifests. Holds no image data.
public struct IllustrationLibrary: Sendable {
    public let editions: [Edition]

    /// Checks every edition and rejects duplicate IDs across them.
    public init(_ editions: [Edition]) throws {
        var keys = Set<EditionKey>()
        var owner: [String: String] = [:]
        for edition in editions {
            try edition.validate()
            guard keys.insert(edition.key).inserted else { throw CatalogError.duplicateID(edition.key.description) }
            for motif in edition.motifs {
                if let series = owner[motif.id], series != edition.series.id {
                    throw CatalogError.duplicateID(motif.id)
                }
                owner[motif.id] = edition.series.id
            }
        }
        // A composite must name motifs this library knows, with the bytes it was built from.
        let deliveries = Set(
            editions.flatMap {
                $0.motifs.flatMap { m in m.variants.compactMap { $0.delivery.map { "\(m.id) \($0.sha256)" } } }
            })
        for edition in editions {
            for motif in edition.motifs {
                for part in motif.composedOf ?? [] where !deliveries.contains("\(part.motif) \(part.sha256)") {
                    throw CatalogError.invalid(
                        "\(motif.id): composed of \(part.motif) \(part.sha256.prefix(12)), not in the library")
                }
            }
        }
        self.editions = editions.sorted { a, b in
            if a.series.id != b.series.id { return a.series.id < b.series.id }
            return a.edition.compare(b.edition, options: .numeric) == .orderedAscending
        }
    }

    /// The manifests shipped in this package. Loading them reads no image data.
    public static func bundled() throws -> IllustrationLibrary {
        guard let folder = Bundle.module.url(forResource: "Catalog", withExtension: nil) else {
            throw CatalogError.unreadable("Catalog resources")
        }
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        return try IllustrationLibrary(files.map { try Edition.decode(Data(contentsOf: $0)) })
    }

    public var series: [Series] {
        var seen = Set<String>()
        return editions.compactMap { seen.insert($0.series.id).inserted ? $0.series : nil }
    }

    public func edition(_ key: EditionKey) -> Edition? { editions.first { $0.key == key } }

    public func editions(of series: String) -> [Edition] { editions.filter { $0.series.id == series } }

    /// Motifs a picker may offer, in edition order.
    public func motifs(in key: EditionKey, policy: SelectionPolicy = .admittedOnly) -> [Motif] {
        guard let edition = edition(key) else { return [] }
        return edition.motifs.sorted { $0.ordinal < $1.ordinal }.filter { motif in
            motif.variant(nil)?.delivery.map { Self.allows($0, in: edition, policy) } ?? false
        }
    }

    /// The reference a picker stores: exact edition, explicit variant and the file digest.
    public func reference(
        _ key: EditionKey, motif id: String, variant name: String? = nil, policy: SelectionPolicy = .admittedOnly
    ) throws(SelectionError) -> IllustrationReference {
        guard let edition = edition(key), let motif = edition.motif(id), let variant = motif.variant(name),
            let file = variant.delivery
        else { throw .notFound("\(key)/\(id)/\(name ?? "default")") }
        guard Self.allows(file, in: edition, policy) else { throw .candidate("\(key)/\(id)") }
        return IllustrationReference(
            series: key.series, edition: key.edition, motif: id, variant: variant.name, sha256: file.sha256)
    }

    /// Resolves a stored reference offline. Missing parts are reported, never substituted.
    public func resolve(
        _ reference: IllustrationReference, media: IllustrationMediaSet = IllustrationMediaSet(),
        policy: SelectionPolicy = .admittedOnly
    ) -> IllustrationResolution {
        var result = IllustrationResolution(reference: reference, availability: .seriesMissing)
        let installed = editions(of: reference.series)
        guard !installed.isEmpty else { return result }
        result.otherEditions = installed.map(\.edition).filter { $0 != reference.edition }
        guard let edition = edition(reference.key) else {
            result.availability = .editionMissing
            return result
        }
        guard let motif = edition.motif(reference.motif) else {
            result.availability = .motifMissing
            return result
        }
        result.motif = motif
        guard let variant = motif.variant(reference.variant), let file = variant.delivery else {
            result.availability = .variantMissing(reference.variant ?? "default")
            return result
        }
        result.variant = variant
        result.file = file
        if let pinned = reference.sha256, pinned != file.sha256 {
            result.availability = .digestMismatch(catalog: file.sha256)
            return result
        }
        guard Self.allows(file, in: edition, policy) else {
            result.availability = .candidate
            return result
        }
        guard let installedMedia = media[edition.key] else {
            result.availability = .mediaNotInstalled
            return result
        }
        let path = file.path ?? ""
        switch FileCheck.check(installedMedia.bytes(at: path), against: file) {
        case .verified(let data):
            result.data = data
            result.availability = .available
        case .missing:
            result.availability = .fileMissing(path)
        case .changed:
            result.availability = .fileChanged(path)
        case .invalid(let reason):
            result.availability = .fileInvalid(path, reason)
        }
        return result
    }

    static func allows(_ file: IllustrationFile, in edition: Edition, _ policy: SelectionPolicy) -> Bool {
        switch policy {
        case .includingCandidates: return true
        case .admittedOnly: return edition.status == .admitted && file.status == .admitted
        }
    }
}
