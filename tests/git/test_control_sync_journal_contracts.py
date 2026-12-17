#!/usr/bin/env python3
"""Focused contracts for journaled Git CONTROL sync actions."""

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


SERVICE = "services/git/GitService.qml"

require(
    SERVICE,
    "property var operationJournal: null",
    "Git control service must accept the shared operation journal",
)
require(
    SERVICE,
    "property var snapshotService: null",
    "Git control service must accept the shared snapshot service",
)

journal_helper = re.search(
    r"function shouldJournalProcessAction\(processAction\) \{(.*?)\n    \}",
    read(SERVICE),
    re.S,
)
assert journal_helper, "journal-action classifier must exist"
helper_body = journal_helper.group(1)

for operation in ("fetch", "pull", "push", "track-checkout", "clone"):
    assert f'"{operation}"' in helper_body, (
        f"{operation} must be classified as a journaled CONTROL mutation"
    )

for operation in ("status", "diff", "log"):
    assert f'"{operation}"' not in helper_body, (
        f"{operation} must stay outside the CONTROL mutation journal"
    )

require_regex(
    SERVICE,
    r'if \(processAction === "clone"\).*'
    r'operationJournal\.beginOperation\(\s*'
    r'"CONTROL/CLONE".*'
    r'cloneBoundaryBeforeSnapshot\(\).*'
    r'startPendingActionProcess\(\)',
    "clone must use a dedicated external-boundary journal start instead of a repository BEFORE snapshot",
)
require_regex(
    SERVICE,
    r'if \(pendingProcessAction === "clone"\).*'
    r'finalizeControlAction\(\s*'
    r'cloneBoundaryAfterSnapshot\(\)',
    "clone must close its journal with synthetic external after-state evidence",
)

require_regex(
    SERVICE,
    r"function journalSnapshot\(snapshot\).*"
    r'pendingProcessAction === "push".*'
    r'out\.recoveryClass = "EVIDENCE_ONLY".*'
    r"CONTROL PUSH MUTATES REMOTE REF STATE",
    "push must not claim recovery from local-only snapshots",
)
require_regex(
    SERVICE,
    r"function runAction\(kind\).*"
    r'snapshotPhase = "BEFORE";.*'
    r'snapshotService\.capture\(',
    "journaled CONTROL actions must request a BEFORE snapshot",
)
require_regex(
    SERVICE,
    r'if \(gitService\.snapshotPhase === "BEFORE"\).*'
    r'operationJournal\.beginOperation\(.*'
    r'"CONTROL/".*'
    r'gitService\.finishControlBeforeJournal\(metrics\)',
    "CONTROL mutation execution must wait for snapshot + journal start",
)
before_gate = read(SERVICE).split("function finishControlBeforeJournal(", 1)[1].split(
    "function finalizeControlAction(", 1
)[0]
assert before_gate.index("operationJournal && !pendingJournalId") < before_gate.index("startPendingActionProcess()")
assert before_gate.index("return;") < before_gate.index("startPendingActionProcess()")
receipt_gate = read(SERVICE).split("function receiveSyncJournalReceipt(", 1)[1].split(
    "function finishControlBeforeJournal(", 1
)[0]
assert receipt_gate.index("receipt.requestId !== ticket.requestId") < receipt_gate.index("pendingJournalId = receipt.operationId")
assert receipt_gate.index("receipt.acknowledged !== true") < receipt_gate.index("pendingJournalId = receipt.operationId")
assert receipt_gate.index("!syncJournalContextCurrent(pending.intent)") < receipt_gate.index("finishControlBeforeJournal(pending.metrics)")
require_regex(
    SERVICE,
    r"function finishActionProcess\(\).*"
    r'snapshotPhase = "AFTER";.*'
    r'snapshotService\.capture\(',
    "CONTROL mutations must capture AFTER state before journal completion",
)
require(
    SERVICE,
    "operationJournal.completeOperation(",
    "successful CONTROL mutations must close their journal record",
)
require(
    SERVICE,
    "operationJournal.failOperation(",
    "failed or uncertain CONTROL mutations must close their journal record",
)
require_regex(
    SERVICE,
    r'if \(raw === "__PA_DONE__"\) \{\s*'
    r'actionProcessDoneSeen = true;\s*'
    r'finishActionProcess\(\);',
    "process completion marker must enter the journal-aware completion seam",
)
require(
    SERVICE,
    "STILL RUNNING // Git exceeded 15 seconds",
    "CONTROL watchdog must warn without releasing subprocess protection",
)
require_regex(
    "widgets/GitW.qml",
    r"GitService \{.*"
    r"id: gitService.*"
    r"operationJournal: operationJournalService.*"
    r"snapshotService: repositorySnapshotService",
    "GitW must inject shared journal + snapshots into Git control",
)

