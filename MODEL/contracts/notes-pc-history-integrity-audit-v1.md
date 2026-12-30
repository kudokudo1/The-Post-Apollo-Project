# Notes PC history integrity audit — read-only v1

In the existing Sync > Recovery, verify PC custody, then START HISTORY AUDIT.
The canonical owner validates the paired metadata chain and exact enrolled
destination. It reads at most two retained generation artifacts per explicit
check, on the same pinned local mount. CHECK NEXT AUDIT BATCH continues with the
exact returned chain head receipt, count and sequence. No automatic continuation
or persistent audit job; session evidence can survive pane navigation but not
application restart. Restart is explicit.

Each archived generation's exact receipt, size and artifact identity/hash are
checked; the existing recovery decoder validates actual archived source,
owner marker, canonical record schema, content-addressed asset bytes, media and
reference inventory. The artifact is independently reread before a verified
result. Current notebook bodies are not read. A failed read or invalid
artifact is FAILED VERIFICATION (not a claim about cause); the other artifact
in that batch is still checked. Exact custody and complete paired metadata
chain are rechecked before returning results. If chain or custody changes,
the entire batch returns HOLD, with no mixed-chain progress presented.
Metadata chain review remains the existing full receipt scan; archive byte
reads are bounded to two generation files per batch (each existing maximum
32 MiB snapshot, one at a time, plus independent readback).

The UI shows checked/total, verified, failed and not yet checked counts, first
failed sequence and latest explicit batch results. No claim that all artifacts
are current simultaneously: each verification is point-in-time. New capture
or explicit custody recheck clears session audit evidence; a changed anchor
between calls cannot be resumed. No prior results are persisted, no background
work or source/destination mutation, no content output, no automatic repair,
rollback, deletion, restoration, NAS or other service data.

Disposable canonical owner tests include 5 generations across 3 batches,
actual corrupt archived artifacts (including semantically corrupt inner
asset with matching synthetic outer receipt), current body not read,
empty/changed anchor/custody/chain holds, native pointer status with visible
unchecked versus failed counts. No actual user media or notebook was accessed.
