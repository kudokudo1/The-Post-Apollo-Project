import QtQuick
import "MediaDeckPortableMediaPolicy.js" as PortableWork

// Common presentation lifecycle for loose objects. It owns no media,
// route, file, device, or capability. Actual owners pass live scope/grab.
QtObject {
    property bool eligible: false
    property bool workingMode: false
    property bool grabActive: false
    property bool orderPulse: false
    property bool raiseOnAcquire: true
    property string fallbackTier: "overlay"
    property bool raisedForWork: false
    property bool startedLoose: false
    property bool scopeClosed: false
    property string capturedTier: ""
    readonly property bool allowsWorkDrop: workingMode && !scopeClosed && capturedTier !== "bottom"
    readonly property bool allowsNewConnection: !startedLoose || allowsWorkDrop
    readonly property string layer: PortableWork.looseLayer(eligible,grabActive,workingMode,
        raisedForWork,orderPulse,capturedTier,fallbackTier)

    onEligibleChanged: if (!grabActive) raisedForWork=eligible && raiseOnAcquire && workingMode
    onWorkingModeChanged: {
        if (!workingMode) {
            raisedForWork=false;
            if (grabActive) scopeClosed=true;
        }
    }
    onGrabActiveChanged: {
        if (grabActive) {
            startedLoose=eligible;
            capturedTier=eligible ? PortableWork.grabTier(workingMode) : fallbackTier;
            scopeClosed=!workingMode;
            if (eligible) raisedForWork=workingMode;
        } else {
            if (capturedTier)
                raisedForWork=eligible && workingMode && !scopeClosed && capturedTier !== "bottom";
            capturedTier="";
            startedLoose=false;
            scopeClosed=false;
        }
    }
    Component.onCompleted: if (eligible && !grabActive) raisedForWork=raiseOnAcquire && workingMode
}
