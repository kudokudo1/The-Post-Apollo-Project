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


## Revision 4 // R8g exact v2 wire and provider-custody disposition proposal

DOC 2F, source baseline 8025ea7d. Nurse #7670758646 and #7670803728
approve bounded same-child direction and joint contract development,
NOT native admission. #3770/#3775/#3776/#3779/#3783/#3786 are merged;
#3789 exact 1a737ad67b64710ae825b6c8fc9afc4b70d238a0 at inspection
is pending its last graphical workflow. HyperVoice #7671180262
concurs with original correlation / authenticated settlement /
distinct successor readiness. This revision makes #7670852592
reviewable down to wire shapes and identifies the actual missing
producer. No parser, issuer, process launch, network or policy change.

### Version and exact bounded public trial envelope

Keep existing protocol 1, including its exact HELLO {} and one-shot
HOLD behavior. Proposed protocol 2 is explicitly negotiated by the
mounting parent using HELLO {"version":2}, reply
{"protocol":2,"ownerId":...,"sessionId":null,"admission":"HOLD","nextTurnAllowed":false}.
No silent v1 downgrade or fallback after failed negotiation; the
selected version remains fixed for the original child lifetime.
Only fixed public First Light prompts and model/settings in this
initial v2 candidate. Not arbitrary private conversation or reopen.

Reuse actual compact ASCII JSON LF frame {seq,op,data} and
{seq,result}, original seq in 1..1024, strict unique fields,
existing size/depth/lexical validation. All numeric epoch/revision
fields exact non-Boolean JS-safe integers; epoch >0 and strictly
increasing, revision >=0 and exact current canonical value. For the
initial two-turn public trial, expected revisions before append 0
and 2, user revisions 1 and 3, committed revisions 2 and 4.
Exact existing generated forms in B1/B3/First Light:
ownerId, correlation.token: 32 lower hex; sessionId: s_ + 32 lower
hex; operationId: first-light- + 32 lower hex; attemptId: a_ + 32
lower hex. Proposed replyRef and settlementRef: opaque 32 lower-hex
references held by their respective independently reviewed issuer;
they are not signatures, authority tokens or raw journal IDs.
No raw reply text, paths, body hashes, keys or provider diagnostics
in a settlement envelope.

- SUBMIT_BEGIN data: exactly epoch, model, prompt,
  expectedRevision, previousSettlementRef. First turn requires null
  predecessor and revision zero; second requires exact retained
  independently authenticated original settlement and current
  revision. The echoed ref identifies original evidence only. Parent
  checks readiness and current recipient; child independently resolves
  original evidence and fresh admission and reserves full remaining
  budget before the user append. No caller flag or ref lifts HOLD.
  Result PENDING; existing SUBMIT_CANCEL/POLL original cancellation
  latch and no-late-acceptance behavior retained.
- Successful SUBMIT_POLL result: exactly accepted:true, version:2,
  ownerId, sessionId, epoch, correlation:{token}, operationId.
  Parent checks original child/epoch/session and canonicalizes one
  immutable JS correlation object per operation; never rekeys it
  on UI/Cherry detach. HELD/REFUSED/UNKNOWN_HOLD remain fixed strings.
  First session ID comes from original canonical host, never from
  UI. No new session in same-child successor.
- ATTACH, STEP_BEGIN/POLL, TAKE, STOP, WITHDRAW retain their existing
  compact data shape for the exact active original correlation.
  Terminal local TAKE no longer immediately CLOSEs in v2; retain
  original operation and enter TERMINAL_PENDING_SETTLEMENT. Local
  COMMIT is neither a provider outcome nor an audio rearm.
- SETTLE_BEGIN data exactly correlation; original owner thread
  asynchronous reconciliation only, returns PENDING or fixed HOLD.
  SETTLE_POLL data {}; repeated PENDING paced by the existing 500ms
  rule and included in same original deadlines/counters. Positive
  result fields exactly version:2, ownerId, sessionId, epoch,
  correlation, operationId, attemptId, outcome:"COMMITTED",
  committedRevision, replyRef, settlementRef. A positive result
  requires actual original provider evidence AND durable current
  local commit and independent release policy. Missing/mismatched
  evidence is fixed UNKNOWN_HOLD, not a fabricated positive result
  or an empty replyRef. Initial qualification permits only committed
  continuation; STOP/failure/unknown is non-rearming HOLD even when
  exact local abort is recorded. Retain original terminal custody.
- SUCCESSOR_READY data exactly correlation for the original settled
  turn. Result exactly version:2, ownerId, sessionId,
  committedRevision, settlementRef, ready (Boolean). May be true
  only after independently verified exact original settlement and
  full next-turn+cleanup reservation feasibility. Readiness itself
  cannot authorize SEND; recheck currentness, effect permission and
  reserve actual remaining counters before new append/POST. A false
  or unavailable result cannot rearm. No automatic SUBMIT or spawn.
  Parent and child retire only the old per-turn control after this
  accepted original settlement. Explicit new authorized input
  requests a fresh epoch/token/operation/attempt in the same session.
