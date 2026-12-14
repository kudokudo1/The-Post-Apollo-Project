import QtQuick
import "../components"

// Shared original Forest conversation title. No session or execution ownership.
Item {
    id: root
    property bool menuOpen: false
    property bool iconInteractive: false
    property bool iconSelected: false
    property string iconHoverPath: ""
    property string iconOpenPath: ""
    property string iconAccessibleName: "Open Tree settings"
    signal iconRequested()
    property string surfaceLabel: "CHAT"
    property var activeTree: ({name:"CHERRY",iconPath:"../assets/forest/cherry-outline.svg",
        identityColor:Colors.white,iconIdleGlowColor:Colors.magenta,
        spiritualIdleGlowColor:Colors.magenta,gradientAccentColor:"#EE76B2",gradientTopRight:false})
    implicitHeight: 27
    Item {
        id: chatTreeIconHost
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: 25
        height: 25
        activeFocusOnTab: root.iconInteractive && root.menuOpen
        Accessible.role: root.iconInteractive ? Accessible.Button : Accessible.NoRole
        Accessible.name: root.iconInteractive ? root.iconAccessibleName : ""
        Accessible.onPressAction: if (root.iconInteractive && root.menuOpen) root.iconRequested()
        Keys.onReturnPressed: if (root.iconInteractive && root.menuOpen) root.iconRequested()
        Keys.onSpacePressed: if (root.iconInteractive && root.menuOpen) root.iconRequested()

        Image {
            id: activeChatTreeIcon
            anchors.fill: parent
            source: Qt.resolvedUrl(root.iconInteractive && root.iconSelected && root.iconOpenPath
                ? root.iconOpenPath : root.iconInteractive && (iconHit.containsMouse || chatTreeIconHost.activeFocus) && root.iconHoverPath
                    ? root.iconHoverPath : root.activeTree.iconPath)
            sourceSize: Qt.size(64, 64)
            fillMode: Image.PreserveAspectFit
            smooth: true
        }
        TextHashGlow {
            safeSource: activeChatTreeIcon
            requestedVisible: root.menuOpen
            foregroundColor: root.activeTree.identityColor
            preferredGlowColor: root.activeTree.iconIdleGlowColor
            radius: 8
            samples: 17
            opacity: 0.82
            z: -1
        }
        MouseArea {
            id: iconHit
            objectName: "forestHeadingIconButton"
            anchors.fill: parent
            enabled: root.iconInteractive && root.menuOpen
            hoverEnabled: enabled
            acceptedButtons: Qt.LeftButton
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: if (enabled) root.iconRequested()
        }
    }

    // The chat title is informational, not a selected button:
    // retain the Tree's idle identity/gradient while its button
    // can be open-magenta. The accent now spans the full
    // NAME // CHAT label, including the suffix, for every Tree.
    ForestGradientName {
        id: chatHeading
        anchors.left: chatTreeIconHost.right
        anchors.leftMargin: 8
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: 27
        text: root.activeTree.name + " // " + root.surfaceLabel
        gradientText: root.activeTree.name + " // " + root.surfaceLabel
        pixelSize: 15
        bold: true
        baseColor: root.activeTree.identityColor
        accentColor: root.activeTree.gradientAccentColor
        accentTopRight: root.activeTree.gradientTopRight
    }
    // The title keeps its independent Tree Spiritual Glow; it
    // does not inherit the active selector's magenta open state.
    TextHashGlow {
        id: chatHeadingGlow
        safeSource: chatHeading
        requestedVisible: root.menuOpen
        foregroundColor: chatHeading.baseColor
        preferredGlowColor: root.activeTree.spiritualIdleGlowColor
        radius: 7
        samples: 13
        opacity: 0.82
        z: -1
    }

}
