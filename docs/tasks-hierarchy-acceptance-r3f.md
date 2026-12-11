# TASKS R3f.1 // Standalone desktop acceptance candidate
Base main cc91ddd59e6742ff02969ec672af16b767aea435; #3611 merged, 6/6 workflows, raw host 5/5 and real Qt progress propagation PASS. External DOC-compatible continuity; live Hospital registration unverified.

## IMPLEMENTATION
Standalone PySide6 window mounts the same real QML tree and editor, private synthetic SQLite host, shared fixture bridge and measured progress. No production path arguments, live registry, migration, network or activation. Fresh fixture on each launch; normal close removes the temporary host and preview application files. Quickshell import stub only; actual desktop uses the available Qt platform. No changes to shared components.

## HOW TO USE
After verified merge, from a checkout containing this PR, check existing Python Qt dependency:
```sh
python3 -c 'import PySide6; print(PySide6.__version__)'
```
If available (CI target 6.10/6.11), launch explicitly:
```sh
python3 tests/tasks/tools/launch_task_hierarchy_r3f.py
```
No installation, checkout update or desktop restart performed by assistant. If dependency absent, stop and request approval before installing. Close window to end session.

## VERIFY
CI smoke exercises standalone startup, synthetic readback and normal close. Existing actual Qt transaction interaction suite reruns. User acceptance checklist:
1. Initial workspace 0/3, Work 0/2, empty bucket EMPTY.
2. Expand/collapse Work and Task 2, arrow navigation, selection, resize.
3. Select Task 3, DONE, REVIEW, APPLY FIXTURE. Parent 100%, Work 50%, workspace 33%; reopen.
4. Create nested bucket and task; first child requires confirmation.
5. Rename task/bucket; move and reorder; detach final child with chosen parent state.
6. Delete an empty bucket only after confirmation; nonempty deletion refused.
7. Change selection after review; APPLY FIXTURE must disarm.
8. Close/reopen preview; initial synthetic records return.
9. Report visual issues and operator acceptance explicitly. No live data acceptance inferred.

## WATCH OUT FOR
Remote project is synthetic and transaction policy refuses edits. Preview uses Qt Window rather than actual Quickshell layer-shell. Existing PySide6 availability on host unknown. Headless smoke does not prove local desktop launch. Draft reset is fixture-only. Root-level creation, project filtering, complete pointer coverage and production async custody remain open; no production activation.

## NEXT
Verify exact-head CI, operator standalone acceptance, then address visual and interaction findings. Production migration admission and actual TasksW mount require separate approved work.

## DECISIONS
Reuse existing verified fixture host and real components. Explicit standalone launch, no automatic production changes.
