// SPDX-License-Identifier: Apache-2.0
import Foundation
import IllustrationCatalog
import Testing

@Test func deliveryIndexListsExactlyTheAdmittedEditions() throws {
    struct Index: Decodable {
        struct Pack: Decodable { var id: String }
        var format, provider: String
        var packs: [Pack]
    }
    let index = try JSONDecoder().decode(Index.self, from: Data(contentsOf: IllustrationDelivery.index))
    #expect(index.format == "resource-index/1")
    #expect(index.provider == "swift-illustrations")
    let library = try IllustrationLibrary.bundled()
    let vector: Set = ["icon.tabler", "ornament.vector"]
    let admitted = library.editions.filter { $0.status == .admitted && !vector.contains($0.series.id) }
    #expect(index.packs.map(\.id).sorted() == admitted.map(\.key.deliveryPackID).sorted())
}
