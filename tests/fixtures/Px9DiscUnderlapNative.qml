import QtQuick
import Quickshell
import Quickshell.Io
import "widgets"

ShellRoot {
    id: h
    property int phase: 0
    property int ticks: 0
    property bool capturing: false
    MediaDeckW {
        id: deck
        menuOpen: true; selectedOutput: Quickshell.screens[0]
        panelLeftMargin: 255; panelWidth: 520; splitHifiPlayers: false
        anchors.top: true; anchors.left: true
        sideMixerOpen: true; opticalOpen: true
        opticalDiscKind: "cd"
        opticalDiscArtwork: Component {
            Rectangle {
                color: "#35df65"; radius: width/2; antialiasing: true
            }
        }
    }
    function find(item,name) {
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const x of item.children??[]) {const result=find(x,name); if(result)return result;}
        return null;
    }
    function fail(message) {timer.stop(); console.error("PX9_UNDERLAP_FAIL",phase,message);Qt.exit(1)}
    Process {
        id: raster
        onExited: code=>{
            if(code!==0)return h.fail("private compositor raster "+code);
            h.capturing=false; h.phase++;
        }
    }
    function capture(name) {
        capturing=true;
        raster.exec(["/usr/bin/grim",Quickshell.env("PA_PX9_UNDERLAP_CAPTURE")+"/"+name+".png"]);
    }
    Timer {
        id: timer; running:true; repeat:true; interval:160
        onTriggered: {
            if(h.capturing)return;
            if(++h.ticks>100)return h.fail("timeout");
            const reveal=h.find(deck.contentItem,"mediaDeckOpticalSidecar"),
                frame=h.find(deck.contentItem,"mediaDeckHousingFrame"),
                bridge=h.find(deck.contentItem,"mediaDeckOpticalRotorUnderlap"),
                motion=deck.opticalSlideMotion,
                spin=deck.opticalSpindleSeat,
                rotor=h.find(spin,"mediaDeckOpticalRotor"),
                disc=h.find(spin,"mediaDeckOpticalArtworkPlane");
            // A reparented rotor no longer belongs to the clipped bay.
            const underRotor=rotor??h.find(bridge,"mediaDeckOpticalRotor"),
                underDisc=disc??h.find(bridge,"mediaDeckOpticalArtworkPlane");
            if(!reveal||!frame||!bridge||!motion||!underRotor||!underDisc||!spin)return;
            switch(h.phase) {
            case 0:
                if(!motion.ready||!underDisc.item)return;
                if(bridge.visible || underRotor.parent!==spin || !reveal.clip)
                    return h.fail("fully extended rotor should remain on spindle");
                motion.animate=false;
                motion.progress=.55;
                h.phase++; return;
            case 1:
                if(!bridge.visible || underRotor.parent!==bridge || !underDisc.item)return;
                const expected=spin.mapToItem(deck.contentItem,spin.spindleCenter.x,spin.spindleCenter.y);
                const actual=underRotor.mapToItem(deck.contentItem,spin.spindleCenter.x,spin.spindleCenter.y);
                const left=frame.mapToItem(deck.contentItem,frame.width,0).x;
                const right=reveal.mapToItem(deck.contentItem,0,0).x;
                if(Math.hypot(expected.x-actual.x,expected.y-actual.y)>.01 || right-left<2
                   || !reveal.clip || bridge.enabled || underDisc.width!==spin.fullDiameter)
                    return h.fail("geometry mismatch "+JSON.stringify([expected,actual,left,right,underDisc.width]));
                console.info("PX9_UNDERLAP_POINTS",JSON.stringify({gapX:Math.round((left+right)/2+deck.margins.left),
                    insidePx5:Math.round(left-8+deck.margins.left),y:Math.round(expected.y+deck.dragScreenTop),
                    center:expected,diameter:underDisc.width}));
                h.capture("full-circle"); return;
            case 2:
                // Disposable witness: disable only the alternate paint host
                // to capture the previous clipped frame at the identical pose.
                spin.rotorUnderlapHost=null;
                h.phase++;return;
            case 3:
                if(underRotor.parent!==spin)return;
                h.capture("old-clip");return;
            case 4:
                spin.rotorUnderlapHost=Qt.binding(()=>bridge.visible?bridge:null);
                motion.progress=1;
                h.phase++;return;
            case 5:
                if(!motion.ready||bridge.visible||underRotor.parent!==spin)return;
                if(!reveal.clip || underDisc.width!==spin.fullDiameter)
                    return h.fail("open restore changed physical ruler or clipping");
                timer.stop();console.info("PX9_UNDERLAP_NATIVE_PASS");Qt.exit(0);
            }
        }
    }
}
