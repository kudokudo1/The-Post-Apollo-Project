import QtQuick
import QtQuick.Controls as Controls

// Uses the existing owner selection and activation contract. No audio calls.
Item {
    id: transport
    property Item selector: null
    property var plasticMaterial: Colors.forestPlastic("post-apollo-black")
    // Null retains the exact live three-key hardware. Only a mounting editor
    // can supply a bounded visual composition. No activation authority moves.
    property var keyRecipe: null
    readonly property var keys: keyRecipe ?? [
        {mode:0,label:"TALK",weight:1,ink:Colors.cyan,fill:plasticMaterial.base},
        {mode:1,label:"STOP",weight:1,ink:Colors.white,fill:plasticMaterial.base},
        {mode:2,label:"DICTATE",weight:1,ink:Colors.omnitrix,fill:plasticMaterial.base}]
    readonly property real totalWeight: keys.reduce((sum,entry)=>sum+entry.weight,0)
    signal choose(int index)
    signal activationPressed()
    signal activationCanceled()
    signal activationRequested()
    implicitWidth: 150
    implicitHeight: 58
    Rectangle {
        anchors.fill: parent
        color: transport.plasticMaterial.base
        border.color: transport.plasticMaterial.edge
        Rectangle { x: 2; y: 2; width: parent.width - 4; height: 1; color: transport.plasticMaterial.highlight }
    }
    ForestCassetteArtwork {
        anchors.top: parent.top
        anchors.topMargin: 4
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 18
        anchors.rightMargin: 5
        height: Math.max(16, parent.height - 29)
        plasticMaterial: transport.plasticMaterial
        captureActive: !!transport.selector && transport.selector.speechCaptureActive
        accent: !transport.selector ? Colors.cyan : transport.selector.accentColor
    }
    Row {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 4
        anchors.leftMargin: 18
        height: 20
        spacing: 3
        Repeater {
            model: transport.keys
            delegate: Controls.Button {
                id: key
                required property int index
                required property var modelData
                readonly property int modeIndex:modelData.mode
                objectName: "forestCassetteKey"+modeIndex
                readonly property int targetIndex: modeIndex === 1 && transport.selector
                    && transport.selector.speechCaptureActive ? transport.selector.currentIndex : modeIndex
                readonly property bool selected: !!transport.selector && transport.selector.currentIndex === modeIndex
                readonly property color ink: modelData.ink
                property bool armed: false
                property int pressedIndex: -1
                width: Math.max(0,(parent.width - Math.max(0,transport.keys.length-1)*3)*modelData.weight/Math.max(1,transport.totalWeight))
                height: parent.height
                enabled: transport.visible && !!transport.selector && (transport.selector.interactive
                    || (transport.selector.activationEnabled && (selected || (modeIndex === 1 && transport.selector.speechCaptureActive))))
                text: modelData.label
                Accessible.name: modelData + (selected ? " selected" : "")
                Accessible.description: "Select mode, then activate selected mode. STOP ends active capture."
                background: Rectangle {
                    color: key.down ? transport.plasticMaterial.recess : key.modelData.fill
                    border.color: key.activeFocus ? Colors.magenta : key.selected ? key.ink : transport.plasticMaterial.edge
                    Rectangle {
                        x: 2; y: 2; width: parent.width - 4; height: 1
                        color: key.down ? transport.plasticMaterial.edge : transport.plasticMaterial.highlight
                    }
                }
                contentItem: GohuText {
                    text: key.text
                    color: key.selected ? key.ink : Colors.white
                    opacity: key.enabled ? 1 : 0.4
                    font.pixelSize: 9
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                onPressed: {
                    pressedIndex = targetIndex;
                    armed = transport.selector.activationEnabled
                        && pressedIndex === transport.selector.currentIndex && pressedIndex !== 1;
                    if (armed) transport.activationPressed();
                }
                onCanceled: {
                    if (armed) transport.activationCanceled();
                    armed = false; pressedIndex = -1;
                }
                onClicked: {
                    const s = transport.selector;
                    if (armed) {
                        if (transport.visible && s && s.activationEnabled && pressedIndex === s.currentIndex
                            && pressedIndex === targetIndex) transport.activationRequested();
                        else transport.activationCanceled();
                    } else if (transport.visible && s && s.interactive && !s.speechCaptureActive
                               && pressedIndex === targetIndex) transport.choose(modeIndex);
                    armed = false; pressedIndex = -1;
                }
                onEnabledChanged: if (!enabled && armed) {
                    transport.activationCanceled(); armed = false; pressedIndex = -1;
                }
            }
        }
    }
}
