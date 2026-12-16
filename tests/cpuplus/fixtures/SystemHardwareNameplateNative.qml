import QtQuick
import QtQuick.Window
import Quickshell
import "widgets/appcontrol"
import "services/system"

ShellRoot {
    id: smoke
    readonly property bool armed: Quickshell.env("POST_APOLLO_HARDWARE_NAMEPLATES") === "CI_DISPOSABLE_ONLY"
    property int phase: 0
    property int ticks: 0
    property string subject: "system:disk:sda"
    property bool open: true
    property bool done: false
    function check(ok, label) {
        if (!ok) {
            done = true;
            console.error("HARDWARE_NAMEPLATES_NATIVE_FAIL // " + label);
            Qt.quit();
        }
        return ok;
    }
    function find(item, name) {
        if (!item) return null;
        if (item.objectName === name) return item;
        for (const child of item.children || []) {
            const found = find(child, name);
            if (found) return found;
        }
        return null;
    }
    function hasVisibleText(item, text) {
        if (!item || !item.visible) return false;
        if (typeof item.text === "string" && item.text.includes(text)) return true;
        for (const child of item.children || [])
            if (hasVisibleText(child, text)) return true;
        return false;
    }
    SystemHardwareNameplates {
        id: inventory
        demanded: smoke.phase > 0
        systemRows: [{id:"system:disk:sda"},{id:"system:disk:sdb"},{id:"system:memory"}]
    }
    Window {
        visible: smoke.armed
        width: 310
        height: 250
        SystemHardwareNameplate {
            id: pane
            subjectKey: smoke.subject
            identity: smoke.phase === 7 ? null : inventory.recordFor(subjectKey)
            exposed: smoke.open
        }
    }
    Timer {
        interval: 80
        repeat: true
        running: smoke.armed && !smoke.done
        onTriggered: {
            if (++smoke.ticks > 65) { smoke.check(false,"timeout"); return; }
            const serial = smoke.find(pane,"systemHardwareSerialLabel");
            const reveal = smoke.find(pane,"systemHardwareSerialReveal");
            if (!serial || !reveal) return;
            if (smoke.phase === 0) {
                if (!smoke.check(!inventory.busy && !inventory.capturedKeys, "idle scan")) return;
                smoke.phase++;
            } else if (smoke.phase === 1) {
                if (!pane.identity) return;
                if (!smoke.check(serial.text.includes("••••••••"), "initially masked")) return;
                reveal.triggered(null);
                smoke.phase++;
            } else if (smoke.phase === 2) {
                smoke.subject = "system:disk:sdb";
                smoke.phase++;
            } else if (smoke.phase === 3) {
                if (!smoke.check(serial.text.includes("••••••••") && !pane.revealing, "switch must conceal")) return;
                reveal.triggered(null);
                smoke.phase++;
            } else if (smoke.phase === 4) {
                if (!serial.text.includes("FIXTURE-SDB")) return;
                if (!smoke.check(!serial.text.includes("FIXTURE-SDA"), "previous serial escaped")) return;
                smoke.open = false;
                smoke.phase++;
            } else if (smoke.phase === 5) {
                if (!smoke.check(serial.text.includes("••••••••") && !pane.revealing, "close must conceal")) return;
                smoke.open = true;
                if (!smoke.check(serial.text.includes("••••••••"), "reopen must not reveal")) return;
                smoke.subject = "system:memory";
                smoke.phase++;
            } else if (smoke.phase === 6) {
                if (!smoke.check(pane.memoryModules.length === 2, "reject malformed EDAC rows")) return;
                if (!smoke.check(smoke.hasVisibleText(pane, "mc0/dimm0 // 32 GiB // DDR5 // channel 0 slot 0"), "reported DIMM label")) return;
                if (!smoke.check(smoke.hasVisibleText(pane, "mc0/dimm1 // 1536 MiB"), "exact nonintegral capacity")) return;
                if (!smoke.check(!reveal.visible && !serial.visible, "no RAM serial action or value")) return;
                smoke.phase++;
            } else {
                if (!smoke.check(smoke.hasVisibleText(pane, "Not reported by Linux EDAC"), "empty EDAC fallback")) return;
                if (!smoke.check(!smoke.hasVisibleText(pane, "32768") && pane.memoryModules.length === 0, "no stale module capacity")) return;
                smoke.done = true;
                console.log("HARDWARE_NAMEPLATES_NATIVE_PASS");
                Qt.quit();
            }
        }
    }
}