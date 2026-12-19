import QtQuick
import "../components"
import "MediaDeckCordGeometry.js" as Cord

// Geometry is in the owner's output space. Owner keeps the setting when
// the head moves or the widget closes; this control never routes audio.
Item {
    id: control
    required property var route
    required property string channelMode
    property bool exposed: false
    property rect occluder: Qt.rect(0, 0, 0, 0)
    property size outputSize: Qt.size(0, 0)
    signal switchRequested(string mode)
    readonly property var mount: exposed ? Cord.inlineMount(route, 32, 40) : null
    readonly property real reach: 19
    readonly property bool inside: !!mount && mount.x >= reach && mount.y >= reach
        && mount.x <= outputSize.width - reach && mount.y <= outputSize.height - reach
    visible: inside && !(mount.x >= occluder.x - reach && mount.x <= occluder.x + occluder.width + reach
        && mount.y >= occluder.y - reach && mount.y <= occluder.y + occluder.height + reach)
    x: (mount?.x ?? 0) - width / 2
    y: (mount?.y ?? 0) - height / 2
    width: 34
    height: 14
    readonly property rect pointerBounds: {
        if (!visible) return Qt.rect(0, 0, 0, 0);
        const r = (mount.angle % 180) * Math.PI / 180;
        const w = Math.abs(width * Math.cos(r)) + Math.abs(height * Math.sin(r));
        const h = Math.abs(width * Math.sin(r)) + Math.abs(height * Math.cos(r));
        return Qt.rect(mount.x - w / 2, mount.y - h / 2, w, h);
    }
    Rectangle {
        anchors.fill: parent
        rotation: {
            const a = control.mount?.angle ?? 0;
            return a > 90 ? a - 180 : a < -90 ? a + 180 : a;
        }
        radius: 4
        color: "#211826"
        border.color: switchHit.pressed ? Colors.magenta : switchHit.containsMouse ? Colors.orange : "#746578"
        Rectangle {
            width: control.channelMode === "mono" ? 19 : 12
            height: parent.height - 4
            x: control.channelMode === "mono" ? parent.width - width - 2 : 2
            y: 2
            radius: 2
            color: "#625268"
            Behavior on x { NumberAnimation { duration: 85 } }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            x: 4
            text: "ST"
            color: control.channelMode === "stereo" ? "#fff5ff" : "#b7a8bd"
            font.pixelSize: 6
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            x: 15
            text: "MONO"
            color: control.channelMode === "mono" ? "#fff5ff" : "#b7a8bd"
            font.pixelSize: 6
        }
        MouseArea {
            id: switchHit
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            onClicked: control.switchRequested(control.channelMode === "mono" ? "stereo" : "mono")
            Accessible.role: Accessible.CheckBox
            Accessible.name: "Cord mono"
            Accessible.checked: control.channelMode === "mono"
            Accessible.onPressAction: control.switchRequested(control.channelMode === "mono" ? "stereo" : "mono")
        }
    }
}
