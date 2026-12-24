import QtQuick
import Quickshell
import "widgets"
ShellRoot {
    id: test
    MediaDeckW {
        id: deck
        menuOpen:true; selectedOutput:Quickshell.screens[0]
        sizeTick:Number(Quickshell.env("PA_MOVE_TICK"))
        panelLeftMargin:460; panelTopMargin:140
        resizePreferencesEnabled:true
        splitHifiPlayers:false; sideMixerOpen:true; rightSidePanelOpen:true
        anchors.top:true; anchors.left:true
    }
    function find(parent,name) {
        if (!parent) return null;
        if (parent.objectName===name) return parent;
        for (const child of parent.children??[]) {const hit=find(child,name); if(hit)return hit;}
        return null;
    }
    property bool reserved:false
    Timer {
        interval:200; repeat:true; running:true
        onTriggered: {
            const grip=test.find(deck.contentItem,"mediaDeckPx0NameplateGrip");
            const home=deck.patchRegistry.current("hifi:deck-out");
            const mixer=deck.patchRegistry.current("px6:patch-in");
            if (!grip || !home || !mixer || !deck.layoutMotionSettled) return;
            if (!test.reserved) {
                if (!deck.patchRegistry.attach("fixture:isolated-cable-end", "px6:patch-in", "cable")) return;
                test.reserved=true;
            }
            const p=grip.mapToItem(null,grip.width/2,grip.height/2);
            console.info("PX5_MOVE_STATE",JSON.stringify({point:[p.x+deck.margins.left,p.y+deck.dragScreenTop],
                enabled:grip.enabled, pressed:grip.pressed, left:deck.visualChassisLeft, top:deck.effectivePanelTop,
                home:home.point, mixer:mixer.point, reservations:deck.patchRegistry.reservations,
                open:deck.sideMixerOpen && deck.rightSidePanelOpen, width:deck.panelWidth}));
        }
    }
}
