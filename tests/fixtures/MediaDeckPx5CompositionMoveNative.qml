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
        activeScreenGlassPreview:true
        cordsVisible:Quickshell.env("PA_MOVE_CORDS") === "1"
        anchors.top:true; anchors.left:true
    }
    function find(parent,name) {
        if (!parent) return null;
        if (parent.objectName===name) return parent;
        for (const child of parent.children??[]) {const hit=find(child,name); if(hit)return hit;}
        return null;
    }
    property bool reserved:false
    property var initialGlass: null
    function glassState(parent,name) {
        const glass=find(find(parent,name),"mediaDeckActiveScreenGlass");
        if (!glass) return null;
        const p=glass.mapToItem(null,0,0);
        const hash=find(glass,"mediaDeckActiveScreenGlassHash");
        return {item:glass,rect:[Math.round(p.x+deck.margins.left),Math.round(p.y+deck.dragScreenTop),
                    Math.round(glass.width),Math.round(glass.height)],hash:!!hash?.sourceAttached};
    }
    // Native geometry signal captures current coordinates before the next
    // periodic status report; the pointer fixture may inspect held frames.
    Connections {
        target:deck
        function onVisualChassisLeftChanged(){Qt.callLater(test.report)}
        function onEffectivePanelTopChanged(){Qt.callLater(test.report)}
    }
    Timer { interval:200; repeat:true; running:true; onTriggered:test.report() }
    function report() {
            const grip=test.find(deck.contentItem,"mediaDeckPx0NameplateGrip");
            const home=deck.patchRegistry.current("hifi:deck-out");
            const mixer=deck.patchRegistry.current("px6:patch-in");
            if (!grip || !home || !mixer || !deck.layoutMotionSettled) return;
            if (!test.reserved) {
                if (!deck.patchRegistry.attach("fixture:isolated-cable-end", "px6:patch-in", "cable")) return;
                test.reserved=true;
            }
            const glass=test.glassState(deck.contentItem,"mediaDeckMainScreenPocket");
            const side=test.glassState(deck.contentItem,"mediaDeckSideMixerChassis");
            if(!glass || !side || !glass.hash || !side.hash)return;
            if(!test.initialGlass)test.initialGlass=[glass.item,side.item];
            const p=grip.mapToItem(null,grip.width/2,grip.height/2);
            console.info("PX5_MOVE_STATE",JSON.stringify({point:[p.x+deck.margins.left,p.y+deck.dragScreenTop],
                enabled:grip.enabled, pressed:grip.pressed, left:deck.visualChassisLeft, top:deck.effectivePanelTop,
                home:home.point, mixer:mixer.point, reservations:deck.patchRegistry.reservations,
                open:deck.sideMixerOpen && deck.rightSidePanelOpen, width:deck.panelWidth,
                glass:[glass.rect,side.rect],glassStable:glass.item===test.initialGlass[0]&&side.item===test.initialGlass[1]}));
    }
}
