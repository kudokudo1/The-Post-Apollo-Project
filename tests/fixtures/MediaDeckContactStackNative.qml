import QtQuick
import Quickshell
import "widgets"
ShellRoot {
    id: witness
    MediaDeckW {
        id: deck
        anchors.top:true; anchors.left:true
        menuOpen:true
        selectedOutput:Quickshell.screens[0]
        panelWidth:360; panelLeftMargin:420
        splitHifiPlayers:false; opticalOpen:true
        contextTrayManualOpen:true; sideMixerOpen:true; rightSidePanelOpen:true
    }
    function find(item,name) {
        if (!item) return null;
        if (item.objectName===name) return item;
        for (const child of item.children??[]) {
            const next=find(child,name);
            if (next) return next;
        }
        return null;
    }
    function n(name) { return find(deck.contentItem,name); }
    function require(ok,message) { if (!ok) throw Error(message); }
    property int ticks:0
    Timer {
        interval:220; running:true; repeat:true
        onTriggered: try {
            if (++witness.ticks>60) throw Error("timed out waiting for real deck");
            const base=witness.n("mediaDeckCastShadow");
            const casts=witness.n("mediaDeckDockedSidecarCasts");
            const chassis=witness.n("mediaDeckHousingFrame");
            const tray=witness.n("mediaDeckContextTray");
            const optical=witness.n("mediaDeckOpticalSidecar");
            if (!base || !casts || !chassis || !tray || !optical || !tray.enabled || !deck.contextTrayMenuOpen) return;
            witness.require(base.z<tray.z && casts.z<base.z && casts.z<tray.z,"ground cast above PX-3");
            witness.require(tray.z<chassis.z,"test needs outer, under-deck PX-3");
            for (const row of [[3,"mediaDeckContextTray"],[6,"mediaDeckSideMixerPanel"],[7,"mediaDeckRightSidePanel"],[9,"mediaDeckOpticalSidecar"]]) {
                const seat=witness.n(row[1]);
                const shade=witness.n("mediaDeckPx"+row[0]+"ReceivingShade");
                witness.require(!!seat && !!shade,"missing receiving shade "+row[0]);
                witness.require(shade.enabled===false && shade.z===seat.z+.03,"shade is not paint-only above its own seat");
                witness.require(shade.x===seat.x && shade.y>=seat.y,"shade did not follow seat "+row[0]);
            }
            const px9=witness.n("mediaDeckPx9ReceivingShade");
            witness.require(px9.width===optical.solidRevealWidth && px9.width<=optical.width,"paint entered optical cable gutter");
            console.warn("HIFI_CONTACT_STACK_PASS",casts.z,base.z,tray.z,chassis.z);
            Qt.quit();
        } catch (e) {
            console.error("HIFI_CONTACT_STACK_FAIL",e);
            Qt.exit(1);
        }
    }
}