- END suppresses all further SEND and goes through existing original
  STOP/withdrawal/close retirement path. Explicit CLOSE ends the
  child, not a view detach. Reap is separately observed and never
  an independent provider receipt. Fault/expiry retains UNKNOWN_HOLD.
  Cleanup capacity is reserved ahead of time, not renewed on END.

Shared owner consumes parent-authenticated exact original accepted
and settlement events, not arbitrary UI envelopes. It maps current
audio operation token/session/tree to the canonical Runtime
correlation object retained through detach. Only after current
recipient and original committed-reply resolution may it deliver
TURN_RESULT with settled:true; nextTurnAllowed is derived from
separately verified successor readiness and current lease, not from
COMMITTED, or the existence of replyRef. No client-facing raw
settlementRef accepted as an admission grant. UI owns exact lease/
recipient verification and presentation. HyperVoice owns audio
mapping and retirement. Native receipt issuer remains absent.

### Exact candidate frame arithmetic (not an executable policy)

Calculated compact ASCII JSON + LF lengths using seq=1024 and
epoch/revision=9007199254740991, max-length fixed hex fields and
above shapes. These deliberately overstate valid first-trial
revisions. Snapshot text excluded from structural length.

| Request/result | Request bytes | Reply bytes | Pair |
| --- | ---: | ---: | ---: |
| HELLO v2 / HOLD | 47 | 142 | 189 |
| SUBMIT_BEGIN first / PENDING | 170 | 32 | 202 |
| SUBMIT_BEGIN next / PENDING | 222 | 32 | 254 |
| SUBMIT_POLL / accepted | 42 | 291 | 333 |
| SETTLE_BEGIN / PENDING | 101 | 32 | 133 |
| SETTLE_POLL / PENDING | 42 | 32 | 74 |
| SETTLE_POLL / committed | 42 | 480 | 522 |
| SUCCESSOR_READY / ready | 104 | 231 | 335 |
| TAKE / terminal (empty text structural) | 93 | 263 | 356 |
| CLOSE / UNKNOWN_HOLD | 36 | 37 | 73 |

The earlier 512-byte structural allowance does NOT cover the positive
settlement pair: reserve its extra 10 bytes. With candidate 32 DELTAs,
256 UTF-8 reply bytes, 65s complete turn deadline, 36 normal frame
opportunities (108 STEP/TAKE commands), 130 repeated PENDING polls
across submission, advancement and settlement, 5 initial commands,
7 priority commands, 3 settlement/readiness commands, and at most
37 cumulative text snapshots escaped at 6x, the analytic ceiling is
253*512 + 37*256*6 + 10 = 186378 bytes per turn, before any unreviewed
extra traffic. The proposed 210000 bytes/300 actions/65s per turn
leaves 23622 bytes and 47 actions; two turns plus session retirement
32768 bytes/32 actions/15s consume 452768 bytes/632 actions/145s.
All current caps retained. This is conditional on EXACT bounded
schedule, no duplicate settlement query or unpaced poll, bounded
receipt sizes and snapshot profile; requires actual codec/scheduler
regressions after agreement. No new positive receipt or cap change
is implemented here. No assumption that 65s is sufficient for a
real model: that is an unqualified planning allocation.

### Real provider settlement is the remaining architectural gate

Source audit at 8025ea7d:

- first_light_delivery.py OriginalTurnLocalEvidence pairs the
  accepted correlation with exact LocalCommitReference; this is
  the local component only. B3 COMMITTED and B4f/B4g outbox do not
  prove independent provider/dispatch/resource custody.
- heart_resource_custody_h2.py ResourceCustody is an in-process
  reference fixture. status explicitly sets physical_resources_released,
  source_authenticated, terminal_verified and safe_to_start_inference
  false. REFERENCE_RELEASED cannot mint settlementRef.
- tests/forest/h14d_runtime_sequence.py check_sequence requires
  exact original process, exit_status=0, original outer populated=0
  and tasks=0, ordered terminal/final/disposal within the 60s no-model
  witness. finish_join derives the final empty scope from retained
  observations; it is offline, not actual OS or provider proof.
- services/connections/forest/ForestC5TerminalReceiptPreflight.py
  verify_unenrolled_terminal_receipt accepts caller-supplied pins
  for signature consistency ONLY. TerminalOutcomeAuthenticated and
  C5 revocation settlement remain false. ForestC5AuthorityBoundary.py
  lookup_terminal_outcome, settle_terminal_receipt and
  authorize_release_committed_reply deny; no enrolled issuer.
  Protected C5 is not being reopened by this public trial.
- H13 candidate 180s whole-provider envelope allocates 30s startup,
  <=120s transport, 30s terminal/accounting. The existing 60s
  H14-D no-model witness cannot be reused as real model qualification.

