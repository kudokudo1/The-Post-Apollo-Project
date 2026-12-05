# NOTES // R1d1 attachment custody candidate

Disposable rehearsal only. Existing JSON Notes writer remains authoritative. Do not activate or add a live operation until R1d2 review. Existing source schema unchanged.

## Candidate lifecycle
1. Explicit user-selected import, bounded bytes and validated media type/content (future R1d2; fixture accepts arbitrary synthetic bytes, not render-safe).
2. Under existing Notes authority admission, stage private asset bytes, fsync file and directory, publish without replacement, fsync directory, remove staging name and verify hash/readback. Content identity is SHA-256 plus admitted type. Never use user filename as a storage key.
3. Only after confirmed asset custody may the editor add a reference to its detached draft. Explicit SAVE uses existing revision and source CAS. An interrupted or discarded draft may leave an unreferenced asset; retain it. Never publish note references first. Future live writer must validate references while holding its authority lock; fixture does not implement document transactions.
4. Render only authorized references with bounded decoding and safe media policy. Hashes establish integrity, not authorization. Never interpret arbitrary file or network URLs.
5. Missing/tampered assets are visible errors, not silently repaired. Explicit recovery must reconcile staging and published bytes before another import. No automatic deletion, retry of uncertain writes, or replacement of changed assets. Future retention policy must account for all notes, drafts, snapshots, backups, exports and migration before collection. Fixture reference inventory is not a complete root-of-reachability proof.

## Rehearsal limits
Private /tmp/pa-notes-r1d1-* directories with exact marker only. 256 KiB/asset, 64 assets, 4 MiB aggregate are test bounds, not chosen product limits. PNG/SVG labels are synthetic; no decoder or sanitizer. Existing authority lock excludes cooperating writers, frozen owner and SQLite cutover. Same-UID hostile processes, old binaries, filesystem substitution races, power-loss durability and portable bundle export remain outside verified scope. Staging recovery never deletes published files. No live CLI, background worker or production root access.

R1d2: explicit selected-file validation and import staging; choose actual supported formats, size bounds, authorization and receipt behavior. R1d3: resolver/rendering. R1d4: export, recovery and removal semantics. R1d5: clipboard/drop. No merge/activation implied by this candidate.
