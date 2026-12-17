import QtQuick
import "../components"

Item {
    id: shelfDivider
    required property var material
    required property color ink
    property bool glowActive: false
    // The managed divider still occupies one pixel. Paint the
    // engraved depth around that line without changing body spacing.
    Item {
        x: 0
        y: -3
        width: shelfDivider.width
        height: 11
        objectName: "engravedDividerGroove"
        clip: true

        Rectangle {
            id: dividerEdge
            objectName: "engravedDividerLip"
            x: 1; y: 4
            width: Math.max(0, parent.width - 2)
            height: 1
            color: Qt.tint(shelfDivider.material.recess, Qt.alpha(shelfDivider.ink, 0.87))
            z: 2
        }
        TextHashGlow {
            objectName: "engravedDividerGlow"
            requestedVisible: shelfDivider.glowActive
            safeSource: requestedVisible ? dividerEdge : null
            foregroundColor: shelfDivider.ink
            opacity: 0.46
            verticalOffset: 0
            z: 0
        }
        Rectangle {
            width: parent.width
            y: 1
            height: 2
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.tint(shelfDivider.material.base, Qt.alpha(shelfDivider.material.recess, 0.28)) }
                GradientStop { position: 1; color: Qt.tint(shelfDivider.material.base, Qt.alpha(shelfDivider.material.recess, 0.52)) }
            }
            z: 1
        }
        Rectangle {
            width: parent.width
            y: 3
            height: 1
            color: Qt.tint(shelfDivider.material.base, Qt.alpha(shelfDivider.material.recess, 0.66))
            z: 1
        }
        Rectangle {
            width: parent.width
            y: 5
            height: 3
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.alpha(shelfDivider.ink, 0.26) }
                GradientStop { position: 1; color: Qt.alpha(shelfDivider.ink, 0) }
            }
            z: 1
        }
    }
}