**Same Runtime child is not the same provider process.** An empty
original provider cgroup is incompatible with keeping a resident
Ollama process in it. Native continuation needs a separate decision:
(A) retain canonical Runtime child/session while each explicitly
admitted user turn uses its own independently qualified provider
custody and final empty-scope settlement, no automatic launch or
retry; or (B) retain an independently isolated resident Ollama
provider and separately implement/qualify exact per-request quiescence,
post-terminal resident resource accounting, no overlapping work,
and final empty-scope retirement. Existing H14-D empty-scope evidence
cannot establish B. Neither route is presently qualified. Under A,
the old 30s startup + 30s terminal planning allowances within each
65s turn leave only 5s for transport and other turn work, so the
two-turn profile is not a demonstrated feasible execution budget.
Do not silently shrink startup/cleanup or assume first-light
success. Prioritize one real independently qualified public turn
under reviewed H13 before claiming two-turn feasibility; continue
bounded R8 code development independently.

### Concrete review requested

Sole Nurse: disposition exact v2 shapes, opaque reference issuer/
resolver boundaries and candidate size/pacing profile; select
provider-custody route A or separately qualify B, and preserve
single-turn qualification priority. UI/HyperVoice: review accepted/
settled/readiness mapping and exact recipient/opaque reply resolution.
Runtime owns existing parent/child/host changes after reconciliation;
no duplicate sender or store. Manifest GET scope spent, no retry
or artifact acquisition; a different evidence route requires separate
review. Native inference, protected/production and Stage1 HOLD.


## Revision 5 // R10a selected first-turn provider lifetime

Sole Nurse #7671762727 selects route A as qualification/design:
one independently qualified public provider scope per explicit
original turn; canonical Runtime session remains separate.
Resident route B deferred. This is not actual acquisition, launch,
native admission, model calibration or workstation authority.
First-turn qualification must not depend on successful two-turn
v2 execution. R9 continues held independently.

### Original provider and child clocks are distinct

Retain existing candidate H13 whole-provider 180s envelope,
30s startup / at most 120s transport / 30s terminal accounting.
Do not substitute the H14-D 60s no-model lifetime or the R8 65s
candidate turn allocation. A 180s provider envelope and a 180s
Runtime child lifetime are separate monotonic deadlines, not a
shared automatically renewable timer.

Proposed order, pending actual authority/runner/observer review:
independent custodian creates and pins original empty provider
scope and baseline before approved startup; captures P0 from the
actual provider launch in the same authoritative monotonic clock
domain. Provider startup readiness must be observed by P0+30s
with exact loaded artifact, immutable runner, preventive limits,
no foreign workload and original scope identity. Do not infer
readiness from an HTTP socket or process name.

Runtime owner may attach the original child to that exact
independent attempt only through separately reviewed admission
and custody handoff. Child C0 is its actual Pipe clock origin,
not a provider start timestamp. No caller-supplied time or
mutable QML field qualifies the provider. Original B2 absolute
deadline must be no later than all of:
  - original stage time + existing 120s ceiling;
  - original provider P0 + 150s (preserve 30s terminal interval);
  - original child C0 + 170s (preserve R8e local 10s retirement);
  - any earlier independently enforced permit/dispatch deadline.
If the exact remaining approved turn allocation plus terminal
accounting cannot fit both lifetimes, refuse before append/POST.
No extension at connect, poll, STOP, local COMMIT or detach.

Provider startup before child construction may preserve child
transport capacity, but does not extend the provider clock.
The initial single-turn proof must explicitly account for actual
startup/handshake/journal/reservation/HTTP/terminal durations;
120s is a ceiling, not a guaranteed usable interval. Parent
startup and frame limits remain independent. Do not let the
child's local reaping destroy the independent provider custody.
On child crash/timeout/STOP, external custodian retains exact
provider identity and original effect fence, independently
terminates/observes descendants and final retained empty scope,
and accounts after terminal before disposal. Unknown stays held
even if the journal shows COMMITTED or the UI shows closed.
No automatic restart, retry, successor or physical-resource
release based on local state.

### First-turn exact sequence and blockers

1. Resolve the exact manifest predicate: R10a separate metadata
   route proposed in tests/forest/FIRST_LIGHT_MANIFEST_EVIDENCE.md.
   Previous diagnostic spent. No retrieval approval here.
2. Review narrow descriptor rule on exact pinned evidence, then
   separately approve acquisition/staging of exact pinned blobs,
   runtime archive and verified executable layout; immutable
   runner and independent observer selection remain unresolved.
3. Qualify effective original provider scope, artifact/runtime/
   placement and finite resource controls, independent original
   process/descendant custody and retained terminal accounting.
   H14-D offline sequence is not a real model observer or grant.
4. Independently authorize one exact fixed public B2 request,
   with original session/operation/attempt/model/settings/claim
   and recipient, real pre-POST deadline and preventive effect
   fence. No caller booleans or fixture reference result accepted.
5. Verify one actual request, exact canonical terminal reply,
   original provider termination, final empty scope and separately
   authenticated settlement. Keep local commit distinct from
   provider/effect outcome. No second turn authorized by that pass.
6. Reconcile observed timings against actual lifetime and resource
   budgets before selecting a real multi-turn profile. Retain the
   same canonical session owner independently of later provider
   scopes; each successor requires a new explicit admission and
   independently qualified original provider scope.

R10a is a concrete qualification proposal only. No executable
adapter, provider launcher, observer, admission or positive
settlement issuer is added; no native operation authorized.
