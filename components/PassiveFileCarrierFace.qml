import QtQuick

// Existing passive file carrier, shared by loose physical media and Credenza.
// No claim about the file's decoder, media type or transport rights.
Item {
    id:face
    property string fileName:""
    property string extension:""
    property bool squareDocument:false
    readonly property real faceCornerRadius:squareDocument ? 0 : Math.max(0,(width-6)/2)
    Rectangle {
        anchors.fill:parent;anchors.margins:3
        radius:face.faceCornerRadius
        color:"#26333a";border.width:2;border.color:"#a5bbc2"
        Rectangle {
            anchors.centerIn:parent;width:parent.width*.8;height:parent.height*.54
            radius:face.squareDocument ? 0 : 4;visible:!face.squareDocument;color:"#1a252a";border.color:"#5c7179"
        }
        Text {
            objectName:"passiveCarrierFilenameInk"
            anchors.horizontalCenter:parent.horizontalCenter
            y:parent.height*.31;width:parent.width*.69
            horizontalAlignment:Text.AlignHCenter;textFormat:Text.PlainText
            elide:Text.ElideRight;color:"#ecf4f5"
            font.pixelSize:Math.max(8,parent.width*.095);text:face.fileName
        }
        Text {
            anchors.horizontalCenter:parent.horizontalCenter
            y:parent.height*.54;textFormat:Text.PlainText
            color:"#8fd5dd";font.pixelSize:Math.max(7,parent.width*.075)
            text:face.extension ? "."+face.extension.toUpperCase().slice(0,12) : "FILE DATA"
        }
    }
}