# Checked-out PULL already fetches. The explicit fetch belongs only to
# the background-local-branch route, and each selected PULL prunes its remote.
pull_section = re.search(r"'  pull\)',(.*?)'  push\)'", read(SERVICE), re.S)
assert pull_section, "PULL branch must be present"
pull_source = pull_section.group(1)
assert pull_source.count('git -C "$repo" fetch --prune "$remote"') == 1, (
    "background-only prefetch must not run before checked-out git pull"
)
assert 'git -C "$repo" pull --ff-only --prune' in pull_source
assert 'git -C "$repo" pull --no-rebase --prune' in pull_source
assert 'BACKGROUND MERGE REFUSED' in pull_source
assert 'git -C "$repo" merge-base --is-ancestor' in pull_source

# Trace stays opt-in and may not bypass the BEFORE/AFTER journal boundaries.
for marker in (
    'POST_APOLLO_GIT_SYNC_TRACE',
    'BEFORE_SNAPSHOT_COMPLETE',
    'GIT_PROCESS_COMPLETE',
    'AFTER_SNAPSHOT_COMPLETE',
):
    require(SERVICE, marker, "Git sync stage timing must remain measurable")

# Context-selected snapshots are explicit, and reduced Fetch snapshots
# must never be promoted to a content-based recovery claim.
SNAPSHOT = "services/git/GitRepositorySnapshotService.qml"
for token in (
    'snapshotProfile === "REFS_ONLY"',
    '"PULL_REF_SAFE"',
    'FETCH REFERENCES ONLY // NO LOCAL CONTENT RECOVERY CLAIM',
    'if [ "$profile" = "REFS_ONLY" ]; then exit 0; fi',
    'if [ "$profile" != "PULL_REF_SAFE" ]; then',
):
    require(SNAPSHOT, token, "profile-specific snapshot contract")
for token in (
    'actionStage = "PREPARING"',
    'actionStage = "RUNNING"',
    'actionStage = "FINALIZING"',
    'actionStage = "IDLE"',
    'id: actionExitFallback',
    'actionProcessDoneSeen = true',
    'gitService.actionOverdueNotified = true',
    'actionProcess.running',
):
    require(SERVICE, token, "Git subprocess lifecycle contract")
assert 'gitService.actionBusy = false;' not in read(SERVICE).split('id: actionWatchdog', 1)[1], (
    "overdue watchdog must not unlock running subprocess"
)
require("widgets/GitW.qml", 'gitService.actionTitle + " // " + gitService.actionStage',
        "Git Menu must show real operation stage")

# Compact persistence keeps the same record set, schema, and crash-safe
# synchronous atomic write boundary while reducing serialized bytes.
JOURNAL = "services/git/GitOperationJournalService.qml"
text = read(JOURNAL)
persist = re.search(r"function persist\(record\) \{(.*?)\n    \}", text, re.S)
assert persist, "durable operation journal persistence path must exist"
assert "JournalCodec.serializeJournal(" in persist.group(1)
assert "schemaVersion, entries, encodedEntries" in persist.group(1)
assert "journalFile.setText(data)" in persist.group(1)
assert "deltaFile.setText(serialized)" in persist.group(1)
assert "null, 2" not in persist.group(1), "pretty JSON must not inflate every journal write"
assert "blockWrites: true" in text and "atomicWrites: true" in text, (
    "the BEFORE-operation durability barrier cannot become asynchronous"
)
for marker in (
    'const snapshotMs = syncPreparation',
    'const journalStartedMs = Date.now()',
    '"\\nPREPARED // snapshot "',
    'Math.max(0, Date.now() - journalStartedMs)',
    'value.indexOf("PREPARED //") === 0',
):
    require(SERVICE, marker, "preparation latency stage accounting")

# Durable full journal writes remain mandatory. Only the serialization of
# unchanged historical entries is cached.
JOURNAL_CODEC = "services/git/GitJournalSerialization.js"
for marker in (
    'import "GitJournalSerialization.js" as JournalCodec',
    'encodedEntries = []',
    'JournalCodec.serializeJournal(',
    'journalFile.setText(data)',
    'deltaFile.setText(serialized)',
    'encodedEntries = encoded.cache',
    'lastPersistWriteMs = written - writeStarted',
):
    require(JOURNAL, marker, "journal encoding cache and durability")
for marker in (
    'function serializeJournal(schemaVersion, entries, previous, checkpointGeneration)',
    'cache.record === record',
    'JSON.stringify(record)',
    'JSON.stringify(schemaVersion)',
):
    require(JOURNAL_CODEC, marker, "lossless serializer contract")
for marker in (
    '"FINISHED // after snapshot "',
    '" ms // journal "',
    '" ms (encode "',
    '" ms / disk "',
    '"REFRESHED // repository view "',
    'syncAfterSnapshotStartedMs = Date.now()',
    'syncAfterRefreshStartedMs = Date.now()',
):
    require(SERVICE, marker, "after-completion stage timing")

print("Git CONTROL sync journal contracts: PASS")
