# First Light FL5 // owner-worker delivery seam

Nurse #2161 7217350418, Spirit #3037 7217426821, UI2 #3037 7217404872.
Development-only fixed-public disposable trial; no native recipient,
execution authorization or installed UI connection. FL4 may integrate
independently; this uses the unchanged FL3 host method contract.

The existing host is created and consumed by one owner worker in
FirstLightDelivery. No iterator, raw frame or raw original ID is handed
to a view. Worker methods submit(view, prompt), advance(), owner_outcome()
and close() reject foreign-thread access and reentry. Observe view
changes independently with observe_view(view or None); an opaque
incarnation object is local correlation only, not an identity or grant.
One original view is pinned when submitted; any change withdraws it
irreversibly for that trial, including A-B-A. No replacement attachment.
Owner must observe every transition; take(view) checks at dequeue and
consumes one latest immutable replacement snapshot. A receiver must
still discard after view change before render; local take is not ACK.
No user callback under lock. Queue bounded to one snapshot, full text
bounded to B1 MAX_BODY UTF-8 bytes, separate increasing sequence may
skip intermediate updates. No raw errors, provider diagnostics or IDs.
No claim of authenticated or atomic cross-process egress.

Status: PREPARED, LOCAL_RESERVED, GENERATING, STOP_REQUESTED,
LOCAL_COMMITTED, UNKNOWN_HOLD. Native admission always false.
No explicit safe-refusal receipt yet: setup/dispatch uncertainty stays
UNKNOWN_HOLD, never auto-retry or clear draft from absence of reservation.
Local commit displayed only after R3 terminal, worker exhaustion and
original journal local outcome plus exact accumulated text. On unknown
the disposable terminal snapshot discards provisional text; no personal
retention/destruction policy. request_stop(view) resolves original local
operation and attempt internally; STOP_LATCHED is request observation
only, not provider terminal. Withdrawal clears queued output but does
not stop the original worker. Owner can still inspect local outcome.
The original host run_internal() remains an internal worker-only API;
the delivery wrapper does not export it. Direct misuse of that generator
outside the wrapper is not prevented by this slice.

UI1/UI2: use this actual local producer in bounded integration tests;
existing composer/feed, one original response row, independent current
menu/view/Tree/Loader observation, no raw IDs and no native SEND unlock.
Coalesced sequence requires monotonic advance, not contiguous delivery.
Do not turn local reservation into native admission or local commit into
provider quiescence. No native wire or actual source/recipient selected.

Heart/Spirit: actual source, POST fence, capacity, independent recipient
and durable original effect/terminal custody remain external requirements.
No qualified provider, actual model invocation, permission, retry,
scheduler, new store or installed host. Existing B3 workflow exercises
this implementation with actual B2 to an ephemeral fake HTTP peer.


## FL7 // test-only serialization/control seam

Nurse #2161 7218321562. Delivery now checks the original Thread object
rather than recyclable numeric identity, aligned with FL6. Existing host
and delivery methods remain unchanged. Combined B3/host/delivery CI is
required against integrated FL4/5/6.

UI1/UI2 disposable child: launch only
`python3 tests/forest/first_light_delivery_child.py` from repo checkout.
No arguments, no actual Ollama, no native launcher. It owns the real
FirstLightDelivery on the child thread and a fixed fake loopback B2
peer emitting RE + ADY. One JSON line command, one JSON line reply,
synchronous request/reply, <=512-byte input and <=64 commands per child.
Use an asynchronous parent process adapter; never block the GUI thread.
No automatic retry. The test child is not a native streaming scheduler
and cannot accept STOP during a blocked STEP; actual native control
must be independently available. Close or EOF disposes the test journal,
not evidence of native settlement.

Commands (exact keys):
- {"op":"OBSERVE","epoch":1,"visible":true}: actual independent view
  incarnation, increasing positive integer (<=2147483647), fresh epoch
  for every close/open/Tree/Loader replacement, including invisible.
- {"op":"SUBMIT","epoch":1,"prompt":"Reply with READY."}: fixed exact
  prompt only; ok means command handled, NOT native admission.
- {"op":"STEP"}: owner advances one internal frame, no raw frame returned.
- {"op":"TAKE","epoch":1}: one latest snapshot or null, plus original
  epoch; snapshot fields sequence/status/text/local_outcome/provisional/
  native_admitted (always false). No raw original IDs.
- {"op":"STOP","epoch":1}: contextual original STOP acknowledgement.
- {"op":"OUTCOME"}: owner local status/outcome only, no body.
- {"op":"CLOSE"}: owner closes test lifetime; no provider settlement.
  Refused command returns {"ok":false,"error":"COMMAND_REFUSED"}.

