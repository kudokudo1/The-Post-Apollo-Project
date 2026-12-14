import QtQuick

// Reusable ASK/SEND composer control. No service calls or implicit submit.
// The hosting view decides when SEND means stop+submit, and whether a
// secondary/right-click action is permitted by its own authorization policy.
ActionButton {
    id: askSendButton

    property bool enabledAction: false
    property bool mechanicalKey: false
    property var plasticMaterial: Colors.forestPlastic("post-apollo-black")
    readonly property color keyAccent: askLabel === "STOP" ? Colors.red : idleAccent
    property bool recording: false
    property bool processing: false
    property bool allowSecondaryAction: false
    property string askLabel: "ASK"
    property string sendLabel: "SEND"
    property string processingLabel: "..."
    property color idleAccent: Colors.green
    property color recordingAccent: Colors.magenta
    property real restingGlowOpacity: 0.30

    signal primaryRequested()
    signal secondaryRequested()

    width: 86
    height: 42
    radius: 0
    showLabel: false
    acceptedButtons: allowSecondaryAction
        ? (Qt.LeftButton | Qt.RightButton) : Qt.LeftButton
    available: enabledAction
    unavailableOpacity: 1.0

    Accessible.role: Accessible.Button
    Accessible.name: processing ? "Sending unavailable while transcribing"
                     : recording ? sendLabel : askLabel

    idleFillColor: mechanicalKey ? plasticMaterial.base : Colors.dark
    hoverFillColor: mechanicalKey ? plasticMaterial.edge : Colors.dark
    pressedFillColor: Colors.black
    selectedFillColor: Colors.dark

    idleForegroundColor: mechanicalKey && !recording ? keyAccent : recording ? recordingAccent : idleAccent
    hoverForegroundColor: recording ? recordingAccent : Colors.orange
    pressedForegroundColor: recording ? recordingAccent : Colors.orange
    selectedForegroundColor: recordingAccent

    idleBorderColor: recording ? recordingAccent : mechanicalKey ? keyAccent : idleAccent
    hoverBorderColor: recording ? recordingAccent : Colors.orange
    pressedBorderColor: recording ? recordingAccent : Colors.orange
    selectedBorderColor: recordingAccent
    idleBorderWidth: 1
    hoverBorderWidth: 2
    pressedBorderWidth: 2

    softGlowEnabled: true
    softGlowSpread: 4
    idleSoftGlowColor: recording ? recordingAccent : idleAccent
    hoverSoftGlowColor: recording ? recordingAccent : Colors.orange
    pressedSoftGlowColor: recording ? recordingAccent : Colors.orange
    softGlowIdleOpacity: enabledAction ? restingGlowOpacity : 0.12
    softGlowHoverOpacity: 0.48
    softGlowPressedOpacity: 0.48

    // Historical Reception and Intercom SEND labels have no separate text
    // halo; the shared ActionButton supplies the perimeter only.
    contentGlowEnabled: false
    wideGlowEnabled: false

    Rectangle {
        visible: askSendButton.mechanicalKey
        anchors.fill: parent
        anchors.margins: 4
        color: askSendButton.pressed ? askSendButton.plasticMaterial.recess : askSendButton.plasticMaterial.base
        border.color: askSendButton.keyAccent
        radius: 2
        Rectangle {
            x: 3; y: 2; width: parent.width - 6; height: 1
            color: askSendButton.pressed ? askSendButton.plasticMaterial.edge : askSendButton.plasticMaterial.highlight
        }
    }
    Canvas {
        visible: askSendButton.mechanicalKey
        anchors.horizontalCenter: parent.horizontalCenter
        y: 10; width: 26; height: 22
        property color ink: askSendButton.foregroundColor
        property bool stopping: askSendButton.askLabel === "STOP"
        onInkChanged: requestPaint()
        onStoppingChanged: requestPaint()
        onPaint: {
            const c = getContext("2d");
            c.reset(); c.fillStyle = ink;
            if (stopping) { c.fillRect(6,4,14,14); return; }
            c.beginPath(); c.moveTo(2,7); c.lineTo(13,7); c.lineTo(13,1);
            c.lineTo(25,11); c.lineTo(13,21); c.lineTo(13,15); c.lineTo(2,15);
            c.closePath(); c.fill();
        }
    }
    GohuText {
        id: askSendText
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: askSendButton.mechanicalKey ? 13 : 0
        text: askSendButton.processing ? askSendButton.processingLabel
            : askSendButton.recording ? askSendButton.sendLabel
            : askSendButton.askLabel
        textFormat: Text.PlainText
        font.pixelSize: 11
        opacity: askSendButton.enabledAction ? 1.0 : 0.34
        color: askSendButton.foregroundColor
    }

    onLeftClicked: primaryRequested()
    onRightClicked: {
        if (allowSecondaryAction)
            secondaryRequested();
    }
}
