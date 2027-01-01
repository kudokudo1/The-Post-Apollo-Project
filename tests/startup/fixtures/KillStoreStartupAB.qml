import QtQuick
import Quickshell
import Quickshell.Wayland
import "components"
import "services/kill" as KillBackend

ShellRoot {
    id: fixture
    readonly property var store: KillBackend.KillStore
    readonly property bool early: Quickshell.env("PA_STARTUP_AB") === "early"
    property bool dockVisible: false
    property int lastLoop: 0
    property int maxPreRailGap: 0
    property int preRows: 0
    property int prePublications: 0
    property int totalPublications: 0
    property int longestPrePublish: 0
    property int prePublishMs: 0
    property int publicationStart: 0
    property bool publicationBeforeRails: false
    property int rowsMeasured: 0
    property int bootStart: 0
    property int railDeadline: 2200
    property int actualDockRequest: 0
    property int firstPublishAt: -1
    ElapsedTimer {id: benchmarkClock}
    PanelWindow {
        id: top
        screen: Quickshell.screens[0]
        anchors {top:true;left:true;right:true}
        implicitHeight:24; color:"red"
        Rectangle {anchors.fill:parent;color:"#12051f"}
    }
    PanelWindow {
        id: bottom
        screen: Quickshell.screens[0]
        visible:fixture.dockVisible
        anchors {bottom:true;left:true;right:true}
        implicitHeight:24; color:"blue"
        Rectangle {anchors.fill:parent;color:"#12051f"}
    }
    WidgetStartupCoordinator {
        id: gate
        topPanel:top;bottomPanel:bottom
        targetOutput:Quickshell.screens[0]
        prepareJobs:[function(){ if(!fixture.early) fixture.store.collectionEnabled=true; }]
    }
    Connections {
        target: fixture.store
        function onSnapshotStarted(rows) {
            fixture.publicationStart=benchmarkClock.elapsedMs();
            fixture.publicationBeforeRails=!gate.railsReported;
            if(fixture.publicationBeforeRails){fixture.preRows+=rows.length;fixture.prePublications++}
        }
        function onSnapshotPublished(rows, sequence) {
            const now=benchmarkClock.elapsedMs();
            fixture.totalPublications++;
            fixture.rowsMeasured=rows.length;
            if(fixture.firstPublishAt<0)fixture.firstPublishAt=now;
            if(fixture.publicationBeforeRails){
                const duration=Math.max(0,now-fixture.publicationStart);
                fixture.prePublishMs+=duration;
                fixture.longestPrePublish=Math.max(fixture.longestPrePublish,duration);
            }
        }
    }
    Component.onCompleted: {
        benchmarkClock.restartMs();
        gate.record("camera");
        if(store.collectionEnabled || store.snapshotInterval!==700 || store.snapshotLean) {
            console.error("PA_STARTUP_AB_FAIL expected actual full preload semantics");Qt.exit(1);return;
        }
        if(early) store.collectionEnabled=true;
        store.snapshotTraceEnabled=true;
    }
    Timer {
        interval:fixture.railDeadline; running:true
        onTriggered: {fixture.actualDockRequest=benchmarkClock.elapsedMs();fixture.dockVisible=true}
    }
    Timer {
        interval:25;repeat:true;running:!gate.railsReported
        onTriggered:{
          const now=benchmarkClock.elapsedMs();
          fixture.maxPreRailGap=Math.max(fixture.maxPreRailGap,now-fixture.lastLoop);
          fixture.lastLoop=now;
        }
    }
    Timer {
        interval:200;repeat:true;running:true
        onTriggered: {
            const now=benchmarkClock.elapsedMs();
            if(now>8000){console.error("PA_STARTUP_AB_FAIL deadline");Qt.exit(1);return}
            if(now<3400 || !gate.railsReported || !fixture.totalPublications || !fixture.store.collectionEnabled) return;
            const stamp=id=>gate.milestones.find(x=>x.id===id)?.elapsedMs ?? -1;
            if(fixture.early && !fixture.prePublications || !fixture.early && (fixture.prePublications || fixture.firstPublishAt<fixture.actualDockRequest) || fixture.rowsMeasured<80){
                console.error("PA_STARTUP_AB_FAIL acquisition or startup admission");Qt.exit(1);return;
            }
            console.info("PA_STARTUP_AB_RESULT "+JSON.stringify({
                mode:fixture.early?"early":"deferred", actualRows:fixture.rowsMeasured,
                eventLoopMs:stamp("event-loop"),topFrameMs:stamp("top-frame"),dockFrameMs:stamp("dock-frame"),
                railsMs:stamp("rails-ready"),dockRequestMs:fixture.actualDockRequest,
                maxPreRailGapMs:fixture.maxPreRailGap,prePublications:fixture.prePublications,
                preRows:fixture.preRows,prePublishMs:fixture.prePublishMs,longestPrePublishMs:fixture.longestPrePublish,
                totalPublications:fixture.totalPublications,firstPublishMs:fixture.firstPublishAt
            }));
            Qt.quit();
        }
    }
}
