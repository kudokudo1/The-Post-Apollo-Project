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
    readonly property real reach: Math.ceil(Math.hypot(width, height) / 2)
    readonly property bool inside: !!mount && mount.x >= reach && mount.y >= reach
        && mount.x <= outputSize.width - reach && mount.y <= outputSize.height - reach
    visible: inside && !(mount.x >= occluder.x - reach && mount.x <= occluder.x + occluder.width + reach
        && mount.y >= occluder.y - reach && mount.y <= occluder.y + occluder.height + reach)
    x: (mount?.x ?? 0) - width / 2
    y: (mount?.y ?? 0) - height / 2
    width: 40
    height: 17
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
        objectName: "mediaDeckInlineModeBarrel"
        radius: 4
        color: "#30153e"
        border.color: switchHit.pressed ? Colors.magenta : switchHit.containsMouse ? Colors.orange : "#79637f"
        // Same molded shell palette as hifi-underbody-jack.svg and the
        // same fine material grain as MediaDeckJackBarrel.
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#16051f" }
            GradientStop { position: .25; color: "#472b56" }
            GradientStop { position: .61; color: "#30153e" }
            GradientStop { position: 1; color: "#16051f" }
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: 2
            radius: 2
            color: "#16051f"
            border.color: "#493653"
            Rectangle {
                objectName: "mediaDeckInlineModeSlide"
                width: control.channelMode === "mono" ? parent.width - 14 : 14
                height: parent.height - 2
                x: control.channelMode === "mono" ? parent.width - width - 1 : 1
                y: 1
                radius: 2
                border.color: "#79637f"
                gradient: Gradient {
                    GradientStop { position: 0; color: "#79637f" }
                    GradientStop { position: .65; color: "#5d4566" }
                    GradientStop { position: 1; color: "#472b56" }
                }
                Behavior on x { NumberAnimation { duration: 85 } }
                Behavior on width { NumberAnimation { duration: 85 } }
            }
        }
        PlasticGrain {
            objectName: "mediaDeckInlineModePlugGrain"
            anchors.fill: parent
            strength: .11
            density: .075
            mottleStrength: .040
            clipPolygons: [[[4,1],[36,1],[39,4],[39,13],[36,16],[4,16],[1,13],[1,4]]]
        }
        Engraving {
            objectName: "mediaDeckInlineStereoEtch"
            x: 2
            width: 14
            mark: "ST"
            selected: control.channelMode === "stereo"
        }
        Engraving {
            objectName: "mediaDeckInlineMonoEtch"
            x: 16
            width: parent.width - x - 2
            mark: "MONO"
            selected: control.channelMode === "mono"
        }
        MouseArea {
            id: switchHit
            objectName: "mediaDeckInlineModeGrip"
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

    component Engraving: Item {
        id: lettering
        required property string mark
        required property bool selected
        height: parent.height
        Text {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: .65
            text: lettering.mark
            color: lettering.selected ? "#e6cfe9" : "#b6a0be"
            font.pixelSize: 7
            font.weight: Font.DemiBold
        }
        Text {
            anchors.centerIn: parent
            text: lettering.mark
            color: lettering.selected ? "#24152b" : "#796580"
            font.pixelSize: 7
            font.weight: Font.DemiBold
        }
    }

}
