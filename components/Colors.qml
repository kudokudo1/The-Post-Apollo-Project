pragma Singleton

import QtQuick

QtObject {
    readonly property color red: "#D16041"
    readonly property color orange: "#ED981A"
    readonly property color yellow: "#F2BE4E"
    readonly property color green: "#9ECE6A"
    readonly property color omnitrix: "#00F782"
    readonly property color cyan: "#55CFCA"
    readonly property color blue: "#5B5FD4"
    readonly property color magenta: "#C74EC7"
    readonly property color rose: "#C94375"
    readonly property color purple: "#A879ED"
    readonly property color white: "#DCF3FA"
    readonly property color black: "#1B0623"
    readonly property color dark: "#16051F"

    // Shared volume glow ramp. The dock reads actual amplified percent;
    // a local control can map its own travel to this color-only domain.
    function volumeGlow(percent) {
        if (percent <= 125) return cyan;
        if (percent <= 165) return mixVolumeInk(cyan, orange, (percent - 125) / 40);
        if (percent <= 250) return mixVolumeInk(orange, magenta, (percent - 165) / 85);
        if (percent <= 300) return mixVolumeInk(magenta, red, (percent - 250) / 50);
        return red;
    }

    function mixVolumeInk(low, high, t) {
        return Qt.rgba(low.r + (high.r - low.r) * t,
            low.g + (high.g - low.g) * t,
            low.b + (high.b - low.b) * t, 1);
    }

    // Shared molded finish for Shelf and the default Media Deck housing.
    readonly property color joystickFaceGray: "#777a80"
    readonly property var shelfPlastic: ({base:"#301C3A", edge:"#584363", highlight:"#907B9D", recess:"#0B0610"})

    // Forest molded-plastic finishes. The canonical semantic colors above
    // remain unchanged. Unknown presets deliberately fall back to Black.
    function forestPlastic(preset) {
        const grain = {strength: 0.11, density: 0.075, mottle: 0.040};
        switch (preset) {
        case "apollo-purple":
            return {base: "#30143F", edge: "#54305F", highlight: "#80558F", recess: "#16091F", grain: grain};
        case "original-crt":
            return {base: "#19171F", edge: "#3D3746", highlight: "#5E5867", recess: "#070609", grain: grain};
        default:
            return {base: black, edge: "#3A2146", highlight: "#60496E", recess: "#12041A", grain: grain};
        }
    }

    // PX6 Shift and PX9 entry/jog caps share the same dark brushed alloy.
    function hifiBrushedKeyBase(alloy=black) { return Qt.darker(alloy,1.16); }
    function hifiBrushedKeyMaterial(material,alloy=black) {
        return Object.assign({},material,{base:hifiBrushedKeyBase(alloy),brushedMetal:true,deepIconCut:true});
    }

    // Subject palette; execution and warning state colors remain caller-owned.
    function resourceColor(subject) {
        switch (String(subject).toUpperCase()) {
        case "CPU": return orange;
        case "MEM":
        case "MEMORY": return magenta;
        case "RSS":
        case "DISK":
        case "STORAGE": return blue;
        case "THREADS":
        case "NET":
        case "NETWORK":
        case "SIGNALS": return cyan;
        case "PID":
        case "IDENTITY": return purple;
        case "PSU":
        case "SWAP": return yellow;
        case "GPU":
        case "FAN":
        case "FANS": return omnitrix;
        case "ALL":
        case "OFF":
        case "TIME":
        case "UPTIME":
        case "AGE": return white;
        default: return white;
        }
    }
}
