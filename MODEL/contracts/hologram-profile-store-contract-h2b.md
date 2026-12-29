# Hologram H2b // Editor-independent profile owner and active reference

**Status:** executable disposable local candidate. Parent architecture:
[Hologram roadmap](hologram-experience-architecture-roadmap-v0.md) and
[H1a/H2a palette contract](hologram-palette-contract-h2a.md).
No production path, mounted QML writer, migration, live theme application,
permissions, or cross-application translation.

## Logical storage and composability

The fixture uses a caller-created existing private directory (0700);
these names are internal paths, not proposed UI labels. The actual user
location remains undecided.

```
<fixture-root>/
  owner.lock                         # one cooperative local owner
  state.json                         # authoritative catalog + active reference
  profiles/
    colors/<id>/<revision>-<sha256>.json
    appearance/<id>/<revision>-<sha256>.json
```

H2a's two Quickshell palette seeds remain read-only repository resources,
accessible by exact versioned reference. Their original values and distinct
v1/v2 key sets are not migrated. The minimal built-in appearance refers to
the v2 seed. It is not a claim that all of Original Post Apollo's installed
assets, materials, fonts, or external application settings have been captured.

**Colors and appearance have independent stable identities and revisions.**
A palette is one typed appearance section, not the identity of the whole
theme. The first supported appearance package is deliberately small:

```json
{
  "version": 1,
  "id": "example-theme",
  "revision": 1,
  "sections": {
    "color": {
      "domain": "colors",
      "id": "example-colors",
      "version": 2,
      "revision": 1,
      "sha256": "<exact published canonical package digest>"
    }
  }
}
```

Colors retain the existing H2a v1/v2 record shape. References always carry
domain, id, schema version, revision and canonical-content SHA-256. An
appearance revision pins one published color revision; publishing new colors
does not alter an existing appearance, nor does publishing an appearance
implicitly select it. The active and previous appearance refs are independent
of the catalog. User IDs cannot shadow the original. User revisions start at
1, and the owner allocates the next revision irrespective of temporary editor
draft numbering. New profile creation can deliberately adopt validated draft
content from another identity; edits to an existing identity require the
draft's matching ID and expected current revision.

Future supported appearance sections can be versioned and validator/resolver
extensions can dispatch by domain. Widget, module/bar, setup, Time Machine,
materials, motion and sound are not folded into this package. The present
reader refuses unsupported formats, domains and extra sections; it never
silently strips unknown data, copies executables or invents an adapter schema.
New editors can generate the same validated typed draft through a form,
canvas, palette extraction, script, AI assistance or another authorized
mechanism. None of these become a second writer.

## Owner protocol

Run the isolated candidate using an explicit fixture root:

```sh
mkdir -m 700 /tmp/hologram-example
printf '%s' '{"operation":"initialize"}' |
  python3 scripts/hologram/profile_store_candidate.py --fixture-root /tmp/hologram-example
```

JSON requests and responses travel through stdin/stdout, no arbitrary paths
or executable arguments in payloads. Every invocation is an independent
process around the same cooperative file lock. The future mounted native
owner can reuse this protocol boundary without choosing an editor layout.

| Operation | Inputs beyond operation | Behavior |
| --- | --- | --- |
| initialize | none | One empty private fixture root; original active appearance |
| state | none | Complete bounded reference catalog, built-in refs, active/previous, generation + exact state SHA |
| open | exact ref | Verify and read an exact immutable package |
| preview | domain, draft | Validate/resolve refs; no state update, no application |
| publish | domain, id, draft, expectedRevision, expectedGeneration, expectedStateSha256 | Owner allocates immutable revision and publishes catalog only; expect null for new identity |
| select | exact appearance ref, expectedGeneration, expectedStateSha256 | Persist selection, previous active becomes rollback target |
| resolve | none | Exact selected appearance, its color ref and full resolved palette document |
| rollback | expectedGeneration, expectedStateSha256 | Swap to prior active appearance; no config/apply operation |

Requests use the exact previously read state generation **and** SHA for
mutation compare-and-swap. Any other committed owner mutation requires
refresh/review. Publication also requires the expected profile revision.
No-op selection does not increment state. Identical publication refuses.
The explicit select operation can choose any historical appearance or the
built-in original; rollback changes only the active pointer.

## Integrity and failure boundaries

- Private descriptor-relative directories, fixed or validated ASCII IDs,
  O_NOFOLLOW ancestry walk, regular-owner-only single-link non-executable
  package/state/lock files. Refuse symlink traversal, hard links, oversized
  files, duplicate JSON keys, malformed/future records, executables and
  unreferenced/digest-mismatched packages. Imports admit one bounded JSON
  draft, not directories or archives. No arbitrary executable or network
  access is available.
- One nonblocking advisory flock wraps all owner operations. Immutable
  content-addressed revisions are written before publishing a single
  authoritative state file; both use fsync + atomic same-directory replacement
  and expected-byte comparison. A failed state publish leaves any payload
  orphan invisible to the catalog. Retrying an explicitly reviewed identical
  payload uses its exact bytes, not a guessed catalog recovery. No automatic
  garbage collection or deletion. If directory fsync fails after replacement,
  return OUTCOME_UNKNOWN_READ_STATE and require readback rather than blindly
  retrying. A partially initialized root refuses re-enrollment.
- The bounded rehearsal reads and verifies every catalog reference on state
  access (at most 64 identities per supported domain and 256 total revisions).
  This is integrity-first evidence, not the eventual high-volume caching
  design. State and package SHA detect inconsistency, not hostile same-user
  authenticated tampering or complete rollback; the eventual production
  trust, custody and admission decision remains open. No protected operations.
- Python uses strict JSON integer types at the raw boundary, the existing
  seed-defined palette keys and H2a policy rules. A test executes the actual
  canonical JS PalettePolicy against valid and invalid fixtures and compares
  normalized outputs and refusal reasons; the original JS remains unchanged.
  No cross-language production authority is inferred from this proof.

## Verification and next

```sh
python3 -B tests/hologram/test_profile_store_candidate.py
node --test tests/components/test_hologram_palette.cjs
```

Nine tests cover real temp directory subprocess save/open/list, independent
theme identities, preview, switching and rollback across processes, pinned
historical colors, preserved legacy palette seed, stale state/profile,
conflicts, malformed/raw duplicate key data, executable/symlink/hardlink
refusal, corrupt or missing package, owner lock, exact orphan retry and
unknown post-replacement readback. H2a seed parity and original Colors
semantic mapping remain untouched.

The next H3 seam is the read-only resolved palette feeding explicit native
Colors/component reactivity, with original fallback and preview separation.
Production local path, single owner admission, durable backup/trust, profile
formats beyond these fields, and external adapters still require their own
review and tests. A selected H2b reference is **not** evidence that a visible
application changed, much less the entire desktop.
