import QtQuick
import "../components"

// Grade the displayed picture; there is no audio or file write behind a cap.
Item {
    id: panel
    objectName: "mediaDeckTrayPictureFaders"
    required property bool solo
    required property vector3d grade
    required property var material
    signal adjust(int channel, real value)
    readonly property var labels: ["H","S","L"]
    readonly property var names: ["Hue","Saturation","Brightness"]
    readonly property var values: [grade.x,grade.y,grade.z]
    GohuText {
        width: parent.width; height: 8
        text: panel.solo ? "TRAY" : "LINKED"
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: 7
        color: panel.solo ? Colors.cyan : Colors.magenta
    }
    Row {
        y: 8; width: parent.width; height: parent.height-y
        spacing: 3
        Repeater {
            model: 3
            delegate: Item {
                id: strip
                required property int index
                width: (panel.width-6)/3; height: parent.height
                SelectorSlider {
                    id: fader
                    objectName: "mediaDeckTrayPictureFader"+strip.index
                    width: parent.width; height: parent.height-9
                    selectorProfile: "step"
                    compactVerticalStep: true
                    compactVerticalRailInset: 2
                    enabledSlider: panel.visible
                    currentValue: panel.values[strip.index]
                    minimumValue: -100; maximumValue: 100
                    valueStep: 5
                    showIndexReadout: false
                    responsiveHardware: true; responsiveThumbMinLength: 9
                    slimVerticalTrack: true; insetMetalVerticalTrack: true
                    facetedJoystickGrip: true
                    standardInteractionInk: true
                    interactionHoverColor: Colors.orange
                    handleColor: panel.material.highlight
                    accentColor: panel.solo ? Colors.cyan : Colors.magenta
                    Accessible.name: panel.names[strip.index] + (panel.solo ? ", optical tray only" : ", linked video")
                    onValueRequested: value => panel.adjust(strip.index,value)
                    Connections { target: panel; function onSoloChanged() { fader.cancelStepPreview(); } }
                }
                GohuText {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                    height: 9
                    text: panel.labels[strip.index]
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: 7
                    color: Colors.cyan
                    MouseArea {
                        anchors.fill: parent
                        Accessible.role: Accessible.Button
                        Accessible.name: "Reset "+panel.names[strip.index]+" to neutral"
                        Accessible.onPressAction: if (panel.visible) panel.adjust(strip.index,0)
                        onClicked: if (panel.visible) panel.adjust(strip.index,0)
                    }
                }
            }
        }
    }
}
