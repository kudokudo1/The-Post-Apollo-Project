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
    Column {
        width: parent.width; height: parent.height
        spacing: 1
        Repeater {
            model: 3
            delegate: Item {
                id: strip
                required property int index
                width: panel.width; height: (panel.height-2)/3
                SelectorSlider {
                    id: fader
                    objectName: "mediaDeckTrayPictureFader"+strip.index
                    x: 12; width: parent.width-x; height: parent.height
                    selectorProfile: "step"
                    horizontalLayout: true
                    horizontalTrackInset: 1
                    enabledSlider: panel.visible
                    currentValue: panel.values[strip.index]
                    minimumValue: -100; maximumValue: 100
                    valueStep: 5
                    showIndexReadout: false
                    responsiveHardware: true; responsiveThumbMinLength: 9
                    horizontalTickColor: panel.material.highlight
                    // Match the horizontal Hi-Fi track grip without changing grade/range.
                    insetPlastic: panel.material
                    facetedJoystickGrip: true
                    handleColor: Colors.joystickFaceGray
                    handleGlowColor: Colors.magenta
                    horizontalHandleHoverGlowColor: Colors.orange
                    handlePressedGlowColor: Colors.magenta
                    accentColor: panel.solo ? Colors.cyan : Colors.magenta
                    Accessible.name: panel.names[strip.index] + (panel.solo ? ", optical tray only" : ", linked video")
                    onValueRequested: value => panel.adjust(strip.index,value)
                    Connections { target: panel; function onSoloChanged() { fader.cancelStepPreview(); } }
                }
                GohuText {
                    width: 11; height: parent.height
                    verticalAlignment: Text.AlignVCenter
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
