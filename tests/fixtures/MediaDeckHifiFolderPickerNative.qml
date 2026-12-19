// Mounted Hi-Fi folder button fixture. Run with an isolated picker child.
import QtQuick
import Quickshell
import "widgets"

ShellRoot {
    id: root
    property int stage: 0
    property string initial: Quickshell.env("HIFI_PICKER_INITIAL")
    property string selected: Quickshell.env("HIFI_PICKER_SELECTED")
    property string lastError: ""
    property int calls: 0
    QtObject {
        id: owner
        property bool running: true
        property bool preferenceReady: false
        property string savedFolder: root.initial
        property var preference: ({enabled:false,shared:false})
        property string failure: ""
        function startSelection() { root.calls++; }
        function startFromLibrary() { root.calls++; }
    }
    MediaDeckW {
        id: deck
        menuOpen: true
        dedicatedSetupOwner: owner
        selectedOutput: Quickshell.screens[0]
    }
    function find(item,name) {
        if (!item) return null
        if (item.objectName===name) return item
        for (const child of item.children || []) {
            const found=find(child,name)
            if (found) return found
        }
        return null
    }
    function invokeFolder(button) {
        button.leftClicked(null);
    }
    function check(ok,message) {
        if (!ok) { console.error("HIFI_FOLDER_FAIL",stage,message); Qt.exit(1) }
        return ok
    }
    Timer { interval: 11000; running: true; onTriggered: root.check(false,"timed out") }
    Timer {
        interval: 80; running: true; repeat: true
        onTriggered: {
            const rail=root.find(deck.contentItem,"mediaDeckHifiSetup")
            const button=root.find(deck.contentItem,"hifi-select-folder")
            if (!rail || !button) return
            if (root.stage===0) {
                if (!button.visible || button.width < 1 || !rail.active) return
                rail.folder=root.initial
                if (!root.check(deck.splitHifiPlayers && owner.running && button.available,
                    "managed Folder stays available without stopping the running owner")) return
                root.invokeFolder(button)
                if (!root.check(rail.pickerPending && !button.available,"FOLDER click starts one child")) return
                root.invokeFolder(button)
                root.stage++
            } else if (root.stage===1 && !rail.pickerPending) {
                if (!root.check(rail.folder===root.initial,"nonzero exit with valid stdout must not be accepted")) return
                root.invokeFolder(button); root.stage++
            } else if (root.stage===2 && !rail.pickerPending) {
                if (!root.check(rail.folder===root.selected,"successful folder with literal whitespace/UTF-8 accepted")) return
                root.invokeFolder(button); root.stage++
            } else if (root.stage===3 && !rail.pickerPending) {
                if (!root.check(rail.folder===root.selected && owner.failure==="HI-FI FOLDER PICKER UNAVAILABLE","missing toolkit leaves folder unchanged")) return
                root.invokeFolder(button); root.stage++
            } else if (root.stage===4 && rail.pickerPending) {
                deck.menuOpen=false
                root.stage++
            } else if (root.stage===5 && !rail.pickerPending) {
                if (!root.check(rail.folder===root.selected && owner.running && root.calls===0,"closing deck invalidates pending picker without stopping playback")) return
                deck.menuOpen=true
                root.stage++
            } else if (root.stage===6 && button.available) {
                root.invokeFolder(button); root.stage++
            } else if (root.stage===7 && !rail.pickerPending) {
                if (!root.check(rail.folder===root.initial && root.calls===0,"can reopen after cancellation and choose")) return
                deck.splitHifiPlayers=false
                if (!root.check(!rail.canChooseFolder, "the playing legacy owner remains protected")) return
                console.info("HIFI_FOLDER_PICKER_MOUNTED_PASS")
                Qt.quit()
            }
        }
    }
}
