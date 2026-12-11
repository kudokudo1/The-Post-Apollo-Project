import QtQuick
import QtQuick.Window
import Quickshell
import qs.components

// Each mode runs in a fresh disposable process. No live compositor or
// provider access. The baseline can run the same fixture without DW7d.2.
ShellRoot {
    Window {
        id: lab
        width: 760
        height: 480
        visible: true
        color: Colors.black
        readonly property string probeMode: "FIXTURE_MODE"
        property int phase: 0
        property int attempts: 0
        function find(item, name) {
            if (!item) return null;
            if (item.objectName === name) return item;
            for (const child of item.children || []) {
                const match = find(child, name);
                if (match) return match;
            }
            return null;
        }
        function fail(detail) {
            console.error("PRISM_ISOLATION_FAIL " + probeMode + " " + detail);
            clock.stop();
            Qt.quit();
        }
        function pass() {
            console.info("PRISM_ISOLATION_PASS " + probeMode);
            clock.stop();
            Qt.quit();
        }
        Component {
            id: buttonProbe
            PrismButton { width: 34; height: 32 }
        }
        Component {
            id: popupProbe
            SoulPopup {
                width: 310
                maximumHeight: 400
                compactTop: 63
                naturalHeight: 320
                title: "PRISM // FIXTURE"
                prismContextLabel: "FIXTURE"
                prismContextExplanation: "A bounded native popup test."
            }
        }
        Component {
            id: chromeProbe
            WindowPanelFrame {
                width: 560
                height: 400
                managed: true
                glowVisible: false
                widgetName: "FIXTURE"
                positionSupported: true
                geometryOutputName: "FIXTURE"
                geometryOutput: ({x:0,y:0,width:1000,height:800})
                geometryArea: geometryOutput
                geometryFootprint: ({width:560,height:400})
            }
        }
        Loader {
            id: probe
            sourceComponent: lab.probeMode === "button" ? buttonProbe
                : lab.probeMode === "popup" ? popupProbe : chromeProbe
        }
        Timer {
            id: clock
            interval: 150
            running: true
            repeat: true
            onTriggered: {
                try {
                    if (++lab.attempts > 40) { lab.fail("bounded initialization"); return; }
                    const item = probe.item;
                    if (!item) return;
                    const chrome = lab.probeMode === "managed" || lab.probeMode === "sequence"
                        ? item.managedChrome.item : null;
                    if ((lab.probeMode === "managed" || lab.probeMode === "sequence") && !chrome) return;
                    if (lab.phase === 0) {
                        console.info("PRISM_ISOLATION_BEGIN " + lab.probeMode);
                        if (lab.probeMode === "button") item.selected = true;
                        else if (lab.probeMode === "popup") {
                            item.open = true;
                            item.prismHelpOpen = true;
                        } else if (lab.probeMode === "sequence") chrome.tesseractOpen = true;
                        else chrome.prismOpen = true;
                        console.info("PRISM_ISOLATION_OPEN_RETURNED " + lab.probeMode);
                        lab.phase++;
                    } else if (lab.phase === 1) {
                        if (lab.probeMode === "sequence") {
                            if (!chrome.tesseractOpen) { lab.fail("Tesseract did not open"); return; }
                            chrome.dismissMenus();
                            chrome.prismOpen = true;
                            console.info("PRISM_ISOLATION_TRANSITION_RETURNED " + lab.probeMode);
                        }
                        lab.phase++;
                    } else if (lab.phase === 2) {
                        if (lab.probeMode === "button") {
                            const art = lab.find(item, "prismOpenArtwork");
                            if (!art || art.lastPaintDurationMs < 0) return;
                            if (!item.selected) { lab.fail("selection lost"); return; }
                        } else if (lab.probeMode === "popup") {
                            const help = lab.find(item, "contextualPrismHelp");
                            if (!item.visible || !item.prismHelpOpen || !help || !help.item) {
                                lab.fail("popup help not mounted"); return;
                            }
                        } else {
                            if (!chrome.prismOpen || chrome.tesseractOpen) {
                                lab.fail("managed menu state incorrect"); return;
                            }
                            const help = lab.findActiveHelp(chrome);
                            if (!help) { lab.fail("managed popup help not mounted"); return; }
                        }
                        console.info("PRISM_ISOLATION_OPEN_RENDERED " + lab.probeMode);
                        if (lab.probeMode === "button") item.selected = false;
                        else if (lab.probeMode === "popup") item.open = false;
                        else chrome.dismissMenus();
                        lab.phase++;
                    } else if (lab.phase === 3) {
                        if ((lab.probeMode === "button" && item.selected)
                            || (lab.probeMode === "popup" && item.visible)
                            || (chrome && chrome.prismOpen)) {
                            lab.fail("close did not settle"); return;
                        }
                        lab.pass();
                    }
                } catch (error) { lab.fail(String(error)); }
            }
        }
        function findActiveHelp(item) {
            if (!item) return null;
            if (item.objectName === "contextualPrismHelp" && item.visible && item.item) return item;
            for (const child of item.children || []) {
                const match = findActiveHelp(child);
                if (match) return match;
            }
            return null;
        }
    }
}
