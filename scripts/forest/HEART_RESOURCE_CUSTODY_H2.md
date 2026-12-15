# Heart H2 // Disposable single-slot custody

DOC 1F · Forest Heart · DEVELOPMENT ACTIVE · PRODUCTION HOLD.

## IMPLEMENTATION
One in-process ResourceCustody instance per disposable host. Claim
recomputes H1 inside a lock; only one active reference at a time.
Retain original TaskContext, turn, operation and attempt. Refuse reuse
of operation, attempt or exact context/turn. At 256 completed or active
claims, refuse further claims instead of forgetting history. No expiry
or automatic retry.

API proposed to DOC2F:
- claim_reference(original, current, now_ns=...) -> fixed reference status.
- observe_terminal_reference(AttemptRef, outcome=..., clock_domain=...,
  observed_ns=...) -> fixed state. Accept only NOT_DISPATCHED, COMMITTED,
  CANCELLED, FAILED or UNKNOWN fixture terminal references. STOP,
  transport COMPLETE/EOF and R2 commit entry are not terminal outcomes.
- account_release_reference(ReleaseReference, now_ns=...) -> fixed
  reference status. Require a separate later resource observation in
  the original clock domain, within H1 age limit, same availability
  source label, all capacity dimensions known, no active workload.
  Account for any resident model in remaining availability.
- status() -> redacted reference-only state, all authority flags false.

UNKNOWN and conflicting/repeated terminal reports retain custody.
Terminal alone does not release the slot. A different task needs new
H1 captures strictly after the previous release and a distinct attempt.
A low or zero post-release capacity is a valid observation, not a
promise the next task fits. The next claim recomputes H1.

## VERIFY
python3 -B -m unittest discover -s tests/forest -p 'test_heart_resource_custody_h2.py' -v
Dedicated tests include 16 eight-thread simultaneous-claim races.

## WATCH OUT FOR
This is local reference accounting, not physical resource reservation,
provider cancellation, authenticated terminal evidence or durable
custody. Caller supplied references, times and source labels are
forgeable. A second instance/process is outside the lock. Restart
does not restore custody and must not be used to clear ambiguity.
Do not wire this as live admission or replace B3 original-attempt
recovery. A real host must own one custody boundary and recover
uncertain attempts; no actual generation or hardware mutation here.

## NEXT / DECISIONS
DOC2F accept/revise exact API and terminal mapping; align with R2
STOP/commit arbitration, not a duplicate. DOC4F journal and DOC3F
release ownership unchanged. 256-reference limit is a provisional
disposable test bound, not a production lifetime limit. Nurse2F
independent review required. Native resource producer, enforceable
runtime settings, durable custody and approved live trial remain HOLD.


## H11 // Exact model and transport lineage through terminal accounting
H2 previously retained task/turn/operation/attempt but dropped the
selected binding and transport settings after H1 claim. Recover the
freeze-once binding at the existing custody boundary: AttemptRef now
requires the exact I2 ModelBinding and H1 TransportSettings, with
matching model name, context, output and settings fingerprint. Claim
takes them directly from the successfully recomputed H1 snapshot.
Terminal and release references must match the entire active attempt,
including artifact, adapter, runtime identity/release/config and
settings. Different same-attempt binding/settings cannot settle or
clear the original slot. Unknown remains sticky. This is an explicit
developer API tightening, not a new wire schema; no legacy four-field
constructor or permissive fallback. Existing H2 test caller migrated.
Equality is fixture consistency, not independently authenticated
identity, actual provider terminal/quiescence, or physical resource
release. R7b's separate exact evidence and local terminal/settlement
checks remain Runtime-owned; do not substitute H2 state for them.
No native execution, new issuer, collector, or runtime modification.
Nurse2F independent review and DOC2F/DOC3F owner compatibility requested.


## Shared capacity custody (development reference only)

SharedResourceCustody composes original ResourceCustody instances under
one batch lock. claim_batch((original,current) pairs, now_ns=...) demands
exact H1 re-evaluation, identical pool/clock/window, global replay history
and one active context; P1 priority policy chooses modeled commitments.
All successful slots are published together. No changes to H1's existing
interactive explicit-model eligibility or single-slot H2 API.
Full approved demand is held conservatively until original terminal and
fresh later ReleaseReference; unknown stays held. This deliberately can
double-count already charged bytes until release rather than speculate
about which commitment is consumed. Never add a released demand back to
an old snapshot; subsequent batch requires fresh captures and the same
clock/source. No authenticated host snapshot, scheduling, physical
reservation, automatic background preemption or kernel writes.
Caller must supply same-scope capacity net of desktop reserve, resident
charges and external commitments. No production or native trial linkage.


