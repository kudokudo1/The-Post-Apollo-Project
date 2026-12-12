# Local knowledge // pinned snapshot and integration

**Planning and recovery:** [Architecture and findings](PLAN.md) · [Milestone tracker](TRACKER.md).

The canonical owners remain Syntagma, How I Think, and Meta Apollo Logos. This is a pinned, read-only local projection, not a second rules authority. No source documents are rewritten or imported into Notes. Classification labels identify source families, not permission grants or executable instructions.

## Explicit offline preparation (Linux)

Prerequisite: local Git repositories under a common, operator-selected source directory, named exactly as the three repository names in manifest.json, containing the listed revisions and blobs. No clone, fetch, checkout, network request, or live-shell activation is performed by this tool. Missing objects are errors. Do not run against an untrusted Git repository.

Run from the Post-Apollo checkout, only after approving a new snapshot destination under an existing trusted parent directory:

```sh
python3 services/knowledge/snapshot.py list
python3 services/knowledge/snapshot.py build --source-root /path/to/checkouts --destination /path/to/new-snapshot
python3 services/knowledge/snapshot.py read --snapshot /path/to/new-snapshot Meta-Apollo-Logos-Syntagma/AGENTS.md
```

For the desktop reader, use the shared destination `${XDG_DATA_HOME:-$HOME/.local/share}/quickshell/knowledge-snapshot` under an existing trusted parent. The reader uses an absolute XDG_DATA_HOME, or HOME/.local/share when XDG_DATA_HOME is unset or not absolute. It does not use the per-configuration Quickshell.dataDir. An already prepared snapshot at the shared destination needs no migration.

The build verifies each Git blob ID and preserves exact bytes and relative paths, stages all files, and publishes a new directory without replacing an existing one. Read checks the selected document's integrity. A different revision requires a reviewed manifest and a new destination. A pinned snapshot may be stale; it is not proof of current remote state. All operations assume a trusted local user and directories; this is not a hostile same-UID security boundary or a durable crash-recovery protocol. SVGs are stored as bytes only; no rendering or remote loading is enabled.

## Scope and remaining work

19 Markdown documents and 18 SVG paths; public source selection only. No complete repository archive, no automatic synchronization, no private evidence, no unreviewed AI instruction promotion, no GUI or Forest/Hospital grant. Links outside the selected set remain unresolved locally. Source root and destination are intentionally not guessed. K3 reader and diagnostics are native-accepted. K4b formatting policy is merged; see the tracker for current gates and remaining work. Keep Notes and Forest owners involved in later integration.

Fixture: `python3 tests/components/test_local_knowledge.py -v`.

## Portable source references (K4d.4)

A locator is plain text: `knowledge:v1:<document-id>@<40-hex-revision>:<40-hex-blob>[#L<one-based-line>]`. Optional line is the last explicit outline/search/reference navigation target, not an assertion about current scroll position. A document-only locator omits the line. In the selected library, INDEX then REFERENCE exposes the current verified locator and a field to paste another. SELECT TO COPY selects the locator for Ctrl+C. OPEN REFERENCE checks the current library catalog for exact document/revision/blob identity and reuses the existing verified read before jumping. Invalid, stale, wrong-library and out-of-range locators are refused (an out-of-range line may still display the verified document, but is not accepted as a location). No automatic retrieval, remote URL, permission, storage mutation or consumer enrollment is implied. Future Notes/Favorites/Forest consumers must use the same contract and independently enforce owner permissions. K4d.4 CI/native acceptance pending; tracker checkpoint #3616 is separate.

## Verified visual assets (K4e)

VISUAL ASSETS explicitly lists the pinned SVG catalog: eight Syntagma assets and ten Soul assets. Select one to verify exact manifest identity, revision, Git blob, UTF-8 and a narrow static SVG profile before delivering the original bytes in a bounded base64 receipt. The viewer uses only the receipt as a data URI, never a mutable source path. No network, arbitrary asset paths, external references, CSS, script, animation or general-purpose SVG import. Assets are limited to 64 KiB, 2048×2048 dimensions and 512 XML elements; native Qt rendering fidelity (including filter effects) is pending verification. No inline Markdown image expansion yet. Closing the library or switching back to documents clears the asset receipt. K4e implementation pending CI/native acceptance; tracker PR #3666 is separate.
