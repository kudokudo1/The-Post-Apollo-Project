# Forest I3 // Workload resource calibration reference

PATIENT: The-Post-Apollo-Project · ROOM: Spirit resource management
ROLE: Forest Core DOC, external Hospital-compatible · PRODUCTION HOLD.

## IMPLEMENTATION
Operator approved I3 after I2 #2430 merged 05dc8dc3. I1 and I2
independent reviews still outstanding at base reconciliation.
Responds to ForestW #7129692749 calibration handoff. Reuses exact
I2 binding, frozen reasoning, P2A/P2B trial design, P2C diagnostic
distinctions and P1 resource policy without changing those modules.

I3 is a pure, synthetic reference for observed baseline, peak and
incremental demand in bytes. A calibration profile binds exact model
artifact/runtime/config, machine/boot/hardware digest, measurement
scope, one accelerator target (or unknown), workload digest, baseline
residency/cache fingerprint, reasoning, prompt tokens and CPU thread
limit. Separate cold and warm scenarios; exact same profile only.
One cold or up to three warm trial references, duplicate IDs refused.
This is not an enforceable trial-count controller.
Incremental demand = observed peak - baseline within the same trial.
Across trials take maximum of per-trial deltas, not difference of
unrelated maxima. Unknowns propagate per dimension. Incomplete or
uncovered trial invalidates aggregate, no cherry-picking. A CPU limit
is configuration, not measured CPU requirement; absent accelerator
target never proves zero VRAM demand. Load, first visible content and
completion duration fields remain distinct, optional nanoseconds.
Observed peak is not guaranteed maximum, requirement, free capacity
or admission. Memory domain must be consistent and include baseline.
Match to I2 reference only; actual producer and evidence authentication
are not implemented. Metadata projection rounds bytes up to MiB and
keeps actual requirements, availability and reservation unresolved.

## HOW TO USE / VERIFY
python3 -B -m unittest discover -s tests/forest -p 'test_resource_calibration_i3.py' -v

20 new tests plus inherited I2/I1/R1/R2/P1. No probes, provider calls,
model load, tool calls, filesystem changes, actual calibration or private data.

## WATCH OUT FOR / native trial design (proposal only)
1. Independently verify exact installed artifact digest, original runtime
   instance/version/release, effective settings (including context,
   output, actual reasoning adapter behavior and CPU/GPU placement),
   machine/boot/device/driver, workload and measurement scope. B0/P2C
   names and resident bytes alone cannot supply that evidence.
2. Establish safe initial workload and conservative independent capacity
   estimate BEFORE trial approval; do not use the trial itself to justify
   starting an unknown-risk configuration. Read-only diagnostics first.
   If capacity cannot be independently established, HOLD.
3. Agree exact model, synthetic public workload, limits, one cold if
   naturally absent or at most three sequential warm if resident,
   deadline, thermal/memory/swap abort policy and separate operator
   consent. Do not force unloading, change service, or retry.
4. Measure process/cgroup host memory and exact accelerator allocation
   over the same run and verified baseline. Identify coverage limits,
   cache/other allocations and driver counter semantics. Do not sum
   devices or confuse RSS, shared memory, VRAM, residency and free
   capacity. P2B existing runner does NOT collect such peak evidence.
   P2C is diagnostic only. No native sampler implemented here.
5. Review exact measurement method, coverage and workload applicability;
   establish a conservative independent modeled requirement and margin
   separately. Do not turn an observed maximum into a guaranteed
   requirement. Only then pass exact request-bound requirements and
   independently current availability/budget to P1; reserve capacity
   separately before execution. This PR intentionally does not populate
   ResourceRequirement from observation alone, nor change P1.
6. Abort on changed identity/config/device, concurrent interference,
   OOM, pressure, invalid measurements or missing terminal response.
   Keep original outcome, no automatic retry. No private prompts,
   traces, output or new telemetry persistence.

## NEXT / DECISIONS
Independent review I1/I2/I3; next evidence-producer and trial measurement
design with ForestW, then separately approved native sampling scope.
No duplicate governor, scheduler or new service. No workstation changes.
C5 native private integration remains separately HOLD.


## H8 // Original Forest residency-aware accounting recovery

