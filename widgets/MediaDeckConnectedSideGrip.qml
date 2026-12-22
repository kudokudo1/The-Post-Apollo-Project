import QtQuick

// One same-output extension lane for sidecar chassis, mounted hardware,
// and dock arms. The owner uses effectiveGap on its real aperture, not
// on one painted child. Closing uses the existing reveal progress.
SidecarTelescopingGrip {
    id: rail
    required property int stockGap
    required property real slideProgress
    required property real outputRoom
    required property bool surfaceReserved
    readonly property int extraRoom: surfaceReserved ? Math.max(0,Math.min(96,Math.floor(outputRoom))) : 0
    readonly property int effectiveGap: Math.round((stockGap + side) * slideProgress)
    showGripArt: false
    travelLimit: 0
    sideLimit: extraRoom
    Keys.onLeftPressed: requestedSide = clampSide(side - 8 * sideDirection)
    Keys.onRightPressed: requestedSide = clampSide(side + 8 * sideDirection)
    Accessible.name: moduleName + " connected side rail"
}
