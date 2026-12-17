// Stage as shell.qml at the root of a disposable Quickshell fixture.
import QtQuick
import Quickshell
import "widgets"

ShellRoot {
    id: fixture
    property int phase: 0
    QtObject {
        id: host
        property string transportMode: "mpris"
        property string catalogSource: "local-mpd"
        property var browseItems: ["fixture", "fixture2"]
        property int browseIndex: 0
        property int navigationZone: 0
        property var highlightedItem: null
        property var nextBrowseCursor: null
        property var tuningGroups: ["ONE", "TWO"]
        property int tuningGroup: 0
        property var plasticMaterial: null
        property int tuneCalls: 0
        function tuneToGroup(index) { tuningGroup = index; tuneCalls++; }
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
            enabled: host.transportMode === "mpd"
            opacity: enabled ? 1 : 0.30
        }
    }
    function find(item,name) {
        if (item.objectName === name) return item;
        for (const child of item.children) {
            const found = find(child,name);
            if (found) return found;
        }
        return null;
    }
    function check(ok,label) {
        if (!ok) throw Error(label);
    }
    Timer {
        interval: 200
        repeat: true
        running: true
        onTriggered: {
            const navigation = fixture.find(controls,"mediaDeckNavigationDial");
            const tuner = fixture.find(controls,"mediaDeckTuningDial");
            try {
                if (phase === 0) {
                    fixture.check(!navigation.interactive && !navigation.powered && !tuner.interactive && !tuner.powered,
                                  "MPRIS dials must be unpowered");
                    navigation.stepIndex(1);
                    tuner.stepIndex(1);
                    navigation.selectionRequested(2,"NOW");
                    tuner.selectionRequested(1,"TWO");
                    fixture.check(host.navigationZone === 0 && host.tuneCalls === 0,"disabled request became an action");
                    host.transportMode = "mpd";
                    navigation.stepIndex(1);
                    tuner.stepIndex(1);
                    phase++;
                    return;
                }
                if (phase === 1 && (navigation.motionActive || tuner.motionActive)) return;
                if (phase === 1) {
                    fixture.check(navigation.powered && tuner.powered && host.navigationZone === 1
                                  && host.tuningGroup === 1 && host.tuneCalls === 1, "enabled behavior changed");
                    host.tuningGroups = ["ONE"];
                    fixture.check(!tuner.interactive && !tuner.powered && navigation.powered,
                                  "single position should power down only its own tuner");
                    navigation.stepIndex(1);
                    controls.enabled = false;
                    phase++;
                    return;
                }
                fixture.check(!navigation.powered && !tuner.powered && host.navigationZone === 1,
                              "disabled transition committed an in-flight option");
                console.warn("MEDIA_DECK_DIAL_POWER_PASS");
            } catch (err) {
                console.error("MEDIA_DECK_DIAL_POWER_FAIL " + err);
            }
            Qt.quit();
        }
    }
}
