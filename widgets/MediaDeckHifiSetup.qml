import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Dialogs
import Quickshell
import Quickshell.Io
import "../components"
import "../services/media/HifiSetupPolicy.js" as Policy

FocusScope {
    id: setup
    required property var owner
    property bool active: visible
    property string folder: ""
    property var output: null
    signal openedChangedByUser(bool open)
    readonly property bool canStart: active && owner && !!owner.libraryFolder(folder)
        && owner.outputOptions.indexOf(output)!==-1 && !owner.running
    function showSetup() {
        if (!active || !owner) return
        folder=owner.savedFolder
        output=owner.preference.enabled ? owner.savedOutput : owner.suggestedOutput
        popup.open()
        if (!folder && !owner.dedicatedRequested && !suggestLibrary.running)
            suggestLibrary.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/hifi_existing_library.py")])
    }
    onActiveChanged: if (!active) {
        popup.close()
        directory.close()
        suggestLibrary.running=false
    }
    Process {
        id: suggestLibrary
        stdout: StdioCollector {
            onStreamFinished: {
                if (!popup.opened || setup.folder) return
                try { setup.folder=setup.owner.libraryFolder(JSON.parse(text).folder) }
                catch (_) {} // User can still select a folder explicitly.
            }
        }
    }

    ActionButton {
        objectName: "hifi-open-owner-setup"
        anchors.fill: parent
        label: "SETUP"
        available: setup.active && !!setup.owner
        selected: popup.opened
        labelPixelSize: 9
        accentColor: Colors.cyan
        Accessible.name: "Set up dedicated Hi-Fi playback and volume"
        onLeftClicked: popup.opened ? popup.close() : setup.showSetup()
    }
    FolderDialog {
        id: directory
        title: "Choose your local Hi-Fi music folder"
        onAccepted: {
            const chosen=Policy.folderFromUrl(selectedFolder)
            if (chosen) setup.folder=chosen
        }
    }
    Controls.Popup {
        id: popup
        objectName: "hifi-owner-setup-popup"
        x: setup.width-width
        y: -height-6
        width: Math.min(340, Math.max(284, setup.parent.width - 24))
        height: 203
        padding: 8
        focus: true
        onOpened: setup.openedChangedByUser(true)
        onClosed: setup.openedChangedByUser(false)
        closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutsideParent
        background: Rectangle { color: Colors.dark; border.color: Colors.cyan; radius: 3 }
        contentItem: Column {
            spacing: 6
            GohuText { text: "HI-FI // INDEPENDENT LOCAL PLAYER"; color: Colors.cyan; font.pixelSize: 12 }
            GohuText {
                width: parent.width; height: 29; wrapMode: Text.WordWrap
                text: "Choose a local folder and a dedicated output. Nothing starts playing automatically."
                color: Colors.white; font.pixelSize: 10
            }
            Row {
                width: parent.width; height: 27; spacing: 5
                ActionButton {
                    objectName: "hifi-pick-music-folder"
                    width: 87; height: parent.height
                    label: "FOLDER"; labelPixelSize: 9
                    available: !setup.owner?.running
                    onLeftClicked: {
                        if (setup.folder) directory.currentFolder="file://" + setup.folder.split("/").map(encodeURIComponent).join("/")
                        directory.open()
                    }
                }
                GohuText {
                    width: parent.width-92; height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    text: setup.folder || "SELECT MUSIC LIBRARY"
                    elide: Text.ElideMiddle; color: Colors.white; textFormat: Text.PlainText
                    font.pixelSize: 10
                }
            }
            Row {
                width: parent.width; height: 27; spacing: 5
                ApolloMixerOutputPicker {
                    width: 32; height: parent.height
                    active: popup.opened && !setup.owner?.running
                    options: setup.owner ? setup.owner.outputOptions : []
                    currentOutput: setup.output
                    outputPurpose: "Dedicated Hi-Fi output"
                    currentTitle: "SELECTED HI-FI OUTPUT"
                    defaultHint: "THIS DOES NOT CHANGE SYSTEM SOUND"
                    activeLabel: "selected for Hi-Fi"
                    onOutputRequested: node => setup.output=node
                }
                GohuText {
                    width: parent.width-37; height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    text: setup.output ? String(setup.output.description || setup.output.nickname || setup.output.name)
                        : "SELECT OUTPUT"
                    elide: Text.ElideRight; color: Colors.white; textFormat: Text.PlainText
                    font.pixelSize: 10
                }
            }
            GohuText {
                width: parent.width; height: 20
                text: setup.owner?.headline || ""; elide: Text.ElideRight
                textFormat: Text.PlainText; color: Colors.orange; font.pixelSize: 10
            }
            Row {
                width: parent.width; height: 27; spacing: 3
                ActionButton {
                    objectName: "hifi-start-once"
                    width: 68; height: parent.height; label: "START ONCE"; labelPixelSize: 8
                    available: setup.canStart
                    onLeftClicked: setup.owner.startSelection(setup.folder,setup.output,false)
                }
                ActionButton {
                    objectName: "hifi-enable-auto"
                    width: 77; height: parent.height; label: "ENABLE AUTO"; labelPixelSize: 8
                    available: setup.canStart && setup.owner.offerAuto(setup.folder,setup.output)
                    onLeftClicked: setup.owner.startSelection(setup.folder,setup.output,true)
                }
                ActionButton {
                    objectName: "hifi-stop-local-owner"
                    width: 44; height: parent.height; label: "STOP"; labelPixelSize: 8
                    accentColor: Colors.red
                    available: setup.owner?.running === true
                    onLeftClicked: setup.owner.stop()
                }
                ActionButton {
                    objectName: "hifi-use-shared"
                    width: 66; height: parent.height; label: "USE SHARED"; labelPixelSize: 8
                    available: setup.owner && setup.owner.dedicatedRequested && !setup.owner.running
                    onLeftClicked: setup.owner.useShared()
                }
            }
        }
    }
}
