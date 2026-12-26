// SPDX-License-Identifier: Apache-2.0
// Usage: illustration-delivery <review folder> <store folder>
// Installs the editions that `Tools/build_delivery_index.py review` laid out, from a folder instead
// of a server, and shows them through the catalog. Run through Scripts/check-delivery.sh.
import Foundation
import IllustrationCatalog
import ResourceDelivery

/// Reads the same addresses a server would answer.
struct FolderSource: ResourceSource {
    let root: URL
    func data(for file: ResourceFile) async throws -> Data {
        let name = file.path.split(separator: "/").last.map(String.init) ?? file.path
        return try Data(contentsOf: root.appendingPathComponent("files/\(file.sha256)/\(name)"))
    }
}

var failures = 0
@MainActor func check(_ ok: Bool, _ name: String) {
    print(ok ? "PASS \(name)" : "FAIL \(name)")
    if !ok { failures += 1 }
}

guard CommandLine.arguments.count == 3 else {
    fatalError("usage: illustration-delivery <review folder> <store folder>")
}
let review = URL(fileURLWithPath: CommandLine.arguments[1])
let store = ResourceStore(root: URL(fileURLWithPath: CommandLine.arguments[2]))
let library = try IllustrationLibrary.bundled()

let shipped = try ResourceIndex(data: Data(contentsOf: IllustrationDelivery.index))
let admitted = Set(library.editions.filter { $0.status == .admitted }.map(\.key.deliveryPackID))
check(
    shipped.packs.allSatisfy { admitted.contains($0.id) },
    "the shipped index lists no candidate (\(shipped.packs.count) editions)")

let index = try ResourceIndex(data: Data(contentsOf: review.appendingPathComponent("review-index.json")))
check(!index.packs.isEmpty, "the review index lists \(index.packs.count) editions")
for pack in index.packs {
    guard let edition = library.editions.first(where: { $0.key.deliveryPackID == pack.id }) else {
        check(false, "\(pack.id) belongs to an edition")
        continue
    }
    let reference = try library.reference(edition.key, motif: edition.motifs[0].id, policy: .includingCandidates)
    let before = library.resolve(reference, media: IllustrationMediaSet(), policy: .includingCandidates)
    check(before.data == nil, "\(pack.id): before loading, the choice is kept and has no picture")

    let installed = try await store.install(pack, provider: index.provider, from: FolderSource(root: review))
    let media = DirectoryMedia(edition.key, directory: installed.directory)
    let result = edition.check(media)
    check(result.isComplete, "\(pack.id): all \(result.verified.count) files and notices match the manifest")

    let shown = library.resolve(reference, media: IllustrationMediaSet([media]), policy: .includingCandidates)
    check(shown.availability == .available, "\(pack.id): the stored choice resolves after loading")
    if edition.status != .admitted {
        let refused = library.resolve(reference, media: IllustrationMediaSet([media]))
        check(refused.data == nil, "\(pack.id): a loaded candidate stays hidden without the review policy")
    }
}
if failures > 0 { fatalError("\(failures) checks failed") }
