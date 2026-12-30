import QtQuick
import "../services/hologram/EventEffectPolicy.js" as Policy

// Mounted deliberately by the target's existing owner. Draft does not affect
// the owner until explicit apply; no shared/global profile mutation.
QtObject {
    id: adapter
    required property ActionButton target
    required property string targetId
    // The owner may supply the existing SemanticSoundService, never a new player.
    property var soundOwner: null
    readonly property var applied: state.record
    readonly property string activeEvent: eligible && target.pressed ? "press"
        : eligible && target.hovered ? "hover" : ""
    readonly property bool eligible: target && target.available && target.interactive
        && !target.destructive && !target.redActionFace && !target.redDismissHeld
        
    readonly property bool glowEligible: eligible && target.contentGlowEnabled && !target.plasticFace
    readonly property var activeGlow: glowEligible ? Policy.recipe(applied,activeEvent,"glow") : null
    readonly property string lastSoundAdmission: state.admission
    readonly property string lastSoundRequest: state.requestId
    property QtObject internalState: QtObject {
        id: state
        property var record:null
        property string admission:"NOT REQUESTED"
        property string requestId:""
    }
    function apply(draft) {
        const next=Policy.normalize(draft);
        if (!next || next.target.id!==targetId || !eligible
                || (next.effects.some(a=>a.effect==="glow") && !glowEligible)
                || (next.effects.some(a=>a.effect==="sound") &&
                   (!soundOwner || typeof soundOwner.request!=="function"))) return false;
        state.record=next;
        return true;
    }
    function clear() {
        state.record=null;
        state.admission="NOT REQUESTED";
        state.requestId="";
    }
    onTargetChanged: clear()
    onTargetIdChanged: clear()
    function dispatch(event) {
        if (!eligible || !Policy.recipe(applied,event,"sound") || !soundOwner) return;
        state.requestId=soundOwner.request(event);
        state.admission=soundOwner.lastAdmission;
    }
    property Connections ownerEvents: Connections {
        target: adapter.target
        function onHoverEntered() { adapter.dispatch("hover"); }
        function onPressStateChanged(pressed) { if (pressed) adapter.dispatch("press"); }
    }
}
