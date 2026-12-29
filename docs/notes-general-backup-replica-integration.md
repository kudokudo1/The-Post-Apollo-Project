# Notes // general capture and hybrid replica plan integration

**Disposable fixture, no live migration or route.** Notes remains sole
canonical local writer. PC-local and Apollo NAS are backup destinations,
not sync authorities or alternative writers. Actual NAS enrollment,
transport, granting, keys, encryption, remote access and restore are absent.

## Stable local fixture identity and generation

An immutable, explicitly caller-selected `nb-<32 hex>` identity is stored
under the existing private fixture Notes owner and its noninitializing
lock. Enrollment begins from the exact independently reviewed current
source+asset snapshot and refuses overwrite. This is a local notebook
scope, not a Sign-In user/device identity, proof of authenticity or
new security service. No implicit enrollment.

Existing v1 capture receipts remain unbound and can be observed as such;
they are never retroactively labeled as belonging to an enrolled notebook.
After enrollment, new captures require the correct explicit notebook scope.
A v2 generation receipt adds the exact notebook and its identity record
hash, and otherwise reuses the existing capture/review/readback/atomic
receipt commit. A substituted identity or cross-notebook receipt refuses.

## Existing independent replica plan now supports a general generation

The version-2 general plan variant binds the scope, current captured JSON
source hash, asset inventory digest, exact snapshot bytes and length,
actual owner marker SHA, generation ID, local notebook identity hash,
and exact existing capture receipt SHA. No lineage claim. Older v1
activation/candidate plan shapes and digests stay unchanged.

Explicitly bind the plan to a committed v2 capture and selected PC-local,
Apollo NAS, or both. Read exact owner capture receipt, independently reread
its fixed PC artifact, then commit immutable plan receipt **under the same
local Notes lock** using its existing atomic primitive. Caller retains the
expected plan receipt digest independently. One immutable plan per generation
in this rehearsal; future additional replica plans/retention policy not
chosen. No automatic retry or overwrite. NAS-only uses the existing PC
artifact as fixture staging source, not a selected permanent PC replica.
No staging cleanup or release policy is implied.

On restart, reconstruct plan from the exact retained owner identity,
capture receipt and plan receipt, independently of PC target availability.
Inspect the selected PC replica against that exact immutable artifact;
NAS simulation verifies a separately supplied byte set. No actual NAS
adapter, credential release or remote IO. One may pass while another
fails or is unavailable; source editing never depends on either result.
Recheck owner plan/receipt after observation and emit sanitized statuses
only. Matching bytes are integrity evidence, not authentication or a
signature. The mounted JSON-only Recovery request is unchanged.

## Qualification

Run `python3 -B tests/hub/test_notes_general_backup_replica_integration_candidate.py`.
Actual synthetic N3g owner, enrollment, general capture and plan receipt;
fresh process restart; independently failed PC with exact simulated NAS,
and vice versa; ordinary local edit after failures; cross-notebook/legacy
refusal; malformed/tampered receipts; selected destination binding;
post-commit uncertain outcome and precommit artifact change. Existing
general capture, replica, activation, recovery and mounted wiring tests
run unchanged.

Remaining: actual user-created notebook and target custody/enrollment,
complete volume scope including independently witnessed history and
branches, secure long-term receipt trust and retention, authorized PC
picker and Apollo NAS via existing Connections/Sign-In, and explicit
recovery destination/authorization. None are granted by these fixtures.
