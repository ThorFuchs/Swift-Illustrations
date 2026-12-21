// SPDX-License-Identifier: Apache-2.0
// Projection to the offline provider format of Swift-Styles DocumentMedia
// (`swift-styles.media-provider/1`), without depending on Swift-Styles.
//
// Provider ID is the series ID and revision the edition version, so a DocumentMedia
// `MediaReference(provider:id:revision:variant:)` maps one to one onto an
// `IllustrationReference`. Write the result as `media-provider.json` into the edition's
// media folder and register `OfflineMediaProvider(directory:)` there.
import Foundation

public enum DocumentMediaManifest {
    public static let fileName = "media-provider.json"
    public static let format = "swift-styles.media-provider/1"

    struct Manifest: Codable {
        var format: String
        var provider: String
        var revision: String
        var items: [Item]
    }

    struct Item: Codable {
        var id: String
        var title: String
        var license: String
        var provenance: String
        var variants: [Variant]
    }

    struct Variant: Codable {
        var name: String
        var file: String
        var sha256: String
        var mediaType: String
    }

    /// The manifest for one edition. Candidates appear only with `.includingCandidates`,
    /// and then say so in their provenance.
    public static func data(for edition: Edition, policy: SelectionPolicy = .admittedOnly) throws -> Data {
        let items = edition.motifs.sorted { $0.ordinal < $1.ordinal }.compactMap { motif -> Item? in
            let variants = motif.variants.compactMap { variant -> Variant? in
                guard let file = variant.delivery, let path = file.path,
                    IllustrationLibrary.allows(file, in: edition, policy)
                else { return nil }
                return Variant(name: variant.name, file: path, sha256: file.sha256, mediaType: file.mediaType)
            }
            guard !variants.isEmpty else { return nil }
            var provenance = edition.provenance.method
            if let source = edition.provenance.source {
                provenance += "; \(source.repository) \(source.path) at \(source.commit.prefix(7))"
            }
            if edition.status == .candidate { provenance += "; candidate, rights review \(edition.rights.review)" }
            return Item(
                id: motif.id, title: motif.description, license: edition.rights.license, provenance: provenance,
                variants: variants)
        }
        let manifest = Manifest(format: format, provider: edition.series.id, revision: edition.edition, items: items)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(manifest)
    }
}
