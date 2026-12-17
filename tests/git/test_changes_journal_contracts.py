#!/usr/bin/env python3
"""Focused contracts for journaled Git Changes mutations."""

from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def require(path: str, needle: str, message: str) -> None:
    text = read(path)
    assert needle in text, f"{message}: missing {needle!r} in {path}"


def require_regex(path: str, pattern: str, message: str) -> None:
    text = read(path)
    assert re.search(pattern, text, re.S), f"{message}: {path}"


SERVICE = "services/git/GitChangesService.qml"

require(
    SERVICE,
    "property var operationJournal: null",
    "Changes service must accept the shared operation journal",
)
require(
    SERVICE,
    "property var snapshotService: null",
    "Changes service must accept the shared snapshot service",
)
require(
    SERVICE,
    'if (operation === "commit")',
    "commit/amend must have an explicit content-recovery classification path",
)
require(
    SERVICE,
    'out.recoveryClass = "CONTENT_RECOVERABLE";',
    "exact commit/amend transitions may advertise content recovery",
)
require(
    SERVICE,
    "commitSnapshotCanRecover(",
    "commit/amend recovery must require exact before/after evidence",
)
require(
    SERVICE,
    "CHANGES CONTENT IS NOT YET PRESERVED FOR AUTOMATIC RECOVERY",
    "non-commit Changes mutations must remain evidence-only until their content is preserved",
)
# Scope the ordered assertions to their owning functions. A later action
# cannot accidentally satisfy the BEFORE gate for an earlier dispatch.
service = read(SERVICE)
run = service.split("function runAction(operation, a, b, c, d, amendApproval) {", 1)[1]
run = run.split("\n    function stage(", 1)[0]
assert re.search(
    r'snapshotPhase = "BEFORE";\s*pendingSnapshotRequest = snapshotService\.capture\(\s*'
    r'"CHANGES BEFORE // " \+ actionName,\s*mutationContext\(\)',
    run,
), "Changes mutations must request the BEFORE snapshot with pending context"
assert re.search(r'if \(!pendingSnapshotRequest\) \{\s*failBeforeSnapshot\(', run)
assert 'if (!operationJournal && !snapshotService)\n            return executePendingAction();' in run
assert run.count("executePendingAction(") == 1, "journaled dispatch must never bypass BEFORE"

ready = service.split("function onSnapshotReady(requestId, snapshot) {", 1)[1]
ready = ready.split("function onSnapshotFailed(", 1)[0]
assert ready.index("!== String(root.pendingSnapshotRequest") < ready.index('root.snapshotPhase === "BEFORE"')
assert re.search(
    r'requestDeferredReceipt\(intent, "BEFORE".*?'
    r'if \(!ticket\).*?failBeforeSnapshot\(.*?return;.*?'
    r'deferredMutationPending = \{ticket: ticket, witness: witness\};\s*return;',
    ready, re.S,
), "typed BEFORE must wait for the original ticket, not start the mutation"
assert re.search(
    r'operationJournal\.beginOperation\(\s*"CHANGES/".*?beforeSnapshot,.*?mutationContext\(\).*?'
    r'if \(root.operationJournal\s*&& !root.pendingJournalId\) \{\s*root.failBeforeSnapshot\(.*?'
    r'return;.*?root.executePendingAction\(\)',
    ready, re.S,
), "inline mutation execution must wait for a successful BEFORE journal ID"
assert ready.count("executePendingAction(") == 1
assert re.search(r'if \(root.snapshotPhase === "AFTER"\).*?root.finalizeMutation\(snapshot, ""\);',
                 ready, re.S), "AFTER must use the matching captured state"

receipt = service.split("function receiveDeferredReceipt(receipt) {", 1)[1]
receipt = receipt.split("\n    function finalizeMutation(", 1)[0]
for identity in ("requestId", "phase", "repository", "epoch"):
    assert f"receipt.{identity} !== ticket.{identity}" in receipt
assert re.search(
    r'if \(ticket.phase === "BEFORE"\).*?if \(receipt.acknowledged !== true.*?'
    r'!receipt.operationId\).*?failBeforeSnapshot\(.*?return;.*?'
    r'if \(!deferredIntentCurrent\(intent\)\).*?return;.*?'
    r'pendingJournalId = receipt.operationId;.*?executePendingAction\(pending.witness\);',
    receipt, re.S,
), "typed mutation execution must wait for a positive correlated BEFORE and current intent"
assert receipt.count("executePendingAction(") == 1
assert re.search(r'ticket.phase === "AFTER" && pendingJournalId === receipt.operationId\).*?'
                 r'finishMutationUi\(.*?receipt.acknowledged === true,', receipt, re.S)
require_regex(
    SERVICE,
    r"function maybeFinishAction\(\).*?"
    r'snapshotPhase = "AFTER";\s*pendingSnapshotRequest = snapshotService\.capture\(',
    "Changes mutations must capture AFTER state before journal completion",
)
require(
    SERVICE,
    "operationJournal.completeOperation(",
    "successful Changes mutations must close their journal record",
)
require(
    SERVICE,
    "operationJournal.failOperation(",
    "failed Changes mutations must be retained in the journal",
)

for operation in (
    "stage",
    "unstage",
    "stage-all",
    "unstage-all",
    "commit",
    "stash",
    "stash-apply",
    "stash-pop",
    "stash-drop",
    "discard-file",
    "resolve-ours",
    "resolve-theirs",
    "mark-resolved",
    "continue-operation",
    "abort-operation",
    "skip-operation",
    "stage-line",
    "unstage-line",
    "discard-line",
    "stage-hunk",
    "unstage-hunk",
    "discard-hunk",
):
    require(
        SERVICE,
        f'"{operation}"',
        f"{operation} must remain in the centralized Changes mutation dispatcher",
    )

require_regex(
    "widgets/GitW.qml",
    r"GitChangesService \{.*"
    r"id: changesService.*"
    r"operationJournal: operationJournalService.*"
    r"snapshotService: repositorySnapshotService",
    "GitW must inject shared journal + snapshots into Changes",
)

print("Git Changes journal contracts: PASS")
