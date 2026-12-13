# Runtime H13 // Native enforcement intake

DOC2F Runtime, Forest Integration; development ACTIVE, native/production HOLD.
H9 owner agreement and Heart succession #2161 comments 7168380016,
7168891934; current source main dcf22ace4872fab3e408051650980483dbe52e7c.
This document specifies an evidence and decision contract, not an approved
native runner, implementation authority, or a workstation procedure.

## Actual execution seam and gaps

B3 turn_bridge_b3.py c5dbbc29 checks current context and STOP, reserves
a durable attempt, then calls its streamer. The generator is lazy:
construction of the iterator does not send a request. B2
ollama_chat_transport.py db572336 serializes model/messages/stream and
options.num_ctx/num_predict, connects to loopback, then calls
HTTPConnection.request("POST", "/api/chat", body=payload, ...). That
call is the first possible prompt-bearing network effect. The current
loopback restriction is not authentication, runner exclusivity, or an
exact model digest check. B2 STARTED is a validated HTTP response, not
runner placement. B2 COMPLETE is a response marker, not physical idle.
B3/R3 local commit/cleanup and socket shutdown do not prove provider
quiescence, external settlement, or released memory.

H1 TransportSettings digest binds the existing B2 subset, not all
effective native settings. H11 AttemptRef adds exact I2 ModelBinding
and H1 TransportSettings to task/turn/operation/attempt. Retain this
reference; do not silently broaden H1 digest meaning or reconstruct
from a mutable model tag. No native settings or admission inferred from
the R6 synthetic child.

## Proposed H13 decision and evidence sequence

1. H12 read-only intake first: existing Heart observers, exact service
   identity, installed artifacts, current load/pressure and device mapping.
   No guessed PID/FD or privilege escalation. An existing Ollama service
   cgroup and API inventory do not establish which runner handled a
   particular operation. Missing observation or stale scope is HOLD.
2. Choose exactly one reviewed execution path, placement and host.
   Either existing B2 conversation or existing P2B benchmark, not both
   for the same attempt. A proposed public Granite3.3:2b 2048/32 workload
   is not a selected installed artifact or authority. Shared service
   requires independently established exclusivity throughout admission
   to terminal accounting. A local mutex, no model in ollama ps, and
   one client socket do not exclude other clients. If exclusivity
   cannot be established, HOLD; a separately approved isolated
   disposable host/runner is an alternative proposal, not a fallback.
3. Freeze the owner-side manifest: exact TaskContext/operation/attempt,
   I2 binding (artifact, adapter, runtime instance/version/release),
   H1 settings, fixed public workload byte commitment, serialized
   request digest, requested context/output/thread/device/think/retention
   policy, independently evidenced effective constraints, clock domain,
   provider/runner lifetime, exclusivity lifetime and one-use admission
   bound to current Heart demand/budget/availability. No default
   assumption for an unsupported field. Any additional native settings
   require versioned owner agreement rather than changing H1 semantics.
4. Before body assembly and before request, independently recheck
   Security authority at each relevant effect boundary (read vs
   release), current original TaskContext and admitted attempt, immutable
   payload and recipient, current capacity and exclusivity. Protected
   use remains denied; the public trial needs explicit operator approval.
   Admission, one-use effect fencing and final pre-send ordering must be
   specified with Security. A boolean callback or an earlier read-only
   snapshot is not a protected fence. Refusal before send must not
   imply no effect from a preceding reservation. No automatic resend.
5. During one admitted attempt: bind actual runner/process lifetime
   (not PID alone) and request/attempt to exact loaded artifact and
   effective context/output/placement/limits. Provider accepted options,
   service cgroup ceiling and model tag are not evidence of effective
   runner behavior; CPU quota is time, not thread count, and host
   memory cgroup limits do not establish a GPU VRAM ceiling. Actual
   effective context/template token accounting, device attribution,
   thread policy and keepalive behavior need supported independent
   witnesses; missing one required witness prevents acceptance. Reuse
   Heart's same-domain bounded baseline/peak/post observations; no new
   background collector or shared-service mutation.
6. Terminal: separately reconcile B3 local outcome (B4d), transport
   result, attributable provider terminal and independent runner
   quiescence/no outstanding work, current H11 resource accounting and
   Security settlement. Do not equate socket EOF, STOP acknowledgement,
   HTTP done, local COMMITTED, no displayed resident model or old
   PID disappearance with all of these. Unknown stays fenced and
   conflicting admission blocked, no retry/unload/restart. Retained
   shared weights may stay only under independently current accounting;
   do not add resident bytes to available capacity.

