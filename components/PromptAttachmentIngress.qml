import QtQuick

// Shared picker and drop presentation. No filesystem reading, importing,
// attachment state or provider submission. Owners validate each result.
Item {
    id: ingress
    property string pickerTitle: "SELECT LOCAL FILES"
    property bool dropEnabled: false
    readonly property bool pickerVisible: CredenzaFilePicker.owns(ingress)
    property var handleDrop: null
    // Optional shared composer artwork; the mounting owner still decides
    // whether a press may open the picker. Existing drop-only users are unchanged.
    property Item buttonHost: null
    property bool buttonAvailable: false
    property bool mechanicalBay: false
    property var plasticMaterial: Colors.forestPlastic("post-apollo-black")
    property real bayWidth: 30
    // Optional authored inks; original live owners inherit their exact source defaults.
    property color bayRecessColor: plasticMaterial.recess
    property color bayRimColor: Colors.white
    property color bayUpperInk: paperclip.foregroundColor
    property color bayLowerInk: Colors.magenta
    property alias pickerButton: paperclip
    signal buttonPressed()
    signal buttonRequested()
    ActionButton {
        id: paperclip
        objectName: "promptAttachmentPicker"
        parent: ingress.buttonHost || ingress
        anchors.left: parent.left
        anchors.leftMargin: 4
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 4
        width: ingress.mechanicalBay ? ingress.bayWidth : 30
        height: ingress.mechanicalBay ? 52 : 32
        radius: 0
        z: 2
        visible: !!ingress.buttonHost
        available: visible && ingress.buttonAvailable
        acceptedButtons: Qt.LeftButton
        accentColor: Colors.cyan
        idleFillColor: ingress.mechanicalBay ? ingress.plasticMaterial.base : Colors.black
        showLabel: false
        Accessible.name: "Attach local files"
        contentGlowEnabled: true
        contentGlowSource: ingress.mechanicalBay ? bayArt : clipArt
        trackCustomGlowLocally: true
        Canvas {
            id: clipArt
            visible: !ingress.mechanicalBay
            anchors.centerIn: parent
            width: 20
            height: 20
            property color ink: paperclip.foregroundColor
            onInkChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.strokeStyle = ink;
                ctx.lineWidth = 1.7;
                ctx.lineCap = "round";
                ctx.lineJoin = "round";
                ctx.beginPath();
                ctx.moveTo(13.8, 5.0);
                ctx.lineTo(6.6, 12.2);
                ctx.quadraticCurveTo(4.5, 14.3, 6.6, 16.3);
                ctx.quadraticCurveTo(8.6, 18.3, 10.8, 16.1);
                ctx.lineTo(17.2, 9.7);
                ctx.quadraticCurveTo(20.0, 6.9, 17.1, 4.0);
                ctx.quadraticCurveTo(14.4, 1.3, 11.5, 4.2);
                ctx.lineTo(3.2, 12.5);
                ctx.quadraticCurveTo(0.2, 15.5, 3.2, 18.3);
                ctx.stroke();
            }
        }
        Item {
            id: bayArt
            objectName: "promptAttachmentMediaBay"
            anchors.fill: parent
            anchors.margins: 4
            visible: ingress.mechanicalBay
            GohuText {
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                text: "MEDIA"
                color: paperclip.foregroundColor
                font.pixelSize: 8
            }
            Rectangle {
                objectName: "promptAttachmentMediaSlotUpper"
                x: 3; y: 14; width: parent.width - 6; height: 10
                color: ingress.bayRecessColor; border.color: ingress.bayRimColor
                Rectangle { anchors.centerIn: parent; width: parent.width - 8; height: 2; color: ingress.bayUpperInk }
            }
            Rectangle {
                objectName: "promptAttachmentMediaSlotLower"
                x: 3; y: 29; width: parent.width - 6; height: 12
                color: ingress.bayRecessColor; border.color: ingress.bayRimColor
                Rectangle { anchors.centerIn: parent; width: parent.width - 8; height: 6; color: "transparent"; border.color: ingress.bayLowerInk }
            }
        }
        onPressStateChanged: pressed => { if (pressed && available) ingress.buttonPressed(); }
        onLeftClicked: { if (available) ingress.buttonRequested(); }
    }
    signal filesSelected(var urls)
    signal selectionRejected()
    function openPicker() {
        if(pickerVisible)return false;
        const admitted=CredenzaFilePicker.request(ingress,{mode:"files",title:pickerTitle,extensions:[]},
            urls=>ingress.filesSelected(urls),()=>ingress.selectionRejected());
        if(!admitted)selectionRejected();
        return admitted;
    }
    function closePicker() { if(pickerVisible)CredenzaFilePicker.cancel(ingress); }
    Component.onDestruction: if(pickerVisible)CredenzaFilePicker.cancel(ingress,false)
    DropArea {
        anchors.fill: parent
        enabled: ingress.dropEnabled
        onDropped: drop => {
            if (typeof ingress.handleDrop !== "function") return;
            if (ingress.handleDrop(drop.hasUrls ? Array.from(drop.urls) : null,
                    drop.hasText ? drop.text : null) === true)
                drop.acceptProposedAction();
        }
    }
}
