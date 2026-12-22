import QtQuick
import QtTest
import Quickshell
import "widgets"
Scope {
    FloatingWindow {
        implicitWidth: 400; implicitHeight: 200; visible: true
        Item {
            id: scene
            anchors.fill: parent
            property int neighbourClicks: 0
            property int detachedStarts: 0
            TestEvent { id: pointer }
            MouseArea {
                x: 50; y: 30; width: 35; height: 40
                onClicked: scene.neighbourClicks++
            }
            MediaDeckNameplateGrip {
                id: detached
                moduleName: "Optical"
                attached: false
                x: 240; y: 30; width: 38; height: 15
                onPressed: scene.detachedStarts++
            }
            SidecarTelescopingGrip {
                id: lower
                moduleName: "PX-1"
                x: 105 - side; y: 30 + travel
                width: 12; height: 32
                showGripArt: false
                sideDirection: -1; sideLimit: 32; travelLimit: 36
            }
            MediaDeckConnectedSideGrip {
                id: sidecar
                moduleName: "PX-6"
                x: 155 + side; y: 95; width: 34; height: 16
                surfaceReserved: true; outputRoom: 40; stockGap: 8; slideProgress: 1
                visible: extraRoom > 0
                enabled: visible
            }
            MediaDeckConnectedSideGrip {
                id: constrained
                moduleName: "PX-7"
                x: 50; y: 30; width: 34; height: 16
                surfaceReserved: true; outputRoom: 0; stockGap: 8; slideProgress: 1
                visible: extraRoom > 0
                enabled: visible
            }
            function require(ok, detail) { if (!ok) throw Error(detail); }
            Timer {
                running: true; interval: 350
                onTriggered: {
                    pointer.mouseClick(scene, 56, 36, Qt.LeftButton, Qt.NoModifier, 0);
                    scene.require(scene.neighbourClicks===1 && constrained.side===0,
                        "zero room must leave the neighbour clickable");
                    pointer.mouseClick(scene, 110, 42, Qt.RightButton, Qt.NoModifier, 0);
                    scene.require(lower.side===0&&lower.travel===0, "right click cannot move a module");
                    pointer.mousePress(scene, 110, 42, Qt.LeftButton, Qt.NoModifier, 0);
                    scene.require(lower.pressed&&lower.cursorShape===Qt.ClosedHandCursor, "title owns grab");
                    pointer.mouseMove(scene, 87, 67, 12, Qt.LeftButton, Qt.NoModifier);
                    pointer.mouseRelease(scene, 87, 67, Qt.LeftButton, Qt.NoModifier, 0);
                    scene.require(lower.side===23&&lower.travel===25, "lower stays on bounded two-axis rail");
                    pointer.mousePress(scene, 160, 100, Qt.LeftButton, Qt.NoModifier, 0);
                    pointer.mouseMove(scene, 190, 125, 12, Qt.LeftButton, Qt.NoModifier);
                    pointer.mouseRelease(scene, 190, 125, Qt.LeftButton, Qt.NoModifier, 0);
                    scene.require(sidecar.side===30 && sidecar.travel===0 && sidecar.effectiveGap===38,
                        "upper name preserves side-only axis");
                    pointer.mouseClick(scene, 244, 35, Qt.LeftButton, Qt.NoModifier, 0);
                    pointer.mouseClick(scene, 280, 35, Qt.LeftButton, Qt.NoModifier, 0);
                    scene.require(scene.detachedStarts===1, "detached exact name hit");
                    console.log("NAMEPLATE_GRIP_OFFSCREEN_PASS"); Qt.quit();
                }
            }
        }
    }
}
