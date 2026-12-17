import QtQuick
import Quickshell
import Quickshell.Io
import "GitJournalSerialization.js" as JournalCodec
import "GitJournalDelta.js" as DeltaCodec

// Durable Git operation journal foundation.
//
// This service deliberately records operations before it claims to support
// Undo. The first contract is continuity: what operation started, what state
// existed before it, whether it completed, and what state existed afterward.
//
// Undo/recovery strategy is a later layer and must not be inferred from the
// mere existence of a journal record.
Scope {
    id: root

    property string repositoryPath: ""
    property int schemaVersion: 1
    property int maxEntries: 500
    property int serial: 0
    property var entries: []
    property var encodedEntries: []
    // Delta writes are initially opt-in; a nonempty existing sidecar always
    // forces replay to prevent silent loss when the option is switched off.
    readonly property bool deltaRequested:
        String(Quickshell.env("POST_APOLLO_GIT_JOURNAL_DELTA") || "").trim() === "1"
    property bool deltaActive: false
    property bool deferInitialLoad: false
    property bool loadRequested: false
    property bool observingManaged: false
    // An explicitly projected owner has no full checkpoint records to write.
    // No production mount enables this opt-in guard.
    property bool checkpointWritesProhibited: false
    property bool storageReady: false

    function ensureLoaded() {
        if (!loadRequested)
            load();
        return storageReady;
    }
    property string storageError: ""
    // FileView.setText() returns void. With blockWrites enabled, these
    // statuses are synchronously set by saved()/saveFailed() before it returns.
    property int journalWriteStatus: 0
    property string journalWriteError: ""
    property int deltaWriteStatus: 0
    property string deltaWriteError: ""
    property int checkpointGeneration: 0
    property var deltaRecords: []
    // Internal-only serialized rows; never use this cache as recovery evidence.
    property var encodedDeltaRecords: []
    property int maxDeltaRecords: 48
    property int lastPersistSerializationMs: 0
    property int lastPersistWriteMs: 0
    property int lastPersistReusedCount: 0
    // Most recent mutation phase timings. No record payloads are copied here.
    property var lastMutationProfile: ({})
    // Journal state lives outside the repository (#3404): files in the
    // repository root dirtied the worktree and blocked branch switches.
    // The old repository-root files are read once for migration and are
    // never written or deleted; they stay as a backup.
    readonly property string journalPath:
        Quickshell.dataDir + "/git-operation-journal.json"
    readonly property string deltaPath:
        Quickshell.dataDir + "/git-operation-journal-delta.json"
    property string migrationState: ""

    signal operationStarted(string operationId, var record)
    signal operationFinished(string operationId, bool success, var record)

    // Presentation can list every retained entry without receiving any of
    // the heavyweight snapshots. This is an observation of the current
    // owner only; opening Operations decides when to request disk loading.
    function reviewRows() {
        const repo = String(root.repositoryPath || "");
        const rows = [];
        for (let index = 0; index < entries.length; ++index) {
            const row = entries[index] || {};
            if (String(row.repository || "") !== repo)
                continue;

            rows.push({
                sourceIndex: index,
                id: String(row.id || ""),
                kind: String(row.kind || "UNKNOWN"),
                status: String(row.status || ""),
                startedAt: String(row.startedAt || ""),
                undoState: String(row.undoState || "NOT_IMPLEMENTED"),
                beforeHead: String((row.before || {}).head || "").slice(0, 12),
                afterHead: String((row.after || {}).head || "").slice(0, 12)
            });
        }
        return rows;
    }

    // Match the exact current summary slot, not merely the first equal ID.
    // The full record stays on the selected detail/recovery path only.
    function reviewRecordAt(sourceIndex, expectedId) {
        if (checkpointWritesProhibited || !Number.isSafeInteger(sourceIndex) || sourceIndex < 0
                || sourceIndex >= entries.length)
            return null;

        const record = entries[sourceIndex] || {};
        return String(record.id || "") === expectedId
                && String(record.repository || "") === String(root.repositoryPath || "")
            ? record : null;
    }

    // The legacy terminal marker resolves by ID. Do not admit a selected
    // row if another retained row (including another repository) shares it.
    // This scans scalar IDs without cloning any journal evidence.
    function isUniqueRetainedUndoRecord(record, reserveNextSlot) {
        if (!record || !record.id || !storageReady)
            return false;
        let selectedIndex = -1;
        for (let i = 0; i < entries.length; ++i) {
            const row = entries[i];
            if (!row || row.id !== record.id)
                continue;
            if (row !== record || selectedIndex >= 0)
                return false;
            selectedIndex = i;
        }
        return selectedIndex >= 0 && (!reserveNextSlot || selectedIndex < maxEntries - 1);
    }

    function recordById(operationId) {
        const index = entryIndex(operationId);
        return index < 0 ? null : entries[index] || null;
    }

    function nowIso() {
        return new Date().toISOString();
    }

    function cloneValue(value) {
        if (value === null || typeof value === "undefined")
            return null;

        try {
            return JSON.parse(JSON.stringify(value));
        } catch (error) {
            return String(value);
        }
    }

    function nextOperationId() {
        serial += 1;
        return String(Date.now().toString(36))
            + "-"
            + String(serial.toString(36));
    }

    function entryIndex(operationId) {
        const needle = String(operationId || "");
        if (!needle || !ensureLoaded())
            return -1;

        for (let i = 0; i < entries.length; ++i) {
            if (String((entries[i] || {}).id || "") === needle)
                return i;
        }

        return -1;
    }

    function markMutationProfile(stage, started, built, published, saved, notified) {
        lastMutationProfile = {
            stage: String(stage),
            recordMs: Math.max(0, built - started),
            entriesMs: Math.max(0, published - built),
            persistMs: Math.max(0, saved - published),
            notifyMs: Math.max(0, notified - saved),
            totalMs: Math.max(0, notified - started)
        };
    }

    function beginOperation(kind, beforeState, metadata) {
        const repo = String(repositoryPath || "").trim();
        const operationKind = String(kind || "").trim();

        if (repo && operationKind)
            ensureLoaded();
        if (!repo || !operationKind || !storageReady)
            return "";

        const mutationStarted = Date.now();
        const operationId = nextOperationId();
        const record = {
            schemaVersion: schemaVersion,
            id: operationId,
            repository: repo,
            kind: operationKind,
            status: "RUNNING",
            startedAt: nowIso(),
            completedAt: "",
            before: cloneValue(beforeState),
            after: null,
            metadata: cloneValue(metadata || {}),
            detail: "",
            recoveryClass:
                String((beforeState || {}).recoveryClass || "EVIDENCE_ONLY"),
            undoState: "NOT_IMPLEMENTED"
        };

        const recordBuiltAt = Date.now();
        const next = [record].concat(entries);

        if (next.length > maxEntries)
            next.length = maxEntries;

        entries = next;
        const entriesPublishedAt = Date.now();
        const saved = persist(record);
        const persistedAt = Date.now();
        if (!saved) {
            markMutationProfile("BEGIN_FAILED", mutationStarted,
                recordBuiltAt, entriesPublishedAt, persistedAt, persistedAt);
            return "";
        }
        operationStarted(operationId, cloneValue(record));
        markMutationProfile("BEGIN", mutationStarted,
            recordBuiltAt, entriesPublishedAt, persistedAt, Date.now());
        return operationId;
    }

    function completedRecoveryClass(previous, afterState) {
        const beforeClass =
            String((previous || {}).recoveryClass || "EVIDENCE_ONLY");
        const afterClass =
            String(
                (afterState || {}).recoveryClass
                || "EVIDENCE_ONLY"
            );

        if (beforeClass === "REF_RECOVERABLE"
                && afterClass === "REF_RECOVERABLE")
            return "REF_RECOVERABLE";

        if (beforeClass === "CONTENT_RECOVERABLE"
                && afterClass === "CONTENT_RECOVERABLE")
            return "CONTENT_RECOVERABLE";

        if (beforeClass === "EXTERNAL_RECOVERABLE"
                && afterClass === "EXTERNAL_RECOVERABLE")
            return "EXTERNAL_RECOVERABLE";

        return "EVIDENCE_ONLY";
    }

    function completeOperation(operationId, afterState, detail) {
        const mutationStarted = Date.now();
        const index = entryIndex(operationId);

        if (index < 0)
            return false;

        const next = entries.slice();
        const previous = next[index] || {};
        const record = {
            schemaVersion: Number(previous.schemaVersion || schemaVersion),
            id: String(previous.id || operationId),
            repository: String(previous.repository || repositoryPath),
            kind: String(previous.kind || "UNKNOWN"),
            status: "COMPLETE",
            startedAt: String(previous.startedAt || ""),
            completedAt: nowIso(),
            before: cloneValue(previous.before),
            after: cloneValue(afterState),
            metadata: cloneValue(previous.metadata || {}),
            detail: String(detail || ""),
            recoveryClass:
                completedRecoveryClass(previous, afterState),
            undoState: "NOT_IMPLEMENTED"
        };

        const recordBuiltAt = Date.now();
        next[index] = record;
        entries = next;
        const entriesPublishedAt = Date.now();
        const saved = persist(record);
        const persistedAt = Date.now();
        if (!saved) {
            markMutationProfile("COMPLETE_FAILED", mutationStarted,
                recordBuiltAt, entriesPublishedAt, persistedAt, persistedAt);
            return false;
        }
        operationFinished(operationId, true, cloneValue(record));
        markMutationProfile("COMPLETE", mutationStarted,
            recordBuiltAt, entriesPublishedAt, persistedAt, Date.now());
        return true;
    }

    function failOperation(operationId, afterState, detail) {
        const mutationStarted = Date.now();
        const index = entryIndex(operationId);

        if (index < 0)
            return false;

        const next = entries.slice();
        const previous = next[index] || {};
        const record = {
            schemaVersion: Number(previous.schemaVersion || schemaVersion),
            id: String(previous.id || operationId),
            repository: String(previous.repository || repositoryPath),
            kind: String(previous.kind || "UNKNOWN"),
            status: "FAILED",
            startedAt: String(previous.startedAt || ""),
            completedAt: nowIso(),
            before: cloneValue(previous.before),
            after: cloneValue(afterState),
            metadata: cloneValue(previous.metadata || {}),
            detail: String(detail || ""),
            recoveryClass: "EVIDENCE_ONLY",
            undoState: "NOT_IMPLEMENTED"
        };

        const recordBuiltAt = Date.now();
        next[index] = record;
        entries = next;
        const entriesPublishedAt = Date.now();
        const saved = persist(record);
        const persistedAt = Date.now();
        if (!saved) {
            markMutationProfile("FAIL_FAILED", mutationStarted,
                recordBuiltAt, entriesPublishedAt, persistedAt, persistedAt);
            return false;
        }
        operationFinished(operationId, false, cloneValue(record));
        markMutationProfile("FAIL", mutationStarted,
            recordBuiltAt, entriesPublishedAt, persistedAt, Date.now());
        return true;
    }

    function migrationWrite(view, verifier, path, text, label) {
        const checkpoint = view === journalFile;
        if (checkpoint) {
            journalWriteStatus = 0;
            journalWriteError = "";
        } else {
            deltaWriteStatus = 0;
            deltaWriteError = "";
        }
        view.setText(text);
        if (!requireWriteAck(checkpoint ? "CHECKPOINT" : "DELTA"))
            return false;
        // Read back from disk through a separate view before trusting it.
        verifier.path = path;
        if (String(verifier.text() || "") !== text)
            return blockStorage("MIGRATION VERIFY FAILED // " + label);
        return true;
    }

    function migrateLegacyStorage() {
        // The new checkpoint is written last, so its presence means the
        // migration finished. A crash before that simply repeats it.
        if (String(journalFile.text() || "").trim()) {
            migrationState = "CURRENT";
            return true;
        }
        const legacyJournal = String(legacyJournalFile.text() || "");
        const legacyDelta = String(legacyDeltaFile.text() || "");
        if (!legacyJournal.trim() && !legacyDelta.trim()) {
            migrationState = "NONE";
            return true;
        }
        if (legacyDelta.trim()
                && !migrationWrite(deltaFile, deltaVerifyFile, deltaPath,
                                   legacyDelta, "DELTA"))
            return false;
        const journalText = legacyJournal.trim()
            ? legacyJournal
            : JSON.stringify({ schemaVersion: schemaVersion, entries: [] });
        if (!migrationWrite(journalFile, journalVerifyFile, journalPath,
                            journalText, "CHECKPOINT"))
            return false;
        migrationState = "MIGRATED";
        console.log("GIT JOURNAL MIGRATED // repository root → "
            + Quickshell.dataDir + " (old files kept)");
        return true;
    }

    // Observe an existing managed checkpoint without granting write readiness,
    // touching legacy repository files, or repairing interrupted records.
    // The first mutation still has to use the normal owner load path.
    function observeManagedForReview() {
        if (loadRequested)
            return storageReady;
        observingManaged = true;
        try {
            return load(true) === true;
        } finally {
            observingManaged = false;
        }
    }

    function load(observeOnly) {
        if (checkpointWritesProhibited)
            return blockStorage("PROJECTED OWNER CANNOT LOAD FULL HISTORY");
        const observing = observeOnly === true;
        if (!observing)
            loadRequested = true;
        // The two FileViews use blocking initial loads. Never interpret a
        // malformed sidecar as an empty record set and start new mutations.
        storageReady = false;
        storageError = "";
        if (!observing && !migrateLegacyStorage())
            return;
        encodedEntries = [];
        encodedDeltaRecords = [];
        const raw = String(journalFile.text() || "").trim();
        const overlayRaw = String(deltaFile.text() || "").trim();
        let source = [];

        try {
            if (observing && (!raw || !overlayRaw))
                throw new Error("MANAGED JOURNAL PAIR UNAVAILABLE");
            const base = raw ? JSON.parse(raw) : {
                schemaVersion: schemaVersion,
                entries: []
            };
            if (!base || !Array.isArray(base.entries))
                throw new Error("INVALID LEGACY JOURNAL CHECKPOINT");
            checkpointGeneration = DeltaCodec.checkGeneration(
                typeof base.checkpointGeneration === "undefined"
                ? 0
                : base.checkpointGeneration
            );
            const overlay = DeltaCodec.readSidecar(
                overlayRaw, checkpointGeneration
            );
            if (observing && (base.schemaVersion !== schemaVersion || !overlay.present || overlay.stale))
                throw new Error("MANAGED JOURNAL PAIR NOT CURRENT");
            deltaRecords = overlay.rows;
            // Only trust current, already replay-validated disk records.
            // Unknown or noncanonical input keeps the ordinary cold encoder.
            if (!observing && overlay.present && !overlay.stale)
                encodedDeltaRecords = DeltaCodec.seedCanonicalCache(
                    overlayRaw, checkpointGeneration, deltaRecords);
            deltaActive = deltaRequested || overlay.present;
            source = DeltaCodec.overlay(
                base.entries, overlay.rows, maxEntries
            );
        } catch (error) {
            storageError = "JOURNAL STORAGE BLOCKED // "
                + String(error);
            console.warn(storageError);
            return;
        }

        const next = [];
        let repairedInterrupted = false;

        for (let i = 0; i < source.length; ++i) {
            const row = source[i] || {};
            const status = String(row.status || "UNKNOWN");
            // JSON.parse created these values exclusively for this journal owner.
            // Adopt the immutable nested snapshots; later mutations replace
            // records and clone any caller-owned values at the boundary.
            const metadata = row.metadata || {};
            const durableRunning =
                status === "RUNNING"
                && Boolean(metadata.durableSession);
            const interrupted =
                !observing && status === "RUNNING"
                && !durableRunning;
            // Preserve future/optional fields (Undo provenance included).
            // Only normalize interruption status and required legacy fields.
            const record = Object.assign({}, row, {
                schemaVersion: Number(row.schemaVersion || schemaVersion),
                id: String(row.id || ""),
                repository: String(row.repository || ""),
                kind: String(row.kind || "UNKNOWN"),
                status:
                    interrupted
                    ? "INTERRUPTED"
                    : status,
                startedAt: String(row.startedAt || ""),
                completedAt:
                    interrupted
                    ? nowIso()
                    : String(row.completedAt || ""),
                before: row.before === undefined ? null : row.before,
                after: row.after === undefined ? null : row.after,
                metadata: metadata,
                detail:
                    interrupted
                    ? "APPLICATION EXITED BEFORE OPERATION COMPLETION WAS RECORDED"
                    : String(row.detail || ""),
                recoveryClass:
                    interrupted
                    ? "EVIDENCE_ONLY"
                    : String(row.recoveryClass || "EVIDENCE_ONLY"),
                undoState: String(row.undoState || "NOT_IMPLEMENTED")
            });

            if (interrupted)
                repairedInterrupted = true;

            next.push(record);

            if (next.length >= maxEntries)
                break;
        }

        entries = next;
        if (observing)
            return true;
        storageReady = true;

        // Interruption repairs checkpoint both partitions before another
        // operation can be accepted.
        if (repairedInterrupted)
            persist();
    }

    function markUndoResult(
            operationId,
            undoOperationId,
            success,
            detail) {
        const index = entryIndex(operationId);

        if (index < 0)
            return false;

        const next = entries.slice();
        const record = cloneValue(next[index] || {}) || {};

        record.undoState = success ? "UNDONE" : "UNDO_FAILED";
        record.undoOperationId = String(undoOperationId || "");
        record.undoDetail = String(detail || "");
        record.undoneAt = success ? nowIso() : "";

        next[index] = record;
        entries = next;
        return persist();
    }

    function blockStorage(reason) {
        storageReady = false;
        storageError = "JOURNAL STORAGE BLOCKED // " + String(reason);
        console.warn(storageError);
        return false;
    }

    function requireWriteAck(channel) {
        const checkpoint = channel === "CHECKPOINT";
        const status = checkpoint ? journalWriteStatus : deltaWriteStatus;
        const error = checkpoint ? journalWriteError : deltaWriteError;
        if (status !== 1)
            return blockStorage(channel + " WRITE FAILED // "
                + (error || "NO SYNCHRONOUS SAVED SIGNAL"));
        return true;
    }

    function persist(record) {
        if (!storageReady)
            return false;

        try {
        const deltaEligible = record
            && (record.kind === "CONTROL/FETCH"
                || record.kind === "CONTROL/PULL");
        if (deltaActive && deltaEligible) {
            const start = Date.now();
            const revised = DeltaCodec.upsert(deltaRecords, record);
            if (revised.length < maxDeltaRecords) {
                const encoded = DeltaCodec.encodeSidecarCached(
                    checkpointGeneration, revised, encodedDeltaRecords
                );
                const serialized = encoded.text;
                const writeStarted = Date.now();
                deltaWriteStatus = 0;
                deltaWriteError = "";
                deltaFile.setText(serialized);
                if (!requireWriteAck("DELTA"))
                    return false;
                const written = Date.now();
                deltaRecords = revised;
                // Publish cache only after the synchronous sidecar save ack.
                encodedDeltaRecords = encoded.cache;
                lastPersistSerializationMs = writeStarted - start;
                lastPersistWriteMs = written - writeStarted;
                lastPersistReusedCount = encoded.reusedCount;
                return true;
            }
        }

        if (checkpointWritesProhibited)
            return blockStorage("PROJECTED OWNER CANNOT WRITE CHECKPOINT");

        // Existing behavior remains the default. A delta-active checkpoint
        // writes the full base FIRST and clears the sidecar SECOND. If the
        // app crashes between writes, generation rules ignore the stale
        // overlay because all of its rows are already in the new base.
        const start = Date.now();
        const nextGeneration = deltaActive
            ? checkpointGeneration + 1
            : checkpointGeneration;
        const encoded = JournalCodec.serializeJournal(
            schemaVersion, entries, encodedEntries,
            deltaActive ? nextGeneration : undefined
        );
        const data = encoded.text;
        const writeStarted = Date.now();
        journalWriteStatus = 0;
        journalWriteError = "";
        journalFile.setText(data);
        if (!requireWriteAck("CHECKPOINT"))
            return false;
        if (deltaActive) {
            deltaWriteStatus = 0;
            deltaWriteError = "";
            deltaFile.setText(
                DeltaCodec.encodeSidecar(nextGeneration, [])
            );
            if (!requireWriteAck("DELTA"))
                return false;
            checkpointGeneration = nextGeneration;
            deltaRecords = [];
            encodedDeltaRecords = [];
        }
        const written = Date.now();
        encodedEntries = encoded.cache;
        lastPersistSerializationMs = writeStarted - start;
        lastPersistWriteMs = written - writeStarted;
        lastPersistReusedCount = encoded.reusedCount;
        return true;
        } catch (error) {
            return blockStorage("PERSIST EXCEPTION // " + String(error));
        }
    }

    FileView {
        id: journalFile

        path: !root.checkpointWritesProhibited && (root.loadRequested || root.observingManaged) ? root.journalPath : ""
        blockLoading: true
        blockWrites: true
        atomicWrites: true
        printErrors: false
        onSaved: root.journalWriteStatus = 1
        onSaveFailed: function(error) {
            root.journalWriteStatus = -1;
            root.journalWriteError = String(error);
        }
    }

    FileView {
        id: deltaFile
        path: (root.loadRequested || root.observingManaged) ? root.deltaPath : ""
        blockLoading: true
        blockWrites: true
        atomicWrites: true
        printErrors: false
        onSaved: root.deltaWriteStatus = 1
        onSaveFailed: function(error) {
            root.deltaWriteStatus = -1;
            root.deltaWriteError = String(error);
        }
    }

    // Pre-#3404 locations, read-only. Used only by migrateLegacyStorage().
    FileView {
        id: legacyJournalFile
        path: root.loadRequested && !root.checkpointWritesProhibited ? Qt.resolvedUrl("../../git-operation-journal.json") : ""
        blockLoading: true
        printErrors: false
    }

    FileView {
        id: legacyDeltaFile
        path: root.loadRequested && !root.checkpointWritesProhibited ? Qt.resolvedUrl("../../git-operation-journal-delta.json") : ""
        blockLoading: true
        printErrors: false
    }

    // Read-back verifiers: the path is set only after a migration write,
    // which forces a fresh blocking load from disk.
    FileView {
        id: journalVerifyFile
        path: ""
        blockLoading: true
        printErrors: false
    }

    FileView {
        id: deltaVerifyFile
        path: ""
        blockLoading: true
        printErrors: false
    }

    Component.onCompleted: {
        if (!deferInitialLoad && !storageReady)
            ensureLoaded();
    }
}
