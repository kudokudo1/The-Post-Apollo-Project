import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import qs.components

// Both the ordinary frame and the externally parented tray exercise the same
// actual managed chrome, never substitute a popup or a fake loader.
ShellRoot {
    Window {
        id: lab
        visible: true
        width: 1200
        height: 850
        TestEvent { id: pointer }
        WindowPanelFrame {
            id: ordinary
            width: 560
            height: 400
            managed: true
            glowVisible: false
            widgetName: "ORDINARY"
            soulExplanation: "Test explanation"
            prismExplanation: "Test context"
            observationSupported: true
        }
        Item {
            id: tray
            x: 600
            width: 500
            height: 650
        }
        Item {
            id: controls
            x: 600
            y: 700
            width: 500
            height: 40
            property bool localPopupActions: true
        }
        WindowPanelFrame {
            id: external
            y: 430
            width: 560
            height: 400
            managed: true
            glowVisible: false
            widgetName: "TRAY"
            managedContextMenuHost: tray
            managedContextControlsHost: controls
            managedContextBackOwnsClose: true
            soulExplanation: "Tray explanation"
            prismExplanation: "Tray context"
        }
        property int phase: 0
        property var prior: []
        readonly property var names: ["managedSoulInformation", "managedPrismInformation", "tesseractMenu"]
        function find(parent, name) {
            if (!parent) return null;
            if (parent.objectName === name) return parent;
            for (const child of parent.children ?? []) {
                const found = find(child, name);
                if (found) return found;
            }
            return null;
        }
        function pages(parent) { return names.map(name => find(parent, name)); }
        function require(ok, msg) { if (!ok) throw Error(msg); }
        function click(item, button=Qt.LeftButton) {
            require(item?.visible, "missing header");
            pointer.mouseClick(item, item.width/2, item.height/2, button, Qt.NoModifier, 10);
        }
        Timer {
            interval: 160
            running: true
            repeat: true
            onTriggered: try {
                const chrome = ordinary.managedChrome.item;
                const trayChrome = external.managedChrome.item;
                const current = lab.pages(chrome);
                const outside = lab.pages(tray);
                const soul = lab.find(chrome, "managedHeaderSoul");
                const prism = lab.find(chrome, "managedHeaderPrism");
                const cube = lab.find(chrome, "managedHeaderCube");
                if (!chrome || !trayChrome || !soul || !prism || !cube) throw Error("managed chrome missing");
                if (lab.phase === 0) {
                    lab.require(current.every(p => !p) && outside.every(p => !p),
                                "cold parts have already been constructed");
                    lab.require(!ordinary.managedManagementOwnerActive && !ordinary.requestObservation(),
                                "cold owner control must be disabled");
                    lab.click(soul);
                } else if (lab.phase === 1) {
                    lab.require(current[0]?.visible && current[0].parent === chrome && !current[1] && !current[2],
                                "Soul did not load independently via header");
                    lab.prior = [current[0]];
                    lab.click(prism);
                } else if (lab.phase === 2) {
                    lab.require(current[1]?.visible && current[1].parent === chrome && current[0] === lab.prior[0]
                                && !current[0].visible && !current[2], "Prism did not replace Soul");
                    lab.prior = lab.prior.concat(current[1]);
                    lab.click(cube, Qt.MiddleButton);
                } else if (lab.phase === 3) {
                    lab.require(current[2]?.visible && current[2].parent === chrome
                                && ordinary.managedManagementOwnerActive && !current[1].visible,
                                "Tesseract owner controls or geometry absent");
                    lab.prior = lab.prior.concat(current[2]);
                    lab.require(ordinary.dismissMenus(), "Escape path did not dismiss root");
                } else if (lab.phase === 4) {
                    lab.require(current.every((page,i) => page === lab.prior[i])
                                && !current[1].visible && !current[2].visible
                                && !ordinary.managedManagementOwnerActive, "close retired or exposed instance");
                    lab.click(cube, Qt.MiddleButton);
                } else if (lab.phase === 5) {
                    lab.require(current[2] === lab.prior[2] && current[2].visible,
                                "reopen recreated Tesseract");
                    ordinary.visible = false;
                    trayChrome.openTrayTool("soul");
                } else if (lab.phase >= 6 && lab.phase <= 8) {
                    const n = lab.phase - 6;
                    lab.require(outside[n]?.visible && outside[n].parent === tray
                                && trayChrome.currentContextMenu === outside[n]
                                && trayChrome.contextualMenuInputRect.width > 0
                                && outside.filter(p => p?.visible).length === 1,
                                "external root geometry/parent or exclusivity changed");
                    lab.require(outside.slice(n+1).every(p => !p), "external unopened sibling constructed");
                    if (n < 2) trayChrome.openTrayTool(["prism","tesseract"][n]);
                    else trayChrome.closeContextMenus();
                } else if (lab.phase === 9) {
                    lab.require(outside.every(p => p && !p.visible) && trayChrome.contextualMenuInputRect.width === 0
                                && current.every((p,i) => p === lab.prior[i] && !p.visible),
                                "closed context not retained safely");
                    trayChrome.openTrayTool("soul");
                    lab.prior = outside;
                } else if (lab.phase === 10) {
                    lab.require(outside[0] === lab.prior[0] && outside[0].visible, "external reopen recreated Soul");
                    console.info("WIDGET_CHROME_DEMAND_PASS normal and external root, first open, close, retention, owner controls");
                    stop();
                    Qt.quit();
                    return;
                }
                lab.phase++;
            } catch (e) {
                console.error("WIDGET_CHROME_DEMAND_FAIL", lab.phase, String(e));
                stop();
                Qt.exit(1);
            }
        }
    }
}
