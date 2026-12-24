import QtQuick
import Quickshell
import "components"
import "widgets"
ShellRoot {
    id: fixture
    readonly property double started: Date.now()
    property double baselineAt:-1
    property double gatedAt:-1
    property double railsAt:-1
    property int baselineReads:0
    property int gatedReads:0
    property int cancelledReads:0
    property int calls:0
    property int phase:0
    QtObject { id: outputToken }
    Window {id: top; width:20;height:20;visible:true;color:"red"}
    Window {id: bottom; width:20;height:20;visible:false;color:"blue"}
    QtObject {id: topPanel;property var contentItem:top.contentItem;property var screen:outputToken;property bool backingWindowVisible:top.visible}
    QtObject {id: bottomPanel;property var contentItem:bottom.contentItem;property var screen:outputToken;property bool backingWindowVisible:bottom.visible}
    ApolloSongCordLayouts {
        id: baseline
        restoreMyDefaultAtStartup:true
        onStartupReadStarted:{fixture.baselineReads++;fixture.baselineAt=Date.now()-fixture.started}
    }
    ApolloSongCordLayouts {
        id: gated
        restoreMyDefaultAtStartup:true;startupAfterRails:true
        onStartupReadStarted:{fixture.gatedReads++;fixture.gatedAt=Date.now()-fixture.started}
    }
    ApolloSongCordLayouts {
        id: cancelled
        restoreMyDefaultAtStartup:true;startupAfterRails:true
        onStartupReadStarted:fixture.cancelledReads++
    }
    WidgetStartupCoordinator {
        id: gate
        topPanel:topPanel;bottomPanel:bottomPanel;targetOutput:outputToken
        onReadyChanged: if (ready && fixture.railsAt<0) fixture.railsAt=Date.now()-fixture.started
        prepareJobs:[
            function() {fixture.calls++;gated.armStartupRestore();},
            function() {fixture.calls++;cancelled.armStartupRestore();}
        ]
    }
    function require(ok,why){if(!ok)throw Error(why)}
    Timer {
        interval:120;repeat:true;running:true
        onTriggered:try {
            const t=Date.now()-fixture.started;
            if(t>6000)throw Error("startup restore fixture timeout");
            if(fixture.phase===0){
                if(!cancelled.perform("list"))return;
                fixture.phase=1;
            }
            if(fixture.phase===1 && t>=1250){
                fixture.require(fixture.baselineReads===1 && fixture.gatedReads===0
                    && fixture.cancelledReads===0 && !gate.released,"one rail allowed optional restore");
                fixture.require(cancelled.startupCancelled && !cancelled.loading,"explicit list did not cancel delayed startup");
                bottom.visible=true;fixture.phase=2;
            }
            if(fixture.phase===2 && fixture.gatedReads===1 && gate.released && !gated.loading){
                fixture.require(fixture.baselineAt<fixture.railsAt && fixture.gatedAt>=fixture.railsAt
                    && gate.topPainted && gate.bottomPainted,"restore started before both real frames");
                fixture.require(fixture.calls===2 && fixture.cancelledReads===0
                    && !gated.armStartupRestore() && !cancelled.armStartupRestore(),"repeated/cancelled activation");
                console.warn("APOLLOSONG_POST_RAIL_NATIVE_PASS baseline_ms="+fixture.baselineAt+
                    " rails_ms="+fixture.railsAt+" gated_ms="+fixture.gatedAt);
                Qt.quit();
            }
        } catch(e){console.error("APOLLOSONG_POST_RAIL_NATIVE_FAIL",e);Qt.exit(1);}
    }
}
