// Stage as shell.qml at a disposable QuickShell configuration root.
import QtQuick
import Quickshell
import "widgets"

ShellRoot {
    id: fixture
    QtObject {
        id: host
        property string transportMode: "mpd"
        property string catalogSource: "local-mpd"
        property var browseItems: ["Fixture", "Second"]
        property int browseIndex: 0
        property int navigationZone: 0
        property var highlightedItem: null
        property var nextBrowseCursor: null
        property var tuningGroups: ["ONE", "TWO"]
        property int tuningGroup: 0
        property var plasticMaterial: null
        property int actions: 0
        function highlightRow(index) { browseIndex = index; actions++; }
        function tuneToGroup(index) { tuningGroup = index; actions++; }
        function selectHighlighted() { actions++; }
    }
    QtObject { id: controller; property bool busy: false; property var selection: null }
    FloatingWindow {
        visible: true
        implicitWidth: 500
        implicitHeight: 270
        MediaDeckBrowserControls {
            id: controls
            anchors.fill: parent
            deckHost: host
            controller: controller
            moldedKeys: true
            // Same bindings as the MediaDeckW host.
            unavailableDecorationOpacity: 0.30
            enabled: host.transportMode === "mpd"
        }
    }
    function find(item, name) {
        if (item.objectName === name) return item;
        for (const child of item.children) {
            const found = find(child, name);
            if (found) return found;
        }
        return null;
    }
    function opacityOf(item) {
        let alpha = 1;
        for (; item && typeof item.opacity === "number"; item = item.parent)
            alpha *= item.opacity;
        return alpha;
    }
    function check(ok, description) { if (!ok) throw Error(description); }
    Timer {
        interval: 250
        running: true
        onTriggered: {
            try {
                const dial = fixture.find(controls, "mediaDeckNavigationDial");
                const stick = fixture.find(controls, "mediaDeckTuningJoystick");
                const track = fixture.find(controls, "mediaDeckTrackSelector");
                fixture.check(dial && stick && track, "Missing production controls");
                fixture.check(dial.interactive && dial.powered && stick.interactive, "MPD cannot use both controls");
                stick.stepped(0, 1);
                fixture.check(host.browseIndex === 1 && host.actions === 1, "MPD cannot browse by joystick");
                host.transportMode = "mpris";
                fixture.check(!dial.interactive && !dial.powered && !stick.interactive && !stick.socketLit,
                              "Empress must turn off both rotary controls");
                fixture.check(fixture.opacityOf(dial) === 1 && fixture.opacityOf(stick) === 1,
                              "Empress must not make rotary hardware transparent");
                fixture.check(fixture.opacityOf(track) === 0.30, "Unrelated browser dimming changed");
                dial.selectionRequested(2, "NOW");
                stick.stepped(0, -1);
                stick.rotated(1);
                stick.selectionRequested();
                fixture.check(host.navigationZone === 0 && host.actions === 1, "Empress browsed via disabled controls");
                host.transportMode = "mpd";
                fixture.check(dial.interactive && dial.powered && stick.interactive, "Returning to MPD did not restore controls");
                controller.busy = true;
                fixture.check(!stick.interactive && fixture.opacityOf(stick) === 1 && dial.interactive,
                              "Busy MPD should stop joystick browsing without fading hardware or disabling the dial");
                console.info("MEDIA_DECK_ROTARY_AVAILABILITY_PASS");
            } catch (error) {
                console.error("MEDIA_DECK_ROTARY_AVAILABILITY_FAIL " + error);
            }
            Qt.quit();
        }
    }
}
