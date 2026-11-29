import QtQuick
import Quickshell
import "services/system" as System
import "services/kill" as Kill

// Native QML history workload, no process acquisition, UI, or action dispatch.
ShellRoot {
    id: root
    readonly property string mode: Quickshell.env("POST_APOLLO_HISTORY_BENCH_MODE")
    readonly property bool armed: Quickshell.env("POST_APOLLO_CPU_KILL_SMOKE") === "CI_DISPOSABLE_ONLY"
    readonly property bool ring: mode === "ring-visible"
    readonly property bool visibleMode: mode !== "legacy-hidden"
    property int round: 0
    property double writeMs: 0
    property double readMs: 0
    property double scoreSum: 0
    property double checksum: 0
    property var lastRows: []
    System.ProcessPresentationState {
        id: state
        taskMiniHistoryKeepImmutable: root.visibleMode
    }
    System.HunterPresentation {
        id: hunter
        presentationState: state
        miniHistoryReader: graph
    }
    Kill.TaskGraphController {
        id: graph
        presentationState: state
        telemetry: null
        hunterPresentation: hunter
        circularMiniEnabled: root.ring
    }
    function samples(n) {
        const rows=[];
        for(let i=0;i<600;i++) rows.push({_taskRecord:true,pid:i+2,startTicks:10000+i,
            comm:"app-"+(i%100),cpuInstant:(i*3+n*7)%101,rss:1024+(i%100)*1024,
            rssObserved:true,mem:(i%100)/4,memObserved:true,ioRate:(i+n)*1024,
            ioRateObserved:true,ageSeconds:60+n+i});
        return rows;
    }
    function fail(message) {
        console.error("MINI_HISTORY_BENCH_FAIL "+message);
        ticker.stop();
        Qt.quit();
    }
    Timer {
        id: ticker
        interval: 1
        repeat: true
        running: root.armed
            && ["legacy-hidden","legacy-visible","ring-visible"].indexOf(root.mode)>=0
        onTriggered: {
            const rows=root.samples(root.round);
            const start=Date.now();
            if(root.ring) {
                if(!graph.appendCircularMiniBatch(rows,rows,[],root.round+1,false)) {
                    root.fail("ring admission"); return;
                }
            } else {
                graph.updateMiniCpuHistories(rows);
                graph.updateMiniHunterMetricHistories(rows);
            }
            state.taskMiniHistoryRevision += 1;
            root.writeMs += Date.now()-start;
            if(root.visibleMode) {
                const readStart=Date.now();
                for(const row of rows) root.scoreSum += hunter.taskMetricScore(row,0);
                for(const row of rows.slice(0,20)) {
                    for(const metric of ["cpu","mem","io","age","combined"]) {
                        const values=graph.miniHunterHistoryForMetric(row,metric);
                        if(!values.length) { root.fail("missing read"); return; }
                        root.checksum += values[values.length-1];
                    }
                }
                root.readMs += Date.now()-readStart;
            }
            root.round += 1;
            if(root.round<80) return;
            stop();
            const histories={};
            for(const metric of ["cpu","mem","io","age","combined"])
                histories[metric]=graph.miniHunterHistoryForMetric(rows[0],metric);
            const favorite=root.ring?graph.circularFavoriteHistory("app-0")
                :state.taskMiniCpuIdentityHistories["identity:app-0"];
            console.log("MINI_HISTORY_BENCH_RESULT "+JSON.stringify({mode:root.mode,count:600,rounds:80,
                writeMs:root.writeMs,readMs:root.readMs,scoreSum:root.scoreSum,checksum:root.checksum,
                histories:histories,favorite:favorite}));
            Qt.quit();
        }
    }
    Component.onCompleted: if(!armed || !ticker.running) Qt.quit()
}
