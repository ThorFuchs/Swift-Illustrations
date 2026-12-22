// SPDX-License-Identifier: Apache-2.0
// The host-side adapter between Swift-Styles DocumentMedia (contract version 1) and
// Swift-Illustrations.
//
// | DocumentMedia `MediaReference`     | Swift-Illustrations                     |
// | ---------------------------------- | --------------------------------------- |
// | `provider`                         | series ID                               |
// | `id`                               | motif ID                                |
// | `revision`, `resourceRevision`     | edition version                         |
// | `variant` (`nil` = default)        | variant name                            |
// | `sha256`                           | SHA-256 of the chosen delivery file     |
// | `catalogRevision`                  | edition version + source commit         |
//
// Neither side rewrites a stored reference on open or save.
import DocumentMedia
import Foundation
import IllustrationCatalog

extension IllustrationReference {
    /// The same choice as DocumentMedia stores it.
    public init(_ media: MediaReference) {
        self.init(
            series: media.provider, edition: media.resourceRevision ?? media.revision, motif: media.id,
            variant: media.variant, sha256: media.sha256)
    }
}

extension MediaReference {
    /// A DocumentMedia selection for an illustration chosen through the catalog.
    public init(_ reference: IllustrationReference) {
        self.init(
            provider: reference.series, id: reference.motif, revision: reference.edition, variant: reference.variant,
            resourceRevision: reference.edition, sha256: reference.sha256)
    }
}

extension MediaRegistry {
    /// A registry whose content check reads the image header: media type and pixel size must
    /// match the manifest.
    public static func illustrations(admitting: Set<MediaStatus> = [.admitted]) -> MediaRegistry {
        MediaRegistry(admitting: admitting) { variant, data in
            guard let header = ImageHeader.read(data) else { return "unreadable image header" }
            if header.mediaType != variant.mediaType { return "media type \(header.mediaType)" }
            if let width = variant.width, let height = variant.height,
                header.widthPx != width || header.heightPx != height
            {
                return "size \(header.widthPx)×\(header.heightPx)"
            }
            return nil
        }
    }

    /// Registers one installed edition as an offline provider.
    ///
    /// Writes `media-provider.json` into the edition's media folder, which therefore has to be
    /// writable (a copy, for bundled media). By default only admitted motifs are listed, so a
    /// production provider may be empty. A review host passes `.includingCandidates`; candidates
    /// then carry their status and the registry's `admitting` still decides whether they are shown.
    public mutating func register(
        _ edition: Edition, media directory: URL, policy: SelectionPolicy = .admittedOnly
    ) throws {
        let manifest = try DocumentMediaManifest.data(for: edition, policy: policy)
        try manifest.write(to: directory.appendingPathComponent(OfflineMediaProvider.manifestName))
        register(try OfflineMediaProvider(directory: directory))
    }
}
