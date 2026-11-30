# Notes N3f // Shared editor asynchronous record adapter

The existing ApolloHubNotesMini now has an optional asynchronous detail/search contract. The production JSON singleton remains synchronous and unchanged. A separate native config injects the real SQLite adapter into the exact same editor (including folders, Markdown, metadata and star graph). No duplicate editor or fake replies. The fixture-only bridge handles requests; mutation success is published only after correlated commit plus a fresh independent editor-view readback. Metadata catalog contains no bodies; at most one selected body is cached. Failed/uncertain writes retain draft and report error; no auto retry. Enter initiates search, and favorites is explicit; stale query results are hidden. Search traverses bounded cursor pages.

This is the existing editor compatibility stage: at most 100 notes, 100 folders, 65,536 code units per editor body. Larger fixture catalogs or selected bodies are explicitly refused, not truncated. No row preview body text in the catalog. Production paging/graph projection and larger body import/preview/export must be adapted before claiming the full SQLite capacity in the UI. No native launch in hosted CI; test script checks actual host calls and source isolation. The fixture guard is not production write admission. No production migration or writer switch.

After merge and pull, from the repository root:
```sh
python3 -I -B scripts/notes/record_bridge_fixture.py --new-fixture
qs -p "$PWD/NotesRecordEditorHarnessN3f.qml"
```
Paste the generated path, ATTACH SYNTHETIC FIXTURE, use the normal editor. Do not use personal data. Existing Notes remains independent. Further work: durable production authority/freeze and exact live-source capture, safe cutover, scalable paging and native acceptance.

## N3h // Bounded editor navigation

The SQLite adapter requests 50 metadata rows per page, scoped to a folder, global search/favorites, or global graph. Independent detail readback is not limited to the loaded page; deletion proof uses explicit detail identity and absence rather than page absence. Relationship browser has independent global title search and 50-row pages. Empty short-query pages can advance; no automatic full-catalog scan. The star graph shows only the current page, with off-page outgoing edge counts and page-only relationship counts; cross-page relationships remain available through LINKS. Current 65,536-unit body and Markdown import/export limit unchanged. No production activation or native acceptance. Existing JSON UI unchanged in the legacy path.

## N3i // Large documents

The paged SQLite adapter admits up to 1,048,576 UTF-16 units in a document. The legacy JSON model and compatibility editorView endpoint retain 65,536. Explicit local Markdown import/export selects the applicable limit, with bounded 8 MiB transport frames and no overwrite. Rich text READ deliberately renders only the first 65,536 units of a large source (without splitting a surrogate pair), clearly marked as an excerpt. SOURCE, COPY MD and export preserve the whole body. Native editor latency, rendering and callback drain need desktop testing. No production SQLite activation.
