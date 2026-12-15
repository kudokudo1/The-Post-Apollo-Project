# H14-D Heart measurement slice — no-model containment harness
Nurse #2806 comment 7172485574 explicitly approves development and
offline checks; actual manual invocation remains HOLD. Runtime owns
launch/original identity/terminal and Security owns isolation. This
is one test-tooling portion of the existing H14-D harness, not a
second launcher, general resource manager, or installed entry point.

Reader pins every visible non-root cgroup ancestor by independently
supplied original (device,inode), uses existing I5 path/mount/read
helpers, H3 pressure/event parsing and H4 quota/cpuset parsing. It
rechecks original paths and mount, reads bounded counters and brackets
host MemAvailable and PSI. Missing, changed or inaccessible data
refuses; caller must treat all exceptions as HOLD. No process creation,
controller writes, device or network probe, or model request.

Runtime integration contract: use a verified fresh external hosted VM,
explicit non-root parent, original ordered ancestry, actual boot/host
and image/device/namespace/mount/security evidence. Before spawning,
preflight parent resource observation against two selected CPUs and
actual launch monotonic reference (<=1s). Independently prove disk,
host CPU visibility, image, entire host/ancestor and isolation scope;
the resource function alone never authorizes launch. After creation
pin original child identity independently, observe with one Reader
until quiescence while original cgroup remains available. evaluate
takes parent sample, bounded tuple of child samples, selected CPUs,
actual launch_ns and independently expected_leaf; no path-derived or
first-sample-derived original. Up to 121 samples, <=1s observation
and gap, <=60s witness. Check exact leaf cap 6 GiB, zero swap,
200000/100000 quota, exact two-CPU set, 128 tasks, no leaf memory
events, bounded peak/current and CPU counter monotonicity, fixed
ancestor identities/limits/events, final observed empty group.
Require independently verified terminal outcome and original
descendant identity; empty group is not terminal proof.

Conservative proposal: require parent effective cpuset >=4, ancestor
hard/high headroom >=10 GiB at preflight, host >=10 GiB available,
and maintain >=10 GiB host available throughout; separately maintain
>=4 GiB plus uncharged part of cap in the ancestor charge domain.
Zero displayed host memory PSI and no observed PSI total change;
any ancestor memory event change refuses. These intentionally strict
conditions may block otherwise feasible runners. Review exact thresholds
with Runtime/Nurse; do not silently relax. No root-only ancestor layout
fallback. Missing kernel peak/oom_group_kill/cgroup.events or removed
original scope before last read refuses; Runtime must design lifecycle
preservation or propose a separately reviewed terminal evidence route.
No reset of peak/counters, no assertion continuous coverage or actual
physical reservation. Disk, scratch, process membership, effective
device denial, network and credential boundary, launch and terminal
remain independent Runtime/Security work. No manual workflow yet;
do not dispatch or launch from this PR.

Offline CI invokes only test_h14d_resource_witness.py (synthetic samples
and mocked identity reader tests), no model/image pull, container,
stress test or live observation. Resource result reports aggregates,
all actual admission/authority/terminal flags false. Independent
exact-head review and owner integration required before any manual run.

## Retained accounting alternative — explicit preselection only

Nurse #7174344329 conditional development approval is satisfied by Runtime
#7174798252 and Spirit #7174800788. Existing DIRECT scope remains default
for backward-compatible offline callers; actual Runtime must explicitly
select its accounting scope before any possible effect. No automatic
scope change or fallback. If the direct child cannot be retained through
the final read, a fresh exclusive outer cgroup may be preselected.

Runtime independently pins original mount/inode and ordered ancestry,
establishes fresh creation/exclusivity and uses the same Reader for
outer baseline, active and final samples. Call preflight_outer with
the uncapped parent observation and empty outer baseline before launch;
both observations must complete within 1s of actual monotonic launch.
Baseline requires exact cap/CPU/swap/pids, populated=0, pids.current=0,
zero swap/events, current and peak observed, never reset or presumed
zero. The existing parent preflight, ancestry, host pressure and margin
requirements remain. Call evaluate with scope="RETAINED_OUTER" and
that same baseline; first active sample must complete within 1s of launch, <=1s gaps,
<=60s total, peak/CPU monotonic from baseline through final empty.
DIRECT refuses any outer baseline; retained mode refuses missing baseline.
Outputs distinguish scope, preserve observed baseline current/peak, and
compute CPU delta from outer baseline rather than first active sample.

