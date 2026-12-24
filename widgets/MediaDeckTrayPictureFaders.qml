import QtQuick
import "../components"

// Grade the displayed picture; there is no audio or file write behind a cap.
Item {
    id: panel
    objectName: "mediaDeckTrayPictureFaders"
    required property bool solo
    required property bool adjustmentAvailable
    readonly property bool canAdjust: visible && adjustmentAvailable
    required property vector3d grade
    required property var material
    signal adjust(int channel, real value)
    function reset(channel) {
        if (canAdjust && values[channel] !== 0) adjust(channel,0);
    }
    readonly property real labelGutter: 13
    readonly property var labels: ["H","S","B"]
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
                    x: 0; width: parent.width-panel.labelGutter; height: parent.height
                    selectorProfile: "step"
                    horizontalLayout: true
                    horizontalTrackInset: 1
                    enabledSlider: panel.canAdjust
                    currentValue: panel.values[strip.index]
                    minimumValue: -100; maximumValue: 100
                    valueStep: 5
                    showIndexReadout: false
                    responsiveHardware: true; responsiveThumbMinLength: 9
                    // Same cut and circular metal cap as the PX-6 bank;
                    // keep the actual horizontal STEP mapping and range.
                    slimHorizontalMetalTrack: true
                    insetPlastic: panel.material
                    accentColor: panel.solo ? Colors.cyan : Colors.magenta
                    Accessible.name: panel.names[strip.index] + (panel.solo ? ", optical tray only" : ", linked video")
                    Accessible.description: panel.canAdjust ? "" : "Picture adjustment unavailable"
                    onValueRequested: value => { if (panel.canAdjust) panel.adjust(strip.index,value); }
                    // Middle is local to PX-3. Leave left drag, wheel,
                    // and every other shared Slider consumer untouched.
                    MouseArea {
                        anchors.fill: parent
                        z: 10
                        acceptedButtons: Qt.MiddleButton
                        enabled: fader.enabledSlider && !fader.stepGestureActive
                        onClicked: panel.reset(strip.index)
                    }
                    Connections {
                        target: panel
                        function onSoloChanged() { fader.cancelStepPreview(); }
                        function onCanAdjustChanged() { if (!panel.canAdjust) fader.cancelStepPreview(); }
                    }
                }
                ShelfEngravedText {
                    objectName: "mediaDeckTrayPictureLabel"+strip.index
                    x: fader.width; width: panel.labelGutter; height: parent.height
                    text: panel.labels[strip.index]
                    alignment: Text.AlignHCenter
                    pixelSize: 9
                    ink: Colors.cyan
                    recess: panel.material.recess
                    highlight: panel.material.highlight
                    sharpDeepCut: true
                    outerStrength: .12
                    MouseArea {
                        anchors.fill: parent
                        enabled: panel.canAdjust
                        Accessible.role: Accessible.Button
                        Accessible.name: "Reset "+panel.names[strip.index]+" to neutral"
                        Accessible.onPressAction: panel.reset(strip.index)
                        onClicked: panel.reset(strip.index)
                    }
                }
            }
        }
    }
}
