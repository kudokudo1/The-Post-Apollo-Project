pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Shared explicit live-session controller; never applies on startup.
Scope {
    id: settings
    readonly property var themes: ["system", "soul"]
    readonly property var sizes: [24, 32, 48, 64, 96]
    property string theme: "soul"
    property int cursorSize: 48
    property bool animationEnabled: true
    property int intensity: 75
    property bool busy: false
    property bool returned: false
    property bool runtimeAvailable: false
    property bool recovery: false
    property bool persistent: false
    property bool canRestore: false
    property bool canApply: false
    property var observation: null
    property string status: "READING CURSOR ON OPEN"
    readonly property string liveLabel: observation ? (observation.current.name === null ? "SYSTEM DEFAULT" : observation.current.name) + " // " + observation.current.size + " PX" : "UNKNOWN"
    function selectTheme(value) {
        if (busy || themes.indexOf(value) < 0) return false;
        theme = value;
        return true;
    }
    function selectSize(value) {
        if (busy || sizes.indexOf(value) < 0) return false;
        cursorSize = value;
        return true;
    }
    function setAnimation(value) {
        if (busy || typeof value !== "boolean") return false;
        animationEnabled = value;
        return true;
    }
    function setIntensity(value) {
        // C4 uses the accepted fixed 75% package; no fake dynamic control.
        return !busy && value === 75;
    }
    function resetDraft() {
        if (busy) return;
        theme = "soul";
        cursorSize = 48;
        animationEnabled = true;
        intensity = 75;
    }
    function launch(action, args) {
        if (busy) return false;
        busy = true;
        returned = false;
        observation = null;
        runtimeAvailable = false;
        canApply = false;
        canRestore = false;
        status = action === "apply" ? "INSTALLING CURSOR PACKAGE // THEN LIVE APPLY"
                 : action === "restore" ? "RESTORING ORIGINAL CURSOR"
                 : "READING LIVE CURSOR MANAGER";
        worker.exec(["python3", "-B", "-I", Quickshell.shellPath("services/input/SwayCursorControl.py"), action].concat(args));
        return true;
    }
    function inspect() {
        if (busy) return false;
        return launch("inspect", []);
    }
    function applySelection() {
        if (busy || !observation || !runtimeAvailable || !canApply) return false;
        return launch("apply", [JSON.stringify(observation), String(cursorSize),
                                animationEnabled ? "on" : "off"]);
    }
    function togglePersistence() {
        if (busy || !observation || !runtimeAvailable || (!persistent && !canRestore)) return false;
        return launch(persistent ? "forget" : "remember", [JSON.stringify(observation)]);
    }
    function restoreOriginal() {
        if (busy || !observation || !runtimeAvailable || !canRestore) return false;
        return launch("restore", [JSON.stringify(observation)]);
    }
    function accept(raw) {
        returned = true;
        let reply;
        try { reply = JSON.parse(String(raw)); }
        catch (_) { status = "INVALID REPLY // RETRY READBACK"; return; }
        if (!reply || ["observed", "applied", "restored"].indexOf(reply.status) < 0
                || !reply.current || (reply.current.name !== null && typeof reply.current.name !== "string")
                || !Number.isInteger(reply.current.size) || !Array.isArray(reply.session)) {
            status = "NOT VERIFIED // " + String(reply && reply.code || "UNKNOWN");
            return;
        }
        observation = {current: reply.current, session: reply.session};
        runtimeAvailable = true;
        recovery = reply.recovery === true;
        persistent = reply.persistent === true;
        canApply = reply.can_apply === true;
        canRestore = reply.can_restore === true;
        status = reply.status === "applied" ? "SOUL MANAGER VERIFIED // CHECK ACTUAL POINTER"
               : reply.status === "restored" ? "ORIGINAL MANAGER RESTORED"
               : reply.recovery_retirable === true && canApply ? "READY TO APPLY // PREVIOUS SESSION ENDED"
               : recovery && !canRestore ? "RECOVERY CONFLICT // DO NOT OVERWRITE"
               : canRestore ? "ORIGINAL CURSOR AVAILABLE"
               : canApply ? "READY TO APPLY"
               : "OBSERVED // CURSOR BUNDLE OR SAFE BASELINE UNAVAILABLE";
    }
    Process {
        id: worker
        running: false
        stdout: StdioCollector {
            onStreamFinished: settings.accept(this.text)
        }
        onExited: function(code, exitStatus) {
            settings.busy = false;
            if (code !== 0 || !settings.returned) {
                settings.observation = null;
                settings.runtimeAvailable = false;
                settings.canApply = false;
                settings.canRestore = false;
                if (!settings.returned) settings.status = "COMMAND FAILED // INSPECT AGAIN";
            }
        }
    }
}