## Revision 1 // Heart owner correction

Heart #7169431384 requests preventive enforcement, not retrospective
confirmation. The prospective integrated conversation route is B2 via
B3/R3 with the existing H11 reference. P2B is a separate timing experiment
which currently bypasses B3/H11; it must not be presented as the integrated
route or reuse its attempt. No route is currently authorized to execute.

Three distinct evidence objects must be agreed before executable scope:

- Requested immutable native manifest: versioned canonical commitment
  separate from H1's existing config digest. Bind exact original H11
  attempt, installed artifact and runtime release/instance, selected
  placement, fixed public workload/serialized payload commitment,
  requested options/limits and exclusive execution lifetime before claim
  and possible send. The future claim/settlement owner must retain this
  original commitment durably across loss/restart, not reconstruct it
  from a mutable tag, provider PID, later settings or current label.
  No persistence or new schema authorized by this document.
- Independently established preventive envelope: actual enforceable
  pre-send resource ceilings, placement, exclusion of competing clients,
  original process lifetime and current capacity/authority. Requested
  options alone, API success and measurements collected after send cannot
  qualify this envelope. Failure or unknown before send remains HOLD.
  Preserve existing H1 ZERO_DEMAND_UNESTABLISHED refusal. A CPU-only route
  cannot use guessed zero accelerator demand or dummy positive values;
  independent no-accelerator proof and a separately coordinated H1
  revision would be required.
- During-run observation: independently attributable effective runner
  settings, placement, process lifetime, actual context/template usage and
  bounded baseline/peak/post evidence tied to that original commitment.
  Evidence of a mismatch after dispatch is not a preventive control.
  Fence the original effect, refuse further admission, retain custody;
  do not infer rollback, retry, or alter a shared provider. Provider
  replacement invalidates new dispatch and cannot replace original
  terminal evidence. Terminal/quiescence and accounting must independently
  reference the original attempt and immutable manifest even after loss;
  missing original evidence remains UNKNOWN_HOLD.

H14 needs supported conservative incremental RAM/VRAM/CPU demand
including overhead and a safety margin for the exact artifact/runtime/
placement. Disk size, hypothetical KV arithmetic, a stale free-memory
snapshot and unmatched observed peaks cannot establish a bound.
Qualification on another approved host is a separate option only.

## Required review and negative acceptance matrix

- Wrong artifact, runtime generation, model label, config, workload,
  principal/Tree/task, operation/attempt, or current recipient: refuse.
- Stale/unknown demand, scope, capacity, clock, effective settings,
  unproved exclusivity or different runner/device: HOLD.
- Second concurrent client/request, provider replacement, lost runner
  identity, settings drift: refuse further dispatch and preserve
  ambiguous original effect, no inferred terminal.
- STOP before dispatch, STOP after dispatch, HTTP failure before
  response, lost completion after local commit, provider idle unknown:
  keep separate local/transport/provider/settlement evidence, no retry.
- Bounded observation coverage and exact post-terminal accounting;
  a missed peak is not a proven bound. Positive native acceptance only
  for the selected manifest and authorized attempt, never global
  admission or protected release.

Heart owns H12/H14 capacity and demand, H15 calibration evidence;
Runtime owns effective enforcement, exclusive dispatch and terminal
correlation; Security owns independent authority/effect/settlement;
Mind owns context assembly and source eligibility. Nurse2F approves
exact scope and verifies evidence independently. Operator approves
exact host, manifest and trial before any actual model execution or
configuration action. No source changes to B2/B3/H1/H2, no process
start, pull, service restart, model unload, native execution, new
daemon or store. R7b scope review remains independent.

## Revision 2 // Hosted First Light feasibility disposition

Nurse #2161 comment 7670051389 accepts the CPU-only disposable hosted
route as planning, not execution. Runtime proposal 7669912407 remains
subject to revision and exact review. Baseline ec2cb7f7. **No presently
qualified runner/artifact/observer combination is established.** Do not
treat this checklist or a future metadata-only pass as native admission.

### Actual historical evidence and feasibility limits

- Stage1 run 46039275672, job 140642552500, original raw log:
  ubuntu-24.04, image version 20261122.23.1, provisioner 20261111.635.
  Fixed verifier ended STAGE1_HOLD BLOB_DESCRIPTOR. The earlier run
  46027506290 ended INHERITED_FD. Both original intents are SPENT;
  neither materialized a verified executable/provider installation.
  Image version is historical, not an immutable image digest or future
  runner selection. Exact manifest descriptor predicate remains unknown.