Separate Runtime/Spirit evidence must bind the preselected scope, exact
same Reader lifetime, independent mount/boot/container/PID identity,
fresh creation, inner effective limits before payload progression, exact
one subtree, no foreign/escaped tasks or untrusted controller writes,
first active sample starts after independent original pin and completes before payload release; original terminal outcome and final original empty outer group before
disposal. Outer accounting cannot prove inner limits or terminal. Any
unknown HOLD, no retry/fallback. No new observer or launcher; no actual
invocation or model. Offline tests exercise both paths and baseline
refusals. Runtime's #2845 offline sequence reference is separate
ownership; integrate against reviewed Heart API without parallel
resource measurement.

## Shared preventive resource reference (Nurse #7175419175)

Call validate_prefix(parent, first, selected=..., launch_ns=...,
expected_leaf=..., scope=..., baseline=...) on the exact first active
Sample before simulated payload progression. The existing parent/outer
preflight, scope/sample limits, pressure/margin, first-completion and
baseline counter checks are shared with evaluate; populated=1 and
positive tasks required. No final empty sample is needed for this
prefix check. Its RESOURCE_PREFIX_REFERENCE result expressly grants
no progression, permission, terminal, isolation, resource reservation
or admission authority. It is not an independent evidence producer.
The final evaluate calls this same function on the original first
Sample and continues the existing full observation sequence.

Runtime owns the separate joined reference: independently bind the
original plan, identity, same Reader provenance, inner limits, and
Spirit isolation before simulated progression; pin<=first.start,
first.end<=release<=launch+1s. Preserve exact parent, baseline and first
Sample objects for final audit; reject substituted objects; terminal
observed before final sample start, disposal after final read completes.
Actual provenance, original process/descendant/terminal, effective
isolation and any native invocation remain HOLD. No duplicate observer
or launcher; no new OS adapter. Offline tests cover both modes, exact
shared refusal reasons, retained baseline continuity, authority flags
and final evaluator forwarding the original prefix objects.

## Conservative host floor (Nurse #7177604459)

The shared host check uses MIN_HOST_MIB = 10240 for preflight and
all retained baseline, active and final samples. MemAvailable is a
reclaimability-inclusive estimate: child.current may already count
pages included in that estimate. Never deduct child charges from the
host floor. The ancestor charged-domain remainder check is unchanged.
Both DIRECT and RETAINED_OUTER use the same check before progression
reference and in the final audit. The exact floor is inclusive; 10239
MiB or 8192 MiB with 2 GiB charged refuses. This conservative threshold
can refuse otherwise feasible hosts and does not establish physical
availability, demand, reservation or safety. No native invocation.

## First Light preventive setup (targeted handoff #7674219710)

Proposed single hosted route #7674286065. The existing Reader now has an
explicit `prepare_retained_trial(parent, selected=...)` context manager.
Runtime must independently create/own a fresh delegated
`/system.slice/forest-first-light-<32 hex>.service` on the disposable VM,
with a trusted supervisor in a sibling management subgroup, no direct
parent processes, and cpu/cpuset/memory/pids enabled. It must hold an
independently pinned parent Reader. Heart creates fresh trial/payload
children, writes and reads exact preventive limits in both before any
payload placement, including group OOM behavior, and holds both Reader
lifetimes and the original outer cgroup.kill descriptor. The new helper
does not adopt existing groups, write parent controller settings, move a
process, start a provider, invoke kill, delete a scope, or grant admission.
Partial setup is spent; Runtime owns original cleanup and must not
progress on failure. No call from ordinary CI or the live desktop.

Runtime must bind original gated placement inside payload before exec,
separately verify inner membership and effective isolation (Spirit),
capture fresh parent and empty outer baseline within 1s of launch, use
the retained outer Reader for active/final observations, and retain
original process and scope until independent terminal plus final empty
read. The 60s witness limit remains unchanged; proposed cancellation
reserve is 10s, subject to integrated owner review, not a relaxation.
The held kill descriptor is for Runtime's whole-subtree cancellation;
opening it is not proof of successful termination. No host capability
or actual enforcement/retirement claimed by the offline tests.

