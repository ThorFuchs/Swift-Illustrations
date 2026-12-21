// SPDX-License-Identifier: Apache-2.0
// Cover-crop selection with the ratios of issue #6: three masters (3:1, 2:3, 5:1) cover every
// calendar zone with at most 40 % crop; nothing beyond the 45 % limit is offered.
import Foundation
import IllustrationCatalog
import Testing

private func variant(_ name: String, _ ratio: [Int], width: Int, height: Int) -> Variant {
    let file = IllustrationFile(
        role: .delivery, path: "images/\(name).jpg", mediaType: "image/jpeg", widthPx: width, heightPx: height,
        byteCount: 1, sha256: String(repeating: "0", count: 64), evidence: .bytes, status: .candidate)
    return Variant(
        name: name, placement: Placement(aspectRatio: ratio, focalPoint: NormalizedPoint(x: 0.5, y: 0.5)),
        files: [file])
}

private let bannerOnly = Motif(
    id: "test.a", ordinal: 1, description: "Banner only",
    variants: [variant("banner-3x1", [3, 1], width: 3600, height: 1200)])

private let threeMasters = Motif(
    id: "test.b", ordinal: 2, description: "Three masters",
    variants: [
        variant("banner-3x1", [3, 1], width: 3600, height: 1200),
        variant("portrait-2x3", [2, 3], width: 1600, height: 2400),
        variant("banner-5x1", [5, 1], width: 3600, height: 720),
    ])

@Test func aCoverCropDiscardsTheShareTheRatiosDiffer() throws {
    let banner = try #require(bannerOnly.variants.first)
    #expect(abs(try #require(banner.fit(aspect: 4)).discarded - 0.25) < 1e-9)
    #expect(abs(try #require(banner.fit(aspect: 2)).discarded - 1.0 / 3) < 1e-9)
    #expect(abs(try #require(banner.fit(aspect: 5)).discarded - 0.4) < 1e-9)
    let wide = try #require(banner.fit(aspect: 4))
    #expect(wide.croppedWidthPx == 3600 && wide.croppedHeightPx == 900)
    let narrow = try #require(banner.fit(aspect: 2))
    #expect(narrow.croppedWidthPx == 2400 && narrow.croppedHeightPx == 1200)
}

@Test func aBannerAloneIsNoSidePicture() {
    #expect(bannerOnly.bestVariant(forAspect: 2.0 / 3) == nil)
    #expect(bannerOnly.bestVariant(forAspect: 1) == nil)
    #expect(bannerOnly.bestVariant(forAspect: 7) == nil)
    #expect(bannerOnly.bestVariant(forAspect: 5)?.variant.name == "banner-3x1")
}

@Test func threeMastersCoverEveryCalendarZoneWithAtMostFortyPercent() throws {
    // 4:1 comes from 5:1 (20 %) rather than from 3:1 (25 %), as in the table of issue #6.
    let zones: [(Double, String)] = [
        (3, "banner-3x1"), (2, "banner-3x1"), (4, "banner-5x1"), (5, "banner-5x1"), (7, "banner-5x1"),
        (1, "portrait-2x3"), (3.0 / 4, "portrait-2x3"), (2.0 / 3, "portrait-2x3"),
    ]
    for (aspect, expected) in zones {
        let fit = try #require(threeMasters.bestVariant(forAspect: aspect))
        #expect(fit.variant.name == expected, "aspect \(aspect)")
        #expect(fit.discarded <= 0.4 + 1e-9, "aspect \(aspect)")
    }
    // A host may tighten the limit; then 1:1 from 2:3 (33 %) is refused.
    #expect(threeMasters.bestVariant(forAspect: 1, maxDiscarded: 0.3) == nil)
}

@Test func theRatioFallsBackToTheDeliverySizeWithoutPlacement() throws {
    let file = try #require(bannerOnly.variants.first?.delivery)
    let plain = Variant(name: "plain", files: [file])
    #expect(plain.aspect == 3)
    #expect(Variant(name: "empty", files: []).fit(aspect: 3) == nil)
}
