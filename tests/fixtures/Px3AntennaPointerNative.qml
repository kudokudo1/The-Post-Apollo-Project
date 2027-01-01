import QtQuick
import Quickshell
import "widgets"
ShellRoot {
    id: probe
    MediaDeckW {
        id: deck
        menuOpen: true
        selectedOutput: Quickshell.screens[0]
        panelWidth: 360
        panelLeftMargin: 200
        splitHifiPlayers: false
        opticalOpen: true
        anchors.top: true
        anchors.left: true
    }
    function find(parent,name) {
        if (!parent) return null;
        if (parent.objectName===name) return parent;
        for (const child of parent.children ?? []) {
            const result=find(child,name); if (result) return result;
        }
        return null;
    }
    property bool ready: false
    Timer {
        interval: 250
        repeat: true
        running: true
        onTriggered: {
            const antenna=probe.find(deck.contentItem,"mediaDeckTrayWifiAntenna");
            if (!antenna?.controlsReady || !antenna.workMouth) return;
            const socket=probe.find(antenna,"mediaDeckWifiFixedSocket");
            if (!socket) return;
            const mouth=antenna.workMouth;
            const seat=antenna.workSeatedContact;
            const fixedEdge=deck.outputSocketPoint(socket,socket.mouthX,socket.mouthY+6);
            const scale=(fixedEdge.y-mouth.y)/6;
            const hinge=deck.outputSocketPoint(socket,socket.mastHingeX,socket.mastHingeY);
            if (!probe.ready) {
                probe.ready=true;
                console.info("ANTENNA_POINTER_READY", JSON.stringify({mouth:{x:mouth.x,y:mouth.y},
                    seat:{x:seat.x,y:seat.y},hinge,scale,opener:antenna.workOpener, workspaceArt:antenna.workspaceArt}));
            }
            console.info("ANTENNA_POINTER_STATE", JSON.stringify({locked:antenna.collarLocked,seated:antenna.antennaSeated,
                raised:antenna.shaftRaised,sweep:antenna.elbowSweep,band:antenna.bandIndex,mouth,looseNose:antenna.looseNose,
                hoverRole:antenna.hoverHardwareRole,pressRole:antenna.pressHardwareRole,
                collar:antenna.hardwareState(1),telescope:antenna.hardwareState(2),pivot:antenna.hardwareState(3),
                collarInk:antenna.collarInteractionInk.toString(),telescopeInk:antenna.telescopeInteractionInk.toString(),
                pivotInk:antenna.pivotInteractionInk.toString()}));
        }
    }
}
