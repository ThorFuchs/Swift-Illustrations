// SPDX-License-Identifier: Apache-2.0
// Runnable example: choose a motif, save the choice, reopen it offline.
//
//     swift run botanical-example [--review] [motif-number] [document.json]
//
// Without --review the edition offers nothing while its rights review is pending. That is a
// valid state: the host goes on without artwork.
import BotanicalClient
import Foundation

let review = CommandLine.arguments.contains("--review")
let arguments = CommandLine.arguments.dropFirst().filter { $0 != "--review" }
let number = Int(arguments.first ?? "1") ?? 1
let document = URL(fileURLWithPath: arguments.dropFirst().first ?? "botanical-choice.json")

let host = try BotanicalHost(policy: review ? .includingCandidates : .admittedOnly)
guard !host.library.motifs(in: BotanicalWatercolor.key, policy: host.policy).isEmpty else {
    print("No admitted artwork in \(BotanicalWatercolor.key). Continuing without a picture.")
    exit(0)
}
if review { print("Review mode, candidates included (rights review pending):") }
for motif in host.library.motifs(in: BotanicalWatercolor.key, policy: host.policy) {
    print(String(format: "  %2d  ", motif.ordinal) + motif.id + "  " + motif.description)
}

let motif = String(format: "art.seasonal-header.botanical-watercolor.%02d", number)
let chosen = try host.choose(motif)
let encoder = JSONEncoder()
encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
try encoder.encode(chosen).write(to: document)
print("\nSaved \(document.path):\n" + String(decoding: try encoder.encode(chosen), as: UTF8.self))

let reopened = try JSONDecoder().decode(IllustrationReference.self, from: Data(contentsOf: document))
let resolved = host.open(reopened)
print("\nReopened: \(resolved.availability)")
if let file = resolved.file, let data = resolved.data {
    print(
        "  \(file.path ?? "") · \(file.widthPx)×\(file.heightPx) · \(data.count) bytes · SHA-256 \(illustrationSHA256(data))"
    )
}
if let title = resolved.variant?.placement?.safeArea("title") {
    let r = title.rect
    print(
        "  measured title area (opt-in only): x \(r.x) y \(r.y) w \(r.width) h \(r.height), \(title.tone ?? "?") artwork"
    )
}
