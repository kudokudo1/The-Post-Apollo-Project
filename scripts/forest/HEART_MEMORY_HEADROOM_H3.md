# Forest Heart H3 // Visible hierarchy memory headroom

DOC 1F · First-Tree resource observation · DEVELOPMENT ACTIVE · PRODUCTION HOLD.

## IMPLEMENTATION
Explicit existing non-root cgroup, reuse I5 bounded path/mount/directory
helpers and P0 MemAvailable reader. Hold descriptors for every visible
non-root ancestor; read memory.current, memory.max, memory.high twice
in opposite traversal order and sample host MemAvailable before/after.
Recheck visible path identities and mount. Refuse missing/malformed
counters, changed limits, changed visible scope or completed sampling
window over one second. The time check is post-read, not a hard IO timeout.

For each finite limit compute max(0, limit - larger sampled charge);
take minimum across ancestors, round down to MiB. memory.high is a
throttling threshold, not a hard ceiling. The reported headroom hint is
the minimum of host available and visible finite max/high headroom.
Unlimited is separate from zero; no omitted ancestor on missing data.
No swap treated as extra available RAM; no new CPU/GPU probes.

## HOW TO USE
After review and merge, from repository root on the intended Linux host:
    python3 -B scripts/forest/heart_memory_headroom_h3.py observe --cgroup /system.slice/ollama.service
Use only an explicitly verified service cgroup. This reads counters,
does not start, stop, load or modify a model/service.

## VERIFY
    python3 -B -m unittest discover -s tests/forest -p 'test_heart_memory_headroom_h3.py' -v
Tests use disposable directories and optional real Linux self-group
observation; a skipped native case is not native acceptance.

## WATCH OUT FOR
The selected path is not an authenticated runtime identity. Visible
hierarchy may omit hidden ancestors; mount namespace, sibling workloads,
reclaim, shared pages and concurrent allocations can change headroom.
Two samples are not atomic or continuous, and ABA changes can evade
rechecks. MemAvailable is a kernel estimate; cgroup charges are not
deduplicated physical memory. The hint is not a guaranteed allocatable
quantity or a workload requirement. No positive safe-start, permission,
reservation, CPU/GPU availability or production flags.

## NEXT / DECISIONS
Proposed one-second completed sampling window, max/high conservative
hint, no inference. Need verified provider group mapping, device scope,
enforceable runtime settings, independently established model demand
and headroom margins before safe native admission. Do not wire hints
directly into P1 as trusted availability. H2 remains local fixture
custody, not durable admission. DOC2F and Nurse2F review requested.


## H10 // Optional selected-cgroup pressure and memory-event observation

Reuse the H3 held leaf descriptor and before/after identity checks.
Explicit opt-in only:
    python3 -B scripts/forest/heart_memory_headroom_h3.py observe --cgroup /system.slice/ollama.service --pressure

Use the actual independently inspected ControlGroup. No new monitor,
polling service, CPU++ file edit or additional process. CPU++ owns host
memory diagnostics and recovery; its swap helper already reads host PSI.
H10 reads only selected cgroup memory.pressure and memory.events twice
around the existing H3 sample. Both bounded at 4096 bytes per read;
strict numeric rows, required fields, no symlink following; missing or
invalid opt-in evidence refuses. Default H3 behavior unchanged.

PSI some/full averages are hundredths of a percent, cumulative total
and delta in microseconds. memory.events is hierarchical for the
selected cgroup, includes descendants, not per-process attribution.
Report known cumulative low/high/max/oom/oom_kill and optional
oom_group_kill; missing optional counter is null. Unknown future event
keys are validated for continuity but not emitted. Do not sum parent
and child counters. Counter rollback or changed key set refuses.

The two reads span a short, non-atomic window; zero observed delta is
not proof of zero pressure, safe memory capacity, no active workload
or absence of earlier OOM. Historical totals are not new events;
host-wide pressure still needs separate evidence. No new thresholds,
abort policy, trusted requirement or native execution authority.
Future independently scoped trial must choose actual coverage and
counter continuity/abort criteria separately. See H9 #2697.


## Live RAM threshold change review

Owner-facing read-only `observe(path, pressure=True, high_change=HighChange(...))`
reuses the same H3 double sample and exact mount/ancestor identities.
Expected finite MiB-aligned memory.max is immutable. Exact expected and
target memory.high (finite MiB-aligned or unlimited within finite hard
cap) must differ. Refuse a proposed effective threshold above hard cap
or below maximum sampled charge plus explicit positive margin. Refuse
selected-group pressure/stall/event change. Require prospective growth
from current charge up to target plus explicit host reserve to fit the
observed host; also check full growth against each ancestor's hard/high
headroom. No swap credit or automatic memory release credit on shrink.
Restoring a threshold is a new review, not replay of an old observation.
No CLI for the change reference, no controller write, no memory.max
adjustment. Caller-supplied identities are not ownership; the existing
KILL creator lease/serialized journal and independently reviewed owner
actuator must enforce scope, currentness, readback and authority. Host
pressure, post-write races, actual reclaimed memory and provider
descendants remain independently verified requirements. Original
fixed Cherry qualification unchanged. CPU++ owner coordination #3245.


### Conservative changing-charge and host-pressure correction

Review contraction margin against the larger sampled charge, but compute
prospective growth against the smaller charge. Use minimum host available
and maximum ancestor charges; do not discount potential growth using a
temporarily high leaf charge. The same explicitly requested review reads
host PSI before/after the existing H3 observation using its strict parser.
Nonzero averages, changed cumulative stall totals or missing host PSI
refuse. Ordinary H3 calls incur no additional read. This is still a soft
threshold review, not a hard bound on growth; memory.high may be exceeded,
and the owner must retain separately accounted hard-cap commitments.


## H3 // Sampled adjustment range and exact restoration review

A successful high-change review now reports the MiB-aligned effective
threshold interval for the same two observations. The lower endpoint is
the maximum sampled charge plus the required margin rounded up. The
upper endpoint is the minimum of the immutable hard cap, host headroom
after desktop reserve plus minimum sampled charge, and each ancestor's
finite headroom plus minimum sampled charge, rounded down. The result
does not choose or substitute a different target. The existing requested
target must independently pass every check.

`review_restore_high(path, original_change)` reverses the original
expected/target threshold values (including the unlimited representation)
and invokes a fresh H3 pressure-aware review. The same mount, ancestor
identities, fixed hard ceiling and margins must still match; the actual
current threshold must equal the original requested target. Any stale
threshold, pressure, charge or capacity refusal prevents the review.
This is not proof the original change was applied or that the caller
owns the group. The actuator owner must independently verify custody,
serialize writes and journal/read back the outcome. The review itself
never writes or claims physical memory release. No automatic restoration,
reclaim, hard-cap contraction or execution authority.

## H3 // Demand-derived threshold review

`review_high_demand` accepts a caller-supplied, independently established
total charge-domain requirement (including baseline/resident charges).
It derives one MiB-aligned finite target from that total plus the explicit
charge margin, rounds upward, and refuses an unknown demand, an excessive
target, or an unchanged effective threshold before observation. It never
clips to a smaller target or substitutes a different scope. The existing
pressure-aware exact-target review checks the result against current
identity, hard cap, charge, capacity and pressure. Its refusal propagates
without retry. The returned HighChange is the exact reference for a
subsequent fresh restoration review. This is not a demand estimator,
proof of independently established demand, allocation or controller write.
CPU++ must independently qualify and authorize any actual application.
