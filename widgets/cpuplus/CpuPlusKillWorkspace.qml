import QtQuick
import QtQuick.Effects
import Qt5Compat.GraphicalEffects
import Quickshell
import "../../components"
import "../appcontrol"
import "../../services/system"
import "../../services/kill" as KillBackend
import "../../services/kill/ProcessPurpose.js" as ProcessPurpose
import qs.services.favorites
import "../../services/favorites/FavoritesAppControlIdentityPolicy.js" as FavoriteIdentity

// CPU++ owns navigation and presentation. KillStore owns live telemetry and
// mini histories and the birth-time-verified action gate. No second poller,
// kill/prlimit backend, detached command, or historical-census actuation.
Item {
    id: workspace
    objectName: "cpuPlusSharedKillWorkspace"
    required property var graphSource
    required property var graphController
    required property var graphSession
    required property var collectionSource
    readonly property var history: graphSource
    readonly property var detailGraph: graphController
    property bool active: true
    property var selectedGraphKeys: ["cpu","mem"]

    function toggleMetricGraph(key) {
        if (["cpu","mem","rss","threads","io","age","swap","combined"].indexOf(key)<0) return;
        const previous=selectedGraphKeys;
        if (key==="combined") {
            selectedGraphKeys=previous.indexOf("combined")>=0 ? [] : ["combined","score"];
            return;
        }
        const normal=previous.filter(k=>k!=="combined" && k!=="score");
        selectedGraphKeys=normal.indexOf(key)>=0
            ? normal.filter(k=>k!==key) : normal.concat([key]).slice(-2);
    }

    readonly property var gate: collectionSource ? collectionSource.actionGate : null
    readonly property var safety: collectionSource ? collectionSource.safety : null
    readonly property bool legacyActionBlocked: !collectionSource
        || collectionSource.donorActionBlocked !== false
    readonly property var taskRows: collectionSource
        && Array.isArray(collectionSource.rows)
        ? collectionSource.rows : []

    // The live owner continues to own sampling and the persistent store.
    // These are CPU++-local view choices, never AppControl's current mode.
    readonly property int displayedTargetCount: filteredRows.length
    property int instrumentWidth: 390
    property int targetWidth: 260
    readonly property int killModeIndex: 7
    readonly property int selectedModeIndex: killModeIndex
    readonly property int killViewNormal: 0
    readonly property int killViewHunter: 1
    property int killViewMode: killViewNormal
    readonly property int hunterMetricCombined: 0
    readonly property int hunterMetricCpu: 1
    readonly property int hunterMetricMemory: 2
    readonly property int hunterMetricIo: 3
    readonly property int hunterMetricAge: 4
    property int hunterMetricMode: hunterMetricCombined
    readonly property int hunterVisibilityTargets: 0
    readonly property int hunterVisibilityProtected: 1
    readonly property int hunterVisibilityAll: 2
    property int hunterVisibilityMode: hunterVisibilityTargets
    readonly property string hunterCombiIcon: hunterGraph.combiIcon
    readonly property string metricKey: ["combined","cpu","mem","io","age"][hunterMetricMode]
    readonly property int miniHistoryRevision: graphSource
        ? Number(graphSource.taskMiniDisplayRevision || 0) : 0
    property var bulkReview: null
    readonly property bool bulkAvailable: !!collectionSource
        && typeof collectionSource.prepareCpuBulkReview === "function"
    readonly property bool hasBulkReview: !!bulkReview && bulkAvailable
        && collectionSource.cpuBulkReview === bulkReview
    readonly property bool bulkOperation: bulkAvailable && !!collectionSource.cpuBulkOperation
    readonly property bool hunterOperationActive: bulkOperation
        && collectionSource.hunterOperationPhase === "running"
    readonly property bool destructiveConfirmOpen: hasBulkReview || bulkOperation
    readonly property string destructiveConfirmKind: hasBulkReview ? bulkReview.kind
        : bulkOperation ? collectionSource.hunterOperationKind : ""
    property bool ready: false
    property bool modelBlank: false
    property int viewSerial: 0
    property int hoveredIndex: -1
    property var orderIds: []
    readonly property var orderSlots: {
        const result = Object.create(null);
        for (let i=0; i<orderIds.length; ++i) result[orderIds[i]]=i;
        return result;
    }

    function keyOf(row) {
        return String(row.id || ("task:" + row.pid));
    }
    // Presentation only: capture identity, eligibility and dispatch remain owner-owned.
    // Linux comm is not a reliable application catalog. Recognize explicit
    // program families, treating other names as ordinary process names.
    function reviewProcessColor(name) {
        const key=String(name || "").toLowerCase().trim();
        if (/^(sway($|[-_])|quickshell($|[-_])|kitty($|[-_])|foot($|[-_])|alacritty($|[-_])|wezterm($|[-_])|ghostty($|[-_])|konsole($|[-_])|gnome-terminal|xterm($|[-_])|xwayland|xorg($|[-_])|waybar($|[-_])|hyprland($|[-_])|weston($|[-_])|wlr-randr|swaybg|swayidle|swaylock|mako($|[-_])|bash$|zsh$|fish$|sh$|zellij($|[-_])|tmux($|[-_]))/.test(key))
            return Colors.omnitrix;
        if (/^(brave|firefox|chromium|chrome|vivaldi|opera|thunderbird|vesktop|discord|spotify|code($|[-_])|codium|obsidian|libreoffice|soffice|gimp|krita|blender|vlc($|[-_])|mpv($|[-_])|steam($|[-_])|nautilus|dolphin|thunar|telegram|signal-desktop|obs($|[-_])|proton-mail)/.test(key))
            return Colors.cyan;
        return Colors.green;
    }
    function escapeReviewText(value) {
        return String(value).replace(/&/g,"&amp;").replace(/</g,"&lt;")
            .replace(/>/g,"&gt;").replace(/"/g,"&quot;").replace(/'/g,"&#39;");
    }
    function reviewInk(value, ink) {
        return '<font color="' + String(ink) + '">' + escapeReviewText(value) + '</font>';
    }
    function reviewTargetText(target, ink) {
        const name=String(target.name || target.comm || "PROCESS");
        const tokens=name.split(/([ \t.,:;_\/\\()[\]{}+\-!?@#$%&*=|<>’'"]+)/);
        return tokens.map(function(token,i) {
            return reviewInk(token,i%2 ? Colors.white : ink);
        }).join("") + reviewInk(" [PID ",Colors.white)
            + reviewInk(String(target.pid || "?"),ink) + reviewInk("]",Colors.white);
    }

    function protectedProcessRisk(row) {
        const reason = row && safety
            ? String(safety.dangerReason(row) || "") : "";
        return "Changing a critical process can freeze the desktop, interrupt essential services, end your session or force a reboot. Unsaved work may be lost."
            + (reason ? "\n" + reason : "");
    }
    function isProtected(row) {
        // Read-only classification, identical to donor filter. Avoid a full
        // exact-row search for every row; mutations still require gate.exactRow.
        if (!row || !safety || !gate) return true;
        return safety.requiresDangerUnlock(row);
    }
    function hunterMetricAccent() { return hunterGraph.metricAccent(); }
    function hunterActive(row) {
        if (!row || !row._taskRecord) return false;
        // Same qualification thresholds as the donor's KILL/HUNTER view.
        if (hunterMetricMode === hunterMetricMemory)
            return hunterGraph.taskMemoryMiB(row) >= 16;
        if (hunterMetricMode === hunterMetricIo)
            return hunterGraph.taskIoRate(row) >= 1024;
        if (hunterMetricMode === hunterMetricAge)
            return hunterGraph.elapsedSeconds(row.elapsed) > 0;
        if (hunterMetricMode === hunterMetricCombined
                && hunterGraph.taskMemoryMiB(row) >= 128) return true;
        return hunterGraph.taskPeak(row) >= 0.35
            || hunterGraph.taskAverage(row) >= 0.15;
    }
    function visibleForView(row) {
        if (!row || row._taskRecord !== true) return false;
        if (killViewMode !== killViewHunter) return true;
        if (!hunterActive(row)) return false;
        if (hunterVisibilityMode === hunterVisibilityAll) return true;
        return hunterVisibilityMode === hunterVisibilityProtected
            ? isProtected(row) : !isProtected(row);
    }
    function rankRows(rows) {
        // Compute each score once, then keep stable slots during publication.
        const ranked = rows.map(function(row) {
            return {row:row, hunter:killViewMode === killViewHunter
                ? hunterGraph.taskMetricScore(row) : 0,
                cpu:Number(row.cpu || 0), mem:Number(row.mem || 0),
                pid:Number(row.pid || 0)};
        });
        ranked.sort(function(a,b) {
            return b.hunter-a.hunter || b.cpu-a.cpu || b.mem-a.mem || a.pid-b.pid;
        });
        return ranked.map(function(record) { return keyOf(record.row); });
    }
    function updateOrder(reset) {
        if (reset) { orderIds=rankRows(taskRows.filter(visibleForView)); return; }
        const known=Object.create(null);
        const live=Object.create(null);
        for (const row of taskRows) if (row && row._taskRecord) live[keyOf(row)]=true;
        const retained=orderIds.filter(function(key) { return !!live[key]; });
        for (const key of retained) known[key]=true;
        const added=rankRows(taskRows.filter(function(row) {
            return row && !known[keyOf(row)] && visibleForView(row);
        }));
        const next=retained.concat(added);
        if (next.length!==orderIds.length || next.some((x,i)=>x!==orderIds[i]))
            orderIds=next;
    }
    readonly property var filteredRows: {
        if (modelBlank || !active) return [];
        const query=processSearch.text.trim().toLowerCase();
        const revision=killViewMode===killViewHunter ? miniHistoryRevision : 0;
        const slots=orderSlots;
        return taskRows.filter(function(row) {
            if (!visibleForView(row)) return false;
            if (!query) return true;
            return [row.comm,row.args,row.user,row.pid,row.ppid,row.state]
                .join(" ").toLowerCase().indexOf(query)!==-1;
        }).sort(function(a,b) {
            const x=slots[keyOf(a)], y=slots[keyOf(b)];
            if (x!==undefined && y!==undefined) return x-y;
            if (x!==undefined) return -1;
            if (y!==undefined) return 1;
            return Number(a.pid)-Number(b.pid);
        });
    }
    function changeView(kind,value) {
        if (locallyPending || hasBulkReview || (gate && (gate.pending || gate.busy))) return;
        const serial=++viewSerial;
        hoveredIndex=-1;
        // Donor blank/reset strategy: no live rowsMoved storm on filter changes.
        modelBlank=true;
        Qt.callLater(function() {
            if (serial!==viewSerial || !active) return;
            if (kind==="view") killViewMode=value===killViewHunter?killViewHunter:killViewNormal;
            if (kind==="metric") hunterMetricMode=Math.max(0,Math.min(4,Number(value)));
            if (kind==="view" || (kind==="metric" && killViewMode===killViewHunter)) {
                selectedGraphKeys=killViewMode===killViewNormal ? ["cpu","mem"]
                    : [["combined","score"],["cpu"],["rss"],["io"],["age"]][hunterMetricMode];
            }
            if (kind==="visibility") hunterVisibilityMode=Math.max(0,Math.min(2,Number(value)));
            updateOrder(true);
            Qt.callLater(function() {
                if (serial!==viewSerial || !active) return;
                modelBlank=false;
                targets.positionViewAtBeginning();
                repaintDetail(true);
            });
        });
    }
    function setKillViewMode(mode) { changeView("view",mode); }
    function setHunterMetricMode(mode) { changeView("metric",mode); }
    function setHunterVisibilityMode(mode) { changeView("visibility",mode); }
    function taskGlyph(row) {
        return row && row._taskRecord ? "(╭ర_•́)" : "";
    }
    function taskRowMetric(row) {
        if (!row) return "NO METRIC";
        if (killViewMode !== killViewHunter)
            return "CPU "+Number(row.cpu || 0).toFixed(1)+"% • MEM "
                +Number(row.mem || 0).toFixed(1)+"%";

        // Donor hunterMetricReason semantics, with the recipient's metric
        // mode. Never call metricGraphValue here: it reads selected-detail
        // history, not the identity of this individual selector row.
        const revision=miniHistoryRevision;
        if (hunterMetricMode===hunterMetricCpu)
            return "CPU HOG • "+hunterGraph.taskPeak(row).toFixed(1)
                +"% PEAK • "+hunterGraph.taskAverage(row).toFixed(1)+"% RECENT";
        if (hunterMetricMode===hunterMetricMemory)
            return "MEMORY HOG • "+hunterGraph.taskMemoryMiB(row).toFixed(0)+" MiB RSS";
        if (hunterMetricMode===hunterMetricIo)
            return "I/O HOG • R "+hunterGraph.formatBytesPerSecond(row.ioReadRate)
                +" • W "+hunterGraph.formatBytesPerSecond(row.ioWriteRate);
        if (hunterMetricMode===hunterMetricAge)
            return "OLD PROCESS • "+hunterGraph.formatAge(hunterGraph.elapsedSeconds(row.elapsed));
        return hunterCombiIcon+" • CPU "+hunterGraph.taskPeak(row).toFixed(1)
            +"% • MEM "+hunterGraph.taskMemoryMiB(row).toFixed(0)
            +" MiB • I/O "+hunterGraph.formatBytesPerSecond(hunterGraph.taskIoRate(row));
    }
    function taskFavoriteKey(row) {
        return FavoriteIdentity.taskKey(row);
    }
    function isTaskFavorite(row) {
        return FavoritesService.isFavoriteKey(taskFavoriteKey(row));
    }
    function toggleTaskFavorite(row) {
        const key=taskFavoriteKey(row);
        if (!active || !key) return;
        FavoritesService.toggleFavoriteKey(key);
    }
    readonly property var miniGeometry: graphGeometry
    readonly property int miniHistoryLimit: history.taskMiniHistoryLimit
    readonly property int miniScrollDuration: history.taskMiniGraphScrollDuration
    function taskDisplayName(row) {
        return row ? String(row.comm || row.name || "PROCESS") : "";
    }
    function miniHistory(row,key) {
        if (key==="normal")
            return detailGraph.miniCpuHistoryByIdentity("",row);
        return detailGraph.miniHunterHistoryForMetric(row,key);
    }
    function miniMetricRange(key) { return hunterGraph.metricRangeForKey(key); }
    function miniRange(key) {
        return key==="io" ? 0.25 : key==="age" ? 1.0 : 5.0;
    }
    function miniGraphPoints(row,key,w,h) {
        return graphGeometry.linePoints(miniHistory(row,key),w,h,
            miniRange(key),miniHistoryLimit,2,3);
    }
    // The shared owner computes candidates; only the explicit metric and
    // visibility are supplied. Search never silently changes global scope.
    function bulkCandidates(kind) {
        if (!active || !bulkAvailable) return [];
        if (bulkOperation) return [{}]; // existing report can be reopened
        if (hasBulkReview || locallyPending || (gate && (gate.pending || gate.busy))) return [];
        const revision = miniHistoryRevision;
        return collectionSource.cpuBulkCandidates(kind,hunterMetricMode,hunterVisibilityMode);
    }
    function killAllEligibleTasks() { return bulkCandidates("kill-all"); }
    function hunterHogCandidates() { return bulkCandidates("kill-hogs"); }
    function hunterMouseCandidates() { return bulkCandidates("kill-mice"); }
    function requestBulk(kind) {
        if (!active || !bulkAvailable) return false;
        if (bulkOperation || hasBulkReview) return true;
        if (locallyPending || modelBlank || (gate && (gate.pending || gate.busy))) return false;
        bulkReview = collectionSource.prepareCpuBulkReview(kind,hunterMetricMode,hunterVisibilityMode);
        return hasBulkReview;
    }
    function requestKillAllEligibleTasks() { return requestBulk("kill-all"); }
    function requestKillHogs() { return requestBulk("kill-hogs"); }
    function requestKillMice() { return requestBulk("kill-mice"); }
    function cancelBulk() {
        if (hasBulkReview) collectionSource.cancelCpuBulkReview(bulkReview);
        bulkReview = null;
    }
    function confirmBulk() {
        if (!active || !hasBulkReview) return false;
        const accepted = collectionSource.confirmCpuBulkReview(bulkReview);
        if (accepted) bulkReview = null;
        return accepted;
    }

    readonly property double appSupportReviewRequestedAt: Number(collectionSource?.appSupportReviewRequestedAt||0)
    readonly property var appSupportObservation: collectionSource?.appSupportObservation??null
    onAppSupportReviewRequestedAtChanged: if(appSupportReviewRequestedAt>0)Qt.callLater(workspace.tryAppSupportSelection)
    onAppSupportObservationChanged: if(appSupportReviewRequestedAt>0)Qt.callLater(workspace.tryAppSupportSelection)
    onModelBlankChanged: if(!modelBlank&&appSupportReviewRequestedAt>0)Qt.callLater(workspace.tryAppSupportSelection)
    function consumeSupportReview(at) {
        if(typeof collectionSource?.consumeAppSupportReview==="function")
            collectionSource.consumeAppSupportReview(at);
    }
    function tryAppSupportSelection() {
        const requested=appSupportReviewRequestedAt;
        if(!requested||!active||!ready||modelBlank||!gate)return false;
        // Never displace an existing review, bulk operation or user action.
        if(locallyPending||gate.pending||gate.busy||hasBulkReview||bulkOperation){
            consumeSupportReview(requested);return false;
        }
        if(Date.now()-requested>20000){
            consumeSupportReview(requested);
            gate.feedback="GTK SERVICE // FRESH TARGET NOT AVAILABLE";return false;
        }
        const observation=appSupportObservation;
        if(!observation||observation.observedAtMs<requested)return false;
        const identity=observation.serviceIdentity;
        if(!identity){
            consumeSupportReview(requested);
            gate.feedback="GTK SERVICE // EXACT PROCESS NOT VERIFIED";return false;
        }
        if(killViewMode!==killViewNormal||processSearch.text!==""){
            killViewMode=killViewNormal;processSearch.text="";updateOrder(true);
            Qt.callLater(workspace.tryAppSupportSelection);return false;
        }
        const row=taskRows.find(candidate=>candidate._taskRecord===true
            &&Number(candidate.pid)===identity.pid&&Number(candidate.startTicks)===identity.startTicks
            &&String(candidate.comm||"")===identity.comm);
        if(!row||!selectTarget(row))return false; // existing live census will settle
        consumeSupportReview(requested);
        const index=filteredRows.findIndex(sameTarget);
        if(index>=0){targets.currentIndex=index;targets.positionViewAtIndex(index,ListView.Contain);}
        gate.feedback=observation.recovery
            ?"GTK FILE PICKER // UNLOCK RESTART, THEN REVIEW MANAGED SERVICE"
            :"GTK FILE PICKER // REQUEST OWNER EVIDENCE INCOMPLETE; RESTART WITHHELD";
        return true;
    }

    property int selectedPid: 0
    property double selectedStartTicks: 0
    property string selectedComm: ""
    property bool locallyPending: false
    property var ownedPendingRef: null
    property string groupReviewIdentity: ""
    property string groupReviewCategory: ""
    property int groupReviewSerial: -1
    property var groupRequestedIntent: null
    property string groupRequestedDiskseq: ""
    readonly property bool groupReviewMatches: active && exactTargetAvailable && !!gate
        && !gate.busy && !gate.pending && !gate.groupOutcomeUnknown
        && groupReviewSerial>=0 && gate.prioritySerial===groupReviewSerial
        && groupReviewIdentity===resourceConsole.targetIdentity
        && groupReviewCategory===resourceConsole.selectedKey && !!gate.groupReview
        && gate.groupReview.target.pid===selectedPid && gate.groupReview.target.startTicks===selectedStartTicks
        && gate.groupReview.target.comm===selectedComm && !resourceConsole.hasDraft
        && stagedLimitPercent===-1 && !hasBulkReview && !bulkOperation && !legacyActionBlocked
    property int stagedLimitPercent: -1

    function matchingRow() {
        for (let i = 0; i < taskRows.length; i++) {
            const row = taskRows[i];
            if (row && row._taskRecord === true
                    && Number(row.pid) === selectedPid
                    && Number(row.startTicks) === selectedStartTicks
                    && String(row.comm || "") === selectedComm)
                return row;
        }
        return null;
    }
    readonly property var currentTask: matchingRow()
    readonly property bool selectedTargetVisible: !modelBlank
        && !!currentTask && filteredRows.some(sameTarget)
    readonly property bool exactTargetAvailable: !!gate && !!currentTask
        && selectedTargetVisible
        && !!gate.exactRow(selectedPid, selectedStartTicks, selectedComm)
    readonly property bool hasOwnedPending: !!gate && locallyPending
        && !!ownedPendingRef && gate.pending === ownedPendingRef && !gate.busy

    function cancelOwned() {
        abandonGroupReview();
        if (gate && locallyPending && ownedPendingRef
                && gate.pending === ownedPendingRef && !gate.busy)
            gate.cancel();
        locallyPending = false;
        ownedPendingRef = null;
    }

    function sameTarget(row) {
        return !!row && Number(row.pid)===selectedPid
            && Number(row.startTicks)===selectedStartTicks
            && String(row.comm || "")===selectedComm;
    }
    function selectTarget(row) {
        if (!row || !active || modelBlank || locallyPending
                || (gate && gate.busy) || !filteredRows.some(function(candidate) {
                    return Number(candidate.pid)===Number(row.pid)
                        && Number(candidate.startTicks)===Number(row.startTicks)
                        && String(candidate.comm || "")===String(row.comm || "");
                })) return false;
        // Explicit ordinary selection supersedes any outstanding navigation.
        if(appSupportReviewRequestedAt>0)consumeSupportReview(appSupportReviewRequestedAt);
        if (sameTarget(row)) return true; // hovering over the current row must not reset graphs
        abandonGroupReview();
        stagedLimitPercent=-1;
        selectedPid=Number(row.pid || 0);
        selectedStartTicks=Number(row.startTicks || 0);
        selectedComm=String(row.comm || "");
        taskHost.detailFocused=false;
        taskHost.selectedDetailActionIndex=-1;
        graphSession.selectCpu(row);
        return true;
    }

    function repaintDetail(reset) {
        if (!ready || !active || !details || !graphSession.matches(currentTask)) return;
        details.cpuCanvas.requestPaint(false,!!reset);
        details.memCanvas.requestPaint(false,!!reset);
        details.combiScoreCanvas.requestPaint(false,!!reset);
    }
    function cycleTarget(direction) {
        if (!active || locallyPending || modelBlank) return;
        const rows=filteredRows;
        if (!rows.length) return;
        const i=rows.findIndex(sameTarget);
        const n=i<0 ? (direction<0?rows.length-1:0)
            : (i+(direction<0?-1:1)+rows.length)%rows.length;
        if (selectTarget(rows[n])) {
            targets.currentIndex=n;
            targets.positionViewAtIndex(n,ListView.Contain);
            taskHost.keyboardActive=true;
        }
    }

    function requestRefresh() {
        if (active && collectionSource)
            collectionSource.refreshSnapshot();
    }

    // Right-side memory editor is another presentation of the existing
    // percentage draft. Keep finite caps away from the old release sentinel.
    readonly property bool memoryEditorReady: active && exactTargetAvailable && !!gate
        && !gate.pending && !gate.busy && !gate.bulkBlocked && !locallyPending
        && !hasBulkReview && !bulkOperation && !legacyActionBlocked
        && !!processView.presentation && processView.dangerActionUnlocked(currentTask,"limit")
        && processView.presentation.limitResultFor(currentTask).state!=="unknown"
        && processView.presentation.limitResultFor(currentTask).state!=="pending"
    function stageResourceMemory(percent) {
        if (!memoryEditorReady || !Number.isInteger(percent)
                || !((percent>=0 && percent<=97) || (percent===100 && processView.hasSoftLimit())))
            return false;
        stagedLimitPercent=percent;
        return true;
    }
    function reviewResourceMemory(percent) {
        if (!memoryEditorReady || resourceConsole.selectedKey!=="memory"
                || !resourceConsole.memoryCanReview || percent!==stagedLimitPercent
                || !Number.isInteger(percent)
                || !((percent>=0 && percent<=97) || (percent===100 && processView.hasSoftLimit())))
            return false;
        return prepareAction("limit",percent);
    }
    function abandonGroupReview() {
        if (gate && groupReviewSerial>=0 && gate.prioritySerial===groupReviewSerial
                && typeof gate.clearGroupReview==="function") gate.clearGroupReview();
        groupReviewIdentity="";
        groupReviewCategory="";
        groupReviewSerial=-1;
        groupRequestedIntent=null;
        groupRequestedDiskseq="";
    }
    function requestResourceGroup(intent) {
        if (!active || !exactTargetAvailable || !resourceConsole.selectionReady
                || !resourceConsole.groupReviewReady || !intent || gate.busy || gate.pending
                || hasBulkReview || bulkOperation || legacyActionBlocked) return false;
        const apply=resourceConsole.groupIntent;
        if (intent.change==="apply" && (!apply || JSON.stringify(apply)!==JSON.stringify(intent))) return false;
        if (intent.change==="restore") {
            const expectedKind={cpu:"cpu",swap:"swap",threads:"tasks",disk:"io"}[resourceConsole.selectedKey];
            if (!resourceConsole.groupCanRestore || intent.kind!==expectedKind
                    || intent.amount!==null || intent.direction!==null
                    || intent.device!==(expectedKind==="io"?resourceConsole.groupDevice:null)
                    || (expectedKind==="io"&&!resourceConsole.groupDevices.includes(intent.device))) return false;
        } else if (intent.change!=="apply") return false;
        abandonGroupReview();
        groupReviewIdentity=resourceConsole.targetIdentity;
        groupReviewCategory=resourceConsole.selectedKey;
        groupRequestedIntent=JSON.parse(JSON.stringify(intent));
        if (intent.kind==="io") {
            if (!resourceConsole.groupDeviceEvidence || resourceConsole.groupDeviceEvidence.device!==intent.device) {
                abandonGroupReview(); return false;
            }
            groupRequestedDiskseq=resourceConsole.groupDeviceEvidence.diskseq;
        }
        const ok=gate.requestGroupReview(selectedPid,selectedStartTicks,selectedComm,intent.kind,
            intent.change,intent.amount,intent.direction,intent.device);
        if (ok) {
            groupReviewSerial=gate.prioritySerial;
            resourceConsole.clearDraft();
        } else abandonGroupReview();
        return !!ok;
    }
    function claimResourceGroup() {
        if (!groupReviewMatches || !groupRequestedIntent) return false;
        const plan=gate.groupReview;
        if (plan.control.kind!==groupRequestedIntent.kind || plan.control.device!==groupRequestedIntent.device
                || plan.operation!==groupRequestedIntent.change) return false;
        if (plan.control.kind==="io" && (!resourceConsole.groupDeviceEvidence
                || resourceConsole.groupDeviceEvidence.diskseq!==groupRequestedDiskseq
                || plan.current.deviceWitness.diskseq!==groupRequestedDiskseq)) {
            abandonGroupReview(); return false;
        }
        const ok=gate.claimGroupReview(plan);
        if (ok) {
            ownedPendingRef=gate.pending;
            locallyPending=!!ownedPendingRef;
            abandonGroupReview();
        }
        return !!ok;
    }
    function groupValueText(control,value) {
        if (control.kind==="cpu") return String(value.quota)+" / "+String(value.periodUs)+" µs";
        if (control.kind==="io") return ["rbps","wbps","riops","wiops"].map(k=>k+"="+String(value.value[k])).join("  ");
        return String(value.value)+(control.kind==="swap"&&value.value!=="max"?" B":"");
    }
    function groupReviewText(plan) {
        if (!plan || !plan.scope || !Array.isArray(plan.scope.members)) return "GROUP REVIEW UNAVAILABLE";
        return "\n"+(plan.operation==="restore"?"RESTORE SAVED GROUP LIMIT":"CHANGE GROUP LIMIT")
            +" // "+plan.control.kind.toUpperCase()
            +(plan.control.device?" // DEVICE "+plan.control.device+" // "+plan.current.deviceWitness.path
                +" // DISK SEQUENCE "+plan.current.deviceWitness.diskseq:"")
            +"\nGROUP "+plan.scope.path
            +(plan.scope.manager?"\nSYSTEMD USER UNIT "+plan.scope.manager.unit+" // RUNTIME PROPERTY CHANGE":"")
            +"\nCURRENT "+groupValueText(plan.control,plan.current)
            +"\nREQUESTED "+groupValueText(plan.control,plan.requested)
            +"\nSAVED ORIGINAL "+groupValueText(plan.control,plan.original)
            +"\nAFFECTED "+plan.scope.members.length+" PROCESSES // NO DESCENDANTS"
            +"\n"+plan.scope.members.map(m=>m.comm+" // PID "+m.pid+" // BIRTH "+m.startTicks).join("\n")
            +"\nGROUP-WIDE CHANGE; NEW MEMBERS MAY JOIN AFTER REVIEW.";
    }
    function reviewResourceIoPriority(operation,target) {
        const intent=resourceConsole.ioPriorityIntent;
        if (!active || !exactTargetAvailable || !gate || locallyPending
                || hasBulkReview || bulkOperation || legacyActionBlocked
                || !intent || intent.operation!==operation || intent.target!==target
                || typeof gate.prepareIoPriority!=="function") return false;
        const ok=gate.prepareIoPriority(selectedPid,selectedStartTicks,selectedComm,operation,target);
        if (ok) {
            ownedPendingRef=gate.pending;
            locallyPending=!!ownedPendingRef;
        }
        return !!ok;
    }
    function ioPriorityLabel(raw) {
        return raw===0 ? "DEFAULT (NONE)" : raw===24576 ? "IDLE"
            : Number.isInteger(raw)&&raw>=16384&&raw<=16391 ? "BEST EFFORT "+String(raw-16384) : "UNAVAILABLE";
    }
    function reviewResourceAffinity(operation,target) {
        const intent=resourceConsole.affinityIntent;
        if (!active || !exactTargetAvailable || !gate || locallyPending
                || hasBulkReview || bulkOperation || legacyActionBlocked
                || !intent || intent.operation!==operation || !Array.isArray(target)
                || JSON.stringify(intent.target)!==JSON.stringify(target)
                || typeof gate.prepareAffinity!=="function") return false;
        const ok=gate.prepareAffinity(selectedPid,selectedStartTicks,selectedComm,operation,target);
        if (ok) {
            ownedPendingRef=gate.pending;
            locallyPending=!!ownedPendingRef;
        }
        return !!ok;
    }
    function reviewResourcePriority(operation,target) {
        const intent=resourceConsole.priorityIntent;
        if (!active || !exactTargetAvailable || !gate || locallyPending
                || hasBulkReview || bulkOperation || legacyActionBlocked
                || !intent || intent.operation!==operation || intent.target!==target
                || typeof gate.preparePriority!=="function") return false;
        const ok=gate.preparePriority(selectedPid,selectedStartTicks,selectedComm,operation,target);
        if (ok) {
            ownedPendingRef=gate.pending;
            locallyPending=!!ownedPendingRef;
        }
        return !!ok;
    }
    function prepareAction(action, percent) {
        const row = currentTask;
        if (!active || !exactTargetAvailable || !gate || locallyPending
                || hasBulkReview || bulkOperation || legacyActionBlocked)
            return false;
        const ok = gate.prepare(
            Number(row.pid), Number(row.startTicks), String(row.comm),
            action, action === "limit" ? Number(percent) : 0
        );
        if (ok) {
            ownedPendingRef = gate.pending;
            locallyPending = !!ownedPendingRef;
        }
        return !!ok;
    }

    function lockMode(row, action) {
        if (!row || !collectionSource || !gate) return "";
        return collectionSource.lockModeForIdentity(Number(row.pid), Number(row.startTicks),
            String(row.comm || ""), action || "", false);
    }
    function localLockMode(row, action) {
        if (!row || !collectionSource || !gate || !action) return "";
        return collectionSource.lockModeForIdentity(Number(row.pid), Number(row.startTicks),
            String(row.comm || ""), action, true);
    }
    function canChangeLock(row) {
        return active && exactTargetAvailable && sameTarget(row)
            && !!gate && !gate.pending && !gate.busy && !gate.bulkBlocked
            && !hasBulkReview && !bulkOperation
            && !legacyActionBlocked && isProtected(row);
    }
    function toggleLock(row,action,sticky) {
        if (!canChangeLock(row) || !collectionSource) return false;
        if (!action && !sticky)
            return gate.toggleOneShotUnlock(selectedPid,selectedStartTicks,selectedComm);
        return collectionSource.toggleLockForIdentity(selectedPid,selectedStartTicks,
            selectedComm,action || "",sticky);
    }
    onCurrentTaskChanged: {
        if (!currentTask && locallyPending) cancelOwned();
    }
    onSelectedTargetVisibleChanged: {
        if (!selectedTargetVisible) abandonGroupReview();
        // A live Hunter ranking can remove a row during review. Cancel only
        // our own unsent request; a submitted operation remains owner-owned.
        if (!selectedTargetVisible && locallyPending && gate && !gate.busy)
            cancelOwned();
    }
    onTaskRowsChanged: {
        if (!ready || !active) return;
        if (!modelBlank) updateOrder(false);
        if(appSupportReviewRequestedAt>0)Qt.callLater(workspace.tryAppSupportSelection);
    }
    onActiveChanged: {
        if (ready) graphSession.setCpuActive(active);
        if (!active) { cancelOwned(); cancelBulk(); }
        else if (ready) {
            graphSession.selectCpu(currentTask);
            requestRefresh();
            if(appSupportReviewRequestedAt>0)Qt.callLater(workspace.tryAppSupportSelection);
        }
    }
    Component.onCompleted: {
        ready=true;
        graphSession.setCpuActive(active);
        updateOrder(true);
        requestRefresh();
        if(appSupportReviewRequestedAt>0)Qt.callLater(workspace.tryAppSupportSelection);
    }
    Component.onDestruction: { graphSession.setCpuActive(false); cancelOwned(); cancelBulk(); }
    // KillStore already samples in all modes; no competing recipient timer.
    Connections {
        target: workspace.gate
        function onPendingChanged() {
            if (workspace.gate
                    && workspace.gate.pending !== workspace.ownedPendingRef) {
                if (workspace.ownedPendingRef && workspace.ownedPendingRef.action === "limit")
                    workspace.stagedLimitPercent = -1;
                workspace.locallyPending = false;
                workspace.ownedPendingRef = null;
            }
        }
    }

    GraphHistory { id: graphGeometry }
    HunterPresentation {
        id: hunterGraph
        presentationState: history
        metricMode: workspace.hunterMetricMode
    }
    HunterPresentation {
        id: detailHunterGraph
        presentationState: history
        metricMode: metricCombined
    }
    Connections {
        target: workspace.graphController
        function onPrepareCpuMemAppend() {
            if (workspace.ready && workspace.active && workspace.graphSession.matches(workspace.currentTask)) {
                details.cpuCanvas.requestPaint(true);
                details.memCanvas.requestPaint(true);
            }
        }
        function onPrepareCombiAppend() {
            if (workspace.ready && workspace.active && workspace.graphSession.matches(workspace.currentTask))
                details.combiScoreCanvas.requestPaint(true);
        }
        function onRepaintCpuMem(reset) {
            // Match the donor: CPU/MEM changes must not invalidate COMBI.
            if (!workspace.ready || !workspace.active || !workspace.graphSession.matches(workspace.currentTask)) return;
            details.cpuCanvas.requestPaint(false,!!reset);
            details.memCanvas.requestPaint(false,!!reset);
        }
        function onRepaintCpu(reset) {
            if (workspace.ready && workspace.active && workspace.graphSession.matches(workspace.currentTask))
                details.cpuCanvas.requestPaint(false,!!reset);
        }
        function onRepaintAll(reset) { workspace.repaintDetail(reset); }
    }
    ScriptModel {
        id: liveTargetModel
        objectProp: "id"
        values: workspace.filteredRows
    }

    QtObject {
        id: processView
        readonly property var currentTask: workspace.currentTask
        readonly property var presentation: workspace.gate
            ? workspace.gate.presentationOwner : null

        function metricIsCritical(entry, metricId) {
            return presentation ? presentation.metricIsCritical(entry, metricId) : false;
        }
        function formatMemory(kib) {
            return presentation ? presentation.formatMemory(kib) : "N/A";
        }
        function requiresDangerUnlock(entry) {
            return workspace.gate && entry
                ? workspace.gate.isProtected(Number(entry.pid),
                    Number(entry.startTicks), String(entry.comm || "")) : true;
        }
        function dangerActionUnlocked(entry, actionKind) {
            return workspace.gate && entry
                ? workspace.gate.isUnlocked(Number(entry.pid),
                    Number(entry.startTicks), String(entry.comm || ""),
                    String(actionKind || "")) : false;
        }
        function relockDangerAction(entry, actionKind) {
            // The action gate consumes one-shot unlocks on confirm/cancel.
            // A slider preview must not silently mutate shared safety state.
        }
        function limitResultFor(entry) {
            const target = entry || currentTask;
            if (!presentation || !target || typeof presentation.limitResultFor !== "function")
                return {state:"unknown",message:"LIMIT STATUS UNAVAILABLE"};
            const result = presentation.limitResultFor(target);
            if (result.state !== "unknown" && result.state !== "pending"
                    && workspace.stagedLimitPercent >= 0)
                return {state:"draft",message:"LIMIT DRAFT // NOT APPLIED"};
            return result;
        }
        function hasSoftLimit() {
            return presentation && currentTask
                ? presentation.hasSoftLimit(currentTask) : false;
        }
        function limitMinimumMiB(entry) {
            return presentation && (entry || currentTask)
                ? presentation.limitMinimumMiB(entry || currentTask) : 128;
        }
        function limitMaximumMiB(entry) {
            return presentation && (entry || currentTask)
                ? presentation.limitMaximumMiB(entry || currentTask) : 8192;
        }
        function limitMiB() {
            return presentation && currentTask
                ? presentation.limitMiB(currentTask) : 0;
        }
        function limitPercent() {
            if (workspace.stagedLimitPercent >= 0)
                return workspace.stagedLimitPercent;
            return presentation && currentTask
                ? presentation.limitPercent(currentTask) : 100;
        }
        function setLimitPercent(percent) {
            if (!workspace.exactTargetAvailable) return;
            workspace.stagedLimitPercent =
                Math.max(0, Math.min(100, Math.round(Number(percent || 0))));
            // Preview only. Existing actuator review requires APPLY then CONFIRM.
        }
        function setLimitMiB(mib) {
            if (!currentTask || !presentation) return;
            const minimum = presentation.limitMinimumMiB(currentTask);
            const maximum = presentation.limitMaximumMiB(currentTask);
            const pct = Number(mib) >= maximum ? 100
                : ((Number(mib) - minimum) / Math.max(1, maximum - minimum)) * 98.5;
            setLimitPercent(pct);
        }
        function isFrozen() {
            return presentation && currentTask
                ? presentation.isFrozen(currentTask) : false;
        }
        function requestRestart() { workspace.prepareAction("restart"); }
        function requestTerminate() { workspace.prepareAction("end"); }
        function toggleFreeze() {
            workspace.prepareAction(isFrozen() ? "resume" : "freeze");
        }
        function scopeProcessText() {
            return presentation && currentTask
                ? presentation.scopeProcessText(currentTask)
                : "NO VERIFIED LIVE PROCESS SELECTED";
        }
    }

    QtObject {
        id: taskHost
        property bool detailFocused: false
        property bool keyboardActive: false
        property bool modeRailFocused: false
        property int selectedDetailActionIndex: -1
        readonly property bool menuOpen: workspace.active
        readonly property bool hunterMetricView: workspace.killViewMode === workspace.killViewHunter
        function setKeyboardActive(value) { keyboardActive = !!value; }
        function clearModeRailFocus() { modeRailFocused = false; }
        function setDetailFocused(value) { detailFocused = !!value; }
        function setDetailActionIndex(index) {
            selectedDetailActionIndex = Number(index);
        }
        function moveDetailSelection(direction) {
            const indices=[0,-2,1,2];
            const position=indices.indexOf(selectedDetailActionIndex);
            selectedDetailActionIndex=indices[Math.max(0,Math.min(indices.length-1,
                position+(direction<0?-1:1)))];
            ensureDetailActionVisible();
        }
        function ensureDetailActionVisible() {
            const item=selectedDetailActionIndex===-2 ? details.limitSlider
                : selectedDetailActionIndex===0 ? details.restartAction
                : selectedDetailActionIndex===1 ? details.freezeAction
                : selectedDetailActionIndex===2 ? details.endAction : null;
            if (!item || !actuatorScroll || item.parent === headerActions || item.parent === killSlot || item.parent === freezeSlot) return;
            // Quick controls are pinned; no scroll offset or hidden actuator.
        }
        function isTaskMetricFavorite(entry, metricId) {
            return FavoritesService.isTaskMetricKey(FavoriteIdentity.taskMetricKey(entry, metricId));
        }
        function toggleTaskMetricFavorite(entry, metricId) {
            const key = FavoriteIdentity.taskMetricKey(entry, metricId);
            if (workspace.active && key)
                FavoritesService.toggleTaskMetricKey(key);
        }
    }

    Component {
        id: safetyLock
        ProcessSafetyLock { controller: workspace }
    }

    Row {
        id: bays
        anchors.fill: parent
        spacing: 0

        Rectangle {
            id: instrumentBay
            objectName: "cpuPlusProcessControlBay"
            width: Math.min(workspace.instrumentWidth, Math.max(0,bays.width-targetBay.width))
            height: bays.height
            color: Colors.dark
            border.width: 1
            border.color: Colors.orange

            GohuText {
                id: instrumentTitle
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.topMargin: 16
                anchors.leftMargin: 16
                text: "KILL // TASK MANAGER"
                color: Colors.magenta
                font.pixelSize: 13
            }
            Rectangle {
                id: instrumentHeaderLine
                objectName: "cpuPlusKillHeaderDivider"
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: instrumentTitle.bottom
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                anchors.topMargin: 6
                height: 2
                color: Colors.red
                RectangularShadow {
                    anchors.fill: parent
                    spread: 3
                    z: -1
                    opacity: 0.38
                    color: parent.color
                }
            }
            Item {
                id: processIdentity
                objectName: "cpuPlusProcessIdentity"
                anchors.top: instrumentHeaderLine.bottom
                anchors.topMargin: 7
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 8
                height: identityContent.implicitHeight + 16
                visible: !!workspace.currentTask
                Column {
                    id: identityContent
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 8
                    anchors.rightMargin: 38
                    spacing: 4
                    Row {
                        id: identityGroup
                        objectName: "cpuPlusProcessIdentityGroup"
                        width: parent.width
                        height: Math.max(identityGlyph.implicitHeight, identityText.implicitHeight)
                        spacing: 8
                        GohuText {
                            id: identityGlyph
                            objectName: "cpuPlusProcessIdentityGlyph"
                            anchors.verticalCenter: parent.verticalCenter
                            text: workspace.currentTask ? workspace.taskGlyph(workspace.currentTask) : ""
                            textFormat: Text.PlainText
                            font.pixelSize: 20
                            color: Colors.red
                            layer.enabled: true
                            layer.effect: DropShadow {
                                radius: 6; samples: 7; opacity: 0.75
                                color: Colors.red; transparentBorder: true
                            }
                        }
                        Column {
                            id: identityText
                            objectName: "cpuPlusProcessIdentityText"
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(0, parent.width - identityGlyph.width - parent.spacing)
                            spacing: 4
                            GohuText {
                                objectName: "cpuPlusProcessIdentityName"
                                width: parent.width
                                text: workspace.currentTask ? String(workspace.currentTask.comm) : ""
                                textFormat: Text.PlainText
                                font.pixelSize: 16
                                color: Colors.orange
                                elide: Text.ElideRight
                                layer.enabled: true
                                layer.effect: DropShadow {
                                    radius: 6; samples: 7; opacity: 0.70
                                    color: Colors.orange; transparentBorder: true
                                }
                            }
                            GohuText {
                                objectName: "cpuPlusProcessIdentityMetadata"
                                width: parent.width
                                text: workspace.currentTask
                                    ? workspace.reviewInk("PID ", Colors.magenta)
                                      + workspace.reviewInk(workspace.selectedPid, Colors.white)
                                      + workspace.reviewInk(" • ", Colors.magenta)
                                      + workspace.reviewInk(workspace.currentTask.user || "?", Colors.white)
                                      + workspace.reviewInk(" • ", Colors.magenta)
                                      + workspace.reviewInk(workspace.currentTask.state || "?", Colors.white) : ""
                                textFormat: Text.StyledText
                                font.pixelSize: 12
                                color: Colors.white
                                elide: Text.ElideRight
                                layer.enabled: true
                                layer.effect: DropShadow {
                                    radius: 5; samples: 7; opacity: 0.65
                                    color: Colors.magenta; transparentBorder: true
                                }
                            }
                        }
                    }
                    GohuText {
                        width: parent.width
                        wrapMode: Text.Wrap
                        objectName: "cpuPlusProcessExactIdentity"
                        visible: !workspace.exactTargetAvailable
                        text: workspace.exactTargetAvailable
                            ? "EXACT LIVE PID + START TICKS + NAME"
                            : workspace.currentTask && !workspace.selectedTargetVisible
                            ? "TARGET OUTSIDE CURRENT FILTER // CONTROLS LOCKED"
                            : "TARGET IDENTITY NOT VERIFIED // CONTROLS LOCKED"
                        color: workspace.exactTargetAvailable ? Colors.white : Colors.orange
                        font.pixelSize: 10
                    }
                    GohuText {
                        width: parent.width
                        wrapMode: Text.Wrap
                        objectName: "cpuPlusProcessLiveOwner"
                        text: "Live owner • explicit review before dispatch"
                        color: Colors.white
                        font.pixelSize: 10
                    }

                }
                ProcessInformationButton {
                    id: processHelpButton
                    objectName: "cpuPlusProcessInformationButton"
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 6
                    selected: cpuProcessInformation.open
                    available: cpuProcessInformation.contextActive
                    onLeftClicked: cpuProcessInformation.open = !cpuProcessInformation.open
                }
            }
            Item {
                id: processStateHeader
                objectName: "cpuPlusProcessStateHeader"
                anchors.top: processIdentity.visible ? processIdentity.bottom : instrumentHeaderLine.bottom
                anchors.topMargin: 4
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                // Reserve the full lock rail even when no individual locks are visible.
                height: Math.max(56, lockRail.reservedHeight + 7 + processHelpButton.y + processHelpButton.height + lockRail.spacing - processIdentity.height - anchors.topMargin)
                visible: !!workspace.currentTask
                GohuText {
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.right: headerLocks.left
                    anchors.rightMargin: 4
                    objectName: "cpuPlusProcessStateLabel"
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 7
                    elide: Text.ElideRight
                    text: "PROCESS STATE"
                    color: Colors.red
                    font.pixelSize: 13
                    layer.enabled: true
                    layer.effect: DropShadow {
                        radius: 6; samples: 7; opacity: 0.72
                        color: Colors.red; transparentBorder: true
                    }
                }
                Row {
                    id: headerLocks
                    anchors.right: parent.right
                    anchors.rightMargin: 42
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 7
                    spacing: 5
                    enabled: workspace.exactTargetAvailable && !workspace.locallyPending
                        && !workspace.hasBulkReview && !workspace.bulkOperation
                        && !!workspace.gate && !workspace.gate.pending && !workspace.gate.busy
                    Item {
                        width: 30; height: 34
                        ProcessSafetyLock {
                            objectName: "cpuPlusProcessMasterLock"
                            anchors.centerIn: parent
                            width: 30; height: 26
                            controller: workspace
                            taskItem: workspace.currentTask
                            accentColor: Colors.magenta
                        }
                    }
                    Item {
                        id: killSlot
                        objectName: "cpuPlusProcessKillSlot"
                        width: 88; height: 34

                    }
                    Item {
                        id: headerActions
                        objectName: "cpuPlusProcessHeaderActions"
                        width: 34; height: 34
                    }
                    Item {
                        id: freezeSlot
                        objectName: "cpuPlusProcessFreezeSlot"
                        width: 34; height: 34

                    }

                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Colors.red
                }
            }
            Column {
                id: lockRail
                objectName: "cpuPlusProcessIndependentLockRail"
                anchors.right: instrumentBay.right
                anchors.rightMargin: 8
                // Match the measured lower lock-to-Help spacing above the
                // first lock too; reserve actual SoulButton height, not 22px.
                anchors.top: processIdentity.top
                anchors.topMargin: processHelpButton.y + processHelpButton.height + spacing
                spacing: 2
                width: 26
                visible: !!workspace.currentTask
                z: 2
                readonly property bool protectedTarget: !!workspace.currentTask && workspace.isProtected(workspace.currentTask)
                readonly property int reservedHeight: killLockSlot.height + restartLockSlot.height + freezeLockSlot.height + lockHelpButton.height + 3 * spacing
                Item {
                    id: killLockSlot
                    objectName: "cpuPlusProcessKillLockSlot"
                    width: parent.width; height: 23
                    // Keep this slot in the layout; the loaded lock itself is conditional.
                }
                Item {
                    id: restartLockSlot
                    objectName: "cpuPlusProcessRestartLockSlot"
                    width: parent.width; height: 23
                    // Keep this slot in the layout; the loaded lock itself is conditional.
                }
                Item {
                    id: freezeLockSlot
                    objectName: "cpuPlusProcessFreezeLockSlot"
                    width: parent.width; height: 23
                    // Keep this slot in the layout; the loaded lock itself is conditional.
                }
            ProcessInformationButton {
                id: lockHelpButton
                objectName: "cpuPlusProcessLockHelpButton"
                anchors.horizontalCenter: parent.horizontalCenter
                Accessible.name: "Lock usage help"
                selected: false
                available: !!workspace.currentTask && !workspace.locallyPending
                    && !workspace.hasBulkReview && !workspace.bulkOperation
                    && !!workspace.gate && !workspace.gate.pending && !workspace.gate.busy
                    && !workspace.legacyActionBlocked && !cpuProcessInformation.open
            }
            }
            Flickable {
                id: actuatorScroll
                objectName: "cpuPlusKillInstrumentViewport"
                anchors.top: workspace.currentTask ? processStateHeader.bottom : instrumentHeaderLine.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 8
                clip: true
                contentWidth: width
                contentHeight: height
                interactive: false
                boundsBehavior: Flickable.StopAtBounds
                Column {
                id: actuatorBody
                objectName: "cpuPlusProcessGlowGutter"
                // Keep shadows inside the clipped viewport on all four edges.
                x: 8
                y: 8
                width: Math.max(0,actuatorScroll.width-30)
                spacing: 6
                GohuText {
                    id: emptyTarget
                    visible: !workspace.currentTask
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: "SELECT A LIVE PROCESS IN THE MIDDLE BAY"
                    color: Colors.cyan
                    font.pixelSize: 12
                }
                TaskManagerView {
                    id: details
                    objectName: "cpuPlusKillSharedTaskView"
                    width: parent.width
                    visible: !!workspace.currentTask
                    host: taskHost
                    presentationState: history
                    graphDataAvailable: workspace.graphSession.matches(workspace.currentTask)
                    processController: processView
                    graphGeometry: graphGeometry
                    hunterGraph: detailHunterGraph
                    metricGraphSelectionEnabled: true
                    selectedGraphKeys: workspace.selectedGraphKeys
                    onMetricGraphRequested: function(key) { workspace.toggleMetricGraph(key); }
                    searchInputTarget: processSearch
                    safetyLockComponent: safetyLock
                    actionTarget: leftActions
                    quickActionTarget: headerActions
                    lockTarget: limitLockSlot
                    killActionTarget: killSlot
                    freezeActionTarget: freezeSlot
                    killLockTarget: killLockSlot
                    restartLockTarget: restartLockSlot
                    freezeLockTarget: freezeLockSlot
                    viewportHeight: Math.max(1,actuatorScroll.height - quickFooter.height - 24)
                }

                // Extra observed metrics use the donor's existing scene-graph
                // renderer, not a second collector or a different chart engine.
                Repeater {
                    model: workspace.currentTask ? [
                        {key:"rss", label:"RSS", unit:" MiB", accent:Colors.resourceColor("rss"), range:16, decimals:1},
                        {key:"threads", label:"THREADS", unit:"", accent:Colors.resourceColor("threads"), range:4, decimals:0},
                        {key:"swap", label:"SWAP", unit:" MiB", accent:Colors.resourceColor("swap"), range:16, decimals:1},
                        {key:"io", label:"I/O", unit:" MiB/s", accent:Colors.cyan, range:0.25, decimals:2},
                        {key:"age", label:"UPTIME", unit:" min", accent:Colors.resourceColor("uptime"), range:1, decimals:2}
                    ].filter(m=>workspace.selectedGraphKeys.indexOf(m.key)>=0) : []
                    delegate: Item {
                        id: extraMetric
                        required property var modelData
                        objectName: "cpuPlusDetailMetric-"+modelData.key
                        width: parent.width
                        height: details.graphHeight
                        readonly property var values: details.graphDataAvailable
                            && history.taskExtraDetailHistories
                            ? history.taskExtraDetailHistories[modelData.key] || [] : []
                        GohuText {
                            id: extraTitle
                            anchors.left: parent.left
                            anchors.top: parent.top
                            width: parent.width
                            elide: Text.ElideRight
                            text: extraMetric.modelData.label+" HISTORY  "+(extraMetric.values.length
                                ? Number(extraMetric.values[extraMetric.values.length-1]).toFixed(extraMetric.modelData.decimals)+extraMetric.modelData.unit
                                : "N/A")
                            font.pixelSize: 12
                            color: extraMetric.modelData.accent
                            layer.enabled: true
                            layer.effect: DropShadow {
                                radius: 5; samples: 5; opacity: 0.34
                                color: extraMetric.modelData.accent; transparentBorder: true
                            }
                        }
                        Rectangle {
                            id: extraFrame
                            anchors.top: extraTitle.bottom
                            anchors.topMargin: 5
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            color: Colors.black
                            border.width: 1
                            border.color: extraMetric.modelData.accent
                            RectangularShadow {
                                anchors.fill: parent
                                anchors.margins: -4
                                spread: 3
                                z: -1
                                opacity: 0.30
                                color: extraMetric.modelData.accent
                            }
                            ProcessMiniGraph {
                                objectName: "cpuPlusDetailGraph-"+extraMetric.modelData.key
                                anchors.fill: parent
                                anchors.margins: 4
                                geometry: graphGeometry
                                showingTask: workspace.active && details.graphDataAvailable
                                taskIdentity: workspace.graphSession.activeKey
                                historyRevision: history.taskHunterDetailHistoryRevision
                                metricKey: extraMetric.modelData.key
                                historyLimit: history.taskHistoryLimit
                                scrollDuration: history.taskGraphScrollDuration
                                graphRange: extraMetric.modelData.range
                                accent: extraMetric.modelData.accent
                                readHistory: function() {
                                    return details.graphDataAvailable && history.taskExtraDetailHistories
                                        ? history.taskExtraDetailHistories[extraMetric.modelData.key] || [] : [];
                                }
                                readMetricHistory: function(key) { return []; }
                                metricRange: function(key) { return extraMetric.modelData.range; }
                            }
                        }
                    }
                }

                }
                Column {
                id: quickFooter
                objectName: "cpuPlusQuickControlFooter"
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 8
                x: 8
                width: actuatorBody.width
                spacing: 6
                visible: !!workspace.currentTask
                Item {
                    id: limitLockSlot
                    objectName: "cpuPlusProcessLimitLockSlot"
                    width: parent.width
                    height: 26
                    visible: !!workspace.currentTask
                }
                Column {
                    id: leftActions
                    objectName: "cpuPlusSharedActionTarget"
                    width: parent.width
                    spacing: 6
                    visible: !!workspace.currentTask
                    enabled: workspace.exactTargetAvailable && !workspace.locallyPending
                }
                Rectangle {
                    width: parent.width
                    height: 34
                    color: Colors.black
                    border.width: 1
                    border.color: Colors.yellow
                    visible: !!workspace.currentTask
                    opacity: workspace.stagedLimitPercent >= 0 && workspace.exactTargetAvailable && !workspace.locallyPending ? 1 : 0.45
                    GohuText {
                        anchors.centerIn: parent
                        text: workspace.stagedLimitPercent >= 0 ? "APPLY LIMIT "+workspace.stagedLimitPercent+"% // REVIEW" : "APPLY LIMIT // REVIEW"
                        color: Colors.yellow
                        font.pixelSize: 11
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: workspace.stagedLimitPercent >= 0 && workspace.exactTargetAvailable
                                 && !workspace.locallyPending
                        onClicked: workspace.prepareAction(
                            "limit", workspace.stagedLimitPercent)
                    }
                }
                GohuText {
                    width: parent.width
                    elide: Text.ElideRight
                    text: !workspace.gate ? "NO SHARED ACTION OWNER"
                        : workspace.gate.feedback || (workspace.currentTask
                            ? processView.limitResultFor(workspace.currentTask).message : "")
                    color: Colors.orange
                    font.pixelSize: 10
                }

                }
            }
            Rectangle {
                id: lockHelp
                objectName: "cpuPlusProcessLockHelpPopup"
                readonly property bool open: lockHelpButton.hovered && lockHelpButton.available && workspace.active
                visible: open
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: processStateHeader.bottom
                anchors.margins: 8
                height: helpContent.implicitHeight + 14
                z: 401
                color: Colors.black
                border.color: Colors.yellow
                clip: true
                MouseArea {
                    anchors.fill: parent
                    onWheel: function(wheel) { wheel.accepted = true }
                }
                Column {
                    id: helpContent
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 7
                    spacing: 4
                    Row {
                        width: parent.width
                        height: 24
                        GohuText {
                            width: parent.width
                            height: parent.height
                            text: "LOCK // HELP"
                            verticalAlignment: Text.AlignVCenter
                            color: Colors.yellow
                            font.pixelSize: 12
                            layer.enabled: lockHelp.visible
                            layer.effect: DropShadow { radius: 6; samples: 7; opacity: 0.60; color: Colors.yellow; transparentBorder: true }
                        }
                    }
                    GohuText {
                        id: lockRiskText
                        objectName: "cpuPlusLockRiskHelp"
                        width: parent.width
                        text: lockRail.protectedTarget
                            ? "PROTECTED TARGET // These locks guard critical processes. Stopping or restarting one can disable the desktop, end your session or force a reboot."
                            : "ORDINARY TARGET // No extra safety locks are required. Actions still require review and confirmation."
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        color: lockRail.protectedTarget ? Colors.red : Colors.white
                        font.pixelSize: 11
                        layer.enabled: lockHelp.visible
                        layer.effect: DropShadow { radius: 6; samples: 7; opacity: 0.60; color: lockRiskText.color; transparentBorder: true }
                    }
                    Rectangle { width: parent.width; height: 1; color: Colors.orange; opacity: 0.7 }
                    Repeater {
                        model: [
                            { name: "MASTER", ink: Colors.magenta, detail: "Unlock all. Closing it clears every individual grant." },
                            { name: "KILL", ink: Colors.red, detail: "Authorize ending this process." },
                            { name: "RESTART", ink: Colors.yellow, detail: "Authorize restart only." },
                            { name: "FREEZE / THAW", ink: Colors.cyan, detail: "Authorize pause or resume only." },
                            { name: "LIMIT", ink: Colors.yellow, detail: "Separate lock beside the limit control." }
                        ]
                        delegate: Row {
                            required property var modelData
                            width: helpContent.width
                            spacing: 6
                            GohuText {
                            id: helpGlowText2
                                width: Math.min(112, parent.width * 0.36)
                                text: modelData.name
                                color: modelData.ink
                                font.pixelSize: 11
                            layer.enabled: lockHelp.visible
                            layer.effect: DropShadow { radius: 6; samples: 7; opacity: 0.60; color: helpGlowText2.color; transparentBorder: true }
                                wrapMode: Text.Wrap
                            }
                            GohuText {
                            id: helpGlowText3
                                width: Math.max(0, parent.width - 6 - Math.min(112, parent.width * 0.36))
                                text: modelData.detail
                                color: Colors.white
                                font.pixelSize: 11
                            layer.enabled: lockHelp.visible
                            layer.effect: DropShadow { radius: 6; samples: 7; opacity: 0.60; color: helpGlowText3.color; transparentBorder: true }
                                wrapMode: Text.Wrap
                            }
                        }
                    }
                    Rectangle { width: parent.width; height: 1; color: Colors.orange; opacity: 0.7 }
                    GohuText {
                            id: helpGlowText4
                        width: parent.width
                        text: "Left click lock: one-shot • Right click: sticky."
                        color: Colors.yellow
                        font.pixelSize: 11
                            layer.enabled: lockHelp.visible
                            layer.effect: DropShadow { radius: 6; samples: 7; opacity: 0.60; color: helpGlowText4.color; transparentBorder: true }
                        wrapMode: Text.Wrap
                    }
                    GohuText {
                            id: helpGlowText5
                        width: parent.width
                        text: "Individual locks work independently. Master overrides them while open. A + or key marks an individual grant."
                        color: Colors.white
                        font.pixelSize: 11
                            layer.enabled: lockHelp.visible
                            layer.effect: DropShadow { radius: 6; samples: 7; opacity: 0.60; color: helpGlowText5.color; transparentBorder: true }
                        wrapMode: Text.Wrap
                    }
                    GohuText {
                            id: helpGlowText6
                        width: parent.width
                        text: "UNLOCK ≠ EXECUTE // Review and confirm. Dispatch is not proof of success."
                        color: Colors.red
                        font.pixelSize: 11
                            layer.enabled: lockHelp.visible
                            layer.effect: DropShadow { radius: 6; samples: 7; opacity: 0.60; color: helpGlowText6.color; transparentBorder: true }
                        wrapMode: Text.Wrap
                    }
                }
            }
            ProcessInformationPanel {
                id: cpuProcessInformation
                objectName: "cpuPlusProcessInformation"
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 6
                anchors.rightMargin: 6
                compactTop: processStateHeader.y + processStateHeader.height + 6
                expandedTop: processStateHeader.y
                fullTop: 6
                maximumHeight: Math.max(0, instrumentBay.height - fullTop - 6)
                contextActive: workspace.active && !!workspace.currentTask
                    && !workspace.locallyPending && !workspace.hasBulkReview && !workspace.bulkOperation
                task: contextActive ? workspace.currentTask : null
                purpose: open && contextActive && task
                    ? ProcessPurpose.taskSimplePurpose(task) : ""
                scopeText: open && contextActive && task ? processView.scopeProcessText() : ""
                virtualMemory: open && contextActive && task ? processView.formatMemory(task.vsz) : "?"
            }

        }

        Rectangle {
            id: targetBay
            width: Math.min(workspace.targetWidth,bays.width)
            height: bays.height
            color: Colors.black
            border.width: 1
            border.color: Colors.orange
            Rectangle {
                id: searchHeader
                objectName: "cpuPlusKillSearchHeader"
                width: parent.width
                height: 70
                anchors.top: parent.top
                color: Colors.black
                Item {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.leftMargin: 15
                    anchors.rightMargin: 15
                    anchors.topMargin: 9
                    height: 22
                    GohuText {
                        id: targetTitle
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.verticalCenter: parent.verticalCenter
                        text: "KILL"
                        font.pixelSize: 19
                        color: Colors.red
                    }
                    SafeDropShadow {
                        anchors.fill: targetTitle
                        safeSource: targetTitle
                        radius: 14
                        samples: 11
                        z: 2
                        opacity: 0.75
                        color: Colors.red
                        transparentBorder: true
                    }
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: -15
                        anchors.rightMargin: -15
                        transform: Translate { y: 4 }
                        height: 1
                        color: Colors.red
                        RectangularShadow {
                            anchors.fill: parent
                            spread: 3
                            z: -1
                            opacity: 0.38
                            color: parent.color
                        }
                    }
                }
                Image {
                    objectName: "processSearchMicroscope"
                    anchors.left: parent.left
                    anchors.leftMargin: 15
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 5
                    width: 18; height: 18
                    source: "../../assets/icons/local-search-microscope.svg"
                    fillMode: Image.PreserveAspectFit
                }
                TextInput {
                    id: processSearch
                    objectName: "cpuPlusKillSearch"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: 37
                    anchors.rightMargin: 15
                    anchors.bottomMargin: 3
                    height: 22
                    font.family: "GohuFont 11 Nerd Font Mono"
                    font.pixelSize: 18
                    verticalAlignment: TextInput.AlignVCenter
                    color: Colors.magenta
                    selectionColor: Colors.yellow
                    selectedTextColor: Colors.black
                    cursorVisible: activeFocus
                    cursorDelegate: Item { width: 0; height: 0; visible: false; opacity: 0.0 }
                    clip: true
                    selectByMouse: true
                    readOnly: workspace.locallyPending || (!!workspace.gate && workspace.gate.busy)
                    layer.enabled: true
                    layer.effect: DropShadow {
                        horizontalOffset: 0
                        verticalOffset: 0
                        radius: 7
                        samples: 9
                        opacity: 0.30
                        color: Colors.magenta
                        transparentBorder: true
                    }
                }
                AnimatedTextCursor {
                    objectName: "cpuPlusKillAnimatedCursor"
                    input: processSearch
                }
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 1
                    color: Colors.red
                    RectangularShadow {
                        anchors.fill: parent
                        spread: 3
                        z: -1
                        opacity: 0.38
                        color: parent.color
                    }
                }
            }
            HunterControls {
                id: hunterControls
                objectName: "cpuPlusSharedHunterControls"
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: searchHeader.bottom
                anchors.bottom: parent.bottom
                controller: workspace
                onFocusSearchRequested: processSearch.forceActiveFocus()
            }
            ListView {
                id: targets
                objectName: "cpuPlusKillLiveTargets"
                anchors.top: searchHeader.bottom
                anchors.topMargin: hunterControls.topSelectorHeight+6
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: 4
                anchors.rightMargin: 20
                anchors.bottomMargin: hunterControls.bottomSelectorHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 0
                highlightResizeDuration: 0
                model: liveTargetModel
                delegate: ProcessTargetRow {
                    required property var modelData
                    required property int index
                    width: targets.width
                    entry: modelData
                    controller: workspace
                    presentationActive: workspace.active
                        && y + height + 12 > targets.contentY
                        && y - 12 < targets.contentY + targets.height
                    selected: workspace.sameTarget(modelData)
                    hovered: workspace.hoveredIndex===index
                    onSelectedRequested: workspace.selectTarget(modelData)
                    onFavoriteSelectedRequested: workspace.selectTarget(modelData)
                }
                // Viewport-level tracker from donor behavior. Real mouse
                // movement selects the row; scrolling under a stationary
                // pointer or a pending confirmation must not steal selection.
                MouseArea {
                    anchors.fill: parent
                    z: 100
                    hoverEnabled: true
                    acceptedButtons: Qt.NoButton
                    onPositionChanged: function(mouse) {
                        if (targets.moving || workspace.locallyPending) return;
                        const i=targets.indexAt(mouse.x,mouse.y+targets.contentY);
                        workspace.hoveredIndex=i;
                        if (i>=0 && i<workspace.filteredRows.length) {
                            taskHost.keyboardActive=false;
                            workspace.selectTarget(workspace.filteredRows[i]);
                        }
                    }
                    onExited: workspace.hoveredIndex=-1
                    onWheel: function(wheel) { wheel.accepted=false; }
                }
            }
            Rectangle {
                objectName: "cpuPlusKillListTopDivider"
                x: 0; y: searchHeader.height + hunterControls.topSelectorHeight
                width: parent.width; height: 1; color: Colors.red; z: 261
            }
            Rectangle {
                objectName: "cpuPlusKillListBottomDivider"
                x: 0; y: parent.height - hunterControls.bottomSelectorHeight
                width: parent.width; height: 1; color: Colors.red; z: 271
            }
            NeonScrollBar {
                objectName: "cpuPlusKillTargetScroll"
                flickable: targets
                geometryMode: "viewport"
                accountForContentOrigin: true
                handleStyle: "star"
                z: 300
                topInset: 0
                bottomInset: 0
                y: searchHeader.height + hunterControls.topSelectorHeight
                height: Math.max(0, targetBay.height - y - hunterControls.bottomSelectorHeight)
                gutterContent: targets
                gutterHost: targetBay
                visible: scrollable
                railColor: Colors.red
                handleColor: Colors.magenta
                wheelEnabled: false
            }

        }

        Rectangle {
            id: resourceBay
            objectName: "cpuPlusProcessReservedBay"
            width: Math.max(0,bays.width-instrumentBay.width-targetBay.width)
            height: bays.height
            color: Colors.dark
            border.width: 1
            border.color: Colors.orange

            // K8d draft-only resource console. The existing owner-owned review
            // overlays it on demand; no additional process collector is mounted.
            KillBackend.KillResourceEvidence {
                id: resourceInspection
                targetKey: resourceConsole.targetIdentity
                eligible: resourceConsole.selectionReady
            }
            CpuPlusKillResourceConsole {
                id: resourceConsole
                objectName: "cpuPlusKillResourceConsoleSurface"
                anchors.fill: parent
                anchors.margins: 6
                target: workspace.currentTask
                resourceEvidence: workspace.graphSession.resourceEvidence
                inspectionResult: resourceInspection.result
                inspectionStatus: resourceInspection.status
                inspectionBusy: resourceInspection.busy
                onInspectionRequested: { workspace.abandonGroupReview(); resourceInspection.inspect(); }
                groupReviewReady: workspace.exactTargetAvailable && typeof workspace.gate.requestGroupReview==="function"
                    && typeof workspace.gate.claimGroupReview==="function" && typeof workspace.gate.priorityEligible==="function"
                    && !workspace.gate.groupOutcomeUnknown
                    && workspace.gate.priorityEligible(workspace.selectedPid,workspace.selectedStartTicks,workspace.selectedComm)
                groupReviewAvailable: workspace.groupReviewMatches
                groupReviewBusy: !!workspace.gate && !!workspace.gate.priorityRequest
                    && workspace.gate.priorityRequest.resource==="groupLimit" && workspace.gate.priorityRequest.operation==="review"
                    && workspace.groupReviewIdentity===targetIdentity
                onGroupReviewRequested: function(intent) { workspace.requestResourceGroup(intent); }
                onGroupReviewClaimRequested: workspace.claimResourceGroup()
                onSelectedKeyChanged: workspace.abandonGroupReview()
                onStagedChanged: if (Object.keys(staged).length>0) workspace.abandonGroupReview()
                onMemoryDraftPercentChanged: if (memoryDraftPercent>=0) workspace.abandonGroupReview()
                onGroupDeviceChanged: if (!groupReviewBusy) workspace.abandonGroupReview()
                ioPriorityRecord: workspace.exactTargetAvailable
                    && typeof workspace.gate.ioPriorityRecordFor==="function"
                    ? workspace.gate.ioPriorityRecordFor(workspace.selectedPid,
                        workspace.selectedStartTicks,workspace.selectedComm) : null
                ioPriorityCaptureReady: workspace.exactTargetAvailable
                    && typeof workspace.gate.captureIoPriority==="function"
                    && typeof workspace.gate.ioPriorityEligible==="function"
                    && workspace.gate.ioPriorityEligible(workspace.selectedPid,
                        workspace.selectedStartTicks,workspace.selectedComm)
                    && (!ioPriorityRecord || ioPriorityRecord.state!=="unknown")
                ioPriorityCaptureBusy: workspace.exactTargetAvailable && !!workspace.gate.priorityRequest
                    && workspace.gate.priorityRequest.resource==="ioPriority"
                    && workspace.gate.priorityRequest.operation==="capture"
                    && workspace.gate.priorityRequest.pid===workspace.selectedPid
                    && workspace.gate.priorityRequest.startTicks===workspace.selectedStartTicks
                    && workspace.gate.priorityRequest.comm===workspace.selectedComm
                onIoPriorityReviewRequested: function(operation,target) {
                    workspace.reviewResourceIoPriority(operation,target);
                }
                onIoPriorityCaptureRequested: {
                    if (ioPriorityCanCapture && workspace.exactTargetAvailable)
                        workspace.gate.captureIoPriority(workspace.selectedPid,
                            workspace.selectedStartTicks,workspace.selectedComm);
                }
                affinityRecord: workspace.exactTargetAvailable
                    && typeof workspace.gate.affinityRecordFor==="function"
                    ? workspace.gate.affinityRecordFor(workspace.selectedPid,
                        workspace.selectedStartTicks,workspace.selectedComm) : null
                affinityCaptureReady: workspace.exactTargetAvailable
                    && typeof workspace.gate.captureAffinity==="function"
                    && typeof workspace.gate.affinityEligible==="function"
                    && workspace.gate.affinityEligible(workspace.selectedPid,
                        workspace.selectedStartTicks,workspace.selectedComm)
                    && (!affinityRecord || affinityRecord.state!=="unknown")
                affinityCaptureBusy: workspace.exactTargetAvailable && !!workspace.gate.priorityRequest
                    && workspace.gate.priorityRequest.resource==="affinity"
                    && workspace.gate.priorityRequest.operation==="capture"
                    && workspace.gate.priorityRequest.pid===workspace.selectedPid
                    && workspace.gate.priorityRequest.startTicks===workspace.selectedStartTicks
                    && workspace.gate.priorityRequest.comm===workspace.selectedComm
                onAffinityReviewRequested: function(operation,target) {
                    workspace.reviewResourceAffinity(operation,target);
                }
                onAffinityCaptureRequested: {
                    if (affinityCanCapture && workspace.exactTargetAvailable)
                        workspace.gate.captureAffinity(workspace.selectedPid,
                            workspace.selectedStartTicks,workspace.selectedComm);
                }
                priorityRecord: workspace.exactTargetAvailable
                    && typeof workspace.gate.priorityRecordFor==="function"
                    ? workspace.gate.priorityRecordFor(workspace.selectedPid,
                        workspace.selectedStartTicks,workspace.selectedComm) : null
                priorityCaptureReady: workspace.exactTargetAvailable
                    && typeof workspace.gate.capturePriority==="function"
                    && typeof workspace.gate.priorityEligible==="function"
                    && workspace.gate.priorityEligible(workspace.selectedPid,
                        workspace.selectedStartTicks,workspace.selectedComm)
                    && (!priorityRecord || priorityRecord.state!=="unknown")
                priorityCaptureBusy: workspace.exactTargetAvailable && !!workspace.gate.priorityRequest
                    && workspace.gate.priorityRequest.resource===undefined
                    && workspace.gate.priorityRequest.operation==="capture"
                    && workspace.gate.priorityRequest.pid===workspace.selectedPid
                    && workspace.gate.priorityRequest.startTicks===workspace.selectedStartTicks
                    && workspace.gate.priorityRequest.comm===workspace.selectedComm
                onPriorityReviewRequested: function(operation,target) {
                    workspace.reviewResourcePriority(operation,target);
                }
                onPriorityCaptureRequested: {
                    if (priorityCanCapture && workspace.exactTargetAvailable)
                        workspace.gate.capturePriority(workspace.selectedPid,
                            workspace.selectedStartTicks,workspace.selectedComm);
                }
                memoryDraftPercent: workspace.stagedLimitPercent
                memoryMinimumMiB: processView.presentation && workspace.currentTask
                    ? processView.limitMinimumMiB(workspace.currentTask) : 0
                memoryMaximumMiB: processView.presentation && workspace.currentTask
                    ? processView.limitMaximumMiB(workspace.currentTask) : 0
                memoryCurrentPercent: processView.presentation && workspace.currentTask
                    ? processView.presentation.limitPercent(workspace.currentTask) : 100
                memoryManaged: processView.hasSoftLimit()
                memoryOwnerReady: workspace.memoryEditorReady
                memoryStatus: processView.presentation && workspace.currentTask
                    ? processView.presentation.limitResultFor(workspace.currentTask).message : "LIMIT STATUS UNAVAILABLE"
                onMemoryStageRequested: function(percent) { workspace.stageResourceMemory(percent); }
                onMemoryClearRequested: if (workspace.exactTargetAvailable && !workspace.locallyPending
                        && !workspace.gate.busy && !workspace.gate.pending) workspace.stagedLimitPercent=-1
                onMemoryReviewRequested: function(percent) { workspace.reviewResourceMemory(percent); }
                selectionReady: workspace.active && workspace.exactTargetAvailable
                    && !workspace.legacyActionBlocked && !workspace.hasBulkReview
                    && !workspace.bulkOperation && !workspace.locallyPending
                    && !!workspace.gate && !workspace.gate.busy && !workspace.gate.pending
                visible: !reviewPanel.visible
            }

            // A separate, top-aligned review surface. Only the captured list
            // or report body scrolls; the resource viewport and footer do not.
            Rectangle {
                id: reviewPanel
                objectName: "cpuPlusRightReviewPanel"
                readonly property bool capture: workspace.hasBulkReview
                readonly property bool single: workspace.hasOwnedPending
                readonly property bool report: workspace.bulkOperation
                readonly property bool reportReady: report
                    && workspace.collectionSource.hunterOperationPhase === "report"
                readonly property bool verifying: workspace.locallyPending && !!workspace.gate
                    && workspace.gate.busy && workspace.gate.pending === workspace.ownedPendingRef
                readonly property var singleTarget: single || verifying ? workspace.ownedPendingRef : null
                readonly property color panelInk: singleTarget
                    ? workspace.reviewProcessColor(singleTarget.name) : Colors.red
                readonly property real bodyRoom: Math.max(0, resourceBay.height - 20
                    - reviewHeading.implicitHeight - reviewFooter.implicitHeight
                    - 2 * reviewContent.spacing)
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 5
                height: Math.min(Math.max(0, resourceBay.height - 10), reviewContent.implicitHeight + 10)
                visible: capture || single || report || verifying
                color: Colors.black
                border.width: 1
                border.color: panelInk

                RectangularShadow {
                    anchors.fill: parent
                    spread: 4
                    z: -1
                    opacity: 0.45
                    color: reviewPanel.panelInk
                }
                Column {
                    id: reviewContent
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 5
                    spacing: 7
                    Column {
                        id: reviewHeading
                        width: parent.width
                        spacing: 5
                        GohuText {
                            id: reviewTitle
                            width: parent.width
                            wrapMode: Text.Wrap
                            color: Colors.red
                            font.pixelSize: 13
                            text: reviewPanel.capture ? "REVIEW // " + workspace.bulkReview.label
                                : reviewPanel.report ? "BULK // " + String(workspace.collectionSource.hunterOperationKind).toUpperCase()
                                : reviewPanel.singleTarget ? "REVIEW // " + String(reviewPanel.singleTarget.action).toUpperCase() : ""
                            layer.enabled: reviewPanel.visible
                            layer.effect: DropShadow { radius: 6; samples: 7; opacity: 0.65; color: Colors.red; transparentBorder: true }
                        }
                        Rectangle { width: parent.width; height: 1; color: Colors.red }
                        Row {
                            objectName: "cpuPlusCapturedTargetCount"
                            width: parent.width
                            visible: reviewPanel.capture
                            spacing: 6
                            Item {
                                width: capturedCount.implicitWidth
                                height: capturedCount.implicitHeight
                                GohuText {
                                    id: capturedCount
                                    objectName: "cpuPlusCapturedTargetNumber"
                                    text: reviewPanel.capture ? String(workspace.bulkReview.targets.length) : ""
                                    color: Colors.magenta
                                    font.pixelSize: 13
                                }
                                SafeDropShadow {
                                    anchors.fill: capturedCount
                                    safeSource: capturedCount
                                    requestedVisible: reviewPanel.capture
                                    radius: 6; samples: 7; opacity: 0.75
                                    color: Colors.magenta
                                    transparentBorder: true
                                }
                            }
                            Item {
                                width: capturedLabel.implicitWidth
                                height: capturedLabel.implicitHeight
                                GohuText {
                                    id: capturedLabel
                                    objectName: "cpuPlusCapturedTargetLabel"
                                    text: "CAPTURED TARGETS"
                                    color: Colors.red
                                    font.pixelSize: 13
                                }
                                SafeDropShadow {
                                    anchors.fill: capturedLabel
                                    safeSource: capturedLabel
                                    requestedVisible: reviewPanel.capture
                                    radius: 6; samples: 7; opacity: 0.75
                                    color: Colors.red
                                    transparentBorder: true
                                }
                            }
                        }
                        GohuText {
                            width: parent.width
                            visible: reviewPanel.capture
                            text: "GLOBAL SCOPE • NOT SEARCH RESULTS\nNO COMMAND SENT • PROTECTION RECHECKED BEFORE DISPATCH"
                            wrapMode: Text.Wrap
                            color: Colors.white
                            font.pixelSize: 11
                            layer.enabled: visible
                            layer.effect: DropShadow { radius: 5; samples: 7; opacity: 0.45; color: Colors.white; transparentBorder: true }
                        }
                        Item {
                            width: parent.width
                            height: singleIdentity.implicitHeight
                            visible: !!reviewPanel.singleTarget
                            GohuText {
                                id: singleIdentity
                                objectName: "cpuPlusSingleReviewIdentity"
                                width: parent.width
                                wrapMode: Text.WrapAnywhere
                                textFormat: Text.RichText
                                text: reviewPanel.singleTarget ? workspace.reviewTargetText(reviewPanel.singleTarget,reviewPanel.panelInk) : ""
                                font.pixelSize: 13
                            }
                            SafeDropShadow {
                                anchors.fill: singleIdentity
                                safeSource: singleIdentity
                                requestedVisible: parent.visible
                                radius: 6; samples: 7; opacity: 0.65
                                color: reviewPanel.panelInk
                                transparentBorder: true
                            }
                        }
                    }
                    ListView {
                        id: captureList
                        objectName: "cpuPlusBulkReview"
                        width: parent.width
                        height: visible ? Math.min(reviewPanel.bodyRoom, count * 36) : 0
                        visible: reviewPanel.capture
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: reviewPanel.capture ? workspace.bulkReview.targets : []
                        onModelChanged: contentY = 0
                        delegate: Item {
                            required property var modelData
                            readonly property color processInk: workspace.reviewProcessColor(modelData.name)
                            width: captureList.width - (captureScroll.visible ? 18 : 0)
                            height: 36
                            GohuText {
                                id: capturedIdentity
                                width: parent.width
                                anchors.verticalCenter: parent.verticalCenter
                                text: workspace.reviewTargetText(modelData,parent.processInk)
                                textFormat: Text.RichText
                                font.pixelSize: 12
                                wrapMode: Text.WrapAnywhere
                            }
                            SafeDropShadow {
                                anchors.fill: capturedIdentity
                                safeSource: capturedIdentity
                                requestedVisible: reviewPanel.capture
                                radius: 6; samples: 7; opacity: 0.65
                                color: parent.processInk
                                transparentBorder: true
                            }
                        }
                    }
                    Flickable {
                        id: reviewTextScroll
                        width: parent.width
                        height: visible ? Math.min(reviewPanel.bodyRoom, reviewMessage.implicitHeight) : 0
                        visible: reviewPanel.single || reviewPanel.report || reviewPanel.verifying
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        contentWidth: width
                        contentHeight: reviewMessage.implicitHeight
                        onVisibleChanged: if (visible) contentY = 0
                        GohuText {
                            id: reviewMessage
                            objectName: "cpuPlusProcessReviewWarning"
                            width: Math.max(0,reviewTextScroll.width - (messageScroll.visible ? 18 : 0))
                            wrapMode: Text.Wrap
                            textFormat: Text.PlainText
                            text: reviewPanel.single
                                ? ("CONFIRM " + String(reviewPanel.singleTarget.action).toUpperCase()
                                    + (reviewPanel.singleTarget.action==="limit"
                                        ? "\n"+(reviewPanel.singleTarget.percent===100 ? "RESTORE ORIGINAL LIMIT" : "LIMIT CONTROL RANGE "+reviewPanel.singleTarget.percent+"%")
                                        : reviewPanel.singleTarget.action==="priority"
                                            ? "\n"+(reviewPanel.singleTarget.operation==="restore" ? "RESTORE SAVED ORIGINAL" : "CHANGE LEADER THREAD NICE")
                                                +"\nCURRENT "+reviewPanel.singleTarget.expected+" → "+reviewPanel.singleTarget.target
                                                +"\nSAVED ORIGINAL "+reviewPanel.singleTarget.original
                                        : reviewPanel.singleTarget.action==="affinity"
                                            ? "\n"+(reviewPanel.singleTarget.operation==="restore" ? "RESTORE SAVED ORIGINAL MASK" : "CHANGE LEADER THREAD CPU MASK")
                                                +"\nCURRENT "+reviewPanel.singleTarget.expectedSnapshot.cpus.join(",")+" → "+reviewPanel.singleTarget.target.join(",")
                                                +"\nSAVED ORIGINAL "+reviewPanel.singleTarget.original.join(",")
                                        : reviewPanel.singleTarget.action==="ioPriority"
                                            ? "\n"+(reviewPanel.singleTarget.operation==="restore" ? "RESTORE SAVED I/O PRIORITY" : "CHANGE LEADER I/O PRIORITY (SHARED CONTEXT POSSIBLE)")
                                                +"\nCURRENT "+workspace.ioPriorityLabel(reviewPanel.singleTarget.expectedSnapshot.raw)+" → "+workspace.ioPriorityLabel(reviewPanel.singleTarget.target)
                                                +"\nSAVED ORIGINAL "+workspace.ioPriorityLabel(reviewPanel.singleTarget.original)
                                        : reviewPanel.singleTarget.action==="groupLimit" ? workspace.groupReviewText(reviewPanel.singleTarget.plan)
                                            : "")
                                    + (reviewPanel.singleTarget.serviceRecovery
                                        ? "\nGTK FILE PICKER // FIXED USER SERVICE"
                                            + "\nPENDING DESKTOP REQUESTS: " + reviewPanel.singleTarget.serviceRecovery.pendingRequests
                                            + "\nVERIFIED REQUESTING APPS: " + reviewPanel.singleTarget.serviceApps.join(", ")
                                            + "\nRESTART MAY CANCEL PENDING PICKERS; DOES NOT RESTART THOSE APPS."
                                            + "\nCONCURRENT EVIDENCE, NOT PROOF OF AN APP FREEZE."
                                        : "")
                                    + "\nNO COMMAND HAS BEEN SENT"
                                    + (workspace.isProtected(workspace.currentTask)
                                        ? "\nWARNING // PROTECTED PROCESS\n" + workspace.protectedProcessRisk(workspace.currentTask)
                                        : ""))
                                : reviewPanel.verifying ? workspace.gate.feedback
                                : reviewPanel.report ? workspace.collectionSource.cpuBulkMessage : ""
                            color: reviewPanel.report ? Colors.white : Colors.red
                            font.pixelSize: 12
                            layer.enabled: reviewTextScroll.visible
                            layer.effect: DropShadow { radius: 5; samples: 7; opacity: 0.45; color: reviewMessage.color; transparentBorder: true }
                        }
                    }
                    Column {
                        id: reviewFooter
                        width: parent.width
                        spacing: 6
                        ActionButton {
                            id: reviewConfirm
                            objectName: reviewPanel.capture ? "cpuPlusBulkConfirm" : "cpuPlusSingleConfirm"
                            width: parent.width
                            height: 38
                            visible: reviewPanel.capture || reviewPanel.single
                            available: workspace.active && (reviewPanel.capture
                                ? workspace.hasBulkReview : workspace.hasOwnedPending && workspace.exactTargetAvailable)
                            label: reviewPanel.capture ? "CONFIRM CAPTURE" : "CONFIRM REQUEST"
                            labelPixelSize: 12
                            accentColor: Colors.red
                            destructive: true
                            acceptedButtons: Qt.LeftButton
                            idleForegroundColor: Colors.red
                            hoverForegroundColor: Colors.red
                            idleContentGlowColor: Colors.red
                            hoverContentGlowColor: Colors.red
                            contentGlowIdleOpacity: 0.82
                            contentGlowHoverOpacity: 1.0
                            softGlowIdleOpacity: 0.55
                            softGlowHoverOpacity: 0.9
                            onLeftClicked: {
                                if (workspace.hasBulkReview) workspace.confirmBulk();
                                else if (workspace.gate && workspace.hasOwnedPending
                                        && workspace.exactTargetAvailable)
                                    workspace.gate.confirm();
                            }
                        }
                        CancelButton { cancelActive: !reviewPanel.reportReady;keyboardActivationSignal:"leftClicked";
                            id: reviewCancel
                            objectName: reviewPanel.capture || reviewPanel.report ? "cpuPlusBulkCancel" : "cpuPlusSingleCancel"
                            width: parent.width
                            height: 34
                            visible: reviewPanel.capture || reviewPanel.single || reviewPanel.reportReady
                            available: workspace.active && visible
                            label: reviewPanel.reportReady ? "ACKNOWLEDGE" : "CANCEL"
                            labelPixelSize: 12
                            normalFace: true
                            accentColor: Colors.red
                            acceptedButtons: Qt.LeftButton
                            idleForegroundColor: Colors.white
                            hoverForegroundColor: reviewPanel.reportReady ? Colors.white : Colors.black
                            pressedForegroundColor: Colors.white
                            hoverFillColor: reviewPanel.reportReady ? Colors.red : Colors.yellow
                            pressedFillColor: Colors.dark
                            idleBorderColor: Colors.red
                            hoverBorderColor: Colors.red
                            pressedBorderColor: Colors.red
                            idleContentGlowColor: Colors.red
                            hoverContentGlowColor: Colors.red
                            pressedContentGlowColor: Colors.red
                            contentGlowIdleOpacity: 0.72
                            contentGlowHoverOpacity: 1.0
                            softGlowEnabled: true
                            idleSoftGlowColor: Colors.red
                            hoverSoftGlowColor: Colors.red
                            pressedSoftGlowColor: Colors.red
                            softGlowIdleOpacity: 0.55
                            softGlowHoverOpacity: 0.9
                            onLeftClicked: {
                                if (workspace.hasBulkReview) workspace.cancelBulk();
                                else if (workspace.hasOwnedPending) workspace.cancelOwned();
                                else if (reviewPanel.reportReady) workspace.collectionSource.acknowledgeCpuBulkReport();
                            }
                        }
                    }
                }
                NeonScrollBar {
                    id: captureScroll
                    objectName: "cpuPlusCaptureReviewScroll"
                    flickable: captureList
                    geometryMode: "viewport"
                    accountForContentOrigin: true
                    topInset: 0; bottomInset: 0
                    gutterContent: captureList
                    gutterContentInset: captureScroll.visible ? 18 : 0
                    gutterHost: reviewContent
                    y: reviewContent.y + captureList.y
                    visible: reviewPanel.capture && scrollable
                    handleStyle: "star"
                    railColor: Colors.red
                    handleColor: Colors.magenta
                    wheelEnabled: false
                }
                NeonScrollBar {
                    id: messageScroll
                    flickable: reviewTextScroll
                    geometryMode: "viewport"
                    topInset: 0; bottomInset: 0
                    gutterContent: reviewMessage
                    gutterHost: reviewContent
                    y: reviewContent.y + reviewTextScroll.y
                    visible: reviewTextScroll.visible && scrollable
                    handleStyle: "star"
                    railColor: Colors.red
                    handleColor: Colors.magenta
                    wheelEnabled: false
                }
            }
        }
    }
}
