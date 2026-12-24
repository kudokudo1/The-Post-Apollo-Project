import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
ShellRoot {
    id: root
    TestEvent { id: pointer }
    QtObject { id: mixer; property bool menuOpen:false; property bool visible:menuOpen; property var screen:deck.screen }
    QtObject { id: shelf; property bool menuOpen:false; property bool visible:menuOpen; property var screen:deck.screen }
    MediaDeckW {
        id: deck
        selectedOutput:Quickshell.screens[0]
        menuOpen:true
        panelWidth:360
        panelLeftMargin:255
        panelTopMargin:145
        splitHifiPlayers:false
        anchors.top:true; anchors.left:true
        desktopMixerOwner:mixer
        shelfMediaPortOwner:shelf
        cordsVisible:false
    }
    readonly property var exact: Object.freeze({kind:"take",ref:"file:///fixture-take.wav",
        identity:"1:2:3:4:5",diameter:100,caption:"synthetic receipt"})
    MediaDeckEjectedTakeDisc { id: disc; output:deck.screen; workingMode:deck.mediaWorkOn(disc.parkedOutput ?? output) }
    MediaDeckApolloSongAnalog {
        id: cord
        sourceScreen:deck.screen
        cordId:"fixture-cord"
        initialA:Qt.point(1200,300); initialB:Qt.point(1260,350)
        workspaceManaged:true
        workspaceWorking:deck.mediaWorkOn(sourceScreen)
        cordsVisible:workspaceLooseEligible || deck.cordsVisible
    }
    function require(ok,why) { if (!ok) throw Error(why); }
    function find(parent,name) {
        if (!parent) return null;
        if (parent.objectName===name) return parent;
        for (const child of parent.children??[]) { const got=find(child,name); if (got) return got; }
        return null;
    }
    function drag(item,x,y) {
        pointer.mousePress(item,x,y,Qt.LeftButton,Qt.NoModifier,0);
        pointer.mouseMove(item,x+16,y+12,20,Qt.LeftButton,Qt.NoModifier);
        pointer.mouseRelease(item,x,y,Qt.LeftButton,Qt.NoModifier,0);
    }
    MediaDeckPortableLayerState { id: captureProof; eligible:true; workingMode:false }
    property int phase:0
    property int ticks:0
    Timer {
        interval:350; running:true; repeat:true
        onTriggered: try {
            require(++root.ticks<45,"timeout phase "+root.phase);
            if (!deck.screen || !cord.visible) return;
            const token=find(disc.contentItem,"mediaDeckDesktopTakeToken");
            const head=cord.endpointA;
            switch(root.phase) {
            case 0:
                captureProof.grabActive=true;
                require(captureProof.layer==="bottom","desktop pickup remains bottom");
                captureProof.workingMode=true;
                require(captureProof.layer==="bottom" && !captureProof.allowsWorkDrop,"reopen cannot promote captured desktop grab");
                captureProof.grabActive=false;
                require(captureProof.layer==="bottom","old desktop grab releases bottom");
                captureProof.grabActive=true;
                require(captureProof.layer==="overlay","new open grab can rise");
                captureProof.workingMode=false;
                require(captureProof.layer==="overlay" && !captureProof.allowsWorkDrop,"close keeps captured layer without fit grant");
                captureProof.workingMode=true;
                captureProof.grabActive=false;
                require(captureProof.layer==="bottom","reopening during old grab cannot raise it");
                require(disc.launchRecorderReceipt(root.exact,Qt.point(1000,250)),"receipt launch");
                root.phase++; break;
            case 1:
                if (!disc.desktopSaveIdle) return;
                require(disc.portableLayer==="overlay" && cord.looseLayerState.layer==="overlay","open initial layer");
                deck.menuOpen=false; root.phase++; break;
            case 2:
                require(disc.visible && disc.disc===root.exact && disc.portableLayer==="bottom","closed disc retained");
                require(cord.visible && cord.looseLayerState.layer==="bottom","closed cord retained");
                drag(token,40,40); drag(head,head.width/2,head.height/2);
                root.phase++; break;
            case 3:
                require(disc.portableLayer==="bottom" && cord.looseLayerState.layer==="bottom","closed drag stays bottom");
                mixer.menuOpen=true; root.phase++; break;
            case 4:
                require(deck.mediaWorkOn(deck.screen),"Mixer-only scope");
                require(disc.portableLayer==="bottom" && cord.looseLayerState.layer==="bottom","opening not promotion");
                drag(token,40,40); drag(head,head.width/2,head.height/2);
                root.phase++; break;
            case 5:
                require(disc.portableLayer==="overlay" && cord.looseLayerState.layer==="overlay","Mixer-only drag promotes");
                shelf.menuOpen=true; mixer.menuOpen=false; root.phase++; break;
            case 6:
                require(deck.mediaWorkOn(deck.screen) && disc.portableLayer==="overlay" && cord.looseLayerState.layer==="overlay","Shelf keeps scope open");
                shelf.menuOpen=false; root.phase++; break;
            case 7:
                require(disc.visible && disc.disc===root.exact && disc.portableLayer==="bottom" && cord.looseLayerState.layer==="bottom","close all keeps exact object");
                console.warn("HIFI_LOOSE_GEAR_LAYER_NATIVE_PASS"); Qt.quit(); break;
            }
        } catch(e) { console.error("HIFI_LOOSE_GEAR_LAYER_NATIVE_FAIL",e); Qt.exit(1); }
    }
}
