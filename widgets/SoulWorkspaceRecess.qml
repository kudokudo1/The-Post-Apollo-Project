import QtQuick
import "../components"

// A recessed area uses the same translucent black sheet as the central
// workspace, over the ordinary outer widget backing.
Rectangle {
    color: Qt.alpha(Colors.black, .30)
}
