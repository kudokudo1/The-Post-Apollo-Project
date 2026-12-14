# TASKS R3m.4c // Native interrupted-write review and fresh admission
Baseline 64affedf80df2b4786e6520af219669e81c0ca81; #3913 merged 20/20, native dynamic-project raw marker verified.

## IMPLEMENTATION
Extend the existing CI-only native host with history identity, a separate read-only inspection invocation after child exit, explicit confirmation of the observed identity, and fresh session launch that rechecks exact revision/digest/history. Failed saves never replay or acknowledge the old request. Only unchanged baseline or un-attributed immediate successor may be explicitly reviewed for new editing. Divergent or unreadable observations remain locked. No production writer or source changes.

## VERIFY
Two actual Quickshell child-loss fixtures terminate inside the transaction before and after commit. Hub pending completion must become unconfirmed and lock; independent review must classify the database, reject false/mismatched confirmation, admit a fresh session only against the reviewed state, then permit one explicitly new mutation. Independent final readback is designed to distinguish pre/post commit and verify no replay. Initial #3916 was merged with native CI failure: job 151533198423 rejected object-spread syntax in TaskSharedNativeReadmissionSmokeR3m4c.qml at line 64 before any transaction executed. This corrective PR uses Object.assign for the same negative test and preserves the two-event inspection join on timeout, cancelling publication rather than dropping an active flight. Corrected CI pending; do not claim native readmission verified until the real test passes.

## WATCH OUT FOR
This is a CI-only control contract, invoked by the smoke driver, not a finished operator recovery screen. It does not prove durable request attribution, authenticated host provenance, same-user adversary exclusion, process ownership after a UI crash, or production authority. Failed request drafts are not acknowledged or cleared by the recovery protocol; explicit UI draft disposition and operator review still required. No real data access or workstation changes.

## NEXT
Complete production-shaped single-writer admission and migration handoff review, with separate operator authorization for production implementation/activation. Integrate the reviewed recovery control into the actual operator UI before production use.

## Correction checkpoint
The first corrected native run (job 151534520109) passed QML loading but failed REVIEW; 15/16 workflows passed. The combined assertion did not expose which condition failed. Add phase, status, revision and gate-only diagnostics and independently read the DB before fixture cleanup on failure. Add actual host-wire preflight covering both crash boundaries, read-only inspection and rejected/accepted fresh sessions. This separates a backend/transport fault from a native UI state fault. Existing native assertions remain required; no diagnosis of the second failure is asserted yet.

## Host-level diagnostic result
Job 151536096537 reproduced INVALID_REVIEW_INPUT in both before-commit and after-commit cases. The earlier standalone inspector tests create the marker via write_new (exclusive mode 0600); both native/host harnesses instead used Path.write_bytes (normally mode 0644 under CI umask 022). guard() delegates marker reads to read_bytes(), which rejects group/other permission bits. Correct both harnesses to reuse write_new and add a negative permission regression proving 0644 remains refused. This is a source-grounded diagnosis pending corrected CI; no inspection guard or acknowledgment semantics are relaxed.
