import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "HifiSetupPolicy.js" as Policy

Item {
    id: control
    visible: false
    property bool localOpen: false
    property bool librarySelected: true
    // Returning from the passive Weather browser must not auto-start even
    // if a saved Library output exists; explicit setup remains available.
    property bool automaticSetupAllowed: true
    readonly property bool guardedRadioForced: Quickshell.env("POST_APOLLO_HIFI_DECK_GUARDED_RADIO") === "1"
    readonly property bool guardedRadioDesired: preference.guardedRadio === true
    // Custody of an in-flight or running player is fixed by its launch arguments.
    property bool guardedRadioLaunch: false
    readonly property bool guardedRadioRequested: guardedRadioForced || guardedRadioLaunch
    readonly property bool guardedPresetRequested: guardedRadioForced
    readonly property bool canSetGuardedRadio: preferenceReady && !guardedRadioForced && !saveContext.before
    property bool guardedRadioAdvertised: false
    readonly property bool guardedRadioReady: guardedRadioRequested && ready && guardedRadioAdvertised
    property bool setupVisible: false
    property var backend: Pipewire
    property string settingsPath: Quickshell.dataDir + "/hi-fi-dedicated.json"
    property bool preferenceReady: settingsPath === ""
    property var preference: ({version: 1, enabled: false})
    property bool explicitRequested: false
    property bool autoAttempted: false
    property bool canceling: false
    property string phase: "idle"
    property string peer: ""
    property string failure: ""
    property var activeOutput: null
    readonly property bool dedicatedRequested: explicitRequested || preference.enabled
    readonly property bool ready: phase === "ready" && peer !== ""
    readonly property bool running: owner.running
    readonly property var inventory: (localOpen || setupVisible) && backend?.ready && backend.nodes
        ? backend.nodes.values.filter(n => n && n.type === PwNodeType.AudioSink && !n.isStream)
        : []
    readonly property var outputOptions: inventory.filter(n => n.ready && n.audio && !!Policy.outputTuple(n))
    readonly property var suggestedOutput: outputOptions.indexOf(backend?.defaultAudioSink) !== -1
        ? backend.defaultAudioSink : null
    readonly property var savedOutput: {
        if (!preference.enabled) return null
        const match=Policy.match(outputOptions,preference.key)
        return match ? outputOptions.find(node=>Policy.outputTuple(node)?.serial===match.serial) : null
    }
    readonly property string savedFolder: preference.enabled ? String(preference.folder) : ""
    readonly property string headline: phase === "ready" ? "LOCAL OWNER READY // VOLUME CONNECTED"
        : phase === "starting" ? "STARTING LOCAL PLAYER"
        : failure || (dedicatedRequested ? "LOCAL OWNER OFF // SELECT OR START" : "SHARED MPD // INDEPENDENT VOLUME OFF")

    PwObjectTracker { objects: control.backend === Pipewire ? control.inventory : [] }

    function remember(value) {
        if (!preferenceReady) return false
        const before=preference
        preference=value
        if (settingsPath) {
            saveContext.before=before
            settings.setText(JSON.stringify(value)+"\n")
        }
        return true
    }
    QtObject { id: saveContext; property var before: null }
    FileView {
        id: settings
        path: control.settingsPath
        preload: !!control.settingsPath
        watchChanges: false
        atomicWrites: true
        blockWrites: true
        printErrors: false
        onLoaded: {
            try {
                const record=Policy.decode(text())
                if (!record) throw Error("invalid")
                control.preference=record
                control.preferenceReady=true
                control.autoTimerKick()
            } catch (_) { control.failure="SAVED HI-FI SETUP UNREADABLE" }
        }
        onLoadFailed: error => {
            if (error===FileViewError.FileNotFound) control.preferenceReady=true
            else control.failure="COULD NOT READ HI-FI SETUP"
        }
        onSaveFailed: {
            if (saveContext.before) control.preference=saveContext.before
            saveContext.before=null
            control.failure="COULD NOT REMEMBER // SESSION ONLY"
        }
        onSaved: saveContext.before=null
    }
    function setGuardedRadio(desired) {
        if (!canSetGuardedRadio || typeof desired !== "boolean" || desired === guardedRadioDesired)
            return false
        return remember(Object.assign({}, preference, {guardedRadio:desired}))
    }
    function libraryFolder(folder) {
        const clean=Policy.cleanFolder(folder)
        return clean && clean!==Quickshell.env("HOME") ? clean : ""
    }
    function offerAuto(folder, output) {
        const value=Policy.outputTuple(output)
        const current=value ? Policy.match(outputOptions,value.key) : null
        return !!libraryFolder(folder) && !!current && current.serial===value.serial && preferenceReady
    }
    function startSelection(folder, output, auto) {
        const path=libraryFolder(folder)
        const selected=outputOptions.indexOf(output)!==-1 ? Policy.outputTuple(output) : null
        if (!path || !selected || !localOpen || !librarySelected || owner.running)
            return false
        if (auto && !offerAuto(path,output)) {
            failure="CHOOSE A UNIQUE STABLE OUTPUT TO REMEMBER"
            return false
        }
        if (auto)
            remember({version:1,enabled:true,folder:path,key:selected.key,guardedRadio:guardedRadioDesired})
        autoAttempted=true
        return launch(path,selected)
    }
    function startFromLibrary(folder) {
        const output=suggestedOutput
        if (!automaticSetupAllowed || !localOpen || !librarySelected || preference.shared || owner.running || dedicatedRequested || autoAttempted || !offerAuto(folder,output))
            return false
        const selected=Policy.outputTuple(output)
        const path=libraryFolder(folder)
        if (!remember({version:1,enabled:true,folder:path,key:selected.key,guardedRadio:guardedRadioDesired})) return false
        autoAttempted=true
        return launch(path,selected)
    }
    function launch(folder, selected) {
        if (!localOpen || owner.running || !selected) return false
        explicitRequested=true
        peer=""
        failure=""
        canceling=false
        guardedRadioAdvertised=false
        phase="starting"
        activeOutput=selected
        const args=["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/dedicated_hifi_owner.py"),
                    "--run","--music-directory",folder,"--sink-node",selected.name,"--sink-serial",selected.serial]
        guardedRadioLaunch=guardedRadioDesired
        if (guardedRadioRequested) args.push("--guarded-deck-radio")
        owner.exec(args)
        startup.restart()
        return true
    }
    function stop() {
        autoAttempted=true
        startup.stop()
        peer=""
        activeOutput=null
        outputCheck.stop()
        canceling=true
        phase="idle"
        if (owner.running) owner.running=false
    }
    function useShared() {
        if (owner.running) return
        if (!remember({version:1,enabled:false,shared:true,guardedRadio:guardedRadioDesired})) return
        explicitRequested=false
        failure=""
        phase="idle"
    }
    function autoTimerKick() {
        if (automaticSetupAllowed && localOpen && librarySelected && preferenceReady && preference.enabled && !owner.running && !autoAttempted)
            autoDecision.restart()
    }
    onAutomaticSetupAllowedChanged: automaticSetupAllowed ? autoTimerKick() : autoDecision.stop()
    onLibrarySelectedChanged: librarySelected ? autoTimerKick() : autoDecision.stop()
    onLocalOpenChanged: {
        if (localOpen) {
            autoAttempted=false
            autoTimerKick()
            if (ready) outputCheck.restart()
        } else { autoDecision.stop(); outputCheck.stop() }
    }
    onOutputOptionsChanged: {
        autoTimerKick()
        if (localOpen && ready && backend?.ready) outputCheck.restart()
    }
    Timer {
        id: outputCheck
        interval: 480
        onTriggered: {
            if (!control.localOpen || !control.ready || !control.backend?.ready || !control.activeOutput) return
            const active=control.activeOutput
            if (!control.outputOptions.some(node => {
                const candidate=Policy.outputTuple(node)
                return candidate && candidate.name===active.name && candidate.serial===active.serial
            })) {
                control.stop()
                control.failure="DEDICATED OUTPUT LOST // RESELECT"
            }
        }
    }
    Timer {
        id: autoDecision
        interval: 360
        onTriggered: {
            if (!control.automaticSetupAllowed || !control.localOpen || !control.librarySelected || !control.preference.enabled || control.autoAttempted || owner.running)
                return
            const current=Policy.match(control.outputOptions,control.preference.key)
            if (!current) { control.failure="SAVED OUTPUT NOT VERIFIED // RESELECT"; return }
            control.autoAttempted=true
            control.launch(control.preference.folder,current)
        }
    }
    Timer {
        id: startup
        interval: 6500
        onTriggered: {
            control.stop()
            control.failure="LOCAL OWNER TIMED OUT // CHECK OUTPUT AND FOLDER"
        }
    }
    Process {
        id: owner
        stdout: SplitParser {
            onRead: raw => {
                const line=String(raw || "").trim()
                if (control.phase==="starting" && line==="HI-FI DEDICATED OWNER // READY // GUARDED DECK RADIO")
                    control.guardedRadioAdvertised=true
                const match=/^HI-FI OWNER PEER ([1-9][0-9]{0,9}:[1-9][0-9]{0,19})$/.exec(line)
                if (match && Number(match[1].split(":")[0])===Number(owner.processId)
                        && !control.canceling && control.phase==="starting") {
                    control.peer=match[1]
                    control.phase="ready"
                    startup.stop()
                } else if (line.startsWith("HI-FI DEDICATED OWNER // ") && !line.includes("// READY //"))
                    control.failure=line.slice("HI-FI DEDICATED OWNER // ".length,180)
            }
        }
        onExited: {
            startup.stop()
            control.peer=""
            control.guardedRadioAdvertised=false
            control.activeOutput=null
            outputCheck.stop()
            if (!control.canceling && !control.failure)
                control.failure="LOCAL OWNER STOPPED // VERIFY OUTPUT AND FOLDER"
            control.phase="idle"
        }
    }
}
