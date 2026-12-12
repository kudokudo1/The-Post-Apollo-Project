# AI Connections III.5f // Saved Notes owner acquisition

**State:** owner-side implementation candidate; no external endpoint or production grant. Operator explicitly delegated Notes and Connections integration custody for this assignment on 2026-12-12 (owners inactive per operator). Existing architecture and separate Identity/host/consent protections remain in force. No live Hospital registration claimed.

## Actual implementation

The existing JSON writer authority owns acquisition via `acquire_note_projection(root, expected, note_id, revision, fields)`. It shares the same advisory lock, source reader, exact bytes digest and canonical record validator as the existing writer. The new internal function does not create a root, lock, marker or notebook. It refuses absent/changed source, wrong revision, missing resource, invalid field scope, writer busy, invalid schema and non-JSON authority. Only the requested canonical ordered subset of id/title/revision/body is returned; never a whole source, metadata, attachments or paths. No CLI dispatch, QML bridge operation, MCP tool, external transport or release is enabled.

The expected source hash must come from a trusted owner review of the saved document; it is not authentication or permission. The caller supplies an owner-selected root, never an external caller path. Exact full source binding is deliberately conservative: an unrelated note edit also invalidates the reviewed source. Existing load/save semantics remain unchanged. This is not a new reader service or a copy of the Notes schema.

## Limits and next

Acquisition is current while the cooperative writer lock is held; after return, the result is a detached snapshot, not a guarantee of current disk state at external release. Same-UID malicious processes and old writers outside the advisory lock remain outside this boundary. Reading can update filesystem access timestamps; no intentional notebook or authority mutation occurs. The next seam must join reviewed owner scope, verified recipient and real consent/settlement and revalidate freshness before release; no external egress until those gates are satisfied. The function is deliberately internal, not an access-control boundary for untrusted Python callers. No changes to production UI, prior grants, or the closed Connections broker.

## Verification

Dedicated tests use the actual Notes writer to initialize and save disposable notebooks, then exercise all 15 field subsets, excluded fields, exact revision, full-source freshness, missing storage/lock/marker, contention, invalid authority and source, detached result and unchanged file contents/mtime/inode. No live notebook, network or provider used. CI and operator acceptance separate.
