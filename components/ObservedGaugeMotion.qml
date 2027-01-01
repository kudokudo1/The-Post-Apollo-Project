import QtQuick

// A presentation-only, normalized gauge. The owner publishes one coherent
// observation; numeric labels, validity, warning colors and commands always
// use that observation directly, never the interpolated fraction below.
QtObject {
    id: motion
    property var observation: ({key:"",known:false,fraction:0,active:false,state:""})
    property real displayedFraction: 0
    readonly property bool animating: transition.running
    readonly property int durationMs: 260
    property bool initialized: false
    property bool previousKnown: false
    property bool previousActive: false
    property string previousKey: ""
    property string previousState: ""
    property real destination: 0

    function reconcile() {
        const o=observation??{};
        const known=o.known===true&&typeof o.fraction==="number"&&Number.isFinite(o.fraction);
        const next=known?Math.max(0,Math.min(1,o.fraction)):0;
        const active=o.active===true;
        const key=typeof o.key==="string"?o.key:"";
        const state=typeof o.state==="string"?o.state:"";
        // Never interpolate across identity, availability, warning-band or
        // visibility transitions. Inactive meters have no animation work.
        const same=initialized&&known&&previousKnown&&active&&previousActive
            &&key!==""&&key===previousKey&&state===previousState;
        initialized=true;previousKnown=known;previousActive=active;previousKey=key;previousState=state;
        if(!same){transition.stop();destination=next;displayedFraction=next;return;}
        // Other sample fields may update while this fraction is unchanged.
        // Do not restart a running animation or schedule another frame.
        if(next===destination)return;
        const from=displayedFraction;
        transition.stop();destination=next;
        if(Math.abs(next-from)<0.0001){displayedFraction=next;return;}
        transition.from=from;transition.to=next;transition.start();
    }
    onObservationChanged: reconcile()
    Component.onCompleted: reconcile()
    property NumberAnimation transition: NumberAnimation {
        target:motion;property:"displayedFraction"
        duration:motion.durationMs;easing.type:Easing.OutCubic
    }
}
