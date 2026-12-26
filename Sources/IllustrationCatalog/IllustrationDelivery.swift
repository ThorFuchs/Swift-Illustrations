// SPDX-License-Identifier: Apache-2.0
// Editions that a host fetches instead of linking them. This package downloads nothing.
import Foundation

public enum IllustrationDelivery {
    /// The delivery index (`resource-index/1`): every admitted edition with its files, sizes,
    /// license and digests. It is empty while no edition is admitted. Swift-Styles'
    /// `ResourceDelivery` reads it; the host sets the server's address.
    public static var index: URL {
        Bundle.module.url(forResource: "delivery-index", withExtension: "json")
            ?? Bundle.module.bundleURL.appendingPathComponent("delivery-index.json")
    }
}

extension EditionKey {
    /// The edition's pack in ``IllustrationDelivery/index``. The folder of the installed pack is
    /// laid out like the manifest paths, so ``DirectoryMedia`` reads it as it is.
    public var deliveryPackID: String { "\(series)-\(edition)" }
}
