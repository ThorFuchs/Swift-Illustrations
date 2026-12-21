// SPDX-License-Identifier: Apache-2.0
// Choosing a variant for a frame by cover crop. Pure geometry; the frame, the crop limit and
// whether to crop at all stay with the host.
import Foundation

/// How a variant covers a frame of another aspect ratio when cropped around its focal point.
public struct VariantFit: Hashable, Sendable {
    public var variant: Variant
    /// Share of the picture's area the cover crop discards, 0 for an exact ratio.
    public var discarded: Double
    /// Pixel size of the delivery file after the crop, for a resolution check by the host.
    public var croppedWidthPx: Int
    public var croppedHeightPx: Int
}

extension Variant {
    /// Width divided by height of the picture: the placement ratio, else the delivery size.
    public var aspect: Double? {
        if let ratio = placement?.aspectRatio, ratio.count == 2, ratio[0] > 0, ratio[1] > 0 {
            return Double(ratio[0]) / Double(ratio[1])
        }
        guard let file = delivery, file.widthPx > 0, file.heightPx > 0 else { return nil }
        return Double(file.widthPx) / Double(file.heightPx)
    }

    /// How this variant covers a frame of `aspect` (width / height); `nil` without a delivery file.
    public func fit(aspect frame: Double) -> VariantFit? {
        guard frame > 0, let own = aspect, let file = delivery else { return nil }
        let discarded = 1 - min(own, frame) / max(own, frame)
        // A picture wider than the frame keeps its full height; a taller one its full width.
        let width = own > frame ? Int((Double(file.heightPx) * frame).rounded()) : file.widthPx
        let height = own > frame ? file.heightPx : Int((Double(file.widthPx) / frame).rounded())
        return VariantFit(variant: self, discarded: discarded, croppedWidthPx: width, croppedHeightPx: height)
    }
}

extension Motif {
    /// The variant that covers a frame of `aspect` (width / height) with the smallest crop, or
    /// `nil` when every variant would discard more than `maxDiscarded`. Ties keep the variant
    /// order of the motif. Nothing is substituted: a host that gets `nil` shows no artwork.
    public func bestVariant(forAspect aspect: Double, maxDiscarded: Double = 0.45) -> VariantFit? {
        variants.compactMap { $0.fit(aspect: aspect) }
            .filter { $0.discarded <= maxDiscarded + 1e-9 }
            .min { $0.discarded < $1.discarded }
    }
}
