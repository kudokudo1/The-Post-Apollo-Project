import QtQuick
import "../components"

// A session-only draft of bounded parameters supported by the actual shared
// PlasticGrain material renderer. No appearance-profile admission or apply.
QtObject {
    id: draft
    objectName: "creationStationTextureDraft"
    readonly property var original: Colors.forestPlastic("original-crt").grain
    property int density: Math.round(original.density * 1000)
    property int strength: Math.round(original.strength * 1000)
    property int mottle: Math.round(original.mottle * 1000)
    // Exact numeric grain recipe, no theme/application permission.
    readonly property var recipe: Object.freeze({density:draft.density,strength:draft.strength,mottle:draft.mottle})
    function setParameter(key, value) {
        if (!Number.isInteger(value) || value < 0 || value > 1000)
            return false;
        switch(key) {
        case "density": density=value; break;
        case "strength": strength=value; break;
        case "mottle": mottle=value; break;
        default: return false;
        }
        return true;
    }
    function reset() {
        density=Math.round(original.density*1000);
        strength=Math.round(original.strength*1000);
        mottle=Math.round(original.mottle*1000);
    }
}