Original [resources/live_providers.py](https://github.com/kudokudo1/The-Post-Apollo-Forest-Project/blob/28895aafdddb07cf402f1e75574eea1ee79a516d/raw-import/2026-09-22-transfer/The-Forest/bristlecone/resources/live_providers.py)
(blob 02bb29e3da4df54c5977b3fa277da71936d4d8b6) recognizes
additional demand may differ when weights already reside in memory.
Its 6144 MiB historical floor, CPU-only assumption, and subtraction
of aggregate Ollama resident bytes are NOT recovered as live policy.

H8 adds residency_budget_reference(binding_result, current_profile,
cold=..., warm=...) to I3. The existing exact profile, trial and
summary are reused; no parallel governor, store or provider.
Optional separate cold/warm summaries must match exact model/runtime/
configuration, hardware/boot, measurement scope, accelerator, workload,
reasoning, prompt tokens and thread setting. Distinct baseline and
residency are allowed across campaigns, but not within a campaign.
Reject reused trial IDs and same baseline fingerprint across cold/warm.
The selected increment comes only from the exact current profile,
including baseline fingerprint and residency; no cross-residency
fallback. Other campaign numbers are comparison-only; incomplete or
unknown values remain null. A zero observed increment is not zero
requirement. No assumption warm is always cheaper. Report rounded-up
per-trial observed incremental maxima, never subtract model size,
never construct ResourceRequirement, and never add residency to free RAM.

Caller-supplied current profile does not prove actual residency,
currentness or authenticated source. All outputs stay UNKNOWN_HOLD.
Real baseline attribution, native workload bounds, measured coverage,
independent headroom and operator-approved trial still required.
No R6 source or runtime changes. H7 requires its own independent review
and merge decision; H8 does not depend on its new function.


## Mixed-placement candidate cross-check

`evaluate_calibrated_candidate` consumes the existing exact I3 campaign,
I2 frozen binding and P1 resource request/independent requirement/budget/
availability. Requires an explicitly selected accelerator, exact current
profile including residency and baseline, complete measured host and
accelerator incremental references, positive per-dimension memory margins,
and independent candidate demands not below rounded-up observed increments
plus margins. CPU thread candidate is independently supplied, positive,
and within calibrated configuration. Require explicit candidate budgets;
P1 decides modeled fit without changing model, reasoning or budget.
Availability is caller-supplied net capacity after separate desktop/device
reserves and other commitments. No reuse of historical file sizes,
unknown or changed baseline, no CPU-only inference, no assumed physical
reservation. Actual profile currentness, device identity/placement,
calibration provenance and native admission still independent. No
provider execution, actuator, or changes to fixed local qualification.


## H6/I3 // Explicit frozen-context budget review

The existing mixed-placement candidate evaluator optionally accepts all
three of model_metadata (bounded Ollama show JSON bytes), artifact_digest
(the caller's exact bound model artifact reference), and
kv_payload_budget_mib (positive, explicitly hypothetical KV-only budget).
Partial input, mismatched artifact label, unavailable metadata or context
above the reported maximum refuses. A label match is not authentication.
The H6 estimator evaluates exactly the I2 frozen context, not prompt
length alone or context plus output again. I3 continues to require the
exact calibrated configuration, baseline, workload and independent
host/accelerator demands and margins.

The redacted context review reports logical FP16 payload, full-context
retention scenario, maximum hypothetical context within the stated KV
budget and the original prompt/output settings. The KV calculation is
not added to observed increments or subtracted from physical capacity;
placement and actual cache allocation are unknown. An explicit KV
scenario that exceeds the supplied budget defers an otherwise approved
modeled candidate. A fit never promotes P1 denial/deferral. Preserve
P1's original modeled outcome separately. No automatic context downgrade,
reconfiguration, allocation, live scheduling, or execution authorization.
Legacy candidate calls with no context inputs retain their behavior.
Existing H6 metadata semantics and I3 calibration limitations still apply.

Independent review: four focused regression methods (hybrid exact-context
comparison, one-way deferral, strict input refusal, calibration/demand
preservation). No Runtime, Spirit, CPU++ or fixed First Light changes.

## Retained H14-D observation intake

Following merged #4001, `retained_observation_reference(binding_result,
profile, observation)` accepts its exact calibration_observation projection
from an existing completed resource audit. It reuses I2 matching and I3
MemoryObservation, verifies field types, incremental arithmetic, conditional
kernel peak increment and outward CPU interval rounding. The profile match
is a caller reference only, not evidence that the original audit belongs
to that profile. Inherited kernel peaks and unknown CPU upper bounds remain
unknown. The returned host observation describes the entire retained outer
cgroup, not model-only RAM, and cannot enter summarize as a TrialReference.
No accelerator measurement, terminal result, coverage, requirement or
permission is inferred. Runtime must preserve original audit custody and
independently bind exact profile and terminal evidence before any complete
campaign; no new sampling or monitoring. Four offline regression methods.

## Context-retention uncertainty gate

With explicit H6 budget inputs, the existing calibrated candidate
review now requires both the logical and full-retention FP16 payload
scenarios to fit before retaining a P1 modeled approval. Logical fit
alone is insufficient without verified sliding retention. The report
preserves both outcomes and both maximum-token scenarios; a
`retention_assumption_hold` flag identifies logical-only fit.
Existing P1 denials and deferrals are never promoted; callers without
H6 inputs are unchanged. No context resize, actual demand estimate,
memory release, native authorization or additional monitoring.

## Retained outer audit pressure disposition

R42 introduces an explicit LOCAL_CHERRY_CPU_DEVELOPMENT profile:
valid host pressure is observational, not strict qualification. Use
`retained_audit_reference(binding_result, profile, audit)` to import
the complete H14-D retained-outer evaluation, preserving this label
and its explicitly false pressure-qualified flag. Hosted and strict
local audit shapes remain distinct; their labels are references, not
authentication or independently verified pressure qualification.
The adapter cross-checks the nested diagnostic against the outer
sample count, baseline, sampled and kernel peaks, and CPU delta,
and retains raw interval bounds and host availability minimum.
The older nested-only intake still provides no pressure provenance.
Neither path constructs a successful TrialReference, authenticates
the Runtime original, establishes requirements, or permits inference.
No fresh sample, policy change, or automatic reuse of development
observations as strict campaign evidence.