### Live refusal during original lifetime
After the same original `validate_prefix`, call `validate_next_sample(parent,
previous, sample, selected=..., launch_ns=..., expected_leaf=...)` on each
new sample from the retained outer Reader. It shares the exact subsequent
sample predicates with final evaluate (limits, events, pressure, host floor,
identity, counters, original time window and gap, coherent occupancy).
Runtime must immediately stop the original scope on any refusal or loss of
observation; this function does not signal, schedule, or grant permission.
Keep original custody even on failure; an empty scope observation does not
prove original process exit. No changed limits or deadline, no second Reader.

### Failure retirement without restoring resource audit
If the full original Reader fails (including pressure/counter observation
loss), its audit remains permanently failed. After independently reaping the
original direct child, Runtime may call the same retained outer Reader's
`retirement_empty()` within the original final deadline. It verifies the
original pinned hierarchy before and after two occupancy reads and reports
true only if both have populated=0 and pids.current=0. False is not a terminal
receipt; exceptions mean retirement unknown. Do not reset the Reader latch,
reopen a replacement, reinterpret the result as a successful audit, or
claim process identity/escape prevention from occupancy alone. No new
observer or execution permission. Runtime owns kill, reap and disposal.


## Local Cherry CPU-only qualification profile

Separate explicit `LOCAL_PROFILE` (LOCAL_CHERRY_CPU_QUALIFICATION).
Hosted defaults and output shape unchanged. All original preparation,
preflight_outer, validate_prefix, validate_next_sample and evaluate calls
must carry the same profile; local prefix/final require RETAINED_OUTER.
Dedicated parent /system.slice/forest-local-first-light-<32hex>.service,
same creator custody and fresh trial/payload, exact 6GiB hard cap,
zero swap, two selected CPUs / 200000 100000 quota, 128 tasks, OOM group.
Before launch parent AND empty baseline require 10240MiB available.
Active and terminal samples require absolute 4096MiB available without
adding cgroup charges, still zero PSI/stall delta, unchanged original
ancestry/events, cap/peak/counters and ancestor remaining headroom+4GiB.
Same 50s stop / 60s final original watchdog, <=1s sample windows/gaps.
No dynamic cap changes in this qualification. Local CPU-only placement,
Cherry:Tree 4096/32, exact artifact/recipient, independent device denial,
actual fit and separate execution authority are Runtime/Spirit/operator
requirements; this code supplies no grant. Runtime must propagate profile
from original selected local inputs across R13 and R20 and reject hosted
cross-binding. No workstation changes or inference in this PR.


### Local residual PSI history (R41e observed HOST_PRESSURE refusal)

Runtime #7711088511/#7711166768: actual Fedora staging succeeded, no
child/provider/POST; later 16s with 14006–14275 MiB available, avg10=0.00,
avg60<=0.04%, avg300<=0.10%, unchanged some/full cumulative totals.
For explicitly selected local retained profile only, proposed inclusive
bounds (0,4,10) hundredths percent on both rows at both Reader endpoints
and every sample. Historical averages may vary within the observed
envelope; any stall total increment or rollback within a read, across
retained Reader samples or parent/baseline/active/final is HOLD.
No rebaselining, retry or reset. Bounds reflect one quiet interval, not
calibrated safe maxima. Hosted exact-zero policy unchanged. Existing
10GiB initial / 4GiB active floor, 6GiB hard cap, zero swap, CPU/task/
ancestor/event constraints and deadlines unchanged. Runtime must pass
profile=LOCAL_PROFILE to its parent Reader in prepare_supervisor_parent
(R13); Heart requires matching Reader profile and propagates to outer/
inner. No Runtime-owned edits. Integrated review and separately approved
new original required.


### R41f post-grant pressure refusal evidence

R41f original e07692519605f85792efd24b2146a874 reached provider POST,
original witness, isolation and grant; stopped with HOST_PRESSURE_CHANGED,
no verified response. See Hospital #7731231398. The original pinned
Heart witness blob 74c459ba7ff27ad23732a35e784d5ce0d6d60fc1 implements
local endpoint validation followed by exact cumulative some/full total
equality. The reported code establishes changed totals between retained
reads or between parent and sample, not a demonstrated host RAM shortage
or attribution to Cherry. No exact old totals/direction survive the
fixed-code diagnostic.

