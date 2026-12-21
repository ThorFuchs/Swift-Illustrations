// SPDX-License-Identifier: Apache-2.0
// The host-side adapter between Swift-Styles DocumentMedia and Swift-Illustrations.
//
// | DocumentMedia `MediaReference` | Swift-Illustrations                     |
// | ------------------------------ | --------------------------------------- |
// | `provider`                     | series ID                               |
// | `id`                           | motif ID                                |
// | `revision`                     | edition version                         |
// | `variant` (`nil` = default)    | variant name                            |
// | —                              | SHA-256 of the delivery file at choice  |
//
// MediaReference has no digest, so the host stores `StoredIllustration`: the reference and
// the digest of the file that was chosen. Neither is ever rewritten on open or save.
import DocumentMedia
import Foundation
import IllustrationCatalog

public struct StoredIllustration: Codable, Hashable, Sendable {
    public var media: MediaReference
    /// SHA-256 of the delivery file the person chose.
    public var sha256: String?

    public init(media: MediaReference, sha256: String?) {
        self.media = media
        self.sha256 = sha256
    }

    /// The same choice as an `IllustrationReference`.
    public var illustration: IllustrationReference {
        IllustrationReference(
            series: media.provider, edition: media.revision, motif: media.id, variant: media.variant, sha256: sha256)
    }

    public init(_ reference: IllustrationReference) {
        media = MediaReference(
            provider: reference.series, id: reference.motif, revision: reference.edition, variant: reference.variant)
        sha256 = reference.sha256
    }
}

extension MediaRegistry {
    /// Registers one installed edition as an offline DocumentMedia provider.
    ///
    /// Writes `media-provider.json` into the edition's media folder, which therefore has to be
    /// writable (a copy, for bundled media). Candidates appear only with `.includingCandidates`.
    public mutating func register(
        _ edition: Edition, media directory: URL, policy: SelectionPolicy = .admittedOnly
    ) throws {
        let manifest = try DocumentMediaManifest.data(for: edition, policy: policy)
        try manifest.write(to: directory.appendingPathComponent(OfflineMediaProvider.manifestName))
        register(try OfflineMediaProvider(directory: directory))
    }

    /// Resolves a stored choice and checks that the shown bytes are the ones chosen.
    public func resolve(_ stored: StoredIllustration) -> (resolution: MediaResolution, sameFile: Bool) {
        let resolution = resolve(stored.media)
        let digest = resolution.data.map(illustrationSHA256)
        return (resolution, stored.sha256 == nil || digest == nil || digest == stored.sha256)
    }
}
