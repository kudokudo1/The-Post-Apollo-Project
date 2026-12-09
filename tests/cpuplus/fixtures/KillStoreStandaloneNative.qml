import QtQuick
import Quickshell
import "services/kill" as KillBackend
import qs.services.favorites

// No widget, real process probe or process mutation. Fixture timer only.
ShellRoot {
    id: root
    QtObject {
        id: first
        readonly property var store: KillBackend.KillStore
        readonly property var rows: store.rows
        readonly property var graphState: store.graphState
    }
    QtObject {
        id: second
        readonly property var store: KillBackend.KillStore
        readonly property var rows: store.rows
        readonly property var graphState: store.graphState
    }
    // Independent synthetic graph controller: never launches a real probe.
    property var witnessRows: [
        {_taskRecord:true,pid:4321,startTicks:10,comm:"first"},
        {_taskRecord:true,pid:4322,startTicks:20,comm:"second"}
    ]
    QtObject {
        id: witnessState
        property int taskHistoryPid: 0
    }
    QtObject {
        id: witnessGraph
        property int clears: 0
        property int accepted: 0
        function clearDetailHistory() { clears++; witnessState.taskHistoryPid=0; }
        function miniCpuHistory(entry) { return []; }
        function resetForSelection(entry, preload, forceReset) { witnessState.taskHistoryPid=entry.pid; }
        function refreshDetailProbe(entry) {}
        function applyDetailProbe(sample, entry) { accepted++; }
    }
    KillBackend.KillDetailSession {
        id: witness
        graph: witnessGraph
        state: witnessState
        rows: root.witnessRows
    }
    QtObject {
        id: secondWitnessState
        property int taskHistoryPid: 0
    }
    QtObject {
        id: secondWitnessGraph
        property int accepted: 0
        function clearDetailHistory() { secondWitnessState.taskHistoryPid=0; }
        function miniCpuHistory(entry) { return []; }
        function resetForSelection(entry, preload, forceReset) { secondWitnessState.taskHistoryPid=entry.pid; }
        function refreshDetailProbe(entry) {}
        function applyDetailProbe(sample, entry) { accepted++; }
    }
    KillBackend.KillDetailSession {
        id: secondWitness
        graph: secondWitnessGraph
        state: secondWitnessState
        rows: root.witnessRows
    }
    function verifyIndependentDetail() {
        const a=witnessRows[0], b=witnessRows[1];
        const store=first.store;
        if (store.collectionEnabled || store.detailSession === store.cpuDetailSession
                || store.graphState === store.cpuGraphState
                || store.graphController === store.cpuGraphController
                || store.cpuGraphController.sharedMiniController !== store.graphController
                || !store.cpuDetailTelemetry.detailOnly) return false;
        store.cpuDetailTelemetry.refreshSnapshot();
        store.cpuDetailTelemetry.refreshMiniProbe([{pid:4321}]);
        if (store.cpuDetailTelemetry.snapshotLoading || store.cpuDetailTelemetry.miniProbeLoading)
            return false;
        witness.selectDonor(a);
        witness.donorActive=true;
        secondWitness.setCpuActive(true);
        secondWitness.selectCpu(b);
        if (!witness.matches(a) || !secondWitness.matches(b)
                || witness.matches(b) || secondWitness.matches(a)) return false;
        if (secondWitness.accept({pid:a.pid,startTicks:a.startTicks})
                || !secondWitness.accept({pid:b.pid,startTicks:b.startTicks})
                || secondWitnessGraph.accepted!==1) return false;
        secondWitness.collectionAllowed=false;
        if (secondWitness.activeKey || !witness.matches(a)) return false;
        secondWitness.setCpuActive(false);
        return true;
    }
    function verifySession() {
        const a=witnessRows[0], b=witnessRows[1];
        witness.selectDonor(a);
        witness.donorActive=true;
        if (!witness.matches(a) || witness.matches(b)) return false;
        witness.setCpuActive(true);
        witness.selectCpu(a);
        if (!witness.matches(a)) return false;
        const same=witnessGraph.clears;
        witness.selectCpu(a);
        if (witnessGraph.clears!==same) return false;
        witness.selectCpu(b);
        if (!witness.matches(b) || witness.matches(a)) return false;
        if (witness.accept({pid:a.pid,startTicks:a.startTicks})) return false;
        if (witness.accept({pid:b.pid,startTicks:b.startTicks+1})) return false;
        if (!witness.accept({pid:b.pid,startTicks:b.startTicks}) || witnessGraph.accepted!==1) return false;
        const reused={_taskRecord:true,pid:b.pid,startTicks:21,comm:b.comm};
        witnessRows=[a,reused];
        if (witness.activeKey || witness.accept({pid:b.pid,startTicks:b.startTicks})) return false;
        witness.selectCpu(reused);
        if (!witness.matches(reused) || witness.matches(b)) return false;
        if (witness.accept({pid:b.pid,startTicks:b.startTicks})) return false;
        witness.setCpuActive(false);
        return witness.matches(a) && !witness.matches(reused)
            && witnessState.taskHistoryPid===a.pid && witnessGraph.accepted===1;
    }
    // Run after the shell event loop starts, not during component loading.
    Timer {
        interval: 100
        running: true
        repeat: false
        onTriggered: root.verifyStore()
    }
    // Only in-memory lock operations on synthetic identities; never call
    // ProcessControl or ProcessLimits mutation methods.
    function verifyControlCustody() {
        const old={pid:4321,startTicks:98765,comm:"sway",user:"synthetic"};
        const same={pid:4321,startTicks:98765,comm:"sway",user:"synthetic"};
        const reused={pid:4321,startTicks:98766,comm:"sway",user:"synthetic"};
        const unknown={pid:4321,startTicks:0,comm:"sway",user:"synthetic"};
        const safety=first.store.safety;
        // Collection is disabled in the standalone scene. A synthetic
        // capture must not arm the executor even with the canonical policy.
        first.store.hunterOperation.start("kill-all", [{
            pid:4321,startTicks:98765,name:"sway",identity:"synthetic"}],true);
        if (safety !== second.store.safety
                || first.store.control !== second.store.control
                || first.store.limits !== second.store.limits
                || first.store.hunterExecutor !== second.store.hunterExecutor
                || first.store.hunterExecutor.running
                || first.store.hunterExecutor.expectedTarget !== null
                || first.store.hunterExecutor.completionVerified
                || first.store.hunterOperation !== second.store.hunterOperation
                || first.store.hunterOperation.phase !== "idle"
                || first.store.hunterOperation.legacyPresentationAvailable
                || first.store.hunterOperation.policyOwner !== first.store
                || first.store.hunterOperation.policyReady
                || first.store.windowInventory !== second.store.windowInventory
                || first.store.windowInventory.loading || first.store.windowInventory.settled
                || first.store.hunterVisibleWindows !== null
                || first.store.hunterOperation.favoriteStoreObject !== FavoritesStore
                || first.store.favoriteStore !== second.store.favoriteStore
                || !safety.requiresDangerUnlock(old)
                || first.store.limits.applyLoading
                || first.store.limits.activeRequest !== null
                || first.store.limits.queuedRequest !== null) return false;
        safety.toggleDangerStickyUnlock(old);
        if (second.store.safety.dangerUnlockMode(same)!=="sticky"
                || safety.dangerUnlockMode(reused)!==""
                || safety.dangerUnlockMode(unknown)!=="") return false;
        safety.toggleDangerUnlock(old);
        safety.toggleDangerActionUnlock(old,"freeze");
        if (second.store.safety.dangerActionUnlockMode(same,"freeze")!=="once"
                || safety.dangerActionUnlockMode(reused,"freeze")!=="") return false;
        safety.relockDangerAction(same,"freeze");
        return safety.dangerActionUnlockMode(same,"freeze")==="";
    }

    // No confirm() or probe execution: only prepare/cancel and refusal
    // on synthetic process identities inside the isolated singleton.
    function verifyActionGateway() {
        const gate=first.store.actionGate;
        const other=second.store.actionGate;
        if (gate !== other || gate.presentationOwner !== first.store.presentation
                || gate.pending || gate.busy || !first.rows.length) return false;
        const row=first.rows[0], pid=row.pid, birth=row.startTicks, name=row.comm;
        if (gate.prepare(pid,birth+1,name,"end",0)) return false;
        first.store.donorActionBlocked=true;
        const refused=!gate.prepare(pid,birth,name,"end",0);
        first.store.donorActionBlocked=false;
        if (!refused || !gate.prepare(pid,birth,name,"end",0)) return false;
        const pending=gate.pending;
        if (!pending || other.pending !== pending || other.busy
                || other.prepare(pid,birth,name,"restart",0)) return false;
        return other.cancel() && !gate.pending && !gate.busy
            && gate.feedback==="CANCELLED // NO ACTION";
    }

    // Synthetic completed reports only; collection and executor stay disabled.
    function verifyReportCustody() {
        const op=first.store.hunterOperation;
        if (first.store.collectionEnabled || op.phase!=="idle"
                || first.store.hunterExecutor.running) return false;
        for (const cpu of [true,false]) {
            op.recipientOwned=cpu;
            op.kind="kill-all";
            op.targets=[{pid:4321}];
            op.results=[{status:"gone"}];
            op.completed=1;
            op.total=1;
            op.phase="report";
            const wrong=cpu ? first.store.acknowledgeDonorBulkReport()
                            : first.store.acknowledgeCpuBulkReport();
            if (wrong || op.phase!=="report" || op.results.length!==1
                    || op.total!==1 || !first.store.actionGate.bulkBlocked) return false;
            const correct=cpu ? second.store.acknowledgeCpuBulkReport()
                              : second.store.acknowledgeDonorBulkReport();
            if (!correct || op.phase!=="idle" || op.kind!==""
                    || op.targets.length || op.results.length || op.completed || op.total
                    || first.store.actionGate.bulkBlocked) return false;
            if (first.store.acknowledgeCpuBulkReport()
                    || first.store.acknowledgeDonorBulkReport()) return false;
        }
        return !first.store.hunterExecutor.running;
    }

    function verifyCircularCandidate() {
        // This fixture exercises the dedicated mini path deliberately.
        first.store.legacyMiniDemand = true;
        const store = first.store;
        const g = store.graphController;
        const other = store.cpuGraphController;
        const a = {_taskRecord:true, pid:4321, startTicks:98765, comm:"synthetic",
            cpuInstant:12, rss:2048, rssObserved:true, mem:3, memObserved:true,
            ageSeconds:5, ioRate:1048576, ioRateObserved:true};
        const b = Object.assign({}, a, {startTicks:98766,cpuInstant:25});
        store.circularMiniCandidateEnabled = true;
        if (store.miniHistoryResourceUsage().status!=="not-initialized") return false;
        store.cpuVisible = true;
        store.telemetry.snapshotReady([a]);
        store.telemetry.miniHistoryTicket = store.telemetry.issueHistoryTicket("mini");
        store.telemetry.miniProbeReady([a]);
        const before = g.circularProcessHistory(a,"cpu");
        const account = store.miniHistoryResourceUsage();
        const recipient = other.miniHistoryResourceUsage();
        if (account.status!=="observed" || account.usage.processRecords!==1
                || account.usage.occupiedSlots<=0 || account.usage.heapBytes!==null
                || JSON.stringify(account)!==JSON.stringify(recipient)
                || other.miniHistoryBank!==null) {
            console.error("KILL_STORE_NATIVE_FAIL accounting");
            return false;
        }
        store.telemetry.miniHistoryTicket = store.telemetry.issueHistoryTicket("mini");
        store.telemetry.miniProbeReady([Object.assign({},a,{cpuInstant:15})]);
        const revision = first.graphState.taskMiniHistoryRevision;
        store.telemetry.miniProbeReady([Object.assign({},a,{cpuInstant:99})]);
        if (first.graphState.taskMiniHistoryRevision !== revision) return false;
        const old = store.telemetry.issueHistoryTicket("mini");
        store.cpuVisible = false;
        store.cpuVisible = true;
        store.telemetry.miniHistoryTicket = old;
        store.telemetry.miniProbeReady([Object.assign({},a,{cpuInstant:99})]);
        if (first.graphState.taskMiniHistoryRevision !== revision) return false;
        if (before.length!==1 || before[0]!==12
                || other.circularProcessHistory(a,"cpu").join(",")!=="12,15"
                || store.hunterPresentation.taskHistoryValues(a).join(",")!=="12,15"
                || g.circularFavoriteHistory("synthetic").join(",")!=="12,15"
                || Object.keys(first.graphState.taskMiniCpuHistories).length
                || Object.keys(first.graphState.taskMiniHunterMetricHistories).length
                || other.miniHistoryBank!==null) return false;
        store.telemetry.snapshotReady([b]);
        store.telemetry.miniHistoryTicket = store.telemetry.issueHistoryTicket("mini");
        store.telemetry.miniProbeReady([a,b]);
        const valid = g.circularProcessHistory(a,"cpu").length===0
            && g.circularProcessHistory(b,"cpu").join(",")==="25"
            && g.miniHunterHistoryForMetric(b,"io").join(",")==="1";
        store.cpuVisible = false;
        store.circularMiniCandidateEnabled = false;
        return valid && g.miniHistoryBank===null
            && store.miniHistoryResourceUsage().status==="legacy-unaccounted";
    }

    // Two independent selected-detail states; shared mini storage excluded.
    function verifyDetailAccounting() {
        const store=first.store;
        const a=store.graphState, c=store.cpuGraphState;
        if (store.collectionEnabled || a===c) return false;
        const empty=store.detailHistoryResourceUsage();
        if (empty.status!=="observed" || empty.usage.appControl.arrays!==12
                || empty.usage.cpuPlus.arrays!==12
                || empty.usage.appControl.samples!==0
                || empty.usage.cpuPlus.samples!==0) return false;
        a.taskHistoryPid=4321;
        a.taskCpuHistory=[1,2,3];
        a.taskMemHistory=[4];
        c.taskHistoryPid=4322;
        c.taskExtraDetailHistories=({rss:[1,2],threads:[],io:[],age:[],swap:[]});
        const usage=store.detailHistoryResourceUsage();
        const valid=usage.status==="observed"
            && usage.usage.appControl.samples===4 && usage.usage.cpuPlus.samples===2
            && usage.usage.appControl.selectionRetained && usage.usage.cpuPlus.selectionRetained
            && usage.usage.appControl.allocatedSlots===null
            && usage.usage.cpuPlus.heapBytes===null;
        a.resetDetailHistories();
        c.resetDetailHistories();
        const after=store.detailHistoryResourceUsage();
        return valid && after.usage.appControl.samples===0 && after.usage.cpuPlus.samples===0
            && !after.usage.appControl.selectionRetained && !after.usage.cpuPlus.selectionRetained;
    }

    function verifyTelemetryAccounting() {
        const store=first.store;
        const primary=store.telemetry, detail=store.cpuDetailTelemetry;
        if (store.collectionEnabled || primary===detail) return false;
        const initial=store.telemetryResourceUsage();
        if (initial.status!=="observed" || initial.usage.primary.rowCount!==0
                || initial.usage.cpuDetail.rowCount!==0
                || initial.usage.primary.snapshot.present
                || initial.usage.primary.heapBytes!==null) return false;
        // Synthetic counters and completed stream text only; no process launch.
        primary.snapshotCpuSamples=({"pid:4321:10":{ticks:20}});
        primary.snapshotIoSamples=({"pid:4321:10":{read:30,write:40}});
        primary.miniCpuSamples=({"pid:4321:10":{ticks:20}});
        primary.snapshotSettlement=primary.newAcquisitionSettlement();
        primary.recordAcquisitionEvent(primary.snapshotSettlement,"stdout","abc",0);
        detail.detailProbeRequest=({pid:4322,startTicks:20});
        const observed=store.telemetryResourceUsage();
        const valid=observed.usage.primary.snapshotCpuEntries===1
            && observed.usage.primary.snapshotIoEntries===1
            && observed.usage.primary.miniCpuEntries===1
            && observed.usage.primary.snapshot.stdoutUnits===3
            && observed.usage.cpuDetail.snapshotCpuEntries===0
            && observed.usage.cpuDetail.detailRequestFields===2
            && observed.usage.primary.collectorBufferBytes===null;
        primary.snapshotCpuSamples=({});
        primary.snapshotIoSamples=({});
        primary.miniCpuSamples=({});
        primary.snapshotSettlement=null;
        detail.detailProbeRequest=({});
        const after=store.telemetryResourceUsage();
        return valid && after.usage.primary.snapshotCpuEntries===0
            && !after.usage.primary.snapshot.present
            && after.usage.cpuDetail.detailRequestFields===0;
    }

    function verifyStore() {
        if (!verifyTelemetryAccounting()) {
            console.error("KILL_STORE_NATIVE_FAIL telemetry accounting");
            Qt.quit();
            return;
        }
        if (!verifyDetailAccounting()) {
            console.error("KILL_STORE_NATIVE_FAIL detail accounting");
            Qt.quit();
            return;
        }
        // This fixture exercises the dedicated mini path deliberately.
        first.store.legacyMiniDemand = true;
        // This fixture retains the legacy contract and then exercises the
        // alternate storage. The actual default is tested in the real fixture.
        first.store.circularMiniCandidateEnabled = false;
        const sample = [{_taskRecord: true, pid: 4321, startTicks: 98765,
            comm: "synthetic", cpuInstant: 31, rss: 2048, mem: 3, elapsed: "00:05"}];
        first.store.cpuVisible = true;
        const cpuGraphDemand = first.store.graphVisible
            && first.graphState.taskMiniHistoryKeepImmutable
            && !first.store.donorGraphVisible;
        // Preserve the donor rule: when mini demand is active, census
        // publication updates rows but only dedicated mini samples append graphs.
        first.store.telemetry.snapshotReady(sample);
        const censusDidNotAppend = first.graphState.taskMiniDisplayRevision === 0
            && !first.graphState.taskMiniCpuHistories["pid:4321"];
        first.store.telemetry.miniProbeReady(sample);
        const next = [{_taskRecord: true, pid: 4321, startTicks: 98765,
            comm: "synthetic", cpuInstant: 52, rss: 3072, mem: 4, elapsed: "00:06"}];
        const previous = second.graphState.taskMiniCpuHistories["pid:4321"];
        first.store.telemetry.miniProbeReady(next);
        // Real singleton remains disarmed throughout this synthetic test.
        first.store.cpuVisible=true;
        const cpuCadence=first.store.snapshotInterval===600 && first.store.miniProbeNeeded;
        // Default rule: a 600 ms census makes the 1200 ms mini redundant.
        first.store.legacyMiniDemand=false;
        const censusReplacesMini=!first.store.miniProbeNeeded;
        first.store.cpuVisible=false;
        first.store.donorKillVisible=true;
        const killCensusReplacesMini=first.store.snapshotInterval===600 && !first.store.miniProbeNeeded;
        first.store.donorKillVisible=false;
        first.store.donorFavoritesVisible=true;
        // During preload the census is 700 ms, so Favorites does not need mini.
        const preloadFavoritesReplaceMini=first.store.snapshotInterval===700
            && !first.store.miniProbeNeeded;
        const savedPreload=first.graphState.taskMiniPreloadSnapshots;
        first.graphState.taskMiniPreloadSnapshots=first.graphState.taskMiniPreloadTarget;
        const coarseFavoritesKeepMini=first.store.snapshotInterval>1200 && first.store.miniProbeNeeded;
        first.graphState.taskMiniPreloadSnapshots=savedPreload;
        console.log("KILL_STORE_CADENCE", "preload", preloadFavoritesReplaceMini,
                    "coarse", coarseFavoritesKeepMini);
        first.store.donorFavoritesVisible=false;
        first.store.legacyMiniDemand=true;
        const idleGraphDemand = !first.store.graphVisible
            && !first.graphState.taskMiniHistoryKeepImmutable;
        first.store.donorGraphVisible=true;
        const donorGraphDemand = first.store.graphVisible
            && first.graphState.taskMiniHistoryKeepImmutable;
        first.store.donorGraphVisible=false;
        first.store.donorResourceVisible=true;
        const resourceCadence=first.store.snapshotInterval===900 && !first.store.miniProbeNeeded;
        first.store.donorResourceVisible=false;
        first.store.donorFavoritesVisible=true;
        first.store.donorCombiVisible=true;
        const combiCadence=first.store.snapshotInterval===1800 && first.store.miniProbeNeeded;
        first.store.donorFavoritesVisible=false;
        first.store.donorCombiVisible=false;
        if (!verifyActionGateway() || !verifyControlCustody() || !verifyReportCustody() || !verifyIndependentDetail() || !verifySession() || !cpuCadence || !censusReplacesMini || !killCensusReplacesMini || !preloadFavoritesReplaceMini || !coarseFavoritesKeepMini || !resourceCadence || !combiCadence
                || !cpuGraphDemand || !idleGraphDemand || !donorGraphDemand || !censusDidNotAppend
                || first.store.collectionEnabled || first.store !== second.store
                || first.store.telemetry !== second.store.telemetry
                || first.graphState !== second.graphState
                || first.store.graphController !== second.store.graphController
                || !previous || previous.length !== 1 || previous[0] !== 31
                || second.graphState.taskMiniCpuHistories["pid:4321"].length !== 2
                || second.graphState.taskMiniCpuHistories["pid:4321"][1] !== 52
                || second.graphState.taskMiniHunterMetricHistories["mem:pid:4321"][1] !== 3
                || second.graphState.taskMiniDisplayRevision !== 2
                || second.graphState.taskMiniHistoryRevision !== 2
                || second.graphState.taskMiniPreloadSnapshots !== 1
                || first.rows.length !== 1 || second.rows.length !== 1
                || first.rows[0].startTicks !== second.rows[0].startTicks
                || first.store.telemetry.snapshotLoading
                || first.store.telemetry.miniProbeLoading
                || first.store.telemetry.detailProbeLoading) {
            console.error("KILL_STORE_NATIVE_FAIL");
        } else {
            if (!verifyCircularCandidate()) console.error("KILL_STORE_NATIVE_FAIL circular");
            else console.log("KILL_STORE_NATIVE_PASS");
        }
        Qt.quit();
    }
}
