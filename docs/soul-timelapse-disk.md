# Soul artwork timelapse — disk-backed journal v2

Record Timelapse is explicit per canvas, Off by default. The recording remains
artwork-only/silent. Actual committed visual changes and eligible in-progress
stroke/gradient samples (600 ms, same existing cadence) are recorded. A
checkpoint with exactly identical previous visible artwork is deduplicated.

V2 uses the existing guarded Soul Canvas owner and a separate private SQLite
journal under its canvas archive folder. A canvas save retains a compact exact
session/prefix receipt rather than embedding the recording. Every append is
one transaction, SHA-256 content-addressed unique marks and a previous-head
frame chain, verified per-frame shape and existing immutable asset receipts,
with exact previous receipt CAS. No cumulative frame/mark/byte quota. A saved
prefix can be reopened and exported exactly even after further appends.
Explicit Resume checks current disk head before appending. Existing v1
recordings remain readable/exportable and migrate to a new v2 journal when
recording resumes; the old archive source is never overwritten by migration.

The long-lived writer accepts one bounded checkpoint at a time, with a
bounded asynchronous queue (32 checkpoints / 16 MiB; a per-checkpoint 2 MiB
transport guard compatible with the Canvas document model). Drawing does not
wait for disk. If capture cannot be queued, the writer cannot acknowledge or
free space falls below the disk reserve (256 MiB minimum, up to 1 GiB or 5%),
recording visibly pauses; previously committed checkpoints are never dropped
or overwritten. Resume is explicit. Disk receipts retain their exact prior
history across process exit. A crash before acknowledgement may leave a
committed newer prefix; Resume verifies the saved prefix and reads the
current receipt. Unsaved sessions are retained on disk but this slice does
not offer a separate lost-unsaved-document recovery browser. No automatic
compaction or destructive deletion.

Export streams one validated disk frame at a time through the existing
private artwork renderer and silent fragmented MP4 encoder, fixed 6/12/24 fps
and existing max 1280 dimension. It uses guarded local archive disk and checks
reserve during encoding and before atomic destination creation. No whole
recording in RAM, no frame-count limit beyond index representation and
practical disk resources. Historical image assets use the existing immutable
asset owner. The Canvas document still has its independently enforced
artwork/resource limits; this change does not claim unsupported CMYK
timelapse or live desktop recording.
