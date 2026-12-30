# Notes verified recovery plan — inert detached review v1

In the existing Sync > Recovery, verify PC custody and check PC history.
Select a retained generation, preview selected recovery, and explicitly audit
that exact generation. Once its receipt is VERIFIED in the session's audit,
PREVIEW RECOVERY PLAN is available. A failed or unchecked generation is not
eligible. Other archive failures do not imply that an individually verified
selected generation failed; no claim is made that the entire history passed.

The canonical owner independently revalidates the complete paired metadata
chain and exact audit count/head anchor, selected generation receipt and
enrolled directory identity/marker, current bounded canonical source and
asset snapshot, and selected archived bytes using existing selected-recovery
verification. It rechecks actual current and selected evidence before
returning a deterministic inert recipe. The recipe binds exact current and
retained source hash, snapshot SHA-256/size, asset inventory SHA-256,
enrollment and generation receipt, chain anchor and comparison. Its canonical
SHA-256 is stable for identical evidence and changes when current/selected
scope or anchor changes. No note contents, title, file name or raw bytes leave
the owner; current assets can change even while source hash remains stable.

The explicit plan is DETACHED_REVIEW_ONLY: preserve current Notes and all
original backup generations, identify the selected candidate scope, choose
and approve an independent destination separately later, then independently
reverify exact bytes before any future restoration. At this stage no target
is selected, no candidate is copied or created, and no restore/write/delete
action or grant exists. This is a plan for a future decision, not a promise
of recovery or active-notebook replacement.

The UI retains verified receipt identities from explicit audit batches for
the current session, not a durable authentication or permission. Source,
selection, capture or custody/audit reset retires displayed plan evidence;
changed source, asset, selected bytes, chain or custody must be independently
revalidated on any new plan request. Uncertainty returns HOLD, not an inferred
or repaired plan. No actual user data, live restore, rollback, deletion, NAS,
automatic capture or retention cap.

Disposable owner CLI and native pointer tests cover exact plan digest and
displayed detached scope, audit gating, previous verified batch selection,
source/asset/anchor changes, corruption/custody HOLD, and unchanged files.
