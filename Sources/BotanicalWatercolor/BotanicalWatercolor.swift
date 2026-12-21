// SPDX-License-Identifier: Apache-2.0
// The media of Botanical Watercolor 1.0.0: twelve delivery JPEGs and the contact sheet.
//
// Link this product only where the images are wanted. The manifest itself ships with
// IllustrationCatalog, so a client without this product still lists and resolves every
// motif and reports the media as not installed.
import Foundation
import IllustrationCatalog

public enum BotanicalWatercolor {
    public static let key = EditionKey(series: "art.seasonal-header.botanical-watercolor", edition: "1.0.0")

    /// The folder holding `images/` and `preview.jpg`, laid out like the manifest paths.
    public static var directory: URL {
        Bundle.module.url(forResource: "Media", withExtension: nil) ?? Bundle.module.bundleURL
    }

    /// The installed files of this edition.
    public static var media: DirectoryMedia { DirectoryMedia(key, directory: directory) }
}
