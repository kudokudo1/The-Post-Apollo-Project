import QtQuick
import QtQuick.Dialogs
import Quickshell
import Quickshell.Io
import "../components"
import "../services/media/HifiSetupPolicy.js" as Policy

Column {
    id: rail
    required property var owner
    required property var material
    property bool active: visible
    property string folder: ""
    property var selectedOutput: null
    readonly property var output: selectedOutput || (owner?.preference.enabled ? owner.savedOutput : owner?.suggestedOutput)
    property bool attempted: false
    property int generation: 0
    property int requestedGeneration: -1
    property bool launchAfterDiscovery: false
    spacing: 4
    function activateLibrary() {
        if (!active || !owner || attempted || owner.dedicatedRequested || !owner.preferenceReady ||
            owner.preference.shared || owner.running || owner.autoAttempted || discover.running) return
        attempted=true
        requestedGeneration=generation
        discover.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/hifi_existing_library.py"),"--auto"])
    }
    function acceptDiscovery(result) {
        if (!active || !owner) return
        if (!folder) folder=owner.libraryFolder(result.folder)
        if (launchAfterDiscovery) {
            launchAfterDiscovery=false
            if (folder && output) owner.startSelection(folder,output,false)
            else owner.failure="SELECT HI-FI FOLDER AND OUTPUT"
        } else if (result.sharedStopped && !selectedOutput && !owner.preference.shared && !owner.dedicatedRequested) {
            owner.startFromLibrary(folder)
        }
    }
    function startOnce() {
        if (!active || !owner || owner.running || !output) return
        if (folder || owner.savedFolder) { owner.startSelection(folder || owner.savedFolder,output,false); return }
        launchAfterDiscovery=true
        if (!discover.running) {
            requestedGeneration=generation
            discover.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/hifi_existing_library.py")])
        }
    }
    onActiveChanged: if (!active) {
        ++generation
        attempted=false
        launchAfterDiscovery=false
        directory.close()
        discover.running=false
    }
    Process {
        id: discover
        stdout: StdioCollector {
            onStreamFinished: {
                let result={}
                try { result=JSON.parse(text) } catch (_) {}
                if (rail.requestedGeneration===rail.generation) rail.acceptDiscovery(result)
            }
        }
    }
    FolderDialog {
        id: directory
        title: "Choose your local Hi-Fi music folder"
        onAccepted: {
            const chosen=Policy.folderFromUrl(selectedFolder)
            if (chosen) rail.folder=chosen
        }
    }
    ApolloMixerOutputPicker {
        objectName: "mediaDeckHifiOutput"
        width: rail.width
        height: 24
        active: rail.active && !rail.owner?.running
        options: rail.owner ? rail.owner.outputOptions : []
        currentOutput: rail.output
        alignPopupRight: true
        outputPurpose: "Dedicated Hi-Fi output"
        currentTitle: "SELECTED HI-FI OUTPUT"
        defaultHint: "THIS DOES NOT CHANGE SYSTEM SOUND"
        activeLabel: "selected for Hi-Fi"
        onOutputRequested: node => rail.selectedOutput=node
    }
    ActionButton {
        objectName: "hifi-start-once"
        width: rail.width
        height: 24
        label: "START ONCE"
        labelPixelSize: 10
        idleFillColor: rail.material.base
        idleBorderColor: rail.material.edge
        plasticMaterial: rail.material
        moldedInkStates: true
        available: rail.active && !!rail.output && !rail.owner?.running
        onTriggered: rail.startOnce()
    }
    ActionButton {
        objectName: "hifi-select-folder"
        width: rail.width
        height: 24
        label: "FOLDER"
        labelPixelSize: 10
        idleFillColor: rail.material.base
        idleBorderColor: rail.material.edge
        plasticMaterial: rail.material
        moldedInkStates: true
        available: rail.active && !rail.owner?.running
        onTriggered: directory.open()
    }
}
