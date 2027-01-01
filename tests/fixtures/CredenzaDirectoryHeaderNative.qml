import QtQuick
import Quickshell
import "widgets"

ShellRoot {
    id: harness
    CredenzaW { id: credenza }
    property int stage: 0
    property int ticks: 0
    readonly property string home: Quickshell.env("HOME")
    function find(item, name) {
        if (item.objectName === name) return item;
        for (const child of item.children ?? []) {
            const result = find(child, name);
            if (result) return result;
        }
        return null;
    }
    function require(ok, message) {
        if (!ok) { console.error("CREDENZA_HEADER_FAIL", message); Qt.exit(1); }
        return ok;
    }
    Component.onCompleted: credenza.menuOpen = true
    Timer {
        interval: 200; running: true; repeat: true
        onTriggered: {
            if (++harness.ticks > 70) { harness.require(false, "timeout " + harness.stage); return; }
            const header = harness.find(credenza.contentItem,"credenzaDirectoryHeader");
            if (!header || !header.visible || !header.width) return;
            if (!harness.require(header.text === "CREDENZA // " + credenza.activeDirectory, "actual title bound to active directory")) return;
            const browser=harness.find(credenza.contentItem,"shelfOrdinaryFiles");
            if(!browser||browser.scanning)return;
            if (!harness.require(browser.unifiedBrowser&&credenza.filesView&&browser.currentPath===credenza.activeDirectory,"one active browser and heading"))return;
            if (harness.stage === 0) {
                if (!harness.require(credenza.activeDirectory === harness.home&&credenza.admittedMediaListing,"home pinned receipt")) return;
                credenza.openOrdinaryDirectory(harness.home + "/Documents");
                harness.stage = 1;
            } else if (harness.stage === 1 && credenza.activeDirectory === harness.home + "/Documents") {
                if (!harness.require(!credenza.admittedMediaListing&&browser.history.join("|")===[harness.home,harness.home+"/Documents"].join("|"),"ordinary folder and same navigation history")) return;
                if(!harness.require(browser.selectViewMode(2)&&browser.currentPath===credenza.activeDirectory,"printed view retains directory"))return;
                if(!harness.require(browser.go(browser.history[0],-1),"ordinary back to pinned source"))return;
                harness.stage = 2;
            } else if (harness.stage === 2 && credenza.activeDirectory === harness.home) {
                if(!harness.require(credenza.admittedMediaListing&&browser.viewMode===2&&browser.historyIndex===0,"pinned receipt, persistent view, same history"))return;
                if(!harness.require(browser.go(browser.history[1],1),"forward to exact ordinary directory"))return;
                harness.stage = 3;
            } else if (harness.stage === 3 && credenza.activeDirectory === harness.home + "/Documents") {
                if (!harness.require(header.text.indexOf("/Documents") >= 0&&!credenza.admittedMediaListing&&browser.viewMode===2,"ordinary history and view restored without mode switch")) return;
                console.info("CREDENZA_HEADER_NATIVE_PASS"); Qt.quit();
            }
        }
    }
}
