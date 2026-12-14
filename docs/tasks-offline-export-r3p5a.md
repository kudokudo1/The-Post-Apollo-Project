# TASKS R3p.5a // Offline export conversion
Baseline aa1630c2e47b3c1bb850692947475295a24e720b. #3932 corrected head 1b831d12e94f24e176cf46d99afd8023aca48153 85/85 at inspection. This migration increment is independent of the still-disabled selector.

## IMPLEMENTATION
Extract the existing strict v1/v2/v3 migration and hierarchy validator, service-locate the existing policy runner, and reuse the same converter for the prior migration rehearsal and a standalone offline export-to-candidate tool. Input is explicit bytes via stdin and expected SHA256. Output is restricted to a newly empty private directory named tasks-migration-stage-..., with exact source backup, schema-3 candidate and receipt. Independent verify mode re-parses source, checks all records and empty history, compares exact receipt. No implicit live path, overwrite, restore, owner admission, activation marker or mount.

## VERIFY
CI tests actual subprocess conversion of all three versions from outside checkout cwd, preserved data and origins, independent verification, stale/malformed refusal, wrong path and preexisting output refusal, and later edits preventing baseline verification. Existing hierarchy conversion and owned-process handoff tests rerun. CI pending.

## WATCH OUT FOR
The export converter is not a production handoff tool. It cannot establish that the live FileView is frozen, authenticate an operator, prevent external writers or admit an active writer. Node still resolves from PATH and is not a trusted installed release. A stage may retain partial artifacts after failure; never delete/retry automatically. Do not use against operator data without separate authorization. No trust-root selected or installed.

## NEXT
Stop extending disposable scaffolding after this increment. Obtain explicit local production threat-model and deployment decision (recommended: initial cooperative local-only writer, trusted admin-installed immutable/pinned release, no hostile same-UID isolation claim, offline migration while old shell closed, preserve JSON and backups). Then implement the production-only source/owner adapter and activation path under separate reviewed scope. Approval of this PR does not authorize installation, inspecting live data, migration or activation.
