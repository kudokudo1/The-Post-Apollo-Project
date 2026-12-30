import QtQuick
import "../services/hologram/EventEffectPolicy.js" as Policy
import "../services/hologram/InteractionTransitionPolicy.js" as Transition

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
    readonly property var activeGlow: !glowEligible ? null : transitionRecord
        ? {color:state.paintColor,opacity:state.paintOpacity}
        : Policy.recipe(applied,activeEvent,"glow")
    readonly property var transitionRecord: state.transitionRecord
    readonly property bool transitioning: opacityMotion.running || colorMotion.running
    readonly property string transitionState: activeEvent || "idle"
    readonly property string lastTransition: state.lastEdge
    readonly property string lastSoundAdmission: state.admission
    readonly property string lastSoundRequest: state.requestId
    property QtObject internalState: QtObject {
        id: state
        property var record:null
        property var transitionRecord:null
        property color paintColor:"transparent"
        property real paintOpacity:0
        property string previous:"idle"
        property string lastEdge:""
        property string admission:"NOT REQUESTED"
        property string requestId:""
    }
    property NumberAnimation opacityMotion: NumberAnimation {target:state;property:"paintOpacity"}
    property ColorAnimation colorMotion: ColorAnimation {target:state;property:"paintColor"}
    function easing(id) {
        switch(id){case "in-quad":return Easing.InQuad;case "out-cubic":return Easing.OutCubic;
            case "in-out-quad":return Easing.InOutQuad;default:return Easing.Linear;}
    }
    function stopTransition(){opacityMotion.stop();colorMotion.stop();}
    function settleTransition() {
        stopTransition();
        state.previous=transitionState;state.lastEdge="";
        if(!transitionRecord)return;
        const goal=transitionRecord.states[transitionState];
        state.paintColor=goal.color;state.paintOpacity=goal.opacity;
    }
    // Explicit owner admission; a newly admitted recipe begins at the actual
    // current owner state. Pointer interruptions use the rendered value.
    function applyTransition(draft) {
        const next=Transition.normalize(draft);
        if(!next||next.target.id!==targetId||!glowEligible)return false;
        state.transitionRecord=next;settleTransition();return true;
    }
    function clearTransition(){
        stopTransition();state.transitionRecord=null;state.lastEdge="";
        state.previous=transitionState;
    }
    function retargetTransition() {
        if(!transitionRecord||!glowEligible)return;
        const edge=Transition.edge(state.previous,transitionState);
        if(!edge)return;
        stopTransition();
        state.previous=transitionState;state.lastEdge=edge;
        const timing=transitionRecord.edges[edge],goal=transitionRecord.states[transitionState];
        if(!timing.durationMs){state.paintColor=goal.color;state.paintOpacity=goal.opacity;return;}
        // Capture the current render values after stopping the old motion.
        // Rapid exit/release never jumps back to its nominal starting state.
        opacityMotion.from=state.paintOpacity;opacityMotion.to=goal.opacity;
        colorMotion.from=state.paintColor;colorMotion.to=goal.color;
        opacityMotion.duration=colorMotion.duration=timing.durationMs;
        opacityMotion.easing.type=colorMotion.easing.type=easing(timing.easing);
        opacityMotion.start();colorMotion.start();
    }
    onTransitionStateChanged:retargetTransition()
    onGlowEligibleChanged:if(!glowEligible)stopTransition();else settleTransition()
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
        clearTransition();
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
