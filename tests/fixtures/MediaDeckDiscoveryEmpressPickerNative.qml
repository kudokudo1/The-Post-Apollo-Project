import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id: root
    property int phase: 0
    property int turns: 0
    property bool dispatching: false
    property var chrome
    property var empressGain
    property var empressPlayer
    property var empressTicket
    TestEvent { id: pointer }
    MediaDeckW {
        id: deck
        menuOpen: true
        selectedOutput: Quickshell.screens[0]
        panelLeftMargin: 255
        panelWidth: Number(Quickshell.env("PA_DISCOVERY_WIDTH"))
        splitHifiPlayers: false
        anchors.top: true
        anchors.left: true
    }
    function find(parent, name) {
        if (!parent) return null;
        if (parent.objectName === name) return parent;
        for (const child of parent.children ?? []) {
            const match = find(child, name);
            if (match) return match;
        }
        return null;
    }
    function named(name) { return find(deck.contentItem, name); }
    function click(name) {
        const item = named(name);
        if (!item?.visible) return false;
        dispatching = true;
        try { return pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0); }
        finally { dispatching = false; }
    }
    function fail(text) { console.error("DISCOVERY_EMPRESS_PICKER_FAIL " + phase + " " + text); Qt.exit(1); }
    Timer {
        interval: 135
        repeat: true
        running: true
        onTriggered: {
            if (root.dispatching) return;
            if (++root.turns > 80) return root.fail("timeout");
            const pane = root.named("mediaDeckDiscoveryPane");
            switch (root.phase) {
            case 0:
                root.chrome = root.named("mediaDeckBrowserControls");
                if (!root.chrome) return;
                if (root.click("mediaDeckChooseEmpress")) root.phase++;
                return;
            case 1:
                if (deck.transportMode !== "mpris" || !root.chrome.empressPicker) return;
                root.empressGain = root.chrome.empressPicker;
                if (!root.empressGain.playerPickerEnabled || !root.chrome.empressPlayerPickerAnchor)
                    return root.fail("Empress did not retain its source-cap player picker");
                root.empressPlayer = root.empressGain.player;
                root.empressTicket = root.empressGain.ticket;
                if (root.click("mediaDeckChooseDiscovery")) root.phase++;
                return;
            case 2:
                if (!pane?.visible) return;
                if (deck.transportMode !== "mpris" || root.chrome.empressPicker !== root.empressGain
                    || root.empressGain.player !== root.empressPlayer || root.empressGain.ticket !== root.empressTicket)
                    return root.fail("Discovery replaced or retargeted Empress audio ownership");
                const playerKey = root.find(root.empressGain, "mpris-choose-player");
                const streamKey = root.find(root.empressGain, "mpris-explicit-volume-choose");
                if (!playerKey || !streamKey) return root.fail("Missing control fixture");
                if (root.empressGain.playerPickerEnabled || root.empressGain.canOpenPlayerPicker
                    || playerKey.visible || root.empressGain.togglePlayerPicker())
                    return root.fail("Choose Player exposed inside Discovery over Empress");
                if (!streamKey.visible) return root.fail("Discovery incorrectly removed Choose Stream");
                if (root.click("mediaDeckChooseEmpress")) root.phase++;
                return;
            case 3:
                if (pane.visible || !root.chrome.empressPlayerPickerAnchor) return;
                if (!root.empressGain.playerPickerEnabled || root.chrome.empressPicker !== root.empressGain
                    || root.empressGain.player !== root.empressPlayer || root.empressGain.ticket !== root.empressTicket)
                    return root.fail("Returning to Empress changed player/stream selection or lost its picker");
                console.info("DISCOVERY_EMPRESS_PICKER_PASS " + deck.panelWidth);
                Qt.exit(0);
            }
        }
    }
}
