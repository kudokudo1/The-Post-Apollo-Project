import QtQuick
import QtQuick.Window
import Quickshell
import "components" as Shared
ShellRoot {
    id: fixture
    property int activations: 0
    property int selections: 0
    property bool selectedTop: true
    Window {
        width: 500; height: 180; visible: true
        Row {
            spacing: 8
            Shared.DeckButton {
                id: read
                buttonText: "READ"
                onTriggered: fixture.activations++
            }
            Shared.DeckButton {
                id: stop
                uiScale: 0.75
                accessibleLabel: "Stop"
                artwork: Shared.MediaTransportGlyph { anchors.fill: parent; symbol: "stop" }
            }
            Shared.VerticalRockerSwitch {
                id: rocker
                topActive: fixture.selectedTop
                topArtwork: Shared.MediaTransportGlyph { anchors.fill: parent; symbol: "rewind" }
                bottomArtwork: Shared.MediaTransportGlyph { anchors.fill: parent; symbol: "forward" }
                onSelectionRequested: top => { fixture.selections++; fixture.selectedTop=top; }
            }
        }
    }
    Timer {
        interval: 200; running: true
        onTriggered: {
            try {
                if (read.width!==84 || read.height!==62 || stop.width!==63 || stop.height!==46.5
                    || rocker.width!==44 || rocker.height!==88 || !rocker.topActive)
                    throw Error("original scaled geometry");
                if (fixture.activations!==0 || fixture.selections!==0) throw Error("unexpected initial activation");
                read.triggered();
                rocker.selectionRequested(false);
                if (fixture.activations!==1 || fixture.selections!==1 || rocker.topActive)
                    throw Error("host signal and bound selection");
                fixture.selectedTop=true;
                read.available=false;
                if (read.pressed || !rocker.topActive) throw Error("availability or selection");
                console.info("CRT_HARDWARE_COMPONENTS_PASS");
                Qt.quit();
            } catch(e) {console.error("CRT_HARDWARE_COMPONENTS_FAIL "+e.message);Qt.exit(1);}
        }
    }
}
