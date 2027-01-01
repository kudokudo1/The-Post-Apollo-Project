import Quickshell
import QtQuick
import QtQuick.Controls
import Quickshell.Io
import Quickshell.Wayland
import "../components"
import "../widgets"
import "../services/hospital"
import "../services/tesseract/ResizeCurve.js" as ResizeCurve

// TRASH // Bottom-left utility backed by the user's existing GIO Trash.
// The 50x50 dock button retains Power's exact edge clearances; the panel is
// larger independently, as required by the dock/widget composition contract.
PanelWindow {
    id: trashLauncher

    // File/managed-copy review remains owner-authorized (including bulk).
    // Only the face is shared with ordinary two-click Burn; right-click
    // never bypasses the exact review/receipt paths below.
    component BurnReviewButton: BurnButton {
        legacyOwnerConfirmation: true
        immediateBurnAllowed: false
        property string scopeCaption: "BURN"
        Accessible.name: scopeCaption
        ToolTip.visible: hovered && scopeCaption.length > 0
        ToolTip.text: scopeCaption
        ToolTip.delay: 350
    }

    // Presentation only: a USB-C target is never an audio plug or a file action.
    readonly property var usbCPatchPort: {
        const pose = trashUsbC.poseIn(trashLauncher.contentItem,Qt.point(trashLauncher.margins.left,(trashLauncher.screen?.height ?? 0)-trashLauncher.margins.bottom-trashLauncher.height));
        return {
            id: "trash:usb-c",
            connector: "usb-c",
            point: pose?.point ?? Qt.point(-1,-1),
            outward: pose?.outward ?? Qt.point(0,-1),
            visible: !!pose && !!trashLauncher.screen && trashUsbC.visible,
            screen: trashLauncher.screen
        };
    }
    // Physical carrier intake is a separate session reference inventory.
    // Neither admission nor return invokes GIO Trash, cleanup or Burn.
    property var carrierMediaDeck: null
    readonly property var carrierPort: {
        const p=trashCarrierSlot.mouthCenter;
        const shown=!!trashLauncher.screen && trashLauncher.visible && trashCarrierSlot.visible;
        return {screen:trashLauncher.screen,visible:shown,aperture:shown?trashCarrierSlot.openingWidth:0,
            point:shown?Qt.point(trashLauncher.margins.left+p.x,
                trashLauncher.usableHeight-trashLauncher.margins.bottom-trashLauncher.height+p.y):Qt.point(-1,-1)};
    }
    function offerTopDisc(source,object,pose,release) {return carrierIntake.offerDisc(source,object,pose,release);}
    function offerTopTape(source,object,release) {return carrierIntake.offerTape(source,object,release);}
    function hasIntakePacket(packet) {return carrierIntake.owns(packet);}
    function containsCarrierSpec(spec) {return carrierIntake.containsSpec(spec);}
    function containsCarrierPath(path) {return carrierIntake.containsPath(path);}
    TrashCarrierIntake {
        id:carrierIntake
        available:trashLauncher.menuOpen&&trashLauncher.activeMode==="trash"&&!trashLauncher.burnWarning
        port:trashLauncher.carrierPort
        mediaDeck:trashLauncher.carrierMediaDeck
        verify:request=>carrierProof.start(request)
    }
    Process {
        id:carrierProof
        property var request:null
        property bool exited:false
        property bool streamed:false
        property int exitCode:-1
        property string reply:""
        function start(exact) {
            if (request || running || !exact?.spec) return false;
            request=exact;exited=streamed=false;exitCode=-1;reply="";
            const spec=exact.spec;
            const tool=Quickshell.shellPath(spec.kind==="tape"?"scripts/media/credenza_media_source.py":"scripts/media/credenza_disc_source.py");
            const args=spec.kind==="tape"?["tape-exact",spec.path,spec.identity]
                :["disc-recheck",spec.path,spec.folder,spec.identity];
            exec(["/usr/bin/python3","-B",tool,...args]);
            return true;
        }
        stdout:StdioCollector {
            onStreamFinished:{carrierProof.reply=text.length<=16000?text:"";carrierProof.streamed=true;carrierProof.finish();}
        }
        onExited:(code,status)=>{carrierProof.exitCode=status===0?code:-1;carrierProof.exited=true;carrierProof.finish();}
        function finish(){
            if(!exited||!streamed||!request)return;
            const exact=request;request=null;exited=streamed=false;
            let proof=null;try{if(exitCode===0)proof=JSON.parse(reply);}catch(_){}
            carrierIntake.complete(exact,proof);
        }
    }

    property Item dockHost: null
    readonly property alias dockButtonItem: trashButton
    visible: !dockHost || menuOpen

    property bool menuOpen: false
    property var geometryStore:null
    readonly property alias placementOwner:placement
    // Lifecycle navigation is presentation-only until owner-specific
    // record adapters are approved. Only "trash" has destructive authority.
    property string activeMode: "trash"
    readonly property var lifecycleModes: ["cleanup", "archive", "trash", "burn"]
    // Swipe/Hunt use pointer dragging inside the work area. When the outer
    // page cannot fit on screen, provide buttons outside that gesture area.
    readonly property bool cleanupScrollRailVisible:
        activeMode === "cleanup"
        // In narrow queue review the queue list owns scrolling. Do not
        // waste its action space on a second, competing page scroll rail.
        && !cleanupQueueFocused
        && (chassisSize === "compact"
            || (cameraCleanupController
                && (cameraCleanupController.cleanupTechnique === "swipe"
                    || cameraCleanupController.cleanupTechnique === "hunt")
                && frameHeight < 661))

    // The Cleanup UI itself now lives here; CameraW supplies only its
    // established scan, queue, preview and recoverable file operation logic.
    property var cameraCleanupController: null
    readonly property var cleanupContentView: cleanupViewLoader.item
    property int cameraCleanupQueueCount: 0
    property bool cameraCleanupBusy: false

    // Universal record inventory v1. Read-only and source-owned. The index
    // carries NO archive/trash/burn actions for Weather or demo web scrapes.
    property var archiveRows: []
    property var archiveSources: []
    property bool archiveBusy: false
    property string archiveState: "NOT_SCANNED"
    property string archiveFilter: "all"
    property string archiveSearchText: ""

    // V2 independently stored immutable copies. READ-ONLY page inventory.
    // This never joins the GIO/legacy managed-copy Burn permissions.
    property var archiveV2Rows: []
    property string archiveV2State: "NOT_SCANNED"
    property bool archiveV2Busy: false
    property int archiveV2Total: 0
    // V2h reports real file footprint and the fixed copy budget, never a
    // deletion permission or an estimate from payload length alone.
    property var archiveCapacity: null
    // Only confirmed read-only SQLite capacity measurements drive the bar.
    // This is real charged DB + journal usage, not an illustrative progress.
    readonly property real archiveCapacityRatio: archiveCapacity && archiveCapacity.diskQuotaBytes > 0 ? Math.min(1, Math.max(0, archiveCapacity.chargedBytes / archiveCapacity.diskQuotaBytes)) : 0
    readonly property real archiveCapacityPercent: archiveCapacityRatio * 100
    // Tiny nonzero archives should never be mislabeled as 0.00% used.
    readonly property string archiveCapacityPercentText: archiveCapacityRatio > 0
        && archiveCapacityPercent < 0.01 ? "<0.01%" : archiveCapacityPercent.toFixed(2) + "%"
    readonly property color archiveCapacityColor: !archiveCapacity ? Colors.cyan
        : archiveCapacityRatio >= 1 ? Colors.red
        : archiveCapacityRatio >= 0.80 ? Colors.orange : Colors.cyan
    readonly property string archiveCapacityUsedText: !archiveCapacity ? "UNKNOWN"
        : archiveCapacity.chargedBytes < 1048576
        ? (archiveCapacity.chargedBytes / 1024).toFixed(1) + " KiB"
        : (archiveCapacity.chargedBytes / 1048576).toFixed(2) + " MiB"
    property bool archiveV2HasMore: false
    property string archiveV2NextCursor: ""
    property int archiveV2Page: 0
    property var archiveV2Cursors: [""]
    property int archiveV2PendingPage: -1
    property string archiveV2PendingCursor: ""
    property string archiveV2AppliedQuery: ""
    property string archiveV2PendingQuery: ""
    // V2j: intentionally on-demand. A complete metadata-chain audit can be
    // expensive; it must never be mislabeled as payload or signed verification.
    property bool archiveChainBusy: false
    property var archiveChainReport: null
    property string archiveChainState: "NOT AUDITED"

    // Only the two allowlisted source-row pilots can make a V2 snapshot.
    // Preview reads the owner and returns a witness; the second explicit
    // click revalidates that witness and writes only an independent copy.
    property bool snapshotBusy: false
    property string snapshotPendingAction: ""
    property string snapshotRecordId: ""
    property string snapshotSourceKind: ""
    property string snapshotIdentifier: ""
    property string snapshotTimestamp: ""
    property string snapshotWitness: ""
    property string snapshotStatus: "IDLE"
    readonly property bool archiveV2QueryDirty:
        archiveSearchText.trim() !== archiveV2AppliedQuery

    // Trash++-owned local research copies are separate from source records.
    // Finance's original DEMO crawl stays read-only, and Hospital/Weather are
    // never write targets. Revision increments protect concurrent changes.
    property var researchRows: []
    property int researchRevision: 0
    property int researchBinCount: 0
    property string researchBinDigest: ""
    property bool researchBusy: false
    property string researchPending: ""
    property string researchState: "NOT_SCANNED"
    property string researchBurnId: ""
    property string researchBurnScope: "" // "" | "copy" | "all"
    property string researchBurnTitle: ""
    property int researchBurnRevision: -1
    property int researchBurnCount: 0
    property string researchBurnDigest: ""
    property bool researchBurnPointerRelocated: false
    property bool researchBurnClickArmed: false
    property bool researchBurnLoadComplete: false
    property real researchBurnLoadProgress: 0

    // One Burn view + one confirmation + one post-operation receipt.
    // System files remain GIO-owned; copies remain managed-store-owned.
    property string burnFilter: "all" // all | files | records | events | research
    property string burnUiStage: "" // "" | clicked | working | result | error
    property var burnReceiptItems: []
    property int burnReceiptCount: 0
    property int burnReceiptRequested: 0
    property bool burnReceiptVerified: false
    property string burnReceiptMessage: ""
    property string burnReceiptScope: ""
    readonly property bool burnConfirmationOpen:
        confirmMode !== "" || researchBurnId !== "" || burnUiStage !== ""
    readonly property var burnDisplayRows: {
        const fileRows = (burnFilter === "all" || burnFilter === "files")
            ? items.map(function(row) {
                return {entryType:"file", title:row.name, name:row.name,
                        original:row.original, uri:row.uri,
                        originLabel:row.originLabel};
            }) : [];
        const copyRows = researchBinRows.filter(function(row) {
            return burnFilter !== "files"
                   && (burnFilter !== "events" || row.kind === "SAVED EVENT")
                   && (burnFilter !== "research" || row.kind === "SAVED RESEARCH");
        }).map(function(row) {
            return {entryType:"record", title:row.title, record:row,
                    originLabel:row.source + " // " + row.recordedAt};
        });
        return fileRows.concat(copyRows);
    }

    function showBurnReceipt(payload, scope, attempted) {
        // Accept only an explicit backend outcome, never a guessed success.
        const list = payload && Array.isArray(payload.burnedItems)
            ? payload.burnedItems : [];
        // Up to 2,500 GIO files plus 64 bounded managed copies.
        burnReceiptItems = list.slice(0, 2564).map(function(row) {
            return {name:String(row.name || "UNNAMED"),
                    kind:String(row.kind || "UNKNOWN"),
                    source:String(row.source || row.original || "")};
        });
        burnReceiptCount = burnReceiptItems.length;
        burnReceiptRequested = attempted;
        burnReceiptVerified = payload && payload.verified === true
                              && payload.partial !== true
                              && burnReceiptCount === attempted;
        burnReceiptScope = scope;
        burnReceiptMessage = burnReceiptVerified
            ? "BURN VERIFIED // " + burnReceiptCount + " ITEMS"
            : "PARTIAL OR UNVERIFIED // "
              + burnReceiptCount + " CONFIRMED OF " + attempted;
        burnUiStage = "result";
        activeMode = "burn";
    }

    function failBurnReceipt(message) {
        burnReceiptVerified = false;
        burnReceiptMessage = "NOT CONFIRMED // "
                             + String(message || "BACKEND UNAVAILABLE");
        burnUiStage = "error";
        activeMode = "burn";
    }

    function dismissBurnReceipt() {
        if (burnUiStage === "working" || burnUiStage === "clicked")
            return false;
        burnCommitDelay.stop();
        clearConfirmation();
        clearResearchBurn();
        burnUiStage = "";
        burnReceiptItems = [];
        burnReceiptCount = 0;
        burnReceiptRequested = 0;
        burnReceiptVerified = false;
        burnReceiptMessage = "";
        burnReceiptScope = "";
        activeMode = "burn";
        return true;
    }

    readonly property var researchBinRows: researchRows.filter(function(row) {
        return row.state === "trashed";
    })
    readonly property var archiveFilteredRows: archiveRows.concat(researchRows)
        .concat(archiveV2QueryDirty ? [] : archiveV2Rows).filter(function(row) {
        const selected = archiveFilter;
        // V2 copies appear only in ALL and COPIES. Old BIN actions never see them.
        if (row.kind === "V2 SNAPSHOT"
                && selected !== "all" && selected !== "copies") return false;
        if (selected === "events" && row.kind !== "EVENT HISTORY") return false;
        if (selected === "dossiers" && row.kind !== "SAVED DOSSIER") return false;
        if (selected === "scrapes" && row.kind !== "WEB SCRAPE") return false;
        if (selected === "hub" && row.kind !== "HUB NOTE"
                               && row.kind !== "HUB TASK") return false;
        if (selected === "copies" && row.kind !== "V2 SNAPSHOT"
                && ((row.kind !== "SAVED RESEARCH"
                     && row.kind !== "SAVED EVENT")
                    || row.state !== "archived")) return false;
        if (selected === "bin" && ((row.kind !== "SAVED RESEARCH"
                                   && row.kind !== "SAVED EVENT")
                                   || row.state !== "trashed")) return false;
        const q = archiveSearchText.trim().toLowerCase();
        return !q || (String(row.title) + " " + String(row.source)
                      + " " + String(row.details) + " " + String(row.id)
                      + " " + String(row.ownerId || "")
                      + " " + String(row.resourceId || ""))
                     .toLowerCase().indexOf(q) >= 0;
    })

    function refreshArchive() {
        if (!menuOpen || activeMode !== "archive" || archiveBusy)
            return false;
        archiveBusy = true;
        archiveState = "SCANNING";
        archiveProcess.exec([
            "python3", "-I", "-B",
            Quickshell.shellPath("scripts/trash/record_index.py"),
            "index", Quickshell.dataDir
        ]);
        return true;
    }

    function consumeArchive(raw) {
        if (!archiveBusy)
            return;
        archiveBusy = false;
        let reply = null;
        try { reply = JSON.parse(String(raw || "").trim()); }
        catch (error) {
            archiveState = "STALE // INVALID INDEX RESPONSE";
            return;
        }
        if (!reply || reply.ok !== true || reply.kind !== "record-index"
                || reply.readOnly !== true
                || !Array.isArray(reply.items) || !Array.isArray(reply.sources)) {
            archiveState = "STALE // SOURCE INDEX UNAVAILABLE";
            return;
        }
        archiveRows = reply.items;
        archiveSources = reply.sources;
        archiveState = "READY";
    }

    function refreshArchiveV2(targetPage, cursor, query) {
        if (!menuOpen || activeMode !== "archive"
                || archiveV2Busy || archiveChainBusy)
            return false;
        // The index may have changed since the last full audit.
        archiveChainReport = null;
        archiveChainState = "NOT AUDITED";
        const requested = Number(targetPage);
        const token = String(cursor || "");
        const needle = typeof query === "string"
            ? query.trim() : archiveV2AppliedQuery;
        if (!Number.isInteger(requested) || requested < 0
                || requested > 9999 || token.length > 64
                || needle.length > 80 || /[\u0000-\u001f\u007f]/.test(needle)) {
            archiveV2State = "INVALID SEARCH // MAX 80 CHARACTERS";
            return false;
        }
        archiveV2Busy = true;
        archiveV2State = "SEARCHING // READ ONLY";
        archiveV2PendingPage = requested;
        archiveV2PendingCursor = token;
        archiveV2PendingQuery = needle;
        // The final argument is a parameterized search string, never SQL or
        // an arbitrary path. Blank cursor and query are explicit arguments.
        archiveV2Process.exec([
            "python3", "-I", "-B",
            Quickshell.shellPath("scripts/trash/archive_v2_index.py"),
            "index", Quickshell.dataDir, token, needle
        ]);
        return true;
    }

    function auditArchiveChain() {
        if (!menuOpen || activeMode !== "archive" || archiveChainBusy
                || snapshotBusy || archiveV2Busy || researchBusy || busy)
            return false;
        archiveChainBusy = true;
        archiveChainReport = null;
        archiveChainState = "AUDITING // READ ONLY";
        archiveChainProcess.exec([
            "python3", "-I", "-B",
            Quickshell.shellPath("scripts/trash/archive_v2_chain_audit.py"),
            "audit", Quickshell.dataDir
        ]);
        return true;
    }

    function consumeArchiveChain(raw) {
        if (!archiveChainBusy)
            return;
        archiveChainBusy = false;
        let reply = null;
        try { reply = JSON.parse(String(raw || "").trim()); }
        catch (error) {
            archiveChainReport = null;
            archiveChainState = "FAILED // INVALID AUDIT RESPONSE";
            return;
        }
        if (!reply || reply.ok !== true || reply.kind !== "archive-v2-chain-audit"
                || reply.readOnly !== true || reply.payloadVerified !== false
                || reply.authentication !== "UNSIGNED_LOCAL"
                || reply.completeness !== "DATABASE_LOCAL_ONLY"
                || ["NOT_INSTALLED", "EMPTY", "LEGACY_ONLY", "CHAIN_CONSISTENT"]
                    .indexOf(reply.state) < 0
                || !Number.isInteger(reply.snapshotCount) || reply.snapshotCount < 0
                || !Number.isInteger(reply.receiptCount) || reply.receiptCount < 0
                || !Number.isInteger(reply.legacyCount) || reply.legacyCount < 0
                || !Number.isInteger(reply.sourceCount) || reply.sourceCount < 0
                || reply.snapshotCount !== reply.receiptCount + reply.legacyCount
                || reply.sourceCount > reply.snapshotCount
                || (reply.state === "NOT_INSTALLED" && reply.snapshotCount !== 0)
                || (reply.state === "EMPTY" && reply.snapshotCount !== 0)
                || (reply.state === "LEGACY_ONLY"
                    && (reply.receiptCount !== 0 || reply.snapshotCount === 0))
                || (reply.state === "CHAIN_CONSISTENT" && reply.receiptCount === 0)) {
            archiveChainReport = null;
            const code = reply && typeof reply.error === "string"
                && /^[A-Z0-9_]{1,80}$/.test(reply.error)
                ? reply.error : "CHAIN_AUDIT_REFUSED";
            archiveChainState = "FAILED // " + code;
            return;
        }
        archiveChainReport = reply;
        archiveChainState = reply.state === "CHAIN_CONSISTENT"
            ? "LOCAL CHAIN CONSISTENT // UNSIGNED"
            : reply.state === "LEGACY_ONLY"
            ? "LEGACY ONLY // NO RECEIPTS"
            : reply.state === "EMPTY" ? "EMPTY ARCHIVE // NO RECEIPTS"
            : "NO ARCHIVE DATABASE";
    }

    function pageArchiveV2(direction) {
        if (archiveV2Busy || archiveV2QueryDirty
                || !menuOpen || activeMode !== "archive"
                || (direction !== 1 && direction !== -1))
            return false;
        if (direction === 1 && archiveV2HasMore
                && archiveV2NextCursor !== "")
            return refreshArchiveV2(archiveV2Page + 1, archiveV2NextCursor,
                                    archiveV2AppliedQuery);
        if (direction === -1 && archiveV2Page > 0)
            return refreshArchiveV2(archiveV2Page - 1,
                                    archiveV2Cursors[archiveV2Page - 1],
                                    archiveV2AppliedQuery);
        return false;
    }

    function consumeArchiveV2(raw) {
        if (!archiveV2Busy)
            return;
        archiveV2Busy = false;
        let reply = null;
        try { reply = JSON.parse(String(raw || "").trim()); }
        catch (error) {
            archiveV2Rows = [];
            archiveCapacity = null;
            archiveV2State = "STALE // INVALID COPY INDEX RESPONSE";
            return;
        }
        if (!reply || reply.ok !== true || reply.kind !== "archive-v2-index"
                || reply.readOnly !== true
                || reply.query !== archiveV2PendingQuery
                || !Array.isArray(reply.items)
                || reply.items.length > 25 || typeof reply.total !== "number"
                || !Number.isInteger(reply.total) || reply.total < 0
                || typeof reply.hasMore !== "boolean"
                || (reply.hasMore && (typeof reply.nextCursor !== "string"
                                      || reply.nextCursor.length > 64))
                || (reply.capacity !== null
                    && (!reply.capacity
                        || !Number.isInteger(reply.capacity.chargedBytes)
                        || reply.capacity.chargedBytes < 0
                        || !Number.isInteger(reply.capacity.diskQuotaBytes)
                        || reply.capacity.diskQuotaBytes < 1
                        || !Number.isInteger(reply.capacity.remainingBytes)
                        || reply.capacity.remainingBytes < 0
                        || ["READY", "FULL"].indexOf(
                            reply.capacity.capacityState) < 0))) {
            archiveV2Rows = [];
            archiveCapacity = null;
            archiveV2State = "STALE // " + String(reply && reply.error
                                                  || "COPY INDEX UNAVAILABLE");
            return;
        }
        for (let i = 0; i < reply.items.length; i++) {
            const item = reply.items[i];
            if (!item || item.kind !== "V2 SNAPSHOT"
                    || item.copyOnly !== true || item.verified !== false
                    || item.state !== "archived-v2" || !item.capabilities
                    || item.capabilities.trash !== false
                    || item.capabilities.restore !== false
                    || item.capabilities.burn !== false) {
                archiveV2Rows = [];
                archiveCapacity = null;
                archiveV2State = "STALE // COPY PERMISSIONS INVALID";
                return;
            }
        }
        if (archiveV2PendingPage === 0)
            archiveV2Cursors = [""];
        else if (archiveV2PendingPage === archiveV2Page + 1) {
            const next = archiveV2Cursors.slice(0, archiveV2Page + 1);
            next.push(archiveV2PendingCursor);
            archiveV2Cursors = next;
        }
        archiveV2Page = archiveV2PendingPage;
        archiveV2PendingPage = -1;
        archiveV2PendingCursor = "";
        archiveV2AppliedQuery = archiveV2PendingQuery;
        archiveV2PendingQuery = "";
        archiveV2Rows = reply.items;
        archiveCapacity = reply.capacity;
        archiveV2Total = reply.total;
        archiveV2HasMore = reply.hasMore;
        archiveV2NextCursor = reply.nextCursor || "";
        archiveV2State = reply.state === "NOT_INSTALLED"
            ? "NO READ-ONLY COPIES INSTALLED"
            : archiveV2AppliedQuery !== ""
            ? "READY // SEARCHED ALL COPIES" : "READY // READ ONLY";
    }

    function runResearch(action, args) {
        if (!menuOpen || researchBusy
                || (researchBurnId !== ""
                    && !(burnUiStage === "working"
                         && ["burn", "burn-all"].indexOf(action) >= 0))
                || (activeMode !== "archive" && activeMode !== "burn"
                    && !(activeMode === "trash"
                         && ["list", "restore", "burn"].indexOf(action) >= 0)))
            return false;
        if (["list", "archive", "archive-event", "trash", "restore", "burn",
             "burn-all"].indexOf(action) < 0)
            return false;
        if (activeMode === "trash"
                && ["list", "restore", "burn"].indexOf(action) < 0)
            return false;
        researchBusy = true;
        researchPending = action;
        researchState = action.toUpperCase() + " // REQUESTED";
        researchProcess.exec([
            "python3", "-I", "-B",
            Quickshell.shellPath("scripts/trash/research_records.py"),
            action, Quickshell.dataDir
        ].concat(args || []));
        return true;
    }

    function refreshResearch() {
        if (researchBurnId !== "")
            return false;
        return runResearch("list", []);
    }

    function consumeResearch(raw) {
        if (!researchBusy)
            return;
        const action = researchPending;
        researchPending = "";
        researchBusy = false;
        let payload = null;
        try { payload = JSON.parse(String(raw || "").trim()); }
        catch (error) {
            researchState = "STALE // INVALID MANAGED RESPONSE";
            if (action === "burn" || action === "burn-all"
                    || action === "burn-combined")
                failBurnReceipt(researchState);
            return;
        }
        if (!payload || payload.ok !== true
                || payload.kind !== "managed-research"
                || !Array.isArray(payload.items)
                || typeof payload.revision !== "number"
                || typeof payload.binCount !== "number"
                || typeof payload.binDigest !== "string") {
            researchState = "STALE // " + String(payload && payload.error
                                                || "RESEARCH STORE UNAVAILABLE");
            if (action === "burn" || action === "burn-all"
                    || action === "burn-combined")
                failBurnReceipt(researchState);
            return;
        }
        researchRows = payload.items;
        researchRevision = payload.revision;
        researchBinCount = payload.binCount;
        researchBinDigest = payload.binDigest;
        researchState = action === "list" ? "READY // SAVED RESEARCH"
                                         : action.toUpperCase() + " // COMPLETE";
        if (action === "burn" || action === "burn-all"
                    || action === "burn-combined") {
            const expected = researchBurnScope === "all"
                             ? researchBurnCount : 1;
            showBurnReceipt(payload, researchBurnScope === "all"
                            ? "MANAGED COPIES // ALL" : "MANAGED COPY",
                            expected);
        }
    }

    function snapshotSource(row) {
        if (!row || !row.id || !row.capabilities
                || row.capabilities.saveCopy !== true)
            return null;
        const found = archiveRows.find(function(item) {
            return item.id === row.id && item.kind === row.kind
                   && item.ownerId === row.ownerId;
        });
        if (!found)
            return null;
        if (row.kind === "WEB SCRAPE" && found.ownerId === "demo-scrape"
                && row.sourceUrl === found.sourceUrl
                && row.sourceObservedAt === found.sourceObservedAt
                && typeof row.sourceUrl === "string"
                && typeof row.sourceObservedAt === "string")
            return {kind:"demo", id:String(row.sourceUrl),
                    stamp:String(row.sourceObservedAt)};
        if (row.kind === "EVENT HISTORY" && found.ownerId === "weather-events"
                && row.sourceEventKey === found.sourceEventKey
                && row.sourceLastCapturedAtMs === found.sourceLastCapturedAtMs
                && typeof row.sourceEventKey === "string"
                && typeof row.sourceLastCapturedAtMs === "number")
            return {kind:"weather", id:String(row.sourceEventKey),
                    stamp:String(row.sourceLastCapturedAtMs)};
        return null;
    }

    function clearSnapshotArm() {
        snapshotRecordId = "";
        snapshotSourceKind = "";
        snapshotIdentifier = "";
        snapshotTimestamp = "";
        snapshotWitness = "";
    }

    function requestSnapshot(row) {
        if (!menuOpen || activeMode !== "archive" || snapshotBusy
                || busy || researchBusy || archiveBusy || archiveChainBusy
                || confirmMode !== ""
                || researchBurnId !== "" || burnUiStage !== "")
            return false;
        const source = snapshotSource(row);
        if (!source)
            return false;
        const confirming = snapshotRecordId === String(row.id)
                           && snapshotSourceKind === source.kind
                           && snapshotIdentifier === source.id
                           && snapshotTimestamp === source.stamp
                           && /^[0-9a-f]{64}$/.test(snapshotWitness);
        if (!confirming) {
            clearSnapshotArm();
            snapshotRecordId = String(row.id);
            snapshotSourceKind = source.kind;
            snapshotIdentifier = source.id;
            snapshotTimestamp = source.stamp;
        }
        snapshotBusy = true;
        snapshotPendingAction = confirming ? "capture" : "preview";
        snapshotStatus = confirming ? "SAVING // IMMUTABLE COPY"
                                    : "CHECKING // SOURCE REVISION";
        const args = ["python3", "-I", "-B",
            Quickshell.shellPath("scripts/trash/archive_v2_capture_cli.py"),
            snapshotPendingAction, Quickshell.dataDir, source.kind,
            source.id, source.stamp];
        if (confirming)
            args.push(snapshotWitness);
        snapshotCaptureProcess.exec(args);
        return true;
    }

    function consumeSnapshot(raw) {
        if (!snapshotBusy)
            return;
        const action = snapshotPendingAction;
        snapshotBusy = false;
        snapshotPendingAction = "";
        let reply = null;
        try { reply = JSON.parse(String(raw || "").trim()); }
        catch (error) {
            snapshotStatus = "STALE // INVALID SNAPSHOT RECEIPT";
            clearSnapshotArm();
            return;
        }
        if (!reply || reply.ok !== true || reply.sourceKind !== snapshotSourceKind) {
            snapshotStatus = "COPY REFUSED // " + String(reply && reply.error
                                                       || "SOURCE UNAVAILABLE");
            clearSnapshotArm();
            return;
        }
        if (action === "preview") {
            const preview = reply.preview;
            if (reply.kind !== "snapshot-preview-v2" || reply.readOnly !== true
                    || !preview || !/^[0-9a-f]{64}$/.test(preview.sourceRevision)
                    || preview.ownerId !== (snapshotSourceKind === "demo"
                                           ? "demo-scrape" : "weather-events")) {
                snapshotStatus = "STALE // INVALID SOURCE PREVIEW";
                clearSnapshotArm();
                return;
            }
            // Navigating away or closing the panel revokes the preview.
            if (!menuOpen || activeMode !== "archive"
                    || archiveRows.findIndex(function(r) {
                        return r.id === snapshotRecordId
                               && snapshotSource(r) !== null;
                    }) < 0) {
                snapshotStatus = "IDLE";
                clearSnapshotArm();
                return;
            }
            snapshotWitness = preview.sourceRevision;
            snapshotStatus = "SOURCE CHECKED // CLICK CONFIRM COPY";
            return;
        }
        const receipt = reply.receipt;
        if (action !== "capture" || reply.kind !== "snapshot-captured-v2"
                || reply.copyOnly !== true || !receipt
                || !/^[0-9a-f]{32}$/.test(receipt.id)
                || receipt.sourceRevision !== snapshotWitness
                || receipt.ownerId !== (snapshotSourceKind === "demo"
                                       ? "demo-scrape" : "weather-events")
                || !/^[0-9a-f]{64}$/.test(receipt.sha256)
                || typeof receipt.size !== "number" || receipt.size < 1) {
            snapshotStatus = "STALE // INVALID COPY RECEIPT";
            clearSnapshotArm();
            return;
        }
        snapshotStatus = "SAVED // INDEPENDENT READ-ONLY COPY";
        clearSnapshotArm();
        if (menuOpen && activeMode === "archive")
            Qt.callLater(function() {
                if (trashLauncher.menuOpen
                        && trashLauncher.activeMode === "archive")
                    trashLauncher.refreshArchiveV2(
                        0, "", trashLauncher.archiveSearchText.trim());
            });
    }

    function saveDemoCopy(row) {
        if (!row || row.kind !== "WEB SCRAPE" || !row.sourceUrl
                || !row.sourceObservedAt)
            return false;
        return runResearch("archive", [
            String(row.sourceUrl), String(row.sourceObservedAt),
            String(researchRevision)
        ]);
    }

    function saveWeatherEventCopy(row) {
        if (!row || row.kind !== "EVENT HISTORY"
                || !row.sourceEventKey
                || typeof row.sourceLastCapturedAtMs !== "number")
            return false;
        return runResearch("archive-event", [
            String(row.sourceEventKey),
            String(row.sourceLastCapturedAtMs),
            String(researchRevision)
        ]);
    }

    function trashResearchCopy(row) {
        if (!row || (row.kind !== "SAVED RESEARCH"
                      && row.kind !== "SAVED EVENT")
                || row.state !== "archived")
            return false;
        return runResearch("trash", [String(row.id), String(researchRevision)]);
    }

    function restoreResearchCopy(row) {
        if (!row || (row.kind !== "SAVED RESEARCH"
                      && row.kind !== "SAVED EVENT")
                || row.state !== "trashed")
            return false;
        return runResearch("restore", [String(row.id), String(researchRevision)]);
    }

    // U3 // The new shared ActionDeck only requests review. This Trash-owned
    // adapter maps a strict store-counter witness back to the existing
    // recoverable managed-copy backend. It never touches source-owned records.
    function reviewManagedCopyAction(operation, ownerId, resourceId,
                                     expectedRevision) {
        if (!menuOpen || activeMode !== "archive" || busy || researchBusy
                || archiveBusy || archiveV2Busy || snapshotBusy
                || researchBurnId !== "" || confirmMode !== ""
                || burnUiStage !== ""
                || ownerId !== "trashpp-managed-copy"
                || (operation !== "trash" && operation !== "restore")
                || !/^[0-9a-f]{32}$/.test(resourceId)
                || !/^(0|[1-9][0-9]{0,9})$/.test(expectedRevision)
                || expectedRevision !== String(researchRevision))
            return false;
        const expectedState = operation === "trash" ? "archived" : "trashed";
        const row = researchRows.find(function(item) {
            return item.id === resourceId
                   && (item.kind === "SAVED RESEARCH"
                       || item.kind === "SAVED EVENT")
                   && item.state === expectedState;
        });
        if (!row)
            return false;
        return operation === "trash"
               ? trashResearchCopy(row) : restoreResearchCopy(row);
    }

    function clearResearchBurn() {
        researchBurnArmAnimation.stop();
        researchBurnId = "";
        researchBurnScope = "";
        researchBurnTitle = "";
        researchBurnRevision = -1;
        researchBurnCount = 0;
        researchBurnDigest = "";
        researchBurnPointerRelocated = false;
        researchBurnClickArmed = false;
        researchBurnLoadComplete = false;
        researchBurnLoadProgress = 0;
    }

    function armResearchBurn(row) {
        if (!menuOpen || researchBusy || busy || confirmMode !== ""
                || researchBurnId !== "" || burnUiStage !== ""
                || !row || (row.kind !== "SAVED RESEARCH"
                            && row.kind !== "SAVED EVENT")
                || row.state !== "trashed"
                || researchRows.findIndex(function(r) {
                       return r.id === row.id && r.state === "trashed";
                   }) < 0)
            return false;
        researchBurnId = String(row.id);
        researchBurnScope = "copy";
        researchBurnTitle = String(row.title);
        researchBurnRevision = researchRevision;
        researchBurnPointerRelocated = false;
        researchBurnClickArmed = false;
        researchBurnLoadComplete = false;
        researchBurnLoadProgress = 0;
        activeMode = "burn";
        return true;
    }

    function armResearchBurnAll() {
        if (!menuOpen || activeMode !== "burn" || researchBusy || busy
                || confirmMode !== "" || researchBurnId !== ""
                || burnUiStage !== "" || researchBinCount < 1
                || researchBinCount !== researchBinRows.length
                || researchBinDigest.length !== 64)
            return false;
        researchBurnId = "__managed_bin_all__"; // impossible record ID
        researchBurnScope = "all";
        researchBurnTitle = researchBinCount + " TRASHED MANAGED COPIES";
        researchBurnCount = researchBinCount;
        researchBurnDigest = researchBinDigest;
        researchBurnRevision = researchRevision;
        researchBurnPointerRelocated = false;
        researchBurnClickArmed = false;
        researchBurnLoadComplete = false;
        researchBurnLoadProgress = 0;
        return true;
    }

    function advanceResearchBurn() {
        const isCombined = confirmMode === "combined";
        const isFile = confirmMode === "item" || confirmMode === "all"
                       || isCombined;
        const isCopy = researchBurnId !== "";
        if (burnUiStage !== "" || (!isFile && !isCopy)
                || !researchBurnPointerRelocated || researchBusy || busy
                || (isCopy && researchBurnRevision !== researchRevision)
                || (isCombined && (!indexReady || lastError
                    || researchBurnRevision !== researchRevision
                    || researchBurnCount !== researchBinCount
                    || researchBurnCount !== researchBinRows.length
                    || researchBurnDigest !== researchBinDigest))
                || (isFile && (confirmMode === "all" || isCombined)
                    && (confirmRevision !== revision
                        || confirmCount !== total)))
            return false;
        if (!researchBurnClickArmed) {
            researchBurnClickArmed = true;
            researchBurnLoadComplete = false;
            researchBurnLoadProgress = 0;
            researchBurnArmAnimation.restart();
            return true;
        }
        if (!researchBurnLoadComplete)
            return false;
        // Display the clicked magenta feedback first. Deletion starts only
        // after a separate short, visible feedback interval.
        burnUiStage = "clicked";
        burnCommitDelay.restart();
        return true;
    }

    function confirmResearchBurn() {
        if (!researchBurnId || !researchBurnPointerRelocated
                || !researchBurnClickArmed || !researchBurnLoadComplete
                || burnUiStage !== "working"
                || researchBurnRevision !== researchRevision
                || researchBusy || busy)
            return false;
        if (researchBurnScope === "all") {
            if (activeMode !== "burn"
                    || researchBurnCount < 1
                    || researchBurnCount !== researchBinCount
                    || researchBurnCount !== researchBinRows.length
                    || researchBurnDigest !== researchBinDigest)
                return false;
            const rev = researchBurnRevision;
            const count = researchBurnCount;
            const digest = researchBurnDigest;
            return runResearch("burn-all", [
                String(rev), String(count), digest,
                "BURN_ALL_MANAGED_COPIES_CONFIRMED"
            ]);
        }
        if (researchBurnScope !== "copy"
                || researchRows.findIndex(function(row) {
                    return row.id === researchBurnId && row.state === "trashed";
                }) < 0)
            return false;
        const id = researchBurnId;
        const rev = researchBurnRevision;
        return runResearch("burn", [
            id, String(rev), "BURN_SAVED_COPY_CONFIRMED"
        ]);
    }

    function requestCameraCleanup(technique) {
        const requested = String(technique || "");
        if (!menuOpen || activeMode !== "cleanup" || confirmMode !== ""
                || cameraCleanupBusy || !cameraCleanupController
                || ["batch", "grid", "swipe", "hunt", "desktop", "queue"]
                    .indexOf(requested) < 0)
            return false;
        const accepted = cameraCleanupController.openCleanupFromTrash(requested);
        if (!accepted) {
            status = "CLEANUP // CAMERA SCAN BUSY OR UNAVAILABLE";
            return false;
        }
        status = "CLEANUP // " + requested.toUpperCase()
                 + " // SHARED CAMERA QUEUE";
        return true;
    }

    function setMode(nextMode) {
        const requested = String(nextMode || "");
        if (busy || researchBusy || snapshotBusy || confirmMode !== ""
                || researchBurnId !== "" || burnUiStage !== ""
                || lifecycleModes.indexOf(requested) < 0)
            return false;
        if (requested === "cleanup" && activeMode !== "cleanup") {
            if (!cameraCleanupController || cameraCleanupBusy
                    || !cameraCleanupController.openCleanupFromTrash("batch")) {
                status = "CLEANUP // CAMERA SCAN BUSY OR UNAVAILABLE";
                return false;
            }
        }
        if (activeMode === "cleanup" && requested !== "cleanup"
                && cameraCleanupController)
            cameraCleanupController.suspendHostedCleanup();
        if (requested !== "archive") {
            clearSnapshotArm();
            snapshotStatus = "IDLE";
        }
        activeMode = requested;
        if (menuOpen)
            Qt.callLater(function() {
                if (trashLauncher.activeMode === "archive") {
                    trashLauncher.refreshArchive();
                    trashLauncher.refreshResearch();
                    trashLauncher.refreshArchiveV2(0, "",
                                                   trashLauncher.archiveSearchText.trim());
                } else if (trashLauncher.activeMode === "burn"
                           || trashLauncher.activeMode === "trash")
                    trashLauncher.refreshResearch();
            });
        return true;
    }

    // Four chassis sizes share ONE mapped PanelWindow. The dock button never
    // changes its 50x50 geometry or 25px-left/20px-bottom position.
    property int sizeTick: 0
    readonly property var chassisSizes: ["compact", "medium", "large", "full"]
    // Keep the established inner interaction profiles until their actual
    // notches. Full is the shell's tray sentinel, never a near-max width.
    readonly property string chassisSize:
        sizeTick === 100 ? "full" : sizeTick >= 67 ? "large" : sizeTick >= 33 ? "medium" : "compact"
    readonly property int usableWidth: screen ? screen.width : 2560
    readonly property int usableHeight: screen ? screen.height : 1440
    // Top bar is 70px; keep a 10px gap below it. The bottom-anchored
    // PanelWindow places this frame 85px above its top when height is
    // converted to the visible menu coordinate (90px shell + 10px margin
    // - 15px frame offset). Reserving 165px gives an 80px menu top.
    readonly property int fullHeightReserve: 70 + 10 + 85
    // QUEUE is a focused review screen in the two narrow chassis sizes:
    // one internal list scroll and its pinned TRASH action, no outer scroll.
    readonly property bool cleanupQueueFocused:
        activeMode === "cleanup" && !!cameraCleanupController
        && cameraCleanupController.cleanupQueueOpen
        && (chassisSize === "compact" || chassisSize === "medium")
    readonly property var sizeStops: chassisSizes.map((level,index) => {
        const widthBudget = usableWidth - 55;
        const heightBudget = usableHeight - fullHeightReserve;
        const targetWidth = [420, 620, 900, widthBudget][index];
        const targetHeight = [450, 570, 730, heightBudget][index];
        return {
            tick: [0, 33, 67, 100][index], label: level.toUpperCase(),
            width: Math.max(320, Math.min(targetWidth, widthBudget)),
            height: Math.max(330, Math.min(targetHeight, heightBudget))
        };
    })
    readonly property var sizeFrame: ResizeCurve.sample(sizeTick, sizeStops)
    readonly property int frameWidth: sizeFrame.width
    readonly property int frameHeight: sizeFrame.height
    readonly property bool burnWarning:
        confirmMode !== "" || pendingAction === "burn"
        || pendingAction === "burn-all" || pendingAction === "burn-combined"
        || researchBurnId !== ""
        || researchPending === "burn" || researchPending === "burn-all"
        || burnUiStage !== ""

    function requestSizeTick(tick) {
        if (!menuOpen || !placement.ready || placement.dimensionLocked || !ResizeCurve.validTick(tick) || tick === sizeTick)
            return false;
        sizeTick = tick;
        return true;
    }
    function requestChassisSize(level) {
        const index = chassisSizes.indexOf(level);
        return index >= 0 && requestSizeTick(sizeStops[index].tick);
    }

    property bool busy: false
    property string pendingAction: ""
    property var items: []
    property int total: 0
    property int page: 0
    property int pageSize: 80
    property string revision: ""
    property string status: "READY // OPEN TO SCAN SYSTEM TRASH"
    property string receipt: ""
    property bool lastError: false
    property bool indexReady: false

    // Visible "LIVE" means that GIO returned a successful full Trash index.
    // Merely opening the menu or starting a request never claims freshness.
    readonly property string liveLabel:
        !menuOpen ? "OFF"
        : busy ? (pendingAction === "index" || pendingAction === "index-live"
                  ? "SYNC" : "BUSY")
        : lastError ? "STALE"
        : indexReady ? "LIVE" : "WAIT"
    readonly property color liveColor:
        liveLabel === "LIVE" ? Colors.omnitrix
        : liveLabel === "STALE" ? Colors.red
        : Colors.orange

    property string confirmMode: "" // "" | "item" | "all"
    property string confirmUri: ""
    property string confirmOriginal: ""
    property string confirmName: ""
    property string confirmRevision: ""
    property int confirmCount: 0
    property bool burnAllPointerRelocated: false

    // One visual Trash list. Files still use GIO and saved records still
    // use the isolated, revision-controlled managed-copy backend.
    // Network records remain owned by the NetworkManager profile adapter.
    // Never send these IDs to GIO, research storage or combined Burn.
    property var networkProfileTransport:null
    property var networkArm:null // reversible Restore only
    property var networkVisibleRows:[]
    property var networkBurnPending:null
    property var networkBurnButton:null

    property string networkOutcome:""
    property bool networkLoaded:false
    function refreshNetworkTrash(){
        if(!menuOpen||activeMode!=="trash"||networkBin.busy||networkBurnPending)return false;
        networkArm=null;return networkBin.readTrash();
    }
    function networkReview(row){
        if(!menuOpen||activeMode!=="trash"||networkBin.busy||networkBin.outcomeUnknown||!networkLoaded||networkBurnPending||!row)return false;
        const current=networkBin.trashedProfiles.find(r=>r.id===row.id&&r.owner===row.owner&&r.path===row.path&&r.version===row.version);
        if(!current||current.trashCanRestore!==true)return false;
        if(networkArm?.id===row.id&&networkArm?.version===row.version&&networkArm?.owner===row.owner){
            networkArm=null;return networkBin.restore(current);
        }
        networkArm={id:row.id,version:row.version,owner:row.owner};
        networkOutcome="REVIEW RESTORE // CLICK AGAIN TO CONFIRM";return true;
    }
    function networkBurnKey(row){return row?JSON.stringify([row.owner,row.path,row.id,row.version]):"";}
    function networkCommitBurn(row,button,key,token){
        if(!menuOpen||activeMode!=="trash"||networkBin.busy||networkBin.outcomeUnknown||!networkLoaded||networkBurnPending||key!==networkBurnKey(row)){
            button.finishBurn(key,token,false,"PROFILE REVIEW EXPIRED // REFRESH");return false;
        }
        const current=networkBin.trashedProfiles.find(r=>networkBurnKey(r)===key);
        if(!current||current.trashCanBurn!==true){button.finishBurn(key,token,false,"PROFILE CHANGED // REFRESH");return false;}
        networkArm=null;networkBurnPending={key,token,id:row.id};networkBurnButton=button;
        if(networkBin.burnTrashed(current))return true;
        button.finishBurn(key,token,false,"PROFILE OWNER REFUSED");networkBurnPending=null;networkBurnButton=null;return false;
    }
    NetworkSavedProfileOwner{
        id:networkBin;transport:trashLauncher.networkProfileTransport
        onSettled:(ok,result,action)=>{
            if(action==="list-trash"){
                trashLauncher.networkLoaded=ok;trashLauncher.networkVisibleRows=trashedProfiles;
            }else if(action==="burn-trashed"&&trashLauncher.networkBurnPending){
                const receipt=trashLauncher.networkBurnPending,button=trashLauncher.networkBurnButton;
                const verified=ok&&result?.id===receipt.id;
                const presentation=verified&&button?networkTrashReceipt.capture(button):null;
                if(button&&button.finishBurn(receipt.key,receipt.token,verified,notice)&&verified)networkTrashReceipt.showReceipt(presentation);
                trashLauncher.networkVisibleRows=trashedProfiles;trashLauncher.networkBurnPending=null;trashLauncher.networkBurnButton=null;
            }else if(ok)trashLauncher.networkVisibleRows=trashedProfiles;
            trashLauncher.networkOutcome=notice;trashLauncher.networkArm=null;
        }
    }
    property string trashViewFilter: "all"

    // Hospital is a source-owned record family, NOT a GIO file or copy.
    property string hospitalSelectedRoomId: ""
    property string hospitalArmRoomId: ""
    property string hospitalArmDigest: ""
    property int hospitalArmRevision: -1
    property string hospitalOutcome: ""

    function clearHospitalArm() {
        hospitalArmRoomId = "";
        hospitalArmDigest = "";
        hospitalArmRevision = -1;
    }

    function reviewHospitalRestore(row) {
        const roomId = String((row || {}).roomId || "");
        if (!menuOpen || activeMode !== "trash" || !hospitalBin.loaded
                || hospitalBin.busy || !roomId
                || !hospitalBin.rows.some(function(x) {
                    return x.roomId === roomId && x.revision === row.revision;
                })) {
            hospitalOutcome = "HOSPITAL RESTORE // STALE BIN";
            return false;
        }
        if (hospitalSelectedRoomId !== roomId) {
            clearHospitalArm();
            hospitalSelectedRoomId = roomId;
            hospitalOutcome = "HOSPITAL // READING EXACT ROOM";
            Qt.callLater(function() { hospitalRestore.refresh(); });
            return true;
        }
        const snapshot = hospitalRestore.review || {};
        if (!hospitalRestore.reviewReady || snapshot.roomId !== roomId
                || snapshot.state !== "TRASHED"
                || snapshot.revision !== row.revision) {
            clearHospitalArm();
            hospitalOutcome = "HOSPITAL RESTORE // REFRESH SOURCE FIRST";
            hospitalRestore.refresh();
            return false;
        }
        if (!hospitalRestore.permissionReady
                || snapshot.canRestore !== true) {
            clearHospitalArm();
            hospitalOutcome = "HOSPITAL RESTORE // TRUSTED OPERATOR AUTHORITY HOLD";
            return false;
        }
        if (hospitalArmRoomId === roomId
                && hospitalArmDigest === snapshot.digest
                && hospitalArmRevision === snapshot.revision) {
            const witness = {digest:hospitalArmDigest,
                             revision:hospitalArmRevision};
            clearHospitalArm();
            hospitalOutcome = "HOSPITAL // SUBMITTING RESTORE";
            return hospitalRestore.execute("RESTORE", witness);
        }
        hospitalArmRoomId = roomId;
        hospitalArmDigest = String(snapshot.digest || "");
        hospitalArmRevision = snapshot.revision;
        hospitalOutcome = "ARMED // CLICK AGAIN FOR " + roomId;
        return true;
    }

    readonly property bool trashShowsFiles:
        trashViewFilter === "all" || trashViewFilter === "files"
    readonly property var trashDisplayRows: {
        const fileRows = trashShowsFiles
            ? filteredItems.map(function(item) {
                return {entryType:"file", name:item.name,
                        originLabel:item.originLabel, uri:item.uri,
                        original:item.original, reviewId:item.reviewId};
            }) : [];
        const needle = String(trashSearch.text || "").trim().toLowerCase();
        const copyRows = researchBinRows.filter(function(row) {
            if (trashViewFilter === "files"
                    || trashViewFilter === "hospital" || trashViewFilter === "network") return false;
            if (trashViewFilter === "events" && row.kind !== "SAVED EVENT")
                return false;
            if (trashViewFilter === "research" && row.kind !== "SAVED RESEARCH")
                return false;
            return !needle || (String(row.title) + " " + String(row.source)
                               + " " + String(row.details) + " " + String(row.id))
                               .toLowerCase().indexOf(needle) >= 0;
        }).map(function(row) {
            return {entryType:"record", name:row.title, kind:row.kind,
                    originLabel:row.source + " // " + row.recordedAt,
                    record:row};
        });
        const hospitalRows = hospitalBin.loaded
            ? hospitalBin.rows.filter(function(row) {
                if (trashViewFilter !== "all"
                        && trashViewFilter !== "records"
                        && trashViewFilter !== "hospital")
                    return false;
                return !needle || (String(row.name || "") + " "
                    + String(row.roomId || "") + " "
                    + String(row.repository || "")).toLowerCase()
                    .indexOf(needle) >= 0;
            }).map(function(row) {
                return {entryType:"hospital", name:String(row.name || row.roomId),
                        originLabel:String(row.repository || "UNKNOWN PATIENT")
                            + " // PX ROOM " + String(row.roomId),
                        roomId:String(row.roomId), revision:row.revision,
                        record:row};
            }) : [];
        const networkRows=["all","records","network"].includes(trashViewFilter)&&networkLoaded
            ?networkVisibleRows.filter(row=>!needle||(String(row.name)+" "+String(row.type)+" NETWORK "+String(row.id)).toLowerCase().includes(needle))
                .map(row=>({entryType:"network",name:row.name,originLabel:"NETWORK // "+row.type.toUpperCase()+" // "+row.trashState,record:row})):[];
        const carrierRows=trashShowsFiles?carrierIntake.entries.filter(packet=>!needle
            || (packet.label+" "+packet.spec.path).toLowerCase().includes(needle))
            .map(packet=>({entryType:"carrier",name:packet.label,originLabel:"SESSION INTAKE // ORIGINAL UNCHANGED",record:packet})):[];
        return carrierRows.concat(fileRows).concat(copyRows).concat(hospitalRows).concat(networkRows);
    }

    readonly property var filteredItems: items.filter(function(item) {
        const needle = String(trashSearch.text || "").trim().toLowerCase();
        if (!needle) return true;
        return (String(item.name) + " " + String(item.originLabel))
                .toLowerCase().indexOf(needle) !== -1;
    })

    function clearConfirmation() {
        confirmMode = "";
        confirmUri = "";
        confirmOriginal = "";
        confirmName = "";
        confirmRevision = "";
        confirmCount = 0;
        burnAllPointerRelocated = false;
    }

    function toggle() {
        if (burnUiStage === "clicked" || burnUiStage === "working"
                || burnUiStage === "result" || burnUiStage === "error")
            return false;
        menuOpen = !menuOpen;
        clearConfirmation();
        clearResearchBurn();
        if (menuOpen) {
            // Opening keeps the existing one-shot Trash inventory refresh.
            // Cleanup is hosted here; never open a separate Camera panel.
            refresh(true);
            if (activeMode === "cleanup" && cameraCleanupController)
                cameraCleanupController.openCleanupFromTrash(
                    cameraCleanupController.cleanupTechnique);
            if (activeMode === "archive")
                Qt.callLater(function() {
                    trashLauncher.refreshArchive();
                    trashLauncher.refreshResearch();
                    trashLauncher.refreshArchiveV2(0, "",
                                                   trashLauncher.archiveSearchText.trim());
                });
            else if (activeMode === "burn" || activeMode === "trash")
                Qt.callLater(function() {
                    trashLauncher.refreshResearch();
                    if (trashLauncher.activeMode === "trash")
                        hospitalBin.refresh();
                });
        }
    }

    onMenuOpenChanged: {
        if(menuOpen&&activeMode==="trash")Qt.callLater(()=>refreshNetworkTrash());
        if (!menuOpen) {
            networkArm=null;networkLoaded=false;networkBurnPending=null;networkBurnButton=null;networkVisibleRows=[];
            // A committed capture must complete even if the user closes
            // the panel; only previews can be silently discarded.
            if (!snapshotBusy || snapshotPendingAction !== "capture")
                clearSnapshotArm();
            burnCommitDelay.stop();
            burnUiStage = "";
            clearConfirmation();
            clearResearchBurn();
            if (cameraCleanupController)
                cameraCleanupController.suspendHostedCleanup();
        }
    }

    function run(action, args, passive) {
        if (busy) return false;
        busy = true;
        pendingAction = action;
        if (passive !== true) {
            lastError = false;
            status = "TRASH // " + action.toUpperCase() + " REQUESTED";
        }
        trashProcess.exec(["python3", "-I", "-B",
                           (action === "burn-combined"
                               ? Quickshell.shellPath("scripts/trash/trash_all_cli.py")
                               : Quickshell.shellPath("scripts/trash/trash_cli.py"))]
                          .concat(args));
        return true;
    }

    // Header refresh never clears a Burn receipt or starts a destructive
    // operation. Archive uses its read-only record index; Trash/Burn re-read
    // the GIO inventory in passive mode, preserving unchanged status.
    function refreshVisibleInventory() {
        if (!menuOpen || busy || archiveBusy
                || confirmMode !== "" || researchBurnId !== ""
                || burnUiStage !== "" || activeMode === "cleanup")
            return false;
        if (activeMode === "archive")
            return refreshArchive();
        if (activeMode === "trash" || activeMode === "burn")
            return refresh(false, true);
        return false;
    }

    function refresh(clearReceipt, passive) {
        if (busy) return false;
        if (activeMode === "trash" && hospitalBin.active && !hospitalBin.busy)
            hospitalBin.refresh();
        if(activeMode==="trash"&&passive!==true)refreshNetworkTrash();
        if (clearReceipt === true)
            receipt = "";
        // Passive polling never triggers destructive operations or overwrites
        // the user's most recent status while the inventory is unchanged.
        return run(passive === true ? "index-live" : "index",
                   ["index", String(page)], passive === true);
    }

    function consume(raw) {
        const action = pendingAction;
        if (!action) return;
        pendingAction = "";
        busy = false;
        let payload = null;
        try { payload = JSON.parse(String(raw || "").trim()); }
        catch (error) {
            lastError = true;
            status = "TRASH // INVALID BACKEND RESPONSE";
            if (action === "burn" || action === "burn-all"
                    || action === "burn-combined")
                failBurnReceipt(status);
            return;
        }
        if (!payload || payload.ok !== true) {
            lastError = true;
            status = "TRASH // " + String(payload && payload.error
                                              || "BACKEND_UNAVAILABLE");
            // A failed operation never implies items were deleted.
            if (action === "burn" || action === "burn-all"
                    || action === "burn-combined")
                failBurnReceipt(status);
            return;
        }
        if (action === "index" || action === "index-live") {
            const nextRevision = String(payload.revision || "");
            const changed = !indexReady || nextRevision !== revision;
            // Keep delegates, cursor and scroll position intact when a live
            // poll reports exactly the same complete inventory.
            if (action === "index" || changed)
                items = Array.isArray(payload.items) ? payload.items : [];
            total = Number(payload.total) || 0;
            page = Number(payload.page) || 0;
            pageSize = Number(payload.pageSize) || 80;
            revision = nextRevision;
            indexReady = true;
            lastError = false;
            if (action === "index" || changed)
                status = receipt || ("TRASH // " + total + " ITEMS");
        } else {
            if (action === "burn" || action === "burn-all"
                    || action === "burn-combined") {
                const expected = action === "burn" ? 1
                                 : action === "burn-combined"
                                 ? confirmCount + researchBurnCount
                                 : confirmCount;
                showBurnReceipt(payload, action === "burn"
                                ? "SYSTEM TRASH // FILE"
                                : action === "burn-combined"
                                ? "FILES + MANAGED COPIES // ALL"
                                : "SYSTEM TRASH // ALL", expected);
                receipt = burnReceiptMessage;
            } else {
                receipt = "RESTORED // " + String(payload.name || "");
            }
            status = receipt;
            // Refresh inventory WITHOUT dismissing the confirmed result.
            Qt.callLater(function() {
                if (trashLauncher.menuOpen && !trashLauncher.busy) {
                    trashLauncher.refresh(false, true);
                    if (action === "burn-combined")
                        trashLauncher.refreshResearch();
                }
            });
        }
    }

    // U4 // Request-only GIO review adapter. A per-row SHA-256 review ID
    // matches the exact currently displayed URI+original tuple; it is not
    // a source identity credential or a substitute for backend GIO checks.
    function reviewGioFileRestore(ownerId, resourceId, expectedRevision) {
        if (!menuOpen || activeMode !== "trash" || !indexReady || lastError
                || busy || researchBusy || archiveBusy || archiveV2Busy
                || snapshotBusy || researchBurnId !== ""
                || confirmMode !== "" || burnUiStage !== ""
                || ownerId !== "filesystem-gio"
                || !/^[0-9a-f]{64}$/.test(resourceId)
                || !/^[0-9a-f]{64}$/.test(expectedRevision)
                || expectedRevision !== revision)
            return false;
        const matching = items.filter(function(item) {
            return item.reviewId === resourceId
                   && typeof item.uri === "string"
                   && item.uri.startsWith("trash:///")
                   && typeof item.original === "string"
                   && item.original.startsWith("/");
        });
        if (matching.length !== 1)
            return false;
        const item = matching[0];
        return restoreItem(item, expectedRevision, resourceId) === true;
    }

    function restoreItem(item, expectedRevision, expectedReviewId) {
        if (busy || !item || !/^[0-9a-f]{64}$/.test(expectedRevision)
                || !/^[0-9a-f]{64}$/.test(expectedReviewId)
                || String(item.reviewId) !== expectedReviewId)
            return false;
        clearConfirmation();
        // U10 // Pass the UI's exact reviewed inventory+row witness into the
        // backend for fresh double-index revalidation before GIO Restore.
        return run("restore", ["restore-reviewed",
                               String(item.uri), String(item.original),
                               expectedRevision, expectedReviewId]);
    }

    function armBurn(item) {
        if (!menuOpen || busy || researchBusy || !item
                || confirmMode !== "" || researchBurnId !== ""
                || burnUiStage !== "")
            return false;
        clearConfirmation();
        clearResearchBurn();
        confirmMode = "item";
        confirmUri = String(item.uri);
        confirmOriginal = String(item.original);
        confirmName = String(item.name);
        activeMode = "burn";
        return true;
    }

    function armBurnAll() {
        if (!menuOpen || activeMode !== "burn" || burnFilter !== "files"
                || busy || researchBusy || total < 1 || revision.length !== 64
                || confirmMode !== "" || researchBurnId !== ""
                || burnUiStage !== "")
            return false;
        clearConfirmation();
        clearResearchBurn();
        confirmMode = "all";
        confirmRevision = revision;
        confirmCount = total;
        burnAllPointerRelocated = false;
        return true;
    }

    function armCombinedBurnAll() {
        if (!menuOpen || activeMode !== "burn" || burnFilter !== "all"
                || busy || researchBusy || !indexReady || lastError
                || confirmMode !== "" || researchBurnId !== ""
                || burnUiStage !== "" || revision.length !== 64
                || researchBinDigest.length !== 64
                || researchBinCount !== researchBinRows.length
                || (total < 1 && researchBinCount < 1))
            return false;
        clearConfirmation();
        clearResearchBurn();
        confirmMode = "combined";
        confirmRevision = revision;
        confirmCount = total;
        researchBurnScope = "combined";
        researchBurnTitle = total + " SYSTEM FILES + "
                            + researchBinCount + " MANAGED COPIES";
        researchBurnRevision = researchRevision;
        researchBurnCount = researchBinCount;
        researchBurnDigest = researchBinDigest;
        researchBurnPointerRelocated = false;
        return true;
    }

    function confirmBurn() {
        if (busy || researchBusy || burnUiStage !== "working"
                || !researchBurnPointerRelocated
                || !researchBurnClickArmed || !researchBurnLoadComplete)
            return false;
        if (confirmMode === "combined" && activeMode === "burn"
                && indexReady && !lastError
                && confirmRevision === revision && confirmCount === total
                && researchBurnRevision === researchRevision
                && researchBurnCount === researchBinCount
                && researchBurnCount === researchBinRows.length
                && researchBurnDigest === researchBinDigest
                && (confirmCount > 0 || researchBurnCount > 0)) {
            // One coordinated operation, two independently guarded backends.
            // The result explicitly reports partial/uncertain outcomes.
            return run("burn-combined", [
                "burn-all", Quickshell.dataDir,
                confirmRevision, String(confirmCount),
                String(researchBurnRevision), String(researchBurnCount),
                researchBurnDigest, "BURN_ALL_FILES_AND_COPIES_CONFIRMED"
            ]);
        }
        if (confirmMode === "item" && confirmUri) {
            return run("burn", ["burn", confirmUri, confirmOriginal,
                                "BURN_CONFIRMED"]);
        }
        if (confirmMode === "all" && confirmCount > 0
                && activeMode === "burn"
                && confirmRevision === revision
                && confirmCount === total) {
            // Same spatial/two-click modal as managed-copy Burn. GIO
            // independently revalidates count and revision.
            return run("burn-all", ["burn-all", confirmRevision,
                                    String(confirmCount),
                                    "BURN_ALL_CONFIRMED"]);
        }
        return false;
    }


    HospitalRoomBinService {
        id: hospitalBin
        active: trashLauncher.menuOpen && trashLauncher.activeMode === "trash"
    }
    HospitalRoomLifecycleService {
        id: hospitalRestore
        active: trashLauncher.menuOpen && trashLauncher.activeMode === "trash"
        roomId: trashLauncher.hospitalSelectedRoomId
        onCommitted: function(receipt) {
            trashLauncher.clearHospitalArm();
            trashLauncher.hospitalOutcome = "HOSPITAL ROOM RESTORED // "
                + String(receipt.roomId || "");
            hospitalBin.refresh();
        }
        onRefused: function(reason) {
            trashLauncher.clearHospitalArm();
            trashLauncher.hospitalOutcome = hospitalRestore.unresolvedOutcome
                ? hospitalRestore.unknownHoldMessage : "HOSPITAL RESTORE REFUSED // " + String(reason);
            hospitalBin.refresh();
        }
    }

    onActiveModeChanged: {
        clearHospitalArm();networkArm=null;
        hospitalSelectedRoomId = "";
        if (menuOpen && activeMode === "trash")
            Qt.callLater(function() { hospitalBin.refresh();trashLauncher.refreshNetworkTrash(); });
    }

    IpcHandler {
        target: "trash"

        function toggle() {
            trashLauncher.toggle();
        }
    }

    // The search field may retain activeFocus even when the operator is not
    // typing. Never let that suppress every live refresh. Updating the list
    // does not clear the filter's text, focus, or insertion position.
    // This timer is a fallback if the GIO watcher cannot deliver an event.
    Timer {
        id: trashLiveTimer
        interval: 15000
        repeat: true
        triggeredOnStart: false
        running: trashLauncher.menuOpen
        onTriggered: {
            if (trashLauncher.menuOpen && !trashLauncher.busy
                    && trashLauncher.confirmMode === "")
                trashLauncher.refresh(false, true);
        }
    }

    // GIO's virtual trash:/// directory can be monitored across mounts.
    // Debounce bursts of create/remove signals into ONE read-only index
    // request; there is no filesystem write or Burn action on an event.
    Timer {
        id: trashEventDebounce
        interval: 450
        repeat: false
        onTriggered: {
            if (trashLauncher.menuOpen && !trashLauncher.busy
                    && trashLauncher.confirmMode === "")
                trashLauncher.refresh(false, true);
        }
    }

    Process {
        id: trashChangeMonitor
        command: ["gio", "monitor", "--dir=trash:///"]
        running: trashLauncher.menuOpen
        stdout: SplitParser {
            onRead: function(data) {
                if (trashLauncher.menuOpen && String(data || "").trim() !== "")
                    trashEventDebounce.restart();
            }
        }
    }

    // Separate process, separate stdout and no shared destructive command
    // channel. This process can only run the read-only record-index command.
    Process {
        id: archiveProcess
        running: false
        stdout: StdioCollector {
            onStreamFinished: trashLauncher.consumeArchive(this.text)
        }
        onExited: function(code, status) {
            Qt.callLater(function() {
                if (trashLauncher.archiveBusy) {
                    trashLauncher.archiveBusy = false;
                    trashLauncher.archiveState = "STALE // INDEX PROCESS FAILED";
                }
            });
        }
    }

    // Dedicated read-only V2 SQLite metadata page reader. It exposes no
    // writer verbs and is never routed into GIO/managed-copy Burn.
    Process {
        id: archiveV2Process
        running: false
        stdout: StdioCollector {
            onStreamFinished: trashLauncher.consumeArchiveV2(this.text)
        }
        onExited: function(code, status) {
            Qt.callLater(function() {
                if (trashLauncher.archiveV2Busy) {
                    trashLauncher.archiveV2Busy = false;
                    trashLauncher.archiveV2Rows = [];
                    trashLauncher.archiveCapacity = null;
                    trashLauncher.archiveV2State = "STALE // COPY INDEX PROCESS FAILED";
                }
            });
        }
    }

    // V2j: separate metadata-only global audit, no payload or write verbs.
    Process {
        id: archiveChainProcess
        running: false
        stdout: StdioCollector {
            onStreamFinished: trashLauncher.consumeArchiveChain(this.text)
        }
        onExited: function(code, status) {
            Qt.callLater(function() {
                if (trashLauncher.archiveChainBusy) {
                    trashLauncher.archiveChainBusy = false;
                    trashLauncher.archiveChainReport = null;
                    trashLauncher.archiveChainState =
                        "FAILED // CHAIN AUDIT PROCESS";
                }
            });
        }
    }

    // Separate allowlisted copy-only process. It cannot invoke GIO Trash,
    // managed V1 Burn, or source deletion. Preview is a read-only verb.
    Process {
        id: snapshotCaptureProcess
        running: false
        stdout: StdioCollector {
            onStreamFinished: trashLauncher.consumeSnapshot(this.text)
        }
        onExited: function(code, status) {
            Qt.callLater(function() {
                if (trashLauncher.snapshotBusy) {
                    trashLauncher.snapshotBusy = false;
                    trashLauncher.snapshotPendingAction = "";
                    trashLauncher.clearSnapshotArm();
                    trashLauncher.snapshotStatus = "STALE // COPY PROCESS FAILED";
                }
            });
        }
    }

    // First remote click visibly loads before the destructive second click.
    NumberAnimation {
        id: researchBurnArmAnimation
        target: trashLauncher
        property: "researchBurnLoadProgress"
        from: 0
        to: 1
        duration: 850
        easing.type: Easing.Linear
        onFinished: {
            // Both a reviewed GIO file and a managed copy share this timer.
            // A GIO file has no researchBurnId; require the live confirmation
            // modal instead of gating completion on a managed-copy identity.
            if (trashLauncher.menuOpen
                    && trashLauncher.burnConfirmationOpen
                    && trashLauncher.burnUiStage === ""
                    && trashLauncher.researchBurnClickArmed)
                trashLauncher.researchBurnLoadComplete = true;
        }
    }

    // The second click gets a visible magenta feedback pulse before the
    // actual subprocess begins. Cancelling or closing never commits.
    Timer {
        id: burnCommitDelay
        interval: 420
        repeat: false
        onTriggered: {
            if (!trashLauncher.menuOpen || trashLauncher.burnUiStage !== "clicked")
                return;
            trashLauncher.burnUiStage = "working";
            const accepted = trashLauncher.confirmMode !== ""
                ? trashLauncher.confirmBurn()
                : trashLauncher.confirmResearchBurn();
            if (!accepted)
                trashLauncher.failBurnReceipt("STALE OR UNAVAILABLE BURN TARGET");
        }
    }

    // Dedicated writer for ONLY Trash++'s managed demo research copies.
    // It never shares the GIO file-deletion process or Finance crawler writer.
    Process {
        id: researchProcess
        running: false
        stdout: StdioCollector {
            onStreamFinished: trashLauncher.consumeResearch(this.text)
        }
        onExited: function(code, status) {
            const action = trashLauncher.researchPending;
            Qt.callLater(function() {
                if (trashLauncher.researchBusy
                        && trashLauncher.researchPending === action) {
                    trashLauncher.researchBusy = false;
                    trashLauncher.researchPending = "";
                    trashLauncher.researchState = "STALE // RESEARCH PROCESS FAILED";
                    if (action === "burn" || action === "burn-all"
                    || action === "burn-combined")
                        trashLauncher.failBurnReceipt(trashLauncher.researchState);
                }
            });
        }
    }

    Process {
        id: trashProcess
        running: false
        stdout: StdioCollector {
            onStreamFinished: trashLauncher.consume(this.text)
        }
        onExited: function(code, status) {
            const action = trashLauncher.pendingAction;
            // Missing Python or a crashed subprocess must never leave the
            // entire Trash panel stuck with disabled buttons.
            Qt.callLater(function() {
                if (trashLauncher.busy && trashLauncher.pendingAction === action) {
                    trashLauncher.pendingAction = "";
                    trashLauncher.busy = false;
                    trashLauncher.lastError = true;
                    trashLauncher.status = "TRASH // BACKEND PROCESS UNAVAILABLE";
                    if (action === "burn" || action === "burn-all"
                    || action === "burn-combined")
                        trashLauncher.failBurnReceipt(trashLauncher.status);
                }
            });
        }
    }

    anchors {
        top: false
        bottom: true
        left: true
        right: false
    }

    // Power edge math: 10px outer + 15px inner = 25px from left;
    // 10px window bottom + 10px button offset = 20px from bottom.
    ManagedTopLeftPlacement {
        id:placement
        widgetId:"trash";geometryStore:trashLauncher.geometryStore;outputScreen:trashLauncher.screen;open:trashLauncher.menuOpen
        // The real dock remains externally hosted; never drag the standalone
        // dock button, active burn confirmation, or an in-flight file receipt.
        movable:!!trashLauncher.dockHost&&trashLauncher.sizeTick!==100&&!trashLauncher.burnWarning&&!trashLauncher.busy&&!trashLauncher.archiveBusy
        retainPlacement:trashLauncher.sizeTick!==100
        footprint:({width:trashLauncher.implicitWidth,height:trashLauncher.implicitHeight})
        usableArea:trashLauncher.screen?({x:0,y:0,width:trashLauncher.usableWidth,height:trashLauncher.usableHeight}):null
        defaultOrigin:Qt.point(10,trashLauncher.usableHeight-trashLauncher.implicitHeight-10)
        allowedLevels:trashLauncher.chassisSizes
        storedLevel:trashLauncher.chassisSizes[trashLauncher.sizeStops.findIndex(stop=>stop.tick===trashLauncher.sizeTick)]||""
        restoreLevel:level=>{const i=trashLauncher.chassisSizes.indexOf(level);if(i<0)return false;trashLauncher.sizeTick=trashLauncher.sizeStops[i].tick;return true;}
    }
    margins {
        top: 0
        bottom: placement.custom?Math.max(0,trashLauncher.usableHeight-trashLauncher.implicitHeight-placement.top):10
        left: placement.custom?placement.left:10
        right: 0
    }

    implicitWidth: frameWidth + 30
    implicitHeight: frameHeight + 90

    color: "transparent"
    // OnDemand allows the text filter to accept keyboard input when clicked,
    // without claiming Exclusive focus merely because the panel is open.
    WlrLayershell.keyboardFocus: menuOpen
                                    ? WlrKeyboardFocus.OnDemand
                                    : WlrKeyboardFocus.None
    focusable: menuOpen

    // Only the visible button and, when open, the panel take pointer input.
    mask: Region {
        Region {
            item: trashLauncher.dockHost ? null : trashButton
        }

        Region {
            x: trashMenu.x
            y: trashMenu.y
            width: trashMenu.visible ? trashMenu.width : 0
            height: trashMenu.visible ? trashMenu.height : 0
        }
    }

    Item {
        id: trashArea
        parent: trashLauncher.dockHost ?? trashLauncher.contentItem
        width: trashLauncher.implicitWidth
        height: trashLauncher.implicitHeight
        anchors.left: parent.left
        anchors.leftMargin: trashLauncher.dockHost ? 10 : 0
        anchors.bottom: parent.bottom

        DockButton {
            id: trashButton
            borderEnabled: true
            normalBorderColor: Colors.white
            x: 15
            y: trashArea.height - 60
            width: 50
            height: 50
            z: 1
            radius: width / 100

            acceptedButtons: Qt.LeftButton
            open: trashLauncher.menuOpen

            // Match top-row DockButton glow strengths, radii and spreads
            // by inheriting its numeric defaults rather than Power's
            // intentionally subdued overrides. Color planes stay independent:
            // closed icon = white with Omnitrix sampled glow;
            // closed chassis = green; open = yellow + magenta icon/glows.
            normalForegroundColor: Colors.white
            hoverForegroundColor: Colors.white
            pressedForegroundColor: Colors.white
            openForegroundColor: Colors.magenta

            normalContentGlowColor: Colors.omnitrix
            hoverContentGlowColor: Colors.omnitrix
            pressedContentGlowColor: Colors.omnitrix

            normalDockGlowColor: Colors.green
            hoverDockGlowColor: Colors.green
            pressedDockGlowColor: Colors.green

            openFillColor: Colors.yellow
            openGlowColor: Colors.magenta

            // The sampled glow follows the actual rendered glyph at every
            // interaction state, instead of painting a detached silhouette.
            contentGlowSource: trashGlyph

            TrashRecycleGlyph {
                id: trashGlyph
                anchors.centerIn: parent
                // Text-presentation variation keeps the glyph monochrome.
                text: "♻︎"
                font.pixelSize: 35
                color: trashButton.foregroundColor
            }

            onLeftClicked: trashLauncher.toggle()
        }
    }

    // Use the same reusable frame family as Finance/AppControl panels.
    // Burn arming affects only this panel's outline and halo; the dock's
    // magenta OPEN identity and the user's data are otherwise unchanged.
    MediaDeckUsbCSocket {
        id: trashUsbC

        objectName: "trashUsbCSocket"
        parent: trashMenu
        width: 28
        height: width * 8 / 34
        // Reserve the same right-hand connector lane as Credenza so the
        // left physical mouth fits full discs in the compact chassis.
        x: trashMenu.width - width - 14
        y: -height + 0.15
        z: 12
        visible: trashLauncher.menuOpen
        enabled: false
        source: "../assets/icons/hifi-usbc-receptacle.svg"
        sourceSize: Qt.size(56, 14)
        Accessible.role: Accessible.Graphic
        Accessible.name: "Trash USB-C receptacle (visual only)"
    }

    MediaDeckOpticalSourceCartridge {
        id:trashCarrierSlot
        objectName:"trashCarrierTopSlot"
        parent:trashLauncher.contentItem
        outwardUp:true
        x:trashMenu.x+14
        y:trashMenu.y-height+2
        width:Math.max(0,Math.min(258,trashUsbC.x-26))
        visible:trashLauncher.menuOpen&&trashLauncher.activeMode==="trash"&&width>=38
        preview:!!carrierIntake.preview||carrierIntake.pending?.mode==="admit"
        z:2
        Accessible.role:Accessible.Graphic
        Accessible.name:"Trash carrier intake; drop exact local carrier, original file unchanged"
    }

    WindowPanelFrame {
        id: trashMenu
        x: 15
        y: 15
        width: trashLauncher.frameWidth
        height: trashLauncher.frameHeight
        z: 1
        radius: 0
        fillColor: Colors.black
        fillOpacity: 0.95
        borderWidth: 1
        borderColor: trashLauncher.burnWarning ? Colors.orange : Colors.green
        glowVisible: trashLauncher.menuOpen
        glowColor: trashLauncher.burnWarning ? Colors.red : Colors.green
        closeGlowSpread: 6
        closeGlowOpacity: 0.56
        wideGlowSpread: 12
        wideGlowOpacity: 0.20

        visible: trashLauncher.menuOpen
        focus: false

        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) {
                if(trashLauncher.networkArm)trashLauncher.networkArm=null;
                else if (trashLauncher.researchBurnId !== "")
                    trashLauncher.clearResearchBurn();
                else if (trashLauncher.confirmMode !== "")
                    trashLauncher.clearConfirmation();
                else if (!trashMenu.dismissMenus())
                    trashLauncher.menuOpen = false;
                event.accepted = true;
            }
        }

        managed: true
        widgetName: "TRASH++"
        widgetHeading: "TRASH++ // " + trashLauncher.activeMode.toUpperCase()
                       + " // " + trashLauncher.chassisSize.toUpperCase()
        managedHeadingColor: Colors.magenta
        managedDividerColor: Colors.cyan
        soulExplanation: "Trash++ hosts cleanup, archive, recoverable Trash and reviewed Burn. The header does not authorize file operations."
        prismExplanation: "Green identifies the inventory; orange border and red glow warn of armed destructive operations. The feed badge reports actual index health."
        currentSize: trashLauncher.sizeStops.some(stop => stop.tick === trashLauncher.sizeTick)
            ? trashLauncher.chassisSize : "custom"
        tesseractResizeParent: true
        tesseractResizeProgress: trashLauncher.sizeTick
        tesseractResizeStops: trashLauncher.sizeStops
        onManagedResizeProgressRequested: tick => trashLauncher.requestSizeTick(tick)
        sizeOptions: trashLauncher.chassisSizes.map(level => ({
            id: level, label: level.toUpperCase()
        }))
        onManagedSizeRequested: level => trashLauncher.requestChassisSize(level)
        geometryReady:placement.ready
        positionSupported:placement.movable
        geometryOutputName:trashLauncher.screen?trashLauncher.screen.name:""
        geometryOutput:placement.output;geometryArea:placement.usableArea;geometryFootprint:placement.footprint
        managedTitlePosition:placement.titleMargins;managedTitleDragObjectName:"trashPositionDrag"
        managedTitleDragSubmit:(operation,args)=>placement.submit(operation,args)
        positionCustom:placement.custom;positionReadout:placement.custom?"CUSTOM":"DOCK DEFAULT"
        lockSupported:true;positionLocked:placement.positionLocked;dimensionLocked:placement.dimensionLocked
        onManagedPositionRequested:(output,x,y)=>placement.request(output,x,y)
        onManagedPositionResetRequested:placement.reset()
        onManagedLocksRequested:(position,dimensions)=>placement.locks(position,dimensions)
        persistenceSupported:!!trashLauncher.geometryStore;persistenceAvailable:placement.saveAvailable
        persistenceDeferred:placement.deferred;persistenceReadout:placement.readout
        onManagedGeometrySaveRequested:replace=>placement.save(replace)
        reloadSupported: true
        reloadAvailable: trashLauncher.menuOpen
                         && !trashLauncher.busy && !trashLauncher.archiveBusy
                         && trashLauncher.confirmMode === ""
                         && trashLauncher.researchBurnId === ""
                         && trashLauncher.burnUiStage === ""
                         && trashLauncher.activeMode !== "cleanup"
        managedReloadAccessibleName: trashLauncher.activeMode === "archive"
                     ? "Refresh local archive index" : "Resync local Trash inventory"
        onManagedReloadRequested: trashLauncher.refreshVisibleInventory()
        onManagedCloseRequested: trashLauncher.toggle()
        managedHeaderExtras: Component {
            Item {
                implicitWidth: 68
                Rectangle {
                    id: trashLiveIndicator
                    width: 68
                    anchors.verticalCenter: parent.verticalCenter
                    height: 27
                    color: Colors.dark
                    radius: 0
                    border.width: 1
                    border.color: trashLauncher.liveColor

                    GohuText {
                        anchors.centerIn: parent
                        text: "● " + trashLauncher.liveLabel
                        color: trashLauncher.liveColor
                        font.pixelSize: 10
                    }
                }
            }
        }

        managedBodyItem: trashBody
        Column {
            id: trashBody
            parent: trashMenu.managedBodyHost
            anchors.fill: parent
            spacing: 6

            Row {
                id: trashLifecycleModes
                width: parent.width
                height: 28
                spacing: 5

                Repeater {
                    model: ["CLEANUP", "ARCHIVE", "TRASH", "BURN"]
                    delegate: ActionButton {
                        required property string modelData
                        width: (trashLifecycleModes.width - 15) / 4
                        height: 28
                        label: modelData
                        labelPixelSize: 10
                        accentColor: modelData === "BURN"
                                     ? Colors.red : modelData === "ARCHIVE" ? Colors.blue : Colors.cyan
                        selected: trashLauncher.activeMode
                                  === modelData.toLowerCase()
                        available: !trashLauncher.busy
                        onLeftClicked: trashLauncher.setMode(
                                           modelData.toLowerCase())
                    }
                }
            }

            Row {
                width: parent.width
                height: 23
                visible: trashLauncher.activeMode === "trash"
                spacing: 7

                GohuText {
                    width: parent.width - 203
                    height: 23
                    font.pixelSize: 10
                    color: Colors.white
                    verticalAlignment: Text.AlignVCenter
                    text: "FILES " + trashLauncher.total
                          + " // COPIES " + trashLauncher.researchBinRows.length
                          + " // HOSP " + (hospitalBin.loaded ? hospitalBin.rows.length : "?")+" // NET "+(networkLoaded?networkBin.trashedProfiles.length:"?")
                }

                ActionButton {
                    width: 92
                    height: 23
                    label: "RECORD BIN " + (trashLauncher.researchBinRows.length
                        + (hospitalBin.loaded ? hospitalBin.rows.length : 0)+(networkLoaded?networkBin.trashedProfiles.length:0))
                    labelPixelSize: 9
                    accentColor: Colors.orange
                    available: !trashLauncher.researchBusy
                    onLeftClicked: trashLauncher.trashViewFilter = "records"
                }

                ActionButton {
                    width: 97
                    height: 23
                    label: trashLauncher.busy ? "WORKING" : "REFRESH"
                    labelPixelSize: 10
                    accentColor: Colors.green
                    available: !trashLauncher.busy
                    onLeftClicked: trashLauncher.refresh(true)
                }
            }

            TextField {
                id: trashSearch
                visible: trashLauncher.activeMode === "trash"
                width: parent.width
                height: 33
                placeholderText: "SEARCH TRASH // FILES, CARRIERS, COPIES, HOSPITAL, NETWORK"
                color: Colors.white
                font.pixelSize: 11
                placeholderTextColor: Colors.cyan
                selectionColor: Colors.magenta
                background: Rectangle {
                    color: Colors.dark
                    border.color: Colors.cyan
                    border.width: 1
                    radius: 0
                }
            }

            Row {
                id: trashSourceFilters
                width: parent.width
                height: 27
                spacing: 4
                visible: trashLauncher.activeMode === "trash"

                Repeater {
                    model: [
                        {id:"all", label:"ALL"},
                        {id:"files", label:"FILES"},
                        {id:"records", label:"RECORDS"},
                        {id:"events", label:"EVENTS"},
                        {id:"research", label:"RESEARCH"},
                        {id:"hospital", label:"HOSP"},{id:"network",label:"NET"}
                    ]
                    ActionButton {
                        required property var modelData
                        objectName:"trashSourceFilter_"+modelData.id
                        width: (trashSourceFilters.width - 24) / 7
                        height: 26
                        label: modelData.label
                        labelPixelSize: 9
                        accentColor: modelData.id === "files"
                                     ? Colors.cyan
                                     : modelData.id === "records"
                                     ? Colors.orange : Colors.magenta
                        selected: trashLauncher.trashViewFilter === modelData.id
                        onLeftClicked:{trashLauncher.networkArm=null;trashLauncher.trashViewFilter=modelData.id}
                    }
                }
            }

            GohuText {
                width: parent.width
                height: 20
                visible: trashLauncher.activeMode === "trash"
                    && (!!trashLauncher.hospitalSelectedRoomId
                        || !!hospitalBin.lastError || hospitalRestore.unresolvedOutcome)
                text: hospitalRestore.unresolvedOutcome ? hospitalRestore.unknownHoldMessage
                    : hospitalBin.lastError
                    || trashLauncher.hospitalOutcome
                    || (hospitalRestore.lastError
                        || "HOSPITAL SOURCE // REVIEW HELD")
                font.pixelSize: 9
                color: hospitalBin.lastError || hospitalRestore.lastError
                    ? Colors.red : Colors.orange
                elide: Text.ElideMiddle
            }

            GohuText{
                width:parent.width;height:visible?20:0
                visible:trashLauncher.activeMode==="trash"&&(trashLauncher.trashViewFilter==="network"||!!trashLauncher.networkArm)
                text:networkBin.busy?"NETWORK TRASH // WORKING":(trashLauncher.networkOutcome||"NETWORK TRASH // SOURCE OWNER")+(networkBin.trashMissingCount?" // MISSING "+networkBin.trashMissingCount:"")
                color:networkBin.outcomeUnknown?Colors.red:Colors.cyan;font.pixelSize:9;elide:Text.ElideMiddle
            }
            GohuText {
                id:carrierIntakeStatus
                objectName:"trashCarrierIntakeStatus"
                width:parent.width;height:visible?20:0
                visible:trashLauncher.activeMode==="trash"
                text:"CARRIER INTAKE // SESSION "+carrierIntake.entries.length+" / "+carrierIntake.capacity
                    +(carrierIntake.notice?" // "+carrierIntake.notice:"")
                color:carrierIntake.pending||carrierIntake.full?Colors.orange:Colors.cyan
                font.pixelSize:9;elide:Text.ElideRight
            }
            Item {
                id: trashListBox
                visible: trashLauncher.activeMode === "trash"
                width: parent.width
                height: Math.max(90, trashBody.height - 262 - (carrierIntakeStatus.visible?26:0)
                                 - (trashLauncher.confirmMode === "item" ? 46 : 0)
                                 - (trashLauncher.hospitalSelectedRoomId
                                    || hospitalBin.lastError || hospitalRestore.unresolvedOutcome ? 20 : 0)
                                 - (trashLauncher.trashViewFilter==="network"||!!trashLauncher.networkArm?20:0))

                BurnReceiptLayer{id:networkTrashReceipt;objectName:"networkGlobalTrashBurnReceiptLayer";anchors.fill:parent;visible:trashLauncher.menuOpen;z:100}
                ListView {
                    id: trashFileList
                    width: parent.width - 18
                    height: parent.height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    spacing: 4
                    model: trashLauncher.trashDisplayRows

                    delegate: Rectangle {
                        id: trashEntry
                        required property var modelData
                        width: trashFileList.width
                        height: 55
                        color: Colors.dark
                        border.width: 1
                        border.color: trashEntry.modelData.entryType === "hospital"
                                      ? Colors.magenta
                                      : trashEntry.modelData.entryType === "record"
                                      ? Colors.orange : Colors.green
                        radius: 0

                        Column {
                            x: 6
                            y: 5
                            width: parent.width - 146
                            spacing: 3

                            GohuText {
                                width: parent.width
                                height: 19
                                text: (trashEntry.modelData.entryType === "hospital"
                                       ? "[HOSPITAL] "
                                       : trashEntry.modelData.entryType === "record"
                                       ? "[COPY] " : trashEntry.modelData.entryType==="network"?"[NETWORK] "
                                       : trashEntry.modelData.entryType==="carrier"?"[CARRIER] ":"[FILE] ")
                                      + String(trashEntry.modelData.name || "UNNAMED")
                                color: Colors.white
                                font.pixelSize: 11
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideMiddle
                            }

                            GohuText {
                                width: parent.width
                                height: 17
                                text: String(trashEntry.modelData.originLabel || "")
                                color: Colors.cyan
                                font.pixelSize: 9
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideMiddle
                            }
                        }

                        Row {
                            anchors.right: parent.right
                            anchors.rightMargin: 5
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 5

                            ActionButton {
                                objectName:"trashCarrierReturn"
                                width:68;height:31;visible:trashEntry.modelData.entryType==="carrier"
                                label:"RETURN";labelPixelSize:9;accentColor:Colors.green
                                available:carrierIntake.available&&!carrierIntake.pending
                                Accessible.name:"Return carrier to its verified original source"
                                onLeftClicked:carrierIntake.requestReturn(trashEntry.modelData.record)
                            }
                            ActionButton {
                                objectName:"trashCarrierEject"
                                width:55;height:31;visible:trashEntry.modelData.entryType==="carrier"
                                label:"EJECT";labelPixelSize:9;accentColor:Colors.cyan
                                available:carrierIntake.available&&!carrierIntake.pending
                                Accessible.name:"Eject the exact staged carrier"
                                onLeftClicked:carrierIntake.eject(trashEntry.modelData.record)
                            }
                            ActionButton{
                                objectName:"trashNetworkRestore_"+String(trashEntry.modelData.record?.id??"")
                                width:68;height:31;visible:trashEntry.modelData.entryType==="network"
                                label:trashLauncher.networkArm?.id===trashEntry.modelData.record?.id?"CONFIRM":"RESTORE"
                                labelPixelSize:9;accentColor:Colors.green
                                available:!networkBin.busy&&!networkBin.outcomeUnknown&&!trashLauncher.networkBurnPending&&trashEntry.modelData.record?.trashCanRestore===true
                                onLeftClicked:trashLauncher.networkReview(trashEntry.modelData.record)
                            }
                            BurnButton{
                                id:networkBurnGlyph;receiptVisualLayer:networkTrashReceipt;objectName:"trashNetworkBurn_"+String(trashEntry.modelData.record?.id??"")
                                width:55;height:31;visible:trashEntry.modelData.entryType==="network"
                                Accessible.name:"Permanently burn trashed Network profile"
                                burnTargetKey:trashLauncher.networkBurnKey(trashEntry.modelData.record)
                                available:!networkBin.busy&&!networkBin.outcomeUnknown&&!trashLauncher.networkBurnPending&&trashEntry.modelData.record?.trashCanBurn===true
                                onBurnArmed:key=>{trashLauncher.networkArm=null;trashLauncher.networkOutcome="BURN ARMED // CLICK AGAIN";}
                                onBurnCommitRequested:(key,token)=>trashLauncher.networkCommitBurn(trashEntry.modelData.record,networkBurnGlyph,key,token)
                            }
                            // The original managed-copy restore remains
                            // owned by its separate revision-checked backend.
                            ActionButton {
                                width: 68
                                height: 31
                                visible: trashEntry.modelData.entryType === "record"
                                label: "RESTORE"
                                labelPixelSize: 10
                                accentColor: Colors.green
                                available: !trashLauncher.busy
                                           && !trashLauncher.researchBusy
                                           && trashLauncher.researchBurnId === ""
                                onLeftClicked: trashLauncher.restoreResearchCopy(
                                    trashEntry.modelData.record)
                            }

                            // Hospital entries are restored ONLY by the
                            // PX source owner. Never use GIO or managed copies.
                            ActionButton {
                                width: 68
                                height: 31
                                visible: trashEntry.modelData.entryType === "hospital"
                                label: trashLauncher.hospitalArmRoomId
                                       === trashEntry.modelData.roomId
                                       ? "CONFIRM" : "REVIEW"
                                labelPixelSize: 9
                                accentColor: Colors.magenta
                                available: hospitalBin.loaded && !hospitalBin.busy
                                    && !hospitalRestore.operating
                                    && !hospitalRestore.loading
                                onLeftClicked: trashLauncher.reviewHospitalRestore(
                                    trashEntry.modelData)
                            }

                            // GIO system-file Restore uses the same U1
                            // request deck as the managed-copy pilot.
                            // This does not add a new delete or Burn path.
                            TrashLifecycleActionDeck {
                                id: gioRestoreReviewDeck
                                readonly property bool isGioFile:
                                    trashEntry.modelData.entryType === "file"
                                visible: isGioFile
                                width: 68
                                height: 31
                                actionWidth: width
                                actionHeight: 31
                                ownerId: "filesystem-gio"
                                resourceId: String(trashEntry.modelData.reviewId || "")
                                resourceRevision: String(trashLauncher.revision)
                                showRestore: isGioFile
                                restoreCapable: isGioFile
                                showTrash: false
                                showBurn: false
                                ownerApproved: isGioFile
                                policyReviewed: isGioFile
                                protectedResource: !isGioFile
                                retentionHold: !isGioFile
                                requestInFlight: !trashLauncher.menuOpen
                                    || trashLauncher.activeMode !== "trash"
                                    || !trashLauncher.indexReady
                                    || trashLauncher.lastError
                                    || trashLauncher.busy
                                    || trashLauncher.researchBusy
                                    || trashLauncher.archiveBusy
                                    || trashLauncher.archiveV2Busy
                                    || trashLauncher.snapshotBusy
                                    || trashLauncher.researchBurnId !== ""
                                    || trashLauncher.confirmMode !== ""
                                    || trashLauncher.burnUiStage !== ""
                                onRestoreReviewRequested: function(ownerId, resourceId, expectedRevision) {
                                    trashLauncher.reviewGioFileRestore(
                                        ownerId, resourceId, expectedRevision);
                                }
                            }

                            BurnReviewButton {
                                objectName: "trashStoredBurn_" + trashEntry.modelData.entryType
                                width: 55
                                height: 31
                                visible: ["file","record"].includes(trashEntry.modelData.entryType)
                                scopeCaption: trashEntry.modelData.entryType === "record"
                                       ? "BURN COPY" : "BURN"
                                available: !trashLauncher.busy
                                           && !trashLauncher.researchBusy
                                           && trashLauncher.researchBurnId === ""
                                onLeftClicked: {
                                    if (trashEntry.modelData.entryType === "record")
                                        trashLauncher.armResearchBurn(
                                            trashEntry.modelData.record);
                                    else
                                        trashLauncher.armBurn(
                                            trashEntry.modelData);
                                }
                            }
                        }
                    }
                }

                NeonScrollBar {
                    flickable: trashFileList
                    x: parent.width - width - 1
                    height: parent.height
                    geometryMode: "viewport"
                    handleStyle: "star"
                    visible: scrollable
                }

                GohuText {
                    anchors.centerIn: parent
                    visible: trashLauncher.trashDisplayRows.length === 0
                    font.pixelSize: 11
                    color: Colors.cyan
                    text: trashLauncher.total === 0
                          && trashLauncher.researchBinRows.length === 0
                          && hospitalBin.loaded && hospitalBin.rows.length === 0 && networkLoaded && networkBin.trashedProfiles.length===0
                          ? "TRASH EMPTY // NOTHING TO RESTORE"
                          : !networkLoaded&&trashLauncher.trashViewFilter==="network"?"NETWORK BIN // NOT VERIFIED"
                          : !hospitalBin.loaded && trashLauncher.trashViewFilter === "hospital"
                            ? "HOSPITAL BIN // NOT VERIFIED"
                            : "NO MATCHES // CHOOSE A SOURCE FILTER"
                }
            }

            Row {
                width: parent.width
                height: 26
                visible: trashLauncher.activeMode === "trash"
                spacing: 6

                ActionButton {
                    width: 79
                    height: 26
                    label: "PREVIOUS"
                    labelPixelSize: 9
                    accentColor: Colors.cyan
                    available: trashLauncher.trashShowsFiles
                               && !trashLauncher.busy && trashLauncher.page > 0
                    onLeftClicked: {
                        trashLauncher.page--;
                        trashLauncher.refresh(true);
                    }
                }

                GohuText {
                    width: parent.width - 170
                    height: 26
                    color: Colors.white
                    font.pixelSize: 10
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: trashLauncher.trashShowsFiles
                          ? "FILE PAGE " + (trashLauncher.page + 1) + " // "
                            + Math.max(1, Math.ceil(trashLauncher.total
                                                    / trashLauncher.pageSize))
                          : "MANAGED BIN // " + trashLauncher.trashDisplayRows.length
                }

                ActionButton {
                    width: 79
                    height: 26
                    label: "NEXT"
                    labelPixelSize: 9
                    accentColor: Colors.cyan
                    available: trashLauncher.trashShowsFiles
                               && !trashLauncher.busy
                               && (trashLauncher.page + 1)
                                  * trashLauncher.pageSize < trashLauncher.total
                    onLeftClicked: {
                        trashLauncher.page++;
                        trashLauncher.refresh(true);
                    }
                }
            }

            Row {
                width: parent.width
                height: 32
                visible: trashLauncher.activeMode === "trash"
                spacing: 8

                GohuText {
                    width: parent.width - 125
                    height: 32
                    color: Colors.cyan
                    font.pixelSize: 10
                    verticalAlignment: Text.AlignVCenter
                    text: "RESTORE HERE // OPEN BURN WORKSPACE"
                }

                BurnReviewButton {
                    objectName: "trashOpenBurn"
                    width: 117
                    height: 32
                    scopeCaption: "OPEN BURN"
                    destructive: false
                    available: !trashLauncher.busy && !trashLauncher.researchBusy
                    onLeftClicked: trashLauncher.setMode("burn")
                }
            }

            Item {
                id: lifecyclePreparation
                width: parent.width
                height: Math.max(145, trashBody.height - 75)
                visible: trashLauncher.activeMode !== "trash"

                // The original Camera Batch/Swipe/Hunt/Desktop/Queue page is
                // physically rendered in this Trash++ surface. There is no
                // redirect to the Camera window and no cloned queue.
                Flickable {
                    id: cleanupPageViewport
                    objectName: "trashCleanupPageViewport"
                    anchors.fill: parent
                    // Compact keeps a pinned scroll rail beneath the content.
                    // Hunt and Swipe retain their own pointer gestures.
                    anchors.bottomMargin: trashLauncher.cleanupScrollRailVisible ? 29 : 0
                    visible: trashLauncher.activeMode === "cleanup"
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    contentWidth: width
                    // Stacked Batch needs more vertical space than the
                    // original 525px side-by-side Camera design. The parent
                    // viewport is bounded; the contents are explicitly
                    // scrollable instead of falling below the panel frame.
                    contentHeight: trashLauncher.cleanupQueueFocused
                        ? height : Math.max(height,
                            trashLauncher.chassisSize === "compact"
                            && trashLauncher.cameraCleanupController
                            && trashLauncher.cameraCleanupController.cleanupTechnique === "batch"
                            ? 650 : 525)
                    onContentHeightChanged: {
                        if (trashLauncher.cleanupQueueFocused)
                            contentY = 0;
                    }
                    interactive: trashLauncher.cameraCleanupController
                                 && trashLauncher.cameraCleanupController.cleanupTechnique
                                    !== "swipe"
                                 && trashLauncher.cameraCleanupController.cleanupTechnique
                                    !== "hunt"

                    Item {
                        // A star-shaped outer scrollbar occupies 16px plus
                        // its edge clearance. Keep inner list rails and page
                        // controls out of that lane when the page scrolls.
                        width: Math.max(0, cleanupPageViewport.width
                            - (cleanupPageViewport.contentHeight
                               > cleanupPageViewport.height + 1 ? 21 : 0))
                        height: cleanupPageViewport.contentHeight

                        Loader {
                            id: cleanupViewLoader
                            anchors.fill: parent
                            active: trashLauncher.menuOpen
                                    && trashLauncher.activeMode === "cleanup"
                                    && trashLauncher.cameraCleanupController !== null
                            sourceComponent: Component {
                                CameraCleanupView {
                                    camera: trashLauncher.cameraCleanupController
                                    hostedCompactLayout: trashLauncher.chassisSize === "compact"
                                    hostedNarrowQueue: trashLauncher.cleanupQueueFocused
                                }
                            }
                        }
                    }
                }

                // This is outside the swipe deck and Hunt arena, so the
                // arrow controls scroll the outer Cleanup page without
                // stealing gestures or changing Camera's selection data.
                Row {
                    id: cleanupCompactScrollRail
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 27
                    spacing: 5
                    visible: trashLauncher.cleanupScrollRailVisible

                    ActionButton {
                        width: 66
                        height: 26
                        label: "↑ UP"
                        labelPixelSize: 10
                        accentColor: Colors.cyan
                        available: cleanupPageViewport.contentY > 0
                        onLeftClicked: cleanupPageViewport.contentY = Math.max(
                            0, cleanupPageViewport.contentY - 170)
                    }

                    GohuText {
                        width: Math.max(20, parent.width - 142)
                        height: 26
                        font.pixelSize: 9
                        color: Colors.yellow
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "SCROLL // "
                              + Math.round(100 * cleanupPageViewport.contentY
                                           / Math.max(1, cleanupPageViewport.contentHeight
                                                      - cleanupPageViewport.height)) + "%"
                    }

                    ActionButton {
                        width: 66
                        height: 26
                        label: "↓ DOWN"
                        labelPixelSize: 10
                        accentColor: Colors.cyan
                        available: cleanupPageViewport.contentY
                                   < cleanupPageViewport.contentHeight
                                     - cleanupPageViewport.height - 1
                        onLeftClicked: cleanupPageViewport.contentY = Math.min(
                            Math.max(0, cleanupPageViewport.contentHeight
                                        - cleanupPageViewport.height),
                            cleanupPageViewport.contentY + 170)
                    }
                }

                NeonScrollBar {
                    flickable: cleanupPageViewport
                    x: cleanupPageViewport.width - width - 1
                    y: 0
                    height: cleanupPageViewport.height
                    geometryMode: "viewport"
                    handleStyle: "star"
                    visible: trashLauncher.activeMode === "cleanup"
                             && scrollable
                }

                Item {
                    id: archiveRecordsView
                    anchors.fill: parent
                    visible: trashLauncher.activeMode === "archive"

                    Column {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6

                        Row {
                            width: parent.width
                            height: 28
                            spacing: 8
                            GohuText {
                                width: Math.max(80, parent.width - 200)
                                height: parent.height
                                color: Colors.blue
                                font.pixelSize: 12
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                                text: "ARCHIVE // " + trashLauncher.archiveFilteredRows.length
                                      + " VISIBLE"
                            }
                            ActionButton {
                                width: 90
                                height: 27
                                label: trashLauncher.archiveChainBusy
                                       ? "AUDITING" : "VERIFY CHAIN"
                                labelPixelSize: 9
                                accentColor: Colors.magenta
                                available: !trashLauncher.archiveChainBusy
                                           && !trashLauncher.archiveV2Busy
                                           && !trashLauncher.snapshotBusy
                                onLeftClicked: trashLauncher.auditArchiveChain()
                            }
                            ActionButton {
                                width: 92
                                height: 27
                                label: trashLauncher.archiveBusy
                                       ? "SCANNING" : "REFRESH"
                                labelPixelSize: 10
                                accentColor: Colors.green
                                available: !trashLauncher.archiveBusy
                                           && !trashLauncher.archiveChainBusy
                                onLeftClicked: {
                                    trashLauncher.refreshArchive();
                                    trashLauncher.refreshResearch();
                                    trashLauncher.refreshArchiveV2(0, "",
                                                   trashLauncher.archiveSearchText.trim());
                                }
                            }
                        }

                        // V2h capacity display: actual charged SQLite DB +
                        // rollback-journal footprint, never a fake time/step
                        // animation. No mutation, buttons or deletion controls.
                        Item {
                            id: archiveCapacityGauge
                            width: parent.width
                            height: trashLauncher.chassisSize === "compact" ? 52 : 66

                            Row {
                                id: archiveCapacityHeader
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                height: trashLauncher.chassisSize === "compact" ? 16 : 20
                                spacing: 6

                                GohuText {
                                    id: archiveCapacityTitle
                                    width: Math.max(95, parent.width * 0.39)
                                    height: parent.height
                                    font.pixelSize: trashLauncher.chassisSize === "compact" ? 11 : 14
                                    color: Colors.blue
                                    verticalAlignment: Text.AlignVCenter
                                    elide: Text.ElideRight
                                    text: "ARCHIVE // CAPACITY"
                                }
                                GohuText {
                                    width: Math.max(0, parent.width
                                        - archiveCapacityHeader.spacing
                                        - archiveCapacityTitle.width)
                                    height: parent.height
                                    font.pixelSize: trashLauncher.chassisSize === "compact" ? 10 : 13
                                    color: trashLauncher.archiveCapacityColor
                                    horizontalAlignment: Text.AlignRight
                                    verticalAlignment: Text.AlignVCenter
                                    elide: Text.ElideRight
                                    text: !trashLauncher.archiveCapacity
                                        ? "NOT MEASURED"
                                        : trashLauncher.archiveCapacityUsedText
                                          + " / "
                                          + (trashLauncher.archiveCapacity.diskQuotaBytes
                                             / 1048576).toFixed(0) + " MiB"
                                }
                            }

                            Rectangle {
                                id: archiveCapacityTrack
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: archiveCapacityHeader.bottom
                                anchors.topMargin: 4
                                height: trashLauncher.chassisSize === "compact" ? 15 : 20
                                radius: 0
                                color: Colors.dark
                                border.width: 1
                                border.color: trashLauncher.archiveCapacityColor
                                clip: true

                                Rectangle {
                                    id: archiveCapacityFill
                                    x: 1
                                    y: 1
                                    height: Math.max(0, parent.height - 2)
                                    // Zero means zero. Real usage drives every
                                    // pixel; no artificial minimum fill width.
                                    width: Math.max(0, (parent.width - 2) * trashLauncher.archiveCapacityRatio)
                                    color: trashLauncher.archiveCapacityColor
                                    radius: 0
                                }
                            }

                            Row {
                                id: archiveCapacityFooter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: archiveCapacityTrack.bottom
                                anchors.topMargin: 3
                                height: trashLauncher.chassisSize === "compact" ? 13 : 17
                                spacing: 4

                                GohuText {
                                    id: archiveCapacityRemaining
                                    width: parent.width * 0.64
                                    height: parent.height
                                    color: trashLauncher.archiveCapacityColor
                                    font.pixelSize: trashLauncher.chassisSize === "compact" ? 10 : 12
                                    verticalAlignment: Text.AlignVCenter
                                    elide: Text.ElideRight
                                    text: !trashLauncher.archiveCapacity
                                        ? "NO DISK INVENTORY"
                                        : (trashLauncher.archiveCapacity.remainingBytes
                                           / 1048576).toFixed(2) + " MiB REMAINING"
                                }
                                GohuText {
                                    width: parent.width - archiveCapacityRemaining.width
                                           - archiveCapacityFooter.spacing
                                    height: parent.height
                                    color: trashLauncher.archiveCapacityColor
                                    font.pixelSize: trashLauncher.chassisSize === "compact" ? 10 : 12
                                    horizontalAlignment: Text.AlignRight
                                    verticalAlignment: Text.AlignVCenter
                                    text: !trashLauncher.archiveCapacity ? "UNAVAILABLE"
                                        : trashLauncher.archiveCapacityPercentText + " USED"
                                }
                            }
                        }

                        GohuText {
                            id: archiveChainAuditStatus
                            width: parent.width
                            height: 23
                            font.pixelSize: trashLauncher.chassisSize === "compact" ? 10 : 12
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                            color: trashLauncher.archiveChainState.indexOf("FAILED") === 0
                                   ? Colors.red
                                   : trashLauncher.archiveChainReport
                                     && trashLauncher.archiveChainReport.state
                                        === "CHAIN_CONSISTENT"
                                   ? Colors.green : Colors.orange
                            text: "CHAIN // " + trashLauncher.archiveChainState
                                  + (trashLauncher.archiveChainReport
                                     ? " // " + trashLauncher.archiveChainReport.receiptCount
                                       + " RECEIPTS // "
                                       + trashLauncher.archiveChainReport.legacyCount
                                       + " LEGACY // "
                                       + trashLauncher.archiveChainReport.sourceCount
                                       + " SOURCES // PAYLOAD NOT CHECKED"
                                     : "")
                        }

                        GohuText {
                            width: parent.width
                            height: 17
                            font.pixelSize: 9
                            color: trashLauncher.archiveState.indexOf("STALE") === 0
                                   ? Colors.red : Colors.cyan
                            elide: Text.ElideRight
                            text: trashLauncher.archiveState + " // "
                                + trashLauncher.researchState + " // "
                                + "COPIES:" + trashLauncher.archiveV2State + " // "
                                + trashLauncher.archiveSources.map(function(v) {
                                    return v.id + ":" + v.state;
                                }).join(" // ")
                        }

                        GohuText {
                            id: snapshotCopyStatus
                            width: parent.width
                            height: 17
                            visible: trashLauncher.snapshotStatus !== "IDLE"
                            font.pixelSize: 9
                            color: trashLauncher.snapshotStatus.indexOf("REFUSED") >= 0
                                   || trashLauncher.snapshotStatus.indexOf("STALE") === 0
                                   ? Colors.red : Colors.green
                            elide: Text.ElideRight
                            text: "SNAPSHOT // " + trashLauncher.snapshotStatus
                        }

                        TextField {
                            id: archiveSearch
                            width: parent.width
                            height: 32
                            color: Colors.white
                            font.pixelSize: 10
                            placeholderTextColor: Colors.cyan
                            placeholderText: "SEARCH ARCHIVE // PRESS ENTER"
                            text: trashLauncher.archiveSearchText
                            onTextChanged: trashLauncher.archiveSearchText = text
                            onAccepted: trashLauncher.refreshArchiveV2(
                                0, "", trashLauncher.archiveSearchText.trim())
                            background: Rectangle {
                                color: Colors.dark
                                border.width: 1
                                border.color: Colors.cyan
                                radius: 0
                            }
                        }

                        Row {
                            id: archiveFilterRow
                            width: parent.width
                            height: 27
                            spacing: 4

                            Repeater {
                                model: [
                                    {id:"all", label:"ALL"},
                                    {id:"events", label:"EVENTS"},
                                    {id:"dossiers", label:"DOSSIERS"},
                                    {id:"scrapes", label:"SCRAPES"},
                                    {id:"hub", label:"HUB"},
                                    {id:"copies", label:"COPIES"},
                                    {id:"bin", label:"BIN"}
                                ]
                                ActionButton {
                                    required property var modelData
                                    width: (archiveFilterRow.width - 24) / 7
                                    height: 26
                                    label: modelData.label
                                    labelPixelSize: 9
                                    accentColor: modelData.id === "all"
                                                 ? Colors.magenta : Colors.cyan
                                    selected: trashLauncher.archiveFilter === modelData.id
                                    onLeftClicked: trashLauncher.archiveFilter = modelData.id
                                }
                            }
                        }

                        Item {
                            id: archiveEntriesBox
                            width: parent.width
                            // The live capacity gauge occupies the top rail,
                            // so reduce only the scrollable records area.
                            // Compact hides its redundant old bottom disclaimer.
                            height: Math.max(trashLauncher.chassisSize === "compact"
                                ? 50 : 65, archiveRecordsView.height
                                - (trashLauncher.snapshotStatus === "IDLE" ? 241 : 258)
                                - (trashLauncher.chassisSize === "compact" ? 34 : 76))
                            ListView {
                                id: archiveEntriesList
                                width: parent.width - 17
                                height: parent.height
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                spacing: 5
                                model: trashLauncher.archiveFilteredRows

                                delegate: Rectangle {
                                    required property var modelData
                                    width: archiveEntriesList.width
                                    height: 86
                                    color: Colors.dark
                                    radius: 0
                                    border.width: 1
                                    border.color: modelData.state === "trashed"
                                                  ? Colors.orange : Colors.cyan

                                    Column {
                                        anchors.fill: parent
                                        anchors.margins: 6
                                        // Non-actionable source/read-only rows
                                        // should use the width recovered from
                                        // the absent action column, especially
                                        // in the compact 420px chassis.
                                        anchors.rightMargin:
                                            (modelData.kind === "WEB SCRAPE"
                                             || modelData.kind === "EVENT HISTORY"
                                             || modelData.kind === "SAVED RESEARCH"
                                             || modelData.kind === "SAVED EVENT")
                                            ? 126 : 6
                                        spacing: 3

                                        GohuText {
                                            width: parent.width
                                            height: 18
                                            font.pixelSize: 11
                                            color: Colors.white
                                            elide: Text.ElideRight
                                            text: (modelData.kind === "V2 SNAPSHOT"
                                                   ? "[READ-ONLY COPY] "
                                                   : modelData.kind === "SAVED RESEARCH"
                                                     || modelData.kind === "SAVED EVENT"
                                                   ? "[MANAGED COPY] " : "[SOURCE] ")
                                                  + String(modelData.title || "UNTITLED RECORD")
                                        }
                                        GohuText {
                                            width: parent.width
                                            height: 17
                                            font.pixelSize: 9
                                            color: Colors.magenta
                                            elide: Text.ElideRight
                                            text: String(modelData.source)
                                                  + " // " + String(modelData.kind)
                                                  + (modelData.state
                                                     ? " // " + String(modelData.state).toUpperCase()
                                                     : "")
                                        }
                                        GohuText {
                                            width: parent.width
                                            height: 17
                                            font.pixelSize: 9
                                            color: Colors.cyan
                                            elide: Text.ElideRight
                                            text: String(modelData.recordedAt)
                                                  + " // " + String(modelData.details)
                                        }
                                    }

                                    Column {
                                        anchors.right: parent.right
                                        anchors.rightMargin: 5
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 109
                                        spacing: 4

                                        // The source-owned SAVE COPY path is
                                        // unchanged and cannot trash originals.
                                        ActionButton {
                                            width: parent.width
                                            height: 30
                                            visible: modelData.kind === "WEB SCRAPE"
                                                     || modelData.kind === "EVENT HISTORY"
                                            label: "SAVE COPY"
                                            labelPixelSize: 9
                                            accentColor: Colors.blue
                                            available: !trashLauncher.researchBusy
                                                       && !trashLauncher.archiveBusy
                                                       && trashLauncher.researchBurnId === ""
                                            onLeftClicked: {
                                                if (modelData.kind === "WEB SCRAPE")
                                                    trashLauncher.saveDemoCopy(modelData);
                                                else if (modelData.kind === "EVENT HISTORY")
                                                    trashLauncher.saveWeatherEventCopy(modelData);
                                            }
                                        }

                                        // U3 replaces only the Trash++-owned
                                        // managed-copy TRASH/RESTORE button.
                                        // UI booleans gate review requests,
                                        // never source permissions. The
                                        // backend rechecks the store revision.
                                        TrashLifecycleActionDeck {
                                            id: managedCopyLifecycleActions
                                            readonly property bool managedRow:
                                                modelData.kind === "SAVED RESEARCH"
                                                || modelData.kind === "SAVED EVENT"
                                            visible: managedRow
                                            width: parent.width
                                            height: 30
                                            actionWidth: width
                                            actionHeight: 30
                                            ownerId: "trashpp-managed-copy"
                                            resourceId: String(modelData.id || "")
                                            resourceRevisionKind: "store-counter"
                                            resourceRevision: String(trashLauncher.researchRevision)
                                            showTrash: managedRow && modelData.state === "archived"
                                            showRestore: managedRow && modelData.state === "trashed"
                                            trashCapable: managedRow && modelData.state === "archived"
                                            restoreCapable: managedRow && modelData.state === "trashed"
                                            showBurn: false
                                            ownerApproved: managedRow
                                            policyReviewed: managedRow
                                            protectedResource: !managedRow
                                            retentionHold: !managedRow
                                            requestInFlight: !trashLauncher.menuOpen
                                                || trashLauncher.activeMode !== "archive"
                                                || trashLauncher.busy
                                                || trashLauncher.researchBusy
                                                || trashLauncher.archiveBusy
                                                || trashLauncher.archiveV2Busy
                                                || trashLauncher.snapshotBusy
                                                || trashLauncher.confirmMode !== ""
                                                || trashLauncher.researchBurnId !== ""
                                                || trashLauncher.burnUiStage !== ""
                                            onTrashReviewRequested: function(ownerId, resourceId, expectedRevision) {
                                                trashLauncher.reviewManagedCopyAction(
                                                    "trash", ownerId, resourceId, expectedRevision);
                                            }
                                            onRestoreReviewRequested: function(ownerId, resourceId, expectedRevision) {
                                                trashLauncher.reviewManagedCopyAction(
                                                    "restore", ownerId, resourceId, expectedRevision);
                                            }
                                        }

                                        ActionButton {
                                            id: saveSnapshotButton
                                            width: parent.width
                                            height: 28
                                            visible: (modelData.kind === "WEB SCRAPE"
                                                      || modelData.kind === "EVENT HISTORY")
                                                     && modelData.capabilities
                                                     && modelData.capabilities.saveCopy === true
                                            label: trashLauncher.snapshotRecordId
                                                   === String(modelData.id)
                                                   && trashLauncher.snapshotWitness !== ""
                                                   ? "CONFIRM COPY" : "SAVE SNAPSHOT"
                                            labelPixelSize: 9
                                            accentColor: trashLauncher.snapshotRecordId
                                                         === String(modelData.id)
                                                         && trashLauncher.snapshotWitness !== ""
                                                         ? Colors.green : Colors.blue
                                            available: !trashLauncher.snapshotBusy
                                                       && !trashLauncher.researchBusy
                                                       && !trashLauncher.archiveBusy
                                                       && !trashLauncher.busy
                                                       && trashLauncher.confirmMode === ""
                                                       && trashLauncher.burnUiStage === ""
                                            onLeftClicked: trashLauncher.requestSnapshot(modelData)
                                        }

                                        BurnReviewButton {
                                            objectName: "trashArchiveBurnCopy"
                                            width: parent.width
                                            height: 29
                                            visible: (modelData.kind === "SAVED RESEARCH"
                                                      || modelData.kind === "SAVED EVENT")
                                                     && modelData.state === "trashed"
                                            scopeCaption: "BURN COPY"
                                            available: !trashLauncher.researchBusy
                                                       && trashLauncher.researchBurnId === ""
                                            onLeftClicked: trashLauncher.armResearchBurn(modelData)
                                        }
                                    }
                                }
                            }

                            NeonScrollBar {
                                flickable: archiveEntriesList
                                x: parent.width - width - 1
                                height: parent.height
                                geometryMode: "viewport"
                                handleStyle: "star"
                                visible: scrollable
                            }

                            GohuText {
                                anchors.centerIn: parent
                                visible: !trashLauncher.archiveBusy
                                         && !trashLauncher.researchBusy
                                         && !trashLauncher.archiveV2Busy
                                         && trashLauncher.archiveFilteredRows.length === 0
                                color: Colors.cyan
                                font.pixelSize: 11
                                text: trashLauncher.archiveRows.length === 0
                                         && trashLauncher.researchRows.length === 0
                                         && trashLauncher.archiveV2Rows.length === 0
                                      ? "NO ARCHIVED RECORDS FOUND"
                                      : "NO MATCHES // TRY ANOTHER FILTER"
                            }
                        }

                        Row {
                            id: archiveV2PageRail
                            width: parent.width
                            height: 26
                            spacing: 5

                            ActionButton {
                                width: 67
                                height: 25
                                label: "PREVIOUS"
                                labelPixelSize: 9
                                accentColor: Colors.cyan
                                available: !trashLauncher.archiveV2Busy
                                           && !trashLauncher.archiveV2QueryDirty
                                           && trashLauncher.archiveV2Page > 0
                                onLeftClicked: trashLauncher.pageArchiveV2(-1)
                            }

                            GohuText {
                                width: Math.max(40, parent.width - 144)
                                height: 25
                                font.pixelSize: 9
                                color: Colors.cyan
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                                // This rail pages only independently stored
                                // READ-ONLY copies. Source and managed-copy
                                // rows stay visible above across every page.
                                text: trashLauncher.archiveV2QueryDirty
                                    ? "PRESS ENTER TO SEARCH ALL COPIES"
                                    : "READ-ONLY COPIES // PAGE "
                                      + (trashLauncher.archiveV2Page + 1)
                                      + " // " + trashLauncher.archiveV2Total
                                      + (trashLauncher.archiveV2AppliedQuery === ""
                                         ? " SAVED" : " MATCHES")
                            }

                            ActionButton {
                                width: 67
                                height: 25
                                label: "NEXT"
                                labelPixelSize: 9
                                accentColor: Colors.cyan
                                available: !trashLauncher.archiveV2Busy
                                           && !trashLauncher.archiveV2QueryDirty
                                           && trashLauncher.archiveV2HasMore
                                onLeftClicked: trashLauncher.pageArchiveV2(1)
                            }
                        }

                        GohuText {
                            visible: trashLauncher.chassisSize !== "compact"
                            width: parent.width
                            height: 24
                            color: Colors.yellow
                            font.pixelSize: 9
                            wrapMode: Text.WordWrap
                            text: trashLauncher.chassisSize === "compact"
                                  ? "ORIGINALS READ-ONLY // SAVED COPIES MANAGED HERE"
                                  : "SAVE COPY // WEATHER EVENTS OR DEMO SCRAPES. TRASH / RESTORE / BURN AFFECT ONLY TRASH++ COPIES."
                        }
                    }
                }

                Item {
                    id: researchBurnReview
                    anchors.fill: parent
                    visible: trashLauncher.activeMode === "burn"

                    Column {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 7

                        GohuText {
                            width: parent.width
                            height: 24
                            font.pixelSize: 13
                            color: Colors.yellow
                            text: "BURN // " + trashLauncher.total + " FILES // "
                                  + trashLauncher.researchBinRows.length + " COPIES"
                        }

                        GohuText {
                            width: parent.width
                            height: trashLauncher.chassisSize === "compact" ? 18 : 34
                            font.pixelSize: 9
                            color: Colors.cyan
                            wrapMode: trashLauncher.chassisSize === "compact"
                                      ? Text.NoWrap : Text.WordWrap
                            text: trashLauncher.chassisSize === "compact"
                                  ? "BURN // FILES OR SAVED COPIES // ONE CONFIRMATION"
                                  : "ONE BURN WORKSPACE // file deletion uses GIO; saved copies use their own verified store. Every Burn uses the same confirmation and result screen."
                            elide: trashLauncher.chassisSize === "compact"
                                   ? Text.ElideRight : Text.ElideNone
                        }

                        Row {
                            id: burnSourceFilters
                            width: parent.width
                            height: 27
                            spacing: 4
                            Repeater {
                                model: [
                                    {id:"all", label:"ALL"},
                                    {id:"files", label:"FILES"},
                                    {id:"records", label:"COPIES"},
                                    {id:"events", label:"EVENTS"},
                                    {id:"research", label:"RESEARCH"}
                                ]
                                ActionButton {
                                    required property var modelData
                                    width: (burnSourceFilters.width - 16) / 5
                                    height: 27
                                    label: modelData.label
                                    labelPixelSize: 9
                                    accentColor: modelData.id === "files"
                                                 ? Colors.cyan : Colors.magenta
                                    selected: trashLauncher.burnFilter === modelData.id
                                    available: trashLauncher.burnUiStage === ""
                                    onLeftClicked: trashLauncher.burnFilter = modelData.id
                                }
                            }
                        }

                        Item {
                            width: parent.width
                            height: Math.max(60, researchBurnReview.height
                                             - (trashLauncher.chassisSize === "compact"
                                                ? 178 : 194))

                            ListView {
                                id: researchBurnList
                                width: parent.width - 14
                                height: parent.height
                                clip: true
                                spacing: 5
                                boundsBehavior: Flickable.StopAtBounds
                                model: trashLauncher.burnDisplayRows

                                delegate: Rectangle {
                                    required property var modelData
                                    width: researchBurnList.width
                                    height: 59
                                    color: Colors.dark
                                    radius: 0
                                    border.width: 1
                                    border.color: modelData.entryType === "file"
                                                  ? Colors.green : Colors.orange

                                    Column {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 6
                                        anchors.right: burnCopyButton.left
                                        anchors.rightMargin: 8
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 4

                                        GohuText {
                                            width: parent.width
                                            height: 18
                                            font.pixelSize: 10
                                            color: Colors.white
                                            elide: Text.ElideMiddle
                                            text: (modelData.entryType === "file"
                                                   ? "[FILE] " : "[COPY] ")
                                                  + String(modelData.title)
                                        }

                                        GohuText {
                                            width: parent.width
                                            height: 16
                                            font.pixelSize: 9
                                            color: Colors.cyan
                                            elide: Text.ElideMiddle
                                            text: String(modelData.originLabel || "")
                                        }
                                    }

                                    BurnReviewButton {
                                        id: burnCopyButton
                                        objectName: "trashBurnList_" + modelData.entryType
                                        anchors.right: parent.right
                                        anchors.rightMargin: 6
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 105
                                        height: 33
                                        scopeCaption: modelData.entryType === "file" ? "BURN FILE" : "BURN COPY"
                                        available: !trashLauncher.busy
                                                   && !trashLauncher.researchBusy
                                                   && !trashLauncher.burnConfirmationOpen
                                        onLeftClicked: {
                                            if (modelData.entryType === "file")
                                                trashLauncher.armBurn(modelData);
                                            else
                                                trashLauncher.armResearchBurn(modelData.record);
                                        }
                                    }
                                }
                            }

                            NeonScrollBar {
                                flickable: researchBurnList
                                x: parent.width - width - 1
                                height: parent.height
                                geometryMode: "viewport"
                                handleStyle: "star"
                                visible: scrollable
                            }

                            GohuText {
                                anchors.centerIn: parent
                                visible: trashLauncher.burnDisplayRows.length === 0
                                color: Colors.cyan
                                font.pixelSize: 11
                                text: "NOTHING IN THIS BURN FILTER"
                            }
                        }

                        Row {
                            width: parent.width
                            height: 32
                            spacing: 8
                            ActionButton {
                                width: Math.max(128, parent.width - 151)
                                height: 32
                                label: "VIEW TRASH"
                                labelPixelSize: 10
                                accentColor: Colors.green
                                available: trashLauncher.burnUiStage === ""
                                           && !trashLauncher.burnConfirmationOpen
                                onLeftClicked: trashLauncher.setMode("trash")
                            }

                            // One Burn All control. Its scope comes from the
                            // selected filter; there is no combined backend
                            // that silently grants authority over both stores.
                            BurnReviewButton {
                                id: burnAllManagedCopiesButton
                                objectName: "trashBurnAll"
                                width: 143
                                height: 32
                                scopeCaption: "BURN ALL"
                                available: !trashLauncher.busy
                                           && !trashLauncher.researchBusy
                                           && !trashLauncher.burnConfirmationOpen
                                           && (trashLauncher.burnFilter === "all"
                                               ? trashLauncher.indexReady
                                                 && !trashLauncher.lastError
                                                 && trashLauncher.revision.length === 64
                                                 && trashLauncher.researchBinDigest.length === 64
                                                 && trashLauncher.researchBinCount
                                                    === trashLauncher.researchBinRows.length
                                                 && (trashLauncher.total > 0
                                                     || trashLauncher.researchBinCount > 0)
                                               : trashLauncher.burnFilter === "files"
                                               ? trashLauncher.total > 0
                                                 && trashLauncher.revision.length === 64
                                               : trashLauncher.burnFilter === "records"
                                                 && trashLauncher.researchBinCount > 0
                                                 && trashLauncher.researchBinCount
                                                    === trashLauncher.researchBinRows.length)
                                onLeftClicked: {
                                    if (trashLauncher.burnFilter === "all")
                                        trashLauncher.armCombinedBurnAll();
                                    else if (trashLauncher.burnFilter === "files")
                                        trashLauncher.armBurnAll();
                                    else if (trashLauncher.burnFilter === "records")
                                        trashLauncher.armResearchBurnAll();
                                }
                            }
                        }

                        GohuText {
                            width: parent.width
                            height: 23
                            font.pixelSize: 9
                            color: Colors.yellow
                            wrapMode: Text.WordWrap
                            text: trashLauncher.burnFilter === "all"
                                  ? "BURN ALL // SYSTEM FILES + TRASHED COPIES"
                                  : trashLauncher.burnFilter === "files"
                                  ? "BURN ALL // SYSTEM TRASH ONLY"
                                  : trashLauncher.burnFilter === "records"
                                  ? "BURN ALL // MANAGED COPIES ONLY"
                                  : "BURN ALL // CHOOSE FILES OR COPIES FOR EXACT SCOPE"
                        }
                    }
                }
            }

            GohuText {
                width: parent.width
                height: 21
                font.pixelSize: 10
                color: trashLauncher.lastError ? Colors.red : Colors.yellow
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
                text: trashLauncher.status
            }
        }

        // All GIO file and managed-copy Burns share the single modal below.
        // Their backends and verified inventories remain strictly separate.
        // This modal is a separate, distant target from the per-row BURN
        // action. It only authorizes deleting an already-trashed, locally
        // managed demo research COPY, never any source-owned original.
        Rectangle {
            id: managedResearchBurnConfirm
            anchors.fill: parent
            z: 95
            visible: trashLauncher.burnConfirmationOpen
            color: Colors.black
            radius: 0
            border.width: 2
            border.color: Colors.orange

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: function(mouse) { mouse.accepted = true; }
            }

            Column {
                id: burnReviewContent
                anchors.centerIn: parent
                width: Math.min(parent.width - 30, 360)
                spacing: 14
                visible: !researchBurnFace.receiptReady

                GohuText {
                    width: parent.width
                    font.pixelSize: 17
                    text: (trashLauncher.researchBurnScope === "all"
                           || trashLauncher.confirmMode === "all"
                           || trashLauncher.confirmMode === "combined")
                          ? "BURN ALL // FINAL REVIEW"
                          : "BURN ITEM // FINAL REVIEW"
                    color: Colors.red
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                }

                Rectangle {
                    width: parent.width
                    height: 2
                    color: Colors.orange
                }

                GohuText {
                    width: parent.width
                    font.pixelSize: 11
                    color: Colors.yellow
                    text: trashLauncher.confirmMode === "combined"
                          ? "SCOPE // " + trashLauncher.confirmCount
                            + " SYSTEM FILES + " + trashLauncher.researchBurnCount
                            + " TRASHED COPIES"
                          : trashLauncher.confirmMode === "all"
                          ? "SCOPE // SYSTEM TRASH // " + trashLauncher.confirmCount + " FILES"
                          : trashLauncher.confirmMode === "item"
                          ? "SCOPE // ONE SYSTEM TRASH FILE"
                          : trashLauncher.researchBurnScope === "all"
                          ? "SCOPE // MANAGED BIN // " + trashLauncher.researchBurnCount + " COPIES"
                          : "SCOPE // ONE TRASH++ MANAGED COPY"
                    wrapMode: Text.WordWrap
                }

                GohuText {
                    width: parent.width
                    font.pixelSize: 13
                    color: Colors.white
                    elide: Text.ElideRight
                    text: trashLauncher.confirmMode === "combined"
                          ? trashLauncher.researchBurnTitle
                          : trashLauncher.confirmMode === "all"
                          ? trashLauncher.confirmCount + " SYSTEM TRASH FILES"
                          : trashLauncher.confirmMode === "item"
                          ? trashLauncher.confirmName
                          : trashLauncher.researchBurnTitle
                }

                GohuText {
                    width: parent.width
                    font.pixelSize: 11
                    color: Colors.cyan
                    wrapMode: Text.WordWrap
                    text: trashLauncher.confirmMode === "combined"
                          ? "This permanently deletes BOTH reviewed Linux Trash files and trashed managed copies. Two separate backends; a failure can leave a PARTIAL deletion, not an atomic rollback. Active copies, V2 snapshots and all source-owned originals remain untouched."
                          : trashLauncher.confirmMode === "all"
                          ? "This empties Linux Trash across mounts, but never managed copies or source-owned Weather, Hospital or Finance records. GIO rechecks the full index revision."
                          : trashLauncher.confirmMode === "item"
                          ? "This permanently removes ONE verified Linux Trash file. Managed copies and source records remain untouched."
                          : trashLauncher.researchBurnScope === "all"
                          ? "This destroys ONLY " + trashLauncher.researchBurnCount
                            + " trashed managed copies. Linux Trash and active copies remain untouched. The backend rechecks count, revision and digest."
                          : "This permanently deletes ONE managed copy. Original Weather events, research sources, Hospital and Finance records remain untouched."
                }

                GohuText {
                    width: parent.width
                    font.pixelSize: 10
                    color: Colors.orange
                    wrapMode: Text.WordWrap
                    text: "MOVE TO THE LEFT BUTTON, CLICK ONCE TO LOAD, THEN CLICK AGAIN TO BURN."
                }

                Row {
                    width: parent.width
                    height: 43
                    spacing: 12

                    Item {
                        id: managedResearchRemoteTarget
                        width: Math.max(145, parent.width - 131)
                        height: 43

                        HoverHandler {
                            id: managedResearchArrival
                            onHoveredChanged: {
                                if (hovered && trashLauncher.burnConfirmationOpen
                                        && trashLauncher.burnUiStage === "")
                                    trashLauncher.researchBurnPointerRelocated = true;
                            }
                        }

                        // Same confirmation control through both visual stages.
                        // Existing input and backend authorization remain here.
                        BurnReviewButton {
                            id: confirmManagedResearchBurn
                            objectName: "trashBurnFinalReview"
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: 43
                            height: 43
                            scopeCaption: trashLauncher.researchBurnClickArmed
                                ? "CLICK AGAIN // BURN" : "CLICK TO ARM"
                            // The owner load/receipt remains separate from the
                            // icon; an armed review uses the canonical glow.
                            selected: trashLauncher.researchBurnClickArmed
                                || trashLauncher.burnUiStage === "clicked"
                            selectedBorderColor: trashLauncher.burnUiStage === "clicked" ? Colors.magenta : Colors.red
                            // Preserve the final review's deliberately dark face
                            // even while hovered; the actual flame and state halo
                            // carry confirmation feedback without a yellow wash.
                            idleFillColor: Colors.black
                            hoverFillColor: Colors.black
                            pressedFillColor: Colors.black
                            selectedFillColor: Colors.black
                            keyboardSelectedFillColor: Colors.black
                            idleBorderColor: Colors.red
                            keyboardSelectedBorderColor: Colors.red
                            available: !trashLauncher.busy
                                       && !trashLauncher.researchBusy
                                       && trashLauncher.burnUiStage === ""
                                       && trashLauncher.burnConfirmationOpen
                                       && (trashLauncher.confirmMode !== ""
                                           || trashLauncher.researchBurnRevision
                                              === trashLauncher.researchRevision)
                            onLeftClicked: trashLauncher.advanceResearchBurn()

                        }

                        EnergyProgressBurnSequence {
                                id: researchBurnFace
                                anchors.left: confirmManagedResearchBurn.right
                                anchors.leftMargin: 4
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                clip: true
                                armed: trashLauncher.researchBurnClickArmed
                                armReady: trashLauncher.researchBurnLoadComplete
                                armProgress: trashLauncher.researchBurnLoadProgress
                                operationStage: trashLauncher.burnUiStage
                                verified: trashLauncher.burnReceiptVerified
                                idleCaption: trashLauncher.burnUiStage === "clicked"
                                    ? "CONFIRMING..."
                                    : !trashLauncher.researchBurnPointerRelocated
                                    ? "MOVE HERE TO ARM"
                                    : !trashLauncher.researchBurnClickArmed
                                    ? "CLICK TO ARM"
                                    : !trashLauncher.researchBurnLoadComplete
                                    ? "LOADING SAFETY..."
                                    : "CLICK AGAIN // BURN"
                        }
                    }

                    ActionButton {
                        id: cancelManagedResearchBurn
                        objectName: "trashBurnCancel"
                        width: 119
                        height: 43
                        label: "CANCEL // SAFE"
                        labelPixelSize: 10
                        accentColor: Colors.cyan
                        available: trashLauncher.burnUiStage === ""
                        onLeftClicked: trashLauncher.dismissBurnReceipt()
                    }
                }

                GohuText {
                    width: parent.width
                    font.pixelSize: 10
                    color: Colors.green
                    text: trashLauncher.burnUiStage === ""
                        ? "CANCEL RETURNS TO BURN // NO DELETION"
                        : trashLauncher.burnUiStage === "working" || trashLauncher.burnUiStage === "clicked"
                        ? "CONFIRMED // WAIT FOR BACKEND"
                        : "RESULT RECORDED // FINISHING DISPLAY"
                    wrapMode: Text.WordWrap
                }
            }

            // Stays here until DONE. Every listed name came from the actual
            // successful backend result, never a guessed input selection.
            Column {
                id: burnResultContent
                anchors.centerIn: parent
                width: Math.min(parent.width - 30, 370)
                spacing: 10
                visible: researchBurnFace.receiptReady

                GohuText {
                    width: parent.width
                    font.pixelSize: 17
                    horizontalAlignment: Text.AlignHCenter
                    color: trashLauncher.burnReceiptVerified
                           ? Colors.green : Colors.orange
                    wrapMode: Text.WordWrap
                    text: trashLauncher.burnUiStage === "error"
                          ? "BURN // VERIFICATION FAILED"
                          : trashLauncher.burnReceiptVerified
                          ? "BURN // VERIFIED RESULT"
                          : "BURN // PARTIAL OR UNVERIFIED"
                }
                Rectangle {
                    width: parent.width
                    height: 2
                    color: Colors.orange
                }
                GohuText {
                    width: parent.width
                    font.pixelSize: 11
                    color: Colors.yellow
                    wrapMode: Text.WordWrap
                    text: trashLauncher.burnReceiptScope
                          + " // " + trashLauncher.burnReceiptCount
                          + " CONFIRMED OF " + trashLauncher.burnReceiptRequested
                }
                GohuText {
                    width: parent.width
                    font.pixelSize: 11
                    color: trashLauncher.burnReceiptVerified
                           ? Colors.cyan : Colors.orange
                    wrapMode: Text.WordWrap
                    text: trashLauncher.burnReceiptMessage
                }

                Item {
                    width: parent.width
                    height: Math.max(85, Math.min(210, trashBody.height - 184))
                    ListView {
                        id: burnReceiptList
                        anchors.fill: parent
                        clip: true
                        spacing: 4
                        boundsBehavior: Flickable.StopAtBounds
                        model: trashLauncher.burnReceiptItems
                        delegate: Rectangle {
                            required property var modelData
                            width: burnReceiptList.width
                            height: 45
                            color: Colors.dark
                            radius: 0
                            border.width: 1
                            border.color: Colors.cyan
                            Column {
                                anchors.fill: parent
                                anchors.margins: 4
                                spacing: 2
                                GohuText {
                                    width: parent.width
                                    height: 16
                                    font.pixelSize: 10
                                    color: Colors.white
                                    elide: Text.ElideMiddle
                                    text: String(modelData.name)
                                }
                                GohuText {
                                    width: parent.width
                                    height: 15
                                    font.pixelSize: 9
                                    color: Colors.cyan
                                    elide: Text.ElideMiddle
                                    text: String(modelData.kind)
                                          + " // " + String(modelData.source)
                                }
                            }
                        }
                    }
                    NeonScrollBar {
                        flickable: burnReceiptList
                        x: parent.width - width
                        height: parent.height
                        geometryMode: "viewport"
                        handleStyle: "star"
                        visible: scrollable
                    }
                    GohuText {
                        anchors.centerIn: parent
                        visible: trashLauncher.burnReceiptItems.length === 0
                        font.pixelSize: 10
                        color: Colors.orange
                        text: "NO DELETIONS VERIFIED // REVIEW STATUS ABOVE"
                    }
                }

                ActionButton {
                    id: burnReceiptDone
                    width: parent.width
                    height: 40
                    label: "DONE // RETURN TO BURN"
                    labelPixelSize: 11
                    accentColor: Colors.green
                    onLeftClicked: trashLauncher.dismissBurnReceipt()
                }
            }
        }
    }
}
