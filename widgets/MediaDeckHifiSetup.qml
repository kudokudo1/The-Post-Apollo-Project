import QtQuick
import Quickshell
import Quickshell.Io
import "../components"
import "../services/media/HifiSetupPolicy.js" as Policy

Column {
    id: rail
    required property var owner
    required property var material
    property bool active: visible
    property bool managedMode: false
    property bool outputView: false
    property bool fallbackOutputLauncher: false
    readonly property bool outputChoiceAvailable: active && !!owner && !owner.running
    readonly property var outputOptions: owner?.outputOptions || []
    signal outputMenuRequested()
    function outputName(node) {
        return node ? String(node.nickname || node.description || node.name || "Output device") : "NONE";
    }
    function canRequestOutput(node) {
        return outputChoiceAvailable && !!node && node.ready && !!node.audio
            && node !== output && outputOptions.indexOf(node) >= 0;
    }
    function requestOutput(node) {
        if (!canRequestOutput(node)) return false;
        selectedOutput = node;
        return true;
    }
    property string folder: ""
    property var selectedOutput: null
    readonly property var output: selectedOutput || (owner?.preference.enabled ? owner.savedOutput : owner?.suggestedOutput)
    property bool attempted: false
    property int generation: 0
    property int requestedGeneration: -1
    property bool launchAfterDiscovery: false
    property int pickerGeneration: -1
    property var pickerOwner: null
    property bool pickerPending: false
    property bool pickerOutputDone: false
    property bool pickerExited: false
    property bool pickerSuccess: false
    property string pickerResult: ""
    signal folderSelected(string path)
    spacing: 4
    function chooseFolder() {
        if (!active || !owner || owner.running || pickerPending || folderPicker.running) return
        pickerPending=true
        pickerGeneration=generation
        pickerOwner=owner
        pickerOutputDone=false
        pickerExited=false
        pickerSuccess=false
        pickerResult=""
        folderPicker.exec(["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/media/hifi_choose_directory.py"),
                           folder || owner.savedFolder || ""])
    }
    function finishFolderPicker() {
        if (!pickerPending || !pickerOutputDone || !pickerExited) return
        const current=active && owner && owner===pickerOwner && !owner.running && pickerGeneration===generation
        pickerPending=false
        pickerOwner=null
        if (current && pickerSuccess) {
            try {
                const response=JSON.parse(pickerResult)
                const selected=Policy.cleanFolder(response.folder)
                if (response.version===1 && Object.keys(response).length===2 && selected) {
                    folder=selected
                    if (owner.failure==="HI-FI FOLDER PICKER UNAVAILABLE") owner.failure=""
                    folderSelected(selected)
                }
            } catch (_) {}
        }
        pickerResult=""
    }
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
        } else if (!managedMode && result.sharedStopped && !selectedOutput && !owner.preference.shared && !owner.dedicatedRequested) {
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
        folderPicker.running=false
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
    Process {
        id: folderPicker
        stdout: StdioCollector {
            onStreamFinished: {
                rail.pickerResult=text.length <= 16000 ? text : ""
                rail.pickerOutputDone=true
                rail.finishFolderPicker()
            }
        }
        onExited: function(code,status) {
            const current=rail.active && rail.owner && rail.owner===rail.pickerOwner && !rail.owner.running
                && rail.pickerGeneration===rail.generation
            if (current && status===0 && code===69)
                rail.owner.failure="HI-FI FOLDER PICKER UNAVAILABLE"
            rail.pickerSuccess=status===0 && code===0
            rail.pickerExited=true
            rail.finishFolderPicker()
        }
    }
    ActionButton {
        objectName: "mediaDeckHifiOutput"
        visible: rail.fallbackOutputLauncher && !rail.outputView
        width: rail.width
        height: 24
        label: "OUT"
        labelPixelSize: 11
        available: visible && rail.outputChoiceAvailable
        idleFillColor: rail.material.base
        idleBorderColor: rail.material.edge
        plasticMaterial: rail.material
        moldedInkStates: true
        Accessible.name: "Choose dedicated Hi-Fi output"
        onLeftClicked: rail.outputMenuRequested()
    }
    ActionButton {
        objectName: "hifi-start-once"
        visible: !rail.outputView && !rail.managedMode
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
        objectName: "hifi-radio-next-start"
        visible: !rail.outputView && !rail.managedMode
        width: rail.width
        height: 24
        label: rail.owner?.guardedRadioForced ? "RADIO // FORCED"
            : rail.owner?.guardedRadioDesired ? "NEXT: RADIO OWN" : "NEXT: RADIO SHARED"
        labelPixelSize: 9
        idleFillColor: rail.material.base
        idleBorderColor: rail.material.edge
        plasticMaterial: rail.material
        moldedInkStates: true
        available: rail.active && rail.owner?.canSetGuardedRadio === true
        Accessible.name: "Change Hi-Fi radio route on the next local player start"
        onTriggered: if (available) rail.owner.setGuardedRadio(!rail.owner.guardedRadioDesired)
    }
    ActionButton {
        objectName: "hifi-select-folder"
        visible: !rail.outputView
        width: rail.width
        height: 24
        label: "FOLDER"
        labelPixelSize: 10
        idleFillColor: rail.material.base
        idleBorderColor: rail.material.edge
        plasticMaterial: rail.material
        moldedInkStates: true
        available: rail.active && !rail.owner?.running && !rail.pickerPending && !folderPicker.running
        onTriggered: rail.chooseFolder()
    }
}