- Existing Stage1 job verifies a raw manifest hash before descriptor
  parsing, and hashes archive members in a bounded spool instead of
  materializing a runnable installation. Its manual workflow uses
  ubuntu-24.04 and checks exact reviewed source SHA. Neither that label,
  revision check nor passing offline FD tests authenticates a native
  container, proves effective device policy, or grants a new acquisition.
- GitHub's hosted runner reference advertises 4 CPUs, 16 GB RAM, 14 GB
  storage for standard public Linux x64. Its runner documentation locates
  the actual image version in each job's setup log. A runner label is not
  a selected immutable image or measured available capacity.
  https://docs.github.com/en/actions/reference/runners/github-hosted-runners
  https://docs.github.com/en/actions/concepts/runners/github-hosted-runners
- Docker exposes memory/swap, CPU quota/affinity and PID limits; these
  are candidate configuration mechanisms, not proof of actual controls.
  Default containers need not have finite limits. Read effective
  original cgroup-v2 ancestry, not just requested configuration.
  https://docs.docker.com/engine/containers/resource_constraints
  https://docs.docker.com/reference/cli/docker/container/run
  https://docs.docker.com/engine/containers/runmetrics/
  H14D_ISOLATION_EVIDENCE.md additionally requires independently
  reviewed effective device-policy semantics, inherited attachment and
  mutation prevention, observer visibility and original scope pinning.
  No eligible exact observer or device-policy profile has been shown.

### Ordered preflight / refusal checklist

These are evidence requirements, not executable instructions. Every row
must pass for the exact original attempt; a missing or unknown value is
HOLD. No probing actual hosts, acquisition, launch or privilege change
is authorized by this revision.

| Stage | Required original evidence | Current disposition |
| --- | --- | --- |
| Source and scope | Exact reviewed integrated commit and dependencies; approved single operator attempt, independent custodian and recipient; fresh hosted x64 Ubuntu VM only, no workstation/self-hosted fallback | Source path exists; actual attempt unapproved |
| Runner | Immutable selected image/root filesystem digest and provenance, actual boot/kernel/container runtime identity, independent observer capability with exact policy and visibility | Unknown; historical image version insufficient |
| Model | Raw granite3.3:2b manifest SHA-256 07bd1f170855240f9e162bf54ea494a8bc1c73d8cbd1365d7fccbeb7d2504947; all referenced config/layer bytes and sizes; immutable verified staged layout | Candidate pin only; exact descriptor refusal unresolved |
| Runtime | Ollama v0.32.14 archive SHA-256 c620917a71e146ab3a7f893084f066069c4c65d144ef8379a91c3cbe8b27de8f; independently verified extracted executables, runners and libraries; actual loaded artifact association | Candidate pin only; no runnable staged install |
| Storage | Account for archive 1421191399 bytes, model cap 1560000000, extraction cap 6 GiB, proposed scratch 256 MiB and reserve 2 GiB simultaneously where applicable, plus image/runtime/observer overhead; measure actual charge domain and free space | Conservative combined base 11839561447 bytes (about 11.03 GiB) before additional overhead; actual free space unknown |
| Host capacity | Fresh MemAvailable at least 10240 MiB and at least 4096 MiB remaining after proposed 6 GiB cap, accounting for extra overhead and independent effective ancestor headroom/pressure; no inferred physical memory release | Advertised host size is not availability |
| Preventive limits | Original provider and all descendants in same finite domain: memory.max 6442450944, memory.swap.max 0, cpu.max 200000/100000, exactly two allowed CPUs, pids.max 128; read effective ancestors and prevent escape/mutation | Candidate ceilings only |
| Device/network/FD isolation | Known reviewed effective device policy including inherited controls, no accelerator access or retained/transferred device FDs, CPU-only actual placement, isolated loopback only, nonroot/no capabilities/no-new-privileges, no host credentials or alternate provider, bounded owned scratch and read-only inputs | Effective policy, observer and continuous prevention unqualified |
| Original startup | Pin original process/start/boot/scope and immutable provider identity before progression; independent resource and isolation evidence, actual monotonic clock, no substitution; no-model H14-D deadline remains unchanged | No actual startup witness |
| Original SEND | B3 exact reserved operation/attempt and immutable B2 public Reply with READY. request, 2048/32; one-use independently verified admission, current recipient and preventive controls before POST | B2/B3 code exists; native admission remains unconditional HOLD |
| Full lifetime | Candidate 180s whole-provider lifetime (30s startup / <=120s transport / 30s terminal/accounting), exact original clock and earlier B2 deadline, independently enforceable scope termination; proposed <=361 samples at 500ms nominal cadence, <=1s gap/duration | Model profile not yet selected or qualified; no-model 60s/121 samples unchanged |
| Terminal | Actual original response or original STOP/failure, provider terminal, no outstanding descendants/work, later original resource accounting and independent settlement; retain scope through final accounting before disposal | HTTP/local commit/reap only; actual settlement unavailable |