Parent must pin its own observed epoch at command issue, compare returned
epoch against the independently current GUI view immediately before
render, discard queued old data on withdrawal (even after TAKE), and
never reattach original on A-B-A. No callback from child establishes
currentness or grant. Keep one child/original trial, no new submit after
withdrawal or terminal; no persistent history. UI1 owns native test mount
and actual epoch observation; UI2 owns typed bounded snapshot/render
validation, same-row response and scroll, no draft clear from native false.
Existing installed SEND remains locked; no R6 relabel or new production
wire. Native admission/recipient/source/capacity/crash custody unresolved.


## FL8 // independent disposable control during a pending step

Existing FL7 commands remain compatible. The same test child owns the
same FirstLightDelivery on a dedicated single original worker thread.
Optional {"op":"STEP_BEGIN"} queues one advance and immediately returns
{"ok":true}; {"op":"STEP_POLL"} returns {"ok":true,"done":false/true}.
Until the pending step is polled complete, refuse another STEP,
STEP_BEGIN, SUBMIT, OUTCOME or CLOSE. OBSERVE, TAKE and contextual STOP
remain available on the control thread, including while B2 blocks on
response I/O. No additional queue, worker replacement or auto-retry.
STEP remains synchronous for existing UI test sequences. Do not use
STEP for an interruptible native action; this is not a native scheduler.

On EOF the disposable child waits for original step completion (B2
existing finite transport deadline) and closes on its owner thread;
no inferred cancellation/release, no detached owner replacement.
Parent still independently fences every view transition and render.
No actual provider, source/recipient authority or crash-resistant custody.
Regression uses the actual owner control and B2 loopback fake peer
with deliberately blocked response, independent original STOP, local
ABORTED/UNKNOWN_HOLD before peer release, one POST. Socket interruption
does not establish real provider quiescence or resource settlement.


## Real local P0 owner seam (source only; execution HOLD)

Nurse #2161 7226638507, Runtime #7226719916, UI2 #7226727949.
The existing single-input B1/M2/B3/R3 owner and latest-snapshot mailbox
are factored into private shared bases, with the unchanged fixed test
host retaining false native admission. RealLocalTrialHost has no injected
test transport; its actual transport method uses B2 stream_chat with the
original prepared request from #3143. No default shared provider endpoint;
the future reviewed owner must supply a private local provider endpoint.
The first candidate model/prompt/settings remain fixed as above, not
qualified or approved. There is no callable grant, UI flag or environment
override: stage/submit and the actual B2 invocation fail closed until
the H9/H13 original admission implementation exists. No fake native
admission can be projected to the real feed.

Owner-worker interface: RealLocalDelivery(endpoint=None), observe(epoch)
for every new positive safe-integer view (strictly increasing), observe(None)
on disappearance; submit(model, exact_prompt, epoch) returns HELD or
REFUSED now, no attach or draft consumption. The future accepted route
uses the same single-input journal and R3 iterator; advance() is worker
only and can block, never GUI thread. take(epoch) returns the existing
TrialSnapshot six-field shape, only for current view; stop(epoch) is
original contextual STOP; withdraw(epoch) requests original STOP then
retires output, without promising provider settlement. close() is worker
only. No new process, timer, sender wire or persistent store; future
independent IPC/lifetime adapter and native-admission snapshot witness
are still required. Source-only tests prove current HOLD before journal
or transport and stale epoch refusal; existing fixture regressions prove
unchanged offline lifecycle. No test claims real model invocation or
native admission; do not activate by replacing the hold with a boolean.


### Typed original correlation bridge

RealLocalRequestBridge is the Runtime-owned in-process translation for
UI1 ForestLocalRequestOwner and UI2 LocalConversationPresentation. Worker
submit(model,prompt,epoch) returns HELD/REFUSED/UNKNOWN_HOLD or, only after
original worker acceptance, {accepted:true,correlation:{token}}. The
single lifetime never rearms on refusal or uncertainty. No native effect
is enabled. Observe new view before submit and retire old before observing
replacement. attach(correlation) is an explicit post-UI-attachment ACK;
take(correlation) returns null until attach, otherwise original epoch,
correlation and six-field snapshot, coalesced in the existing mailbox.
stop/withdraw(correlation) return booleans, not provider settlement. STOP
fences further provisional output, preserves original terminal outcome.
The actual RealLocalDelivery still suppresses unadmitted native output.
The future IPC owner must preserve one canonical JS correlation object,
enforce byte bounds before decode and never derive admission from token
or snapshot. No IPC/process launcher or host containment in this change.
No inference, fake reply, new persistent store or grant. Tests use actual
held host and a separate mocked translation-only control case.


