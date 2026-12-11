import QtQuick
import QtQuick.Window
import Quickshell
import qs.components

ShellRoot {
    Window {
        id: lab
        width: 760
        height: 480
        visible: true
        color: Colors.black
        property int stage: 0
        property int attempts: 0
        property int lastReportedStage: -1
        property int semanticRequests: 0
        property int moveRequests: 0
        onStageChanged: console.info("MANAGED_TITLE_NATIVE_PHASE_COMPLETED " + (stage - 1))
        property real standardWidth: 0
        property real standardX: 0
        function find(item, name) {
            if (!item) return null;
            if (item.objectName === name) return item;
            for (const child of item.children || []) {
                const found = find(child, name);
                if (found) return found;
            }
            return null;
        }
        function require(ok, detail) {
            if (!ok) {
                console.error("MANAGED_TITLE_NATIVE_FAIL " + detail);
                clock.stop();
                Qt.quit();
            }
            return ok;
        }
        Component {
            id: artwork
            Item {
                objectName: "fixtureCustomTitle"
                PrismTextGlow { labelItem: label }
                GohuText {
                    id: label
                    anchors.fill: parent
                    text: "PROJECTOR // FIXTURE"
                    color: Colors.white
                    // The disposable runner installs this exact family.
                    // The title slot still exercises the real PrismTextGlow.
                    font.family: "DejaVu Sans"
                    font.bold: true
                    font.pixelSize: 17
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                }
                MouseArea {
                    objectName: "fixtureOwnerGesture"
                    anchors.fill: parent
                    enabled: frame.managedTitleInteractionAvailable
                    // No actual movement or service calls in this fixture.
                }
            }
        }
        Component {
            id: dividerArt
            Rectangle { objectName: "fixtureDividerArt"; color: Colors.cyan }
        }
        Component {
            id: badgeArt
            Rectangle {
                objectName: "fixtureAccessory"
                color: Colors.black
                border.color: Colors.white
            }
        }
        WindowPanelFrame {
            id: frame
            width: 560
            height: 400
            managed: true
            glowVisible: false
            widgetName: "TITLE FIXTURE"
            positionSupported: true
            geometryOutputName: "FIXTURE"
            geometryOutput: ({x:0,y:0,width:1000,height:800})
            geometryArea: geometryOutput
            geometryFootprint: ({width:frame.width,height:frame.height})
            onManagedPresetRequested: (output, horizontal, vertical) => {
                if (output !== "FIXTURE" || horizontal !== 0.5 || vertical !== 1)
                    lab.require(false, "semantic preset payload");
                lab.semanticRequests++;
            }
            onManagedPositionRequested: (output, x, y) => { lab.moveRequests++; }
        }
        Timer {
            id: clock
            interval: 100
            repeat: true
            running: true
            onTriggered: {
                if (++lab.attempts > 60) {
                    lab.require(false,"bounded initialization at phase " + lab.stage);
                    return;
                }
                if (lab.lastReportedStage !== lab.stage) {
                    lab.lastReportedStage = lab.stage;
                    console.info("MANAGED_TITLE_NATIVE_PHASE_BEGIN " + lab.stage);
                }
                try {
                const chrome = frame.managedChrome.item;
                const ordinary = lab.find(chrome,"managedDefaultHeading");
                const slot = lab.find(chrome,"managedTitleSlot");
                if (!ordinary || !slot) return;
                const gesture = lab.find(slot,"fixtureOwnerGesture");
                if (lab.stage === 0) {
                    if (!lab.require(!slot.active && !slot.item && ordinary.visible
                                     && ordinary.width > 0 && !frame.managedTitleInteractionAvailable,
                                     "legacy heading and no custom instances")) return;
                    lab.standardWidth = ordinary.width;
                    lab.standardX = ordinary.x;
                    console.info("MANAGED_TITLE_NATIVE_LOAD_BEGIN");
                    frame.managedHeaderTitle = artwork;
                    console.info("MANAGED_TITLE_NATIVE_LOAD_RETURNED");
                    lab.stage++;
                } else if (lab.stage === 1) {
                    if (!gesture || slot.status !== Loader.Ready) return;
                    if (!lab.require(slot.visible && !ordinary.visible && slot.clip
                                     && slot.x === lab.standardX && slot.width === lab.standardWidth
                                     && slot.item.width === slot.width && gesture.enabled,
                                     "replacement occupies exactly existing title allocation")) return;
                    frame.positionLocked = true;
                    lab.stage++;
                } else if (lab.stage === 2) {
                    if (!lab.require(!gesture.enabled,"position lock disables owner gesture")) return;
                    frame.positionLocked = false;
                    console.info("MANAGED_TITLE_NATIVE_TESSERACT_BEGIN");
                    chrome.tesseractOpen = true;
                    console.info("MANAGED_TITLE_NATIVE_TESSERACT_RETURNED");
                    lab.stage++;
                } else if (lab.stage === 3) {
                    if (!lab.require(!gesture.enabled,"Tesseract disables owner gesture")) return;
                    chrome.dismissMenus();
                    console.info("MANAGED_TITLE_NATIVE_PRISM_BEGIN");
                    chrome.prismOpen = true;
                    console.info("MANAGED_TITLE_NATIVE_PRISM_RETURNED");
                    lab.stage++;
                } else if (lab.stage === 4) {
                    if (!lab.require(!gesture.enabled,"Prism disables owner gesture")) return;
                    chrome.dismissMenus();
                    frame.width = 300;
                    lab.stage++;
                } else if (lab.stage === 5) {
                    if (!lab.require(slot.width === ordinary.width && slot.width < lab.standardWidth
                                     && slot.item.width === slot.width && gesture.enabled,
                                     "responsive allocation and gesture recovery")) return;
                    frame.geometryReady = false;
                    lab.stage++;
                } else if (lab.stage === 6) {
                    if (!lab.require(!gesture.enabled,"unready geometry disables gesture")) return;
                    frame.geometryReady = true;
                    frame.visible = false;
                    lab.stage++;
                } else if (lab.stage === 7) {
                    if (!lab.require(!frame.managedTitleInteractionAvailable,"closed frame denies gesture")) return;
                    frame.visible = true;
                    frame.width = 560;
                    frame.managedHeaderTitle = null;
                    lab.stage++;
                } else if (lab.stage === 8) {
                    if (!lab.require(!slot.active && !slot.item && ordinary.visible
                                     && ordinary.width === lab.standardWidth
                                     && ordinary.x === lab.standardX && !frame.managedTitleInteractionAvailable,
                                     "custom release restores original heading")) return;
                    frame.managedHeaderTitle = artwork;
                    frame.managedHeaderTitleReserve = 64;
                    frame.managedHeaderAccessory = badgeArt;
                    frame.reloadSupported = true;
                    frame.reloadAvailable = false;
                    frame.width = 560;
                    lab.stage++;
                } else if (lab.stage === 9) {
                    const accessory = lab.find(chrome,"managedHeaderAccessory");
                    const soul = lab.find(chrome,"managedHeaderSoul");
                    const prism = lab.find(chrome,"managedHeaderPrism");
                    if (!accessory || !accessory.item || !gesture) return;
                    if (!lab.require(frame.managedHeaderMinimumFits && slot.width >= 64
                                     && soul.visible && prism.visible && accessory.width === 94
                                     && soul.width === 32 && prism.width === 34,
                                     "wide responsive layout preserves artwork widths")) return;
                    chrome.prismOpen = true;
                    frame.width = 225;
                    lab.stage++;
                } else if (lab.stage === 10) {
                    const accessory = lab.find(chrome,"managedHeaderAccessory");
                    const soul = lab.find(chrome,"managedHeaderSoul");
                    const prism = lab.find(chrome,"managedHeaderPrism");
                    if (!lab.require(frame.managedHeaderMinimumFits && slot.width >= 64
                                     && !soul.visible && !prism.visible && !chrome.prismOpen
                                     && !accessory.active && gesture.enabled,
                                     "narrow layout dismisses contextual pair and reserves title")) return;
                    frame.width = 160;
                    lab.stage++;
                } else if (lab.stage === 11) {
                    if (!lab.require(!frame.managedHeaderMinimumFits && !gesture.enabled,
                                     "insufficient width explicitly denies drag")) return;
                    frame.width = 560;
                    lab.stage++;
                } else if (lab.stage === 12) {
                    const accessory = lab.find(chrome,"managedHeaderAccessory");
                    if (!accessory || !accessory.item) return;
                    if (!lab.require(frame.managedHeaderMinimumFits && slot.width >= 64
                                     && gesture.enabled && accessory.width === 94,
                                     "widening restores title and accessory")) return;
                    if (!lab.require(frame.managedBodyTop === 63
                                     && !frame.managedManagementOpen
                                     && frame.requestPreset(0.5,1) && lab.moveRequests === 1,
                                     "default geometry and legacy coordinate request")) return;
                    frame.managedHeaderGap = 4;
                    frame.managedHeaderTop = 11;
                    frame.managedDividerTopGap = 11;
                    frame.managedBodyGap = 8;
                    frame.managedPopupCompactTop = 62;
                    frame.managedPopupExpandedTop = 6;
                    frame.managedDividerDecoration = dividerArt;
                    frame.managedSemanticPresets = true;
                    lab.stage++;
                } else if (lab.stage === 13) {
                    const decoration = lab.find(chrome,"managedDividerDecoration");
                    if (!lab.require(frame.managedBodyTop === 65 && decoration && decoration.item
                                     && decoration.item.width === decoration.width
                                     && !frame.requestPreset(0.5,1) && lab.semanticRequests === 0,
                                     "specialized header geometry and closed preset denial")) return;
                    chrome.tesseractOpen = true;
                    lab.stage++;
                } else if (lab.stage === 14) {
                    if (!lab.require(frame.managedManagementOpen && frame.managedManagementOwnerActive
                                     && frame.requestPreset(0.5,1) && lab.semanticRequests === 1
                                     && lab.moveRequests === 1,
                                     "semantic preset emitted once without coordinate move")) return;
                    chrome.dismissMenus();
                    lab.stage++;
                } else if (lab.stage === 15) {
                    if (!lab.require(!frame.managedManagementOpen && !frame.managedManagementOwnerActive
                                     && !frame.requestPreset(0.5,1) && lab.semanticRequests === 1,
                                     "menu close revokes preset authority")) return;
                    console.info("MANAGED_TITLE_NATIVE_PHASE_COMPLETED 15");
                    console.info("MANAGED_TITLE_NATIVE_PASS");
                    clock.stop();
                    Qt.quit();
                }
                } catch (error) {
                    lab.require(false, "phase " + lab.stage + " exception: " + String(error));
                }
            }
        }
    }
}