The storage sum is a planning floor for simultaneous allocations, not
measured use, and must not double-credit compressed/decompressed or
shared image storage. Refuse inadequate capacity rather than delete
unrelated runner files. No demand bound inferred from disk size.
The original model-specific lifetime profile, H15 CPU-only applicability
and independently retained H11 claim still require separate reviewed
implementation and evidence. Earlier H13c B2 deadline only shortens
transport; it cannot enforce the enclosing provider lifetime.

### Decision for next development

No eligible route has been demonstrated by the available records.
This is insufficient evidence, not proof that hosted qualification is
impossible. A future separately reviewed read-only feasibility scope
would need to identify exact runner/image/runtime and observer support,
then resolve the original pinned manifest predicate without schema
relaxation by guess. It must not reuse the spent Stage1 grants or create
a new model runner by default. If immutable artifact access or
independent effective policy evidence cannot be established, stop this
route and return a specific refusal to the Nurse. No automatic fallback
to the workstation, shared service, broader artifact source or weaker
isolation. A hosted pass would qualify only that exact hosted attempt,
not the Fedora workstation or ordinary native session admission.


## Revision 3 // Fixed first-light response wire budget (candidate)

Nurse #7670163621 requests aggregate action/byte reconciliation for
#3741. Review exact merged polling head ec6b780c and its matching
Python/JS limits: 1024 actions, 512000 combined bytes, 180s lifetime,
500ms repeated pending polling, 5s pending reply deadline. The
previous 256-action limit is superseded only for this transport.

The existing unrestricted B2/B3 output limit does not establish a
successful wire-budget bound: 32 predicted tokens is not a guarantee
of at most 32 nonempty DELTA packets; B3 permits up to 16000 UTF-8
bytes and replacement snapshots repeat accumulated text. A hostile
or unusually fragmented response can exhaust the protocol allowance
before a normal terminal reply even when every individual frame fits.

Proposed restricted profile for the exact public first-light workload
only: at most 64 nonempty DELTAs, at most 512 cumulative UTF-8 reply
bytes, no NUL or invalid UTF-8. This is a refusal boundary before
B3 commits, not text truncation, a tokenizer limit, a model demand
estimate, or a general Forest conversation setting. Preserve original
stream closure on refusal and no automatic retry. Existing fixture
continuation and generic B2 behavior unchanged.

Conservative single-operation budget assuming the exact current
parent schedule and accepted frame shapes:

- HELLO/OBSERVE/SUBMIT_BEGIN/initial SUBMIT_POLL/ATTACH: 5 actions.
- REQUESTED/RESERVED/STARTED/64 DELTAs/terminal: at most 68 internal
  frames, each at most STEP_BEGIN, initial STEP_POLL and TAKE:
  204 actions.
- Repeated responsive PENDING polls: at most 360 over 180 seconds
  at 500ms pacing, plus bounded exceptions for priority control.
- STOP, withdrawal, CLOSE and priority bypass/early cancellation:
  conservatively reserve 7 additional actions, yielding 576 actions.
- Conservative per action+reply structural overhead allowance: 512
  bytes for the fixed short public prompt/model, opaque 32-hex token,
  safe integer fields, exact compact envelope/status shapes and LF.
  No arbitrary large metadata is included in this scope.
- At most 69 cumulative text-bearing snapshots (68 frame opportunities
  plus one conservative extra), each <=512 UTF-8 bytes and at most
  6x ASCII JSON escaping expansion. Worst-case arithmetic:
  576*512 + 69*512*6 = 506880 bytes, below 512000 by 5120 bytes.
  Each individual frame also fits the existing cap.

This is a conservative analytic candidate for the fixed single
operation, not measured throughput or a proof of native success.
Unexpected extra traffic, malformed output, deadline exhaustion or
an oversized response remains HOLD. Native admission remains
unconditional HOLD and actual provider settlement is unavailable.
Do not generalize the 512-byte profile to ordinary user conversations.
A broader native chat contract needs its own explicit framing/byte
budget (e.g. bounded incremental delivery rather than repeated full
snapshots), independent review and corresponding integration tests.
No cap increase or new sender is proposed here.
