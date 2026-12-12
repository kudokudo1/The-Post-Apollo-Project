# AI Connections III.5h // Check actual saved scope

**State:** local owner verification only; no permission grant, external recipient authentication, acquisition for external use, or release. Builds on III.5f #3700 and III.5g #3702 (both merged). Operator-authorized Notes/Connections integration scope.

## Flow

The existing permission preview's CHECK SAVED SCOPE action requests an exact source hash, saved note id/revision and canonical field list via ApolloHubNotesStore and its existing NotesJsonWriterBridge. The existing writer subprocess handles ai_scope_check using acquire_note_projection under its non-initializing writer lock, discards the selected values inside the Notes owner process, and returns only the exact request metadata on success. A changed source, invalid scope, unavailable storage or busy writer refuses. No body/title values leave the owner process in this operation.

The bridge matches the response token, operation and exact metadata, and waits for child exit plus stream completion. The existing single-flight and deadline remain. A per-store serial correlates the result to the local preview; changed review, hidden/closed preview or changed selection discards late results. Identical metadata while this read-only check owns the writer does not invalidate the review. Other owner activity still clears it. No automatic check, polling or retry.

A positive result says SAVED SCOPE CHECKED // NOT A GRANT, only evidence of a match at the time of that check. It is not a fresh authorization, current-disk guarantee after completion, reusable receipt or release permit. An external release still requires independent recipient proof, exact human consent, original-operation settlement and freshness revalidation. No external client can use this UI action to receive note contents. The local writer CLI is not an authentication boundary against hostile same-UID processes. Existing Notes behavior and closed Connections gate remain.

## Verify

After merge: CPU++ → SETTINGS → CONNECTIONS → AI // CONNECTIONS → PERMISSION PREVIEW. Select a saved note, fields and duration; REVIEW SCOPE; CHECK SAVED SCOPE. Expect checked status with Grant unavailable. Change field or note, close/reopen, or save a note and confirm prior check does not persist. Check a fresh review again. No external assistant session required. Do not use private note contents in reports.

Dedicated subprocess tests exercise actual writer process, exact metadata-only reply, changed/widened scope, duplicate JSON key, writer contention and unchanged files. Node tests verify owner/bridge/preview source connections. Native QML interaction remains operator verification. Production remains HOLD.
