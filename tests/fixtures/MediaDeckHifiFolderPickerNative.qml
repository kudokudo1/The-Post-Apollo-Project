// Mounted Hi-Fi folder button fixture. Run with an isolated picker child.
import QtQuick
import Quickshell
import "widgets"
import "components"

ShellRoot {
    id: root
    property int stage: 0
    // Time out a stalled transition, not a fixture that keeps progressing
    // through native process launches and compositor startup on a busy host.
    onStageChanged: deadline.restart()
    property string initial: Quickshell.env("HIFI_PICKER_INITIAL")
    property string selected: Quickshell.env("HIFI_PICKER_SELECTED")
    property string lastError: ""
    property int calls: 0
    QtObject {
        id:fixturePicker
        property var lease:null
        property int count:0
        function ownsGeneralPicker(owner){return !!lease&&lease.owner===owner}
        function cancelGeneralPick(owner,notify=true){if(!ownsGeneralPicker(owner))return false;const q=lease;lease=null;if(notify)q.canceled();return true;}
        function beginGeneralPick(owner,spec,accepted,canceled){
            if(lease||spec.mode!=="directory")return false;
            const n=++count,q={owner,accepted,canceled};lease=q;
            const path=n<=2?root.selected:root.initial;
            const uri="file://"+path.split("/").map(encodeURIComponent).join("/");
            Qt.callLater(()=>{if(lease===q){lease=null;q.accepted([uri]);}});
            return true;
        }
    }
    Component.onCompleted:CredenzaFilePicker.endpoint=fixturePicker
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
        if (!deck.libraryFoldersOpen) button.leftClicked(null);
        const change = deck.libraryFolderRows.findIndex(row => row.kind === "choose");
        return change >= 0 && deck.highlightLibraryFolder(change) && deck.openLibraryFolderRow();
    }
    function check(ok,message) {
        if (!ok) { console.error("HIFI_FOLDER_FAIL",stage,message); Qt.exit(1) }
        return ok
    }
    Timer { id: deadline; interval: 11000; running: true; onTriggered: root.check(false,"no progress waiting for this lifecycle step") }
    Timer {
        id: probe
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
                button.leftClicked(null)
                if (!root.check(deck.libraryFoldersOpen && !rail.pickerPending,
                    "FOLDER opens the in-deck list, not an external chooser")) return
                root.stage = -1
            } else if (root.stage === -1) {
                const folder = deck.libraryFolderRows.findIndex(row => row.title === "Albums café")
                if (folder < 0) return
                const controls = root.find(deck.contentItem, "mediaDeckBrowserControls")
                if (!root.check(deck.highlightLibraryFolder(folder) && controls.activateFaceKey("A"),
                    "A enters a highlighted directory")) return
                root.stage = -2
            } else if (root.stage === -2) {
                if (!deck.libraryFolderRows.some(row => row.title === "Vol 1")) return
                const controls = root.find(deck.contentItem, "mediaDeckBrowserControls")
                if (!root.check(controls.activateFaceKey("B") && !rail.pickerPending
                    && rail.folder === root.initial && root.calls === 0,
                    "B browses back without changing playback or the selected library")) return
                root.stage = -3
            } else if (root.stage === -3) {
                if (!deck.libraryFolderRows.some(row => row.title === "Albums café")) return
                if (!root.check(root.invokeFolder(button) && rail.pickerPending,
                    "Change Library Folder starts the shared Credenza chooser")) return
                root.invokeFolder(button)
                root.stage = 1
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
                if (!root.check(!deck.libraryFoldersOpen && deck.libraryDirectoryRoot === root.initial,
                    "the accepted chooser finishes at the original root before re-opening")) return
                button.leftClicked(null)
                if (!root.check(deck.libraryFoldersOpen,
                    "Folder opens the returned chooser root")) return
                root.stage = 9
            } else if (root.stage === 9) {
                const folder = deck.libraryFolderRows.findIndex(row => row.title === "Albums café")
                if (folder < 0) return
                if (!root.check(deck.highlightLibraryFolder(folder) && deck.openLibraryFolderRow(),
                    "the selected nested directory is requested")) return
                root.stage = 10
            } else if (root.stage === 10) {
                if (!deck.libraryFolderRows.some(row => row.title === "Vol 1")) return
                const show = deck.libraryFolderRows.findIndex(row => row.kind === "tracks")
                if (!root.check(show >= 0 && deck.highlightLibraryFolder(show) && deck.openLibraryFolderRow()
                    && !deck.libraryFoldersOpen && rail.folder === root.initial + "/Albums café" && root.calls === 0,
                    "Show tracks hands off the exact nested directory without issuing Play")) return
                deck.splitHifiPlayers=false
                if (!root.check(!rail.canChooseFolder, "the playing legacy owner remains protected")) return
                // Qt.quit() is asynchronous. Do not replay the accepted action
                // after its first invocation already closed the browser.
                probe.stop()
                deadline.stop()
                console.info("HIFI_FOLDER_PICKER_MOUNTED_PASS")
                Qt.quit()
            }
        }
    }
}
