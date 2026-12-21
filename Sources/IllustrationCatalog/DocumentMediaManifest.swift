// SPDX-License-Identifier: Apache-2.0
// Projection to the offline provider format of Swift-Styles DocumentMedia
// (`swift-styles.media-provider/1`), without depending on Swift-Styles.
//
// Provider ID is the series ID, revision and each item's `version` the edition version, so a
// DocumentMedia selection (provider, id, revision, variant, resourceRevision, sha256) maps one to
// one onto an `IllustrationReference`. Each item carries its `status`, so DocumentMedia contract
// v1 hides candidates unless the host admits them. Write the result as `media-provider.json`
// into the edition's media folder and register `OfflineMediaProvider(directory:)` there.
import Foundation

public enum DocumentMediaManifest {
    public static let fileName = "media-provider.json"
    public static let format = "swift-styles.media-provider/1"

    struct Manifest: Codable {
        var format: String
        var provider: String
        var revision: String
        var catalogRevision: String?
        var items: [Item]
    }

    struct Item: Codable {
        var id: String
        var title: String
        var license: String
        var provenance: String
        var version: String
        var status: String
        var keywords: [String]?
        var accessibilityLabel: String
        var variants: [Variant]
    }

    struct Variant: Codable {
        var name: String
        var file: String
        var sha256: String
        var mediaType: String
        var role: String
        var width: Int
        var height: Int
        var bytes: Int
    }

    /// The manifest for one edition. Candidates appear only with `.includingCandidates`, marked
    /// `"status": "candidate"`; readers of the first DocumentMedia version ignore the status, so
    /// leave candidates out for them.
    public static func data(for edition: Edition, policy: SelectionPolicy = .admittedOnly) throws -> Data {
        let items = edition.motifs.sorted { $0.ordinal < $1.ordinal }.compactMap { motif -> Item? in
            let variants = motif.variants.compactMap { variant -> Variant? in
                guard let file = variant.delivery, let path = file.path,
                    IllustrationLibrary.allows(file, in: edition, policy)
                else { return nil }
                return Variant(
                    name: variant.name, file: path, sha256: file.sha256, mediaType: file.mediaType, role: "original",
                    width: file.widthPx, height: file.heightPx, bytes: file.byteCount)
            }
            guard !variants.isEmpty else { return nil }
            var provenance = edition.provenance.method
            if let source = edition.provenance.source {
                provenance += "; \(source.repository) \(source.path) at \(source.commit.prefix(7))"
            }
            if edition.status == .candidate { provenance += "; candidate, rights review \(edition.rights.review)" }
            let admitted = edition.status == .admitted && motif.variants.allSatisfy { $0.delivery?.status == .admitted }
            return Item(
                id: motif.id, title: motif.titles?["en"] ?? motif.description, license: edition.rights.license,
                provenance: provenance, version: edition.edition, status: admitted ? "admitted" : "candidate",
                keywords: motif.keywords, accessibilityLabel: motif.description, variants: variants)
        }
        let catalogRevision = edition.provenance.source.map { "\(edition.edition)+\($0.commit.prefix(7))" }
        let manifest = Manifest(
            format: format, provider: edition.series.id, revision: edition.edition, catalogRevision: catalogRevision,
            items: items)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(manifest)
    }
}
