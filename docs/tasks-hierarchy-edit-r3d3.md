# TASKS R3d.3 // Contextual edit request preview

Patient The-Post-Apollo-Project. External DOC-compatible continuity; live registration unverified. Based on exact #3602 head 3ca5996b7777df4b39e5af45e340d394b5ee88f8, 5/5 workflows and native Qt PASS. Predecessor open at preflight; target main, merge #3602 first.

## IMPLEMENTATION
Unmounted contextual pane and pure request builder. Create nested bucket or task, rename bucket, confirmed empty deletion. First-child confirmation, last-child deletion refusal and revision/context binding. Selection, row or revision changes reset draft preview. Emits request preview only, no writer. Host must supply actual nowMs and validate through existing transaction API before any fixture mutation; no callback wired yet.

## VERIFY
Four policy tests, QML syntax parser and sole-writer inventory. CI pending.

## WATCH OUT FOR
No actual task edits yet; movement, task rename, completion, last-child detachment and fixture adapter/native control verification remain outstanding. Draft reset on source change is provisional and must not be used for real unsaved editor content. No live mount or data changes.

## NEXT
R3d.3b connect isolated fixture host, add move/reorder and complete context controls and native verification; R3e progress.

## DECISIONS
Existing ActionButton and TaskGlowText, green creation/yellow review/red deletion. No production authority or local changes.
