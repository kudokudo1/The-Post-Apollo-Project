pragma Singleton
import QtQuick
import Quickshell

// Shared staged preferences. No implicit host writes or claim of live state.
Scope {
    id: settings
    readonly property var themes: ["system", "soul"]
    readonly property var sizes: [24, 32, 48, 64, 96]
    property string theme: "soul"
    property int cursorSize: 48
    property bool animationEnabled: true
    property int intensity: 75
    readonly property bool runtimeAvailable: false
    readonly property string status: "STAGED ONLY // CURSOR RUNTIME NOT CONNECTED"
    function selectTheme(value) {
        if (themes.indexOf(value) < 0) return false;
        theme = value;
        return true;
    }
    function selectSize(value) {
        if (sizes.indexOf(value) < 0) return false;
        cursorSize = value;
        return true;
    }
    function setAnimation(value) {
        if (typeof value !== "boolean") return false;
        animationEnabled = value;
        return true;
    }
    function setIntensity(value) {
        if (!Number.isInteger(value) || value < 0 || value > 100) return false;
        intensity = value;
        return true;
    }
    function resetDraft() {
        theme = "soul";
        cursorSize = 48;
        animationEnabled = true;
        intensity = 75;
    }
}
