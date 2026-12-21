// SPDX-License-Identifier: Apache-2.0
// A host that ships one series. It opts in to candidates because this edition's rights
// review is still pending.
@_exported import BotanicalWatercolor
@_exported import IllustrationCatalog

public struct BotanicalHost: Sendable {
    public let library: IllustrationLibrary
    public var media: IllustrationMediaSet
    public let policy = SelectionPolicy.includingCandidates

    public init(media: (any IllustrationMedia)? = nil) throws {
        library = try IllustrationLibrary.bundled()
        self.media = IllustrationMediaSet([media ?? BotanicalWatercolor.media])
    }

    public func choose(_ motif: String, variant: String? = nil) throws -> IllustrationReference {
        try library.reference(BotanicalWatercolor.key, motif: motif, variant: variant, policy: policy)
    }

    public func open(_ reference: IllustrationReference) -> IllustrationResolution {
        library.resolve(reference, media: media, policy: policy)
    }
}
