// SPDX-License-Identifier: Apache-2.0
// A host that ships one series. By default it offers admitted artwork only, which today is
// nothing: this edition's rights review is pending. A review build opts in to candidates by name.
@_exported import BotanicalWatercolor
@_exported import IllustrationCatalog

public struct BotanicalHost: Sendable {
    public let library: IllustrationLibrary
    public var media: IllustrationMediaSet
    public let policy: SelectionPolicy

    public init(media: (any IllustrationMedia)? = nil, policy: SelectionPolicy = .admittedOnly) throws {
        self.policy = policy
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