### Real owner child stdio (P0)

`scripts/forest/real_local_runtime_stdio.py` is the actual
RealLocalRequestBridge in a separate Python child, no fake HTTP peer.
Fixed interpreter and script, no argv configuration or default endpoint.
Current child cannot dispatch: no native authority/endpoint supplied.
Parent owns exact process and exit, not a shared service. No auto-start.

One ASCII JSON line per request: {seq,op,data}, contiguous seq 1..256.
Reply {seq,result}. Exact keys, no duplicate/prototype keys, depth <=4
before JSON, no nonfinite/fraction numbers, 32768 input and 100000 output
bytes including LF, 512000 total, 180s absolute child lifetime, 5s partial
frame/write. User Unicode encoded as JSON escapes; validated exact UTF8
4096 prompt and 256 model byte bounds. No raw stderr, no replay after bad
frame. Request names OBSERVE(epoch or null), SUBMIT_BEGIN(epoch,model,
prompt), SUBMIT_POLL(), ATTACH(correlation), TAKE(correlation),
STOP(correlation), WITHDRAW(correlation), STEP_BEGIN(), STEP_POLL(),
CLOSE(). BEGIN returns PENDING, POLL returns PENDING or original result;
no queued second operation. ATTACH only after actual UI acceptance;
STEP only after attachment, control STOP/TAKE remain independent of
an outstanding STEP. CLOSE requires no pending action. EOF/malformed/
uncertain loss is not a clean close. Parent must independently enforce
preallocation limits, deadline, process identity and reaping; current
child is not a provider isolation mechanism. UI1 should bind this
asynchronously in existing composer, keep draft until accepted and
canonicalize the original token object; no blocking QML wait. Future
admitted path still needs provider scope and original authority, bounded
native snapshots, full lifetime cleanup, and real STOP qualification.
No real inference, shared service changes, or workstation execution.

### Pending SEND cancellation (Cherry integration)

While SUBMIT_BEGIN remains outstanding, SUBMIT_CANCEL(epoch) on the
control thread returns CANCEL_REQUESTED for the exact original epoch
(or REFUSED for foreign/no pending submission). This is a sticky local
cancellation latch, not STOP_LATCHED, a provider receipt or permission.
The parent must suppress acceptance/render and retain the exact draft
immediately on its cancellation gesture, including a crossing reply.
Continue SUBMIT_POLL: PENDING until original submit and owner-thread
close finish; then UNKNOWN_HOLD and child exits. No attachment or STEP
is allowed during this retirement. A late acceptance never escapes
through the poll after the latch. Reap the exact child; on timeout or
loss retain UNKNOWN_HOLD, no automatic retry, no claim of provider
quiescence. This does not interrupt arbitrary blocked preflight itself:
parent deadlines and future native provider containment still required.
After acceptance has already been polled, use original correlation STOP
or WITHDRAW instead. Same child and original worker; no new sender.


## Continuous native owner — candidate contract for joint disposition

DOC 2F, coordination #2161 comment 7670696791. Source audit main
19d525b644a5b5147812117b9753f4bc0a68b8be. Development ACTIVE,
native inference / protected / production / Stage1 HOLD. Design only:
the v1 child, current parent, admission gate and public wire remain
unchanged. No new provider, store, scheduler or permission producer.

### Existing seams that actually need revision

- RealLocalTrialHost is single-input; its stage_submission/submit and
  native transport independently refuse before any real effect.
- RealLocalDelivery.observe and RealLocalRequestBridge.observe retire
  the old scope with original STOP/withdrawal. These epochs belong to
  the Runtime operation, not the currently visible Cherry/ForestW
  client. SharedConversationOwner must continue owning view leases.
- RealLocalRequestBridge._used and the parent controller's used latch
  are lifetime-scoped. Worker has one pending owner-thread future.
  Parent TAKE of any terminal sets CLOSE; clean exit supplies only
  retirementReceipt with nextTurnAllowed:false. Do not reset these
  fields piecemeal or reinterpret process exit as provider settlement.
- LocalCommitReference and the B4f/B4g local outbox evidence do not
  authenticate provider quiescence, resource release, recipient or
  successor authority. The proposed lifecycle must keep these separate.

### Candidate bounded same-child route (preferred for first qualification)

