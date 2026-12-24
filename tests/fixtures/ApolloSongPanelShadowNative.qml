import QtQuick
import Quickshell
import "widgets"
import "widgets/MediaDeckElevationLighting.js" as Lighting

ShellRoot {
    id: witness
    property int phase: 0
    property int ticks: 0
    property bool capturing: false
    property real mixerBefore
    property bool observedMovingCast: false
    MediaDeckW {
        id: deck
        menuOpen: true; selectedOutput: Quickshell.screens[0]
        panelLeftMargin: 255; panelWidth: 360; splitHifiPlayers: false
        sideMixerOpen: true; opticalOpen: true; rightSidePanelOpen: true; contextTrayManualOpen: true
        anchors.top: true; anchors.left: true
    }
    PanelWindow {
        id: raster
        screen: Quickshell.screens[0]
        implicitWidth: 180; implicitHeight: 100
        anchors { top: true; left: true }
        property string key: "[]"
        color: "#d9d9d9"
        MediaDeckRubberLead {
            id: cord
            anchors.fill: parent
            run: "M 10 60 C 40 60 80 60 90 60 C 100 60 140 60 170 60"
            cordRoundJacket: [{extent:1,ink:"#9f8cb9"}]
            panelShadowKey: raster.key
        }
    }
    function fail(why) { timer.stop(); console.error("PANEL_SHADOW_FAIL",why); Qt.exit(1); }
    function snap(name,done) {
        witness.capturing=true;
        if (!cord.grabToImage(image=>{
            if(!image.saveToFile(Quickshell.env("PA_SHADOW_OUT")+"/"+name+".png")) return witness.fail("capture failed");
            witness.capturing=false; done();
        })) return witness.fail("capture request failed");
    }
    function named(name) { return deck.cordShadowCasters.find(row=>row.name===name); }
    Connections {
        target:deck
        function onCordShadowCastersChanged() {
            if (witness.phase<1) return;
            const moving=witness.named("mediaDeckSideMixerCast");
            if (moving && moving.face.x!==witness.mixerBefore) witness.observedMovingCast=true;
        }
    }
    Timer {
        id: timer
        running:true; repeat:true; interval:180
        onTriggered: {
            if(witness.capturing) return;
            if(++witness.ticks>100) return witness.fail("timeout " + witness.phase + " " + JSON.stringify(deck.cordShadowCasters));
            const crop={x:0,y:0,width:180,height:100};
            const panel={face:{x:62,y:20,width:40,height:37},elevation:0,kind:"px0",corner:15,rise:10};
            switch(witness.phase) {
            case 0: {
                if(!deck.mixerControlsReady||!deck.recorderControlsReady||!deck.layoutMotionSettled) return;
                const cast=deck.cordShadowCasters;
                console.info("PANEL_SHADOW_CASTS",JSON.stringify(cast));
                if(cast.length!==5 || !witness.named("mediaDeckSideMixerCast") || !witness.named("mediaDeckRightPanelCast")
                    || !witness.named("mediaDeckPx3ElevationCast") || !witness.named("mediaDeckPx9ElevationCast")
                    || deck.patchRegistry.cordShadowCasters!==cast || deck.digitalCordRegistry.cordShadowCasters!==cast)
                    return witness.fail("missing actual same-output module caster");
                witness.mixerBefore=witness.named("mediaDeckSideMixerCast").face.x;
                witness.snap("unshaded",()=>{
                    raster.key=Lighting.cordShadowKey([panel],crop,true);
                    witness.phase++;
                    deck.sideMixerOpen=false;
                });
                return;
            }
            case 1: {
                const moving=witness.named("mediaDeckSideMixerCast");
                if(moving && moving.face.x!==witness.mixerBefore) witness.observedMovingCast=true;
                witness.snap("shaded",()=>{
                    panel.face.x=120;
                    raster.key=Lighting.cordShadowKey([panel],crop,true);
                    witness.phase++;
                });
                return;
            }
            case 2:
                witness.snap("moved",()=>{
                    panel.kind="module"; panel.face.x=62;
                    raster.key=Lighting.cordShadowKey([panel],crop,true); witness.phase++;
                });
                return;
            case 3:
                witness.snap("module",()=>{raster.key=Lighting.cordShadowKey([panel],crop,false); witness.phase++;});
                return;
            case 4:
                if(deck.mixerSlide>0) return;
                if(witness.named("mediaDeckSideMixerCast")) return witness.fail("closed cast still shades cords");
                if(!witness.observedMovingCast) return witness.fail("docked moving cast projection never updated");
                witness.snap("raised",()=>{timer.stop(); console.info("PANEL_SHADOW_PASS",witness.observedMovingCast); Qt.exit(0);});
                return;
            }
        }
    }
}
