import QtQuick
import Quickshell
import "widgets"
ShellRoot {
    id: witness
    property int phase: 0
    property int ticks: 0
    property real openTop
    property real openMixerTop
    property real openDiameter
    property real openHeight
    MediaDeckW {
        id: deck
        menuOpen: true
        selectedOutput: Quickshell.screens[0]
        panelLeftMargin: 255
        panelWidth: Number(Quickshell.env("PA_OPTICAL_WIDTH"))
        splitHifiPlayers: false
        anchors.top: true
        anchors.left: true
        sideMixerOpen: true
        opticalOpen: true
        opticalDiscKind: "cd"
    }
    function fail(m) { console.error("OPTICAL_CLEARANCE_FAIL", m); Qt.exit(1); }
    Timer {
        running: true
        repeat: true
        interval: 145
        onTriggered: {
            const spin = deck.opticalSpindleSeat;
            if (++witness.ticks > 80) return witness.fail("timed out " + witness.phase);
            if (!spin || !deck.opticalCanOpen || !deck.sideMixerCanOpen || !deck.mixerControlsReady) return;
            const bottom = deck.opticalTop + deck.opticalHeight;
            const fit = Math.floor(deck.opticalWidth * .675);
            const need = Math.ceil(47 * deck.sharedJackScale) + 8;
            const dimensions = [deck.panelWidth, deck.opticalTop, deck.opticalHeight, deck.opticalWidth,
                spin.fullDiameter, fit, deck.sidecarRestTop, bottom, need];
            if (witness.phase === 0) {
                if (deck.receiverReveal < .999) return;
                console.info("OPTICAL_OPEN", JSON.stringify(dimensions));
                witness.openTop = deck.opticalTop;
                witness.openMixerTop = deck.sidecarRestTop;
                witness.openDiameter = spin.fullDiameter;
                witness.openHeight = deck.opticalHeight
                deck.toggleReceiverBay();
                witness.phase++;
                return;
            }
            if (witness.phase === 1) {
                if (deck.receiverReveal > .001) return;
                console.info("OPTICAL_CLOSED", JSON.stringify(dimensions));
                if (!(deck.sidecarRestTop < witness.openMixerTop && bottom <= deck.sidecarRestTop - need + .01))
                    return witness.fail("lost PX-6 plug clearance");
                if (spin.fullDiameter !== fit || spin.fullDiameter < witness.openDiameter || deck.opticalHeight < witness.openHeight || spin.seatedDiscRect.width !== spin.seatedDiscRect.height
                        || spin.miniDiameter !== spin.fullDiameter * 2/3)
                    return witness.fail("diameter changed");
                if (deck.opticalTop > witness.openTop || deck.opticalTop < deck.usbReceptacleHeight)
                    return witness.fail("optical did not use safe upper room");
                const port = deck.patchRegistry.current("optical:line-out");
                if (!port?.visible || !port.jointPoint || port.point.y < deck.opticalTop)
                    return witness.fail("patch anchor lost after movement");
                deck.toggleReceiverBay();
                witness.phase++;
                return;
            }
            if (deck.receiverReveal < .999) return;
            if (deck.opticalTop !== witness.openTop || spin.fullDiameter !== witness.openDiameter)
                return witness.fail("opening changed the original optical position");
            console.info("OPTICAL_CLEARANCE_PASS", deck.panelWidth);
            Qt.exit(0);
        }
    }
}