Keep one canonical session and original worker, independently of view.
Candidate states: SESSION_IDLE -> ORIGINAL_PENDING -> ORIGINAL_ACTIVE
-> TERMINAL_PENDING_SETTLEMENT -> SESSION_IDLE, with absorbing HOLD
on unknown effects and explicit END -> RETIRING -> REAPED. No
SESSION_IDLE return on local COMMIT alone. The original terminal record
and provider evidence must refer to the same original operation,
attempt, session, exact model/settings, dispatch claim and expected
revision; require current committed revision and exact persisted reply.
The independently qualified provider/Heart/Spirit evidence producer
must establish original terminal/quiescence and resource custody
disposition; its interface and actual producer are not approved here.
A local record cannot authenticate that producer.

At terminal observation keep original correlation and cancellation
custody until settlement is accepted or classified unknown. On positive
settlement retire ONLY the old turn's transport capability, not the
canonical session. Keep one current owner-approved recipient and
canonical history. Next user gesture or authorized audio input requests
a fresh admission using current durable revision. Do not allocate a new
operation or append a user turn automatically on settle. Fresh
correlation object, never reuse old tokens, never retarget late frames.
Independent authority must be revalidated before the next actual POST.
No second provider or concurrently active turn.

HyperVoice's TURN_RESULT must carry the exact accepted correlation
object retained by the shared owner and independently settled outcome.
nextTurnAllowed is a separate successor-readiness decision, not a
property of COMMITTED text or process retirement. Automatic listening
is not automatic model admission. Reply text must be resolved through
the exact current owner/recipient/session/revision-bound committed reply
seam; never copy draft or provisional text. View switch/detach does not
issue STOP or END. Explicit STOP targets only the original operation;
uncertain effects block successor, even if UI disappears. END suppresses
future input, retires original effects and session, and verifies exact
process retirement separately.

### Finite process budget is a real constraint

Current actual v1 child and parent limits: 32768 input bytes, 100000
output bytes, 512000 combined wire bytes, 1024 actions, 180 seconds
absolute lifetime, 5 seconds per frame, 500ms repeated pending polling.
Existing First Light native candidate additionally caps 64 DELTAs and
512 UTF-8 reply bytes. None of these is a demonstrated resource demand.
Cumulative action, byte and elapsed budgets must not reset on a turn,
view switch, or audio mode change. A 512-byte reply can encode to at
most 3072 ASCII JSON escape bytes; complete growing snapshots can
repeat those bytes across many TAKE responses. 64 such full-size
snapshots alone have a conservative text-only bound of 196608 bytes
per turn (before envelope, commands, other frames or cleanup).
Do not promise three turns within 512000 bytes on that bound. A
single turn can also consume the remaining lifetime. Before a new
admission, independently reserve enough budget for its entire reviewed
worst-case protocol and terminal/cleanup path; otherwise refuse
without append or POST. Never reset deadlines or weaken framing.
Actual whole-provider lifetime/containment remains a different gate.
No unrestricted resident process or automatic successor spawn proposed.

If finite process budget is exhausted, explicit retirement must
preserve the canonical session. Reopen requires separately authorized
durable session/attempt custody, independent currentness and correct
history; do not recover private context from QML or reconstruct an
operation from visible text. Current fresh-only fixture journal is not
a native reopen implementation.

### Implementation order after disposition

1. Joint Nurse/Runtime/UI/HyperVoice agreement on same-child versus
   qualified reopen, original settlement evidence and authority source,
   independent recipient and successor policy. Freeze exact versioned
   wire fields before altering parser. v1 remains held and one-shot.
2. Adapt existing session owner and worker bridge, with one original
   operation slot and terminal custody separate from view lifetime.
   Do not add an alternate sender or journal. Retire correlation only
   after exact settled original and current durable continuity.
3. Extend existing parent/child protocol together for settled idle,
   fresh operation/ACK and explicit session END. Keep stale input,
   cancellation priority, cumulative cap and old-process isolation
   regression coverage. Reject copied, missing, mismatched, late or
   ambiguous evidence; no retry or release on timeout.
4. Bind shared owner to original accepted and independently settled
   event; UI and HyperVoice consume only that owner route. Test same
   session across two requests, view transfer, STOP during original,
   budget exhaustion, lost settlement and END. Real provider testing
   is separate and requires qualified artifact, containment, admission
   and Nurse disposition. No simulated positive native settlement.

The manifest diagnostic is still outstanding. This supplement does
not resolve it, authorize retrieval, or implement continuous native
inference. Existing R7 persistence tests only establish local evidence.


