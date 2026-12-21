import QtQuick
import "../../components" as Components

Rectangle {
    width: 320; height: 245
    color: "#948797"
    Components.MediaDeckOpticalNumpad {
        x: 13; anchors.verticalCenter: parent.verticalCenter
        width: 100; height: 155
        cueAvailable: false
    }
    Text {
        x: 135; anchors.verticalCenter: parent.verticalCenter
        text: "PX//9\nNUMPAD PROTOTYPE"
        color: "#302531"; font.pixelSize: 16
    }
}