## Selected-device retirement accounting (reference-only)

An explicitly selected-device SharedResourceCustody instance now retains
positive accelerator commitments until an original-attempt S4 retirement
observation accompanies the existing fresh ReleaseReference. The selected
H4 DeviceSnapshot binds boot, sysfs identity, DRM render minor and total
VRAM for the lifetime of the reference pool. A capacity snapshot exceeding
that device total or preceding the selected observation refuses. This is
one device per pool; no cross-device aggregation or fallback.

The retirement reference must match the full H2 AttemptRef, selected
device and original launch/observation chronology after the claim and
before fresh capacity accounting. It must report original process
retirement, valid device-wide used/total bytes and explicitly false
authority and physical-release flags. Fresh net VRAM availability cannot
exceed the retirement sample's device headroom. Missing or mismatched
retirement evidence holds the full commitment. An unknown original
terminal remains sticky even with retirement evidence. Zero fresh
capacity is acceptable; release never refunds bytes into an old pool.

This consumes the proposed S4 result shape without importing the
qualification-only Spirit module into Heart. The caller's scope and clock
reference are not independently authenticated here; actual original
scope custody and device verification remain Spirit/Runtime obligations.
Legacy unbound fixture custody is unchanged and does not qualify native
accelerator admission. No actual allocation, physical reclamation,
persistent journal, production or native authority.


## Per-Tree accounting / Tomograph reader boundary

The existing shared custody object exposes `read_tree_accounting(context)`
for an explicit owner-side manual read. It aggregates held demand and
active, terminal-awaiting-release, unknown and selected-accelerator
retirement-required reference counts across the exact principal and Tree
(including its different task contexts). It takes the existing batch lock,
returns an independent redacted snapshot and does not add a collector,
timer, storage or source of resource authority. Actual measured usage and
net capacity remain null. A zero reference count is not proof of Tree
existence, idleness or zero physical consumption.

The selector is an existing TaskContext reference, not a recipient grant.
The eventual authenticated Runtime owner must expose this through its
existing boundary to Tomograph's manual read callback. Do not connect the
UI directly to caller-supplied context references or create a second
custody instance as a reader. No live producer/transport is introduced
here; the UI must report unavailable until an existing owner supplies
an authorized reader. Do not display held demand as measured consumption.

## Shared capacity and shortfall review

The owner can explicitly call `review_shared_capacity(availability,
clock_domain=..., observed_ns=..., now_ns=...)` on the existing shared
custody instance after a batch establishes its pool. The supplied net
capacity must carry the original source and clock labels and be newer
than the last custody transition, not future-dated or expired. Selected
device capacity keeps the existing device-total and chronology checks.
The review takes the same batch lock and uses P1's empty-candidate
capacity subtraction; each dimension reports supplied capacity, held
demand, clamped remaining reference capacity and the corresponding
shortfall. Unknown capacity remains unknown. Terminal and UNKNOWN
commitments remain held until the existing independent release path.
No clock advancement, claim, release, polling, physical usage estimate,
preemption or allocation change. Shortfalls are conservative accounting
references, not proof of physical exhaustion; caller must independently
establish capacity scope, freshness and source. Owner-only aggregate
diagnostic, not an authenticated UI endpoint.

## H2/P1 recovery scenario integration

The existing shared custody instance accepts an explicit owner-ordered
tuple of exact original AttemptRef values in plan_recovery_reference.
Under the same batch lock it reuses shared capacity review freshness
checks, rejects missing, changed, duplicate and UNKNOWN attempts, and
passes only the actually held requirements to the existing P1 recovery
planner. Selected results refer to original attempts; no automatic
eligibility or release is inferred. Terminal awaiting release may be
modeled, but remains fully committed. No clock advancement, cancellation,
controller writes, admission, physical capacity credit or authorization.
The owner must independently qualify eligibility, authenticate the
inputs, and settle original retirement through Runtime and Spirit.
Do not expose the private original references directly to Tomograph.
This integration candidate depends on exact #4012 and #4015 sources;
do not merge ahead of those prerequisites or independently qualified
integration CI and review.
