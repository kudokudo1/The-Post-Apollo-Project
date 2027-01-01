import QtQuick
import "../components"

// A recessed area uses the same translucent black sheet as the central
// workspace, over the ordinary outer widget backing.
Rectangle {
    property color recessInk: Colors.black
    color: Qt.alpha(recessInk, .30)
}
