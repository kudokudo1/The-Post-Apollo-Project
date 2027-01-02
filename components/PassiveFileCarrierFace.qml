import QtQuick
import "PhysicalPhotoPrintPolicy.js" as Photo
import "MediaFormatArtwork.js" as Formats

// Existing passive file carrier, shared by loose physical media and Credenza.
// No claim about the file's decoder, media type or transport rights.
Item {
    id:carrierFace
    property string fileName:""
    property string extension:""
    property double fileSizeBytes:-1
    property bool squareDocument:false
    property bool photoPrintEnabled:false
    property var photo:null
    property real photoElevation:0
    readonly property bool isPhoto:photoPrintEnabled&&!!Photo.kind(fileName)
    Loader {
        anchors.fill:parent;active:carrierFace.isPhoto
        sourceComponent:PhysicalPhotoPrint {
            fileName:carrierFace.fileName;photo:carrierFace.photo;elevation:carrierFace.photoElevation
        }
    }
    readonly property real faceCornerRadius:squareDocument ? 0 : Math.max(0,(width-6)/2)
    Rectangle {
        visible:!carrierFace.isPhoto
        anchors.fill:parent;anchors.margins:3
        radius:carrierFace.faceCornerRadius
        color:"#26333a";border.width:2;border.color:"#a5bbc2"
        Rectangle {
            anchors.centerIn:parent;width:parent.width*.8;height:parent.height*.54
            radius:carrierFace.squareDocument ? 0 : 4;visible:!carrierFace.squareDocument;color:"#1a252a";border.color:"#5c7179"
        }
        Text {
            objectName:"passiveCarrierFilenameInk"
            anchors.horizontalCenter:parent.horizontalCenter
            y:parent.height*.31;width:parent.width*.69
            horizontalAlignment:Text.AlignHCenter;textFormat:Text.PlainText
            elide:Text.ElideRight;color:"#ecf4f5"
            font.pixelSize:Math.max(8,parent.width*.095);text:carrierFace.fileName
        }
        Text {
            anchors.horizontalCenter:parent.horizontalCenter
            y:parent.height*.54;textFormat:Text.PlainText
            color:"#8fd5dd";font.pixelSize:Math.max(7,parent.width*.075)
            text: {
                const format=carrierFace.extension ? "."+carrierFace.extension.toUpperCase().slice(0,12) : "FILE DATA";
                const bytes=Formats.fileSizeLabel(carrierFace.fileSizeBytes);
                return format+(bytes?" / "+bytes:"");
            }
        }
    }
}