### R8b // Cumulative accounting foundation (Nurse #7670758646)

The existing parent controller and child Pipe now expose internal
remaining byte/action/millisecond capacity and an arithmetic fit check
for an entire turn AND nonzero terminal/cleanup allocation. Parent
counts actual ASCII frame bytes and original sequence, samples its
existing monotonic clock; child counts actual read/write bytes and
charges each validated command once before dispatch. No per-turn reset,
no new wire fields or QML controls. A parent with pending work, END or
fault cannot offer a remaining-budget snapshot. Both checks are
necessary arithmetic only, not reservation/admission or settlement.

Before connecting this to an admitted successor, freeze the versioned
wire profile and independent provider deadline. In particular B2's
current 120s default is too large to guarantee two full turns plus
cleanup within the existing 180s child lifetime. A shorter independently
enforced original transport deadline and separate provider-lifetime
budget must be selected and reviewed; do not silently shrink cleanup.
For 64 DELTAs there are at most 68 normal R3 events (REQUESTED,
RESERVED, STARTED, 64 DELTA, COMMITTED), but actual successor framing,
settlement exchanges, pending polls and fault cleanup require their own
bounds. No final turn/cleanup allocation is selected in this slice.
The future admission path must reserve that exact reviewed allocation
against both actual counters before append or POST and keep it
non-renewable. An arithmetic fit result is never a positive grant.
v1 remains one-shot and held; no simulated settlement or native use.


### R8e // Bind the original child clock to the B2 transport

The existing actual child Pipe now captures its absolute monotonic
nanosecond lifetime deadline once at construction. The same original
deadline travels through Worker, RealLocalRequestBridge, RealLocalDelivery
and RealLocalTrialHost, without UI or wire input. A future admitted
initial native stage must bind the earlier of the existing B2 120s
transport ceiling (measured from stage) and original child deadline
minus 10s local retirement allowance (existing 5s child close, 4s parent
fault cleanup, 1s margin). This allowance is a local candidate bound,
not independently demonstrated whole-provider cleanup or settlement.
No deadline renewal at append, HTTP start or POST; missing, expired
or already-bound time refuses. The existing B2 owner_deadline_ns
argument receives the exact bound; its watchdog cannot extend it.
The actual native admission check still refuses before storage or
network, even with a valid deadline. No change to v1 wire, ordinary B2
transport ceiling, provider resource limits, or successor permission.

This is not the final two-turn allocation. It does not guarantee a
second full turn within 180s. The approved R8 direction still needs a
reviewed per-turn transport/whole-provider profile and complete byte,
action and cleanup reservation; preserve the independent settlement
gate and no retry on uncertain original effects.


### R8f // Nonrenewable internal reservation

Parent controller and child Pipe can pin one original allocation
against their actual cumulative bytes, action sequence and monotonic
clock. Immutable absolute ceilings preserve a separate retirement
allowance, with exact-object one-way transition into cleanup; no
second reservation or additional SEND in cleanup. Normal frame
charging and time checks enforce active ceilings. Late or excessive
traffic refuses; outer process retirement remains independent.
No reset/release on local COMMIT, and no native settlement inferred.
The cleanup ceiling is cumulative (unused turn capacity is not
renewed or returned as another turn). This slice has no v1 wire
entry or production caller; the existing v1 path is unchanged when
no reservation exists. R8 versioned integration must bind matching
parent/child reservations and exact original operation before append,
and retire that reservation only after independently verified
settlement. No release/rearm implementation here.

Candidate two-turn arithmetic for separate review, not selected policy:
for fixed public prompts, reducing the existing candidate 64 DELTAs /
512 reply bytes to 32 / 256 and limiting each original turn to 65s
would give 36 normal R3 frame opportunities, 108 STEP/TAKE actions,
at most 130 repeated polls at 500ms, plus 5 initial and 7 priority
actions, before new v2 settlement traffic. A 512-byte structural
allowance per action and 37 cumulative escaped snapshots (6x)
gives 250*512 + 37*256*6 = 184832 bytes before v2 additions.
Proposed planning ceilings per turn 210000 bytes / 300 actions /
65000ms, plus 32768 bytes / 32 actions / 15000ms terminal retirement
for the entire session, total 452768 bytes / 632 actions / 145s
for two turns, leaving margins under existing lifetime caps.
This is not a verified v2 bound or provider resource profile;
actual exact frame sizes, settlement/poll counts, deadline partition,
startup and independently enforced provider quiescence must be
reviewed. No changes to existing reply/token/transport caps here.
