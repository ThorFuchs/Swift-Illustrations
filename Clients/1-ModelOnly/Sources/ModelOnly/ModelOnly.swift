// SPDX-License-Identifier: Apache-2.0
// What a host without media does: list, choose and reopen references.
@_exported import IllustrationCatalog

public enum ModelOnly {
    /// A picker's rows for one edition: motif ID and editorial description.
    public static func rows(_ library: IllustrationLibrary, _ key: EditionKey, policy: SelectionPolicy) -> [String] {
        library.motifs(in: key, policy: policy).map { "\($0.id) — \($0.description)" }
    }
}