For valid local endpoint pairs with changed totals, the existing Hold
retains a bounded PressureChange reference: comparison WITHIN_READ,
BETWEEN_READS or PARENT_TO_SAMPLE; each some/full category UNCHANGED,
ROLLBACK, INCREASE_LT_1MS, INCREASE_1_TO_LT_100MS, INCREASE_GE_100MS.
Categories are diagnostic only, not policy thresholds. Original reason
and exception args unchanged; same Reader failure latch, exact total
continuity, endpoint limits and hosted behavior. No additional polling,
raw counters, provider identity or new native authority. Runtime owns
any fixed-code serialization/allowlisting and must preserve this evidence
before failure cleanup; not yet wired to public diagnostic output. No
recovery of lost evidence, policy relaxation or repeat of spent original.


### Retained resource calibration observations

A successful retained-outer evaluate now includes a calibration_observation
projection of the already validated baseline and active/final samples.
No additional reads, timers or provider calls. Direct scope is unchanged.
Sampled charge increment is peak sampled current minus baseline current;
only an advanced kernel lifetime peak can supply a new high-water reference.
CPU usage delta is divided by conservative counter-read interval bounds
using sample start/end timestamps, not a guessed instantaneous CPU rate.
Sample gaps and read durations remain explicit. Values describe the entire
retained outer cgroup, not model weights or observer-only overhead.
No complete I3 campaign, authenticated producer, terminal proof, VRAM
measurement or physical requirement is inferred. Runtime must retain the
original completed audit and independently bind the exact I3 profile and
terminal result before using these observations for calibration. Failed
witnesses still refuse; no change to policy or original deadlines.

### Reader calling-thread CPU cost

Each existing active Reader.sample invocation brackets the existing sample
body with thread_time_ns. Constant-size per-Reader counters retain attempt
count, sum and maximum calling-thread CPU duration, including a failed
sample body. observer_cost_reference() reports those values without any new
counter read or timer scheduling. Missing/invalid/rolled-back clock or
overflow makes durations permanently unknown for this Reader; no fabricated
zero. Failed original audit still latches and cannot be restored by this
diagnostic. Sample schema, pressure checks, original deadline, failure
reason and resource policy remain unchanged. This assumes the existing
serialized Reader custody, not concurrent calls. Does not measure setup,
retirement, caller validation, scheduling, other threads, process memory,
or causal workload slowdown; not total monitoring overhead. Runtime may
retain the bounded diagnostic from its original Readers in a separately
reviewed integration. No automatic export, provider execution or native
qualification here. Four offline regression methods.

## Explicit native observer-cost probe

After review/merge, from the repository root, select a verified existing
non-root cgroup in the current Linux cgroup namespace. Run:

    python3 -B tests/forest/heart_observer_cost_probe.py --cgroup /verified/group --samples 3

The path above is a placeholder, not an assumed installed service.
One short-lived process uses the existing H14-D Reader and performs
one to eight consecutive samples without sleep, polling, retry,
provider invocation or writes. Existing Reader mount/identity and
pressure continuity checks are retained. First refusal stops sampling.
The report distinguishes cumulative calling-thread sampling CPU from
whole probe process CPU and elapsed wall time. The process interval
includes scope setup and descriptor cleanup, but excludes interpreter
startup/imports and report serialization. It does not measure other
Runtime threads, regular polling frequency, memory overhead or causal
inference slowdown. It is not the original Runtime audit, independent
terminal proof or a model requirement. No sensitive scope or raw
resource counters are printed. No safe start or production authority.
The exact existing Runtime trial still needs its own retained
observer-cost report. Three additional offline regression methods use
real clocks and temporary directory descriptors with mocked sample
bodies, not real cgroup qualification.

### Native observer probe refusal diagnostics

Operator's first native probe attempted one sample, completed zero,
and reported 1882681 ns sample-thread CPU, 2948521 ns process CPU,
4487952 ns elapsed. This is a failed attempt cost, not successful
sampling or total monitoring overhead. The probe now returns a
bounded refusal reference (phase, allowlisted reason, optional fixed
counter filename) while preserving the original failed-audit latch.
Unknown error details are suppressed. No pressure relaxation,
additional read, sampling retry or controller write. Repeat only
the explicitly requested standalone read-only diagnostic after the
fix is reviewed and installed; this is not a Runtime original retry.
