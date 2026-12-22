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
    property bool dragging: false
    property bool interactive: true
    property string leadingMode: "stereo"
    property string trailingMode: "mono"
    property string leadingLabel: "ST"
    property string trailingLabel: "MONO"
    property string switchLabel: "Cord mono"
    property rect occluder: Qt.rect(0, 0, 0, 0)
    property var heads: []
    property size outputSize: Qt.size(0, 0)
    signal switchRequested(string mode)
    readonly property bool trailingSelected: channelMode === trailingMode
    readonly property var normalMount: exposed ? Cord.inlineMount(route,44,40,24) : null
    readonly property var shortMount: exposed ? Cord.inlineMount(route,44,1,18) : null
    readonly property var fullBox: switchBox(normalMount,1)
    readonly property var smallBox: switchBox(shortMount,.73)
    readonly property bool fullFits: fits(fullBox)
    readonly property bool smallFits: fits(smallBox)
    readonly property bool shortInOutput: inOutput(smallBox)
    // Compression keeps the switch welded to the same strand near the
    // opposing head. On very tight active folds, paint behind the heads
    // rather than dropping the physical switch on the floor mid-drag.
    readonly property bool compressed: !fullFits
    readonly property var mount: fullFits ? normalMount : shortMount
    readonly property real visualScale: compressed ? .73 : 1
    readonly property bool canPick: visible && interactive && !dragging && (fullFits || smallFits)
    function switchBox(point,scale) {
        if (!point) return Qt.rect(0,0,0,0);
        const r=(point.angle%180)*Math.PI/180;
        const w=scale*(Math.abs(width*Math.cos(r))+Math.abs(height*Math.sin(r)));
        const h=scale*(Math.abs(width*Math.sin(r))+Math.abs(height*Math.cos(r)));
        return Qt.rect(point.x-w/2,point.y-h/2,w,h);
    }
    function inOutput(box) {
        return box.width>0 && box.height>0 && box.x>=0 && box.y>=0
            && box.x+box.width<=outputSize.width && box.y+box.height<=outputSize.height;
    }
    function collides(a,b,gap=0) {
        return b.width>0 && b.height>0 && a.x<b.x+b.width+gap && a.x+a.width+gap>b.x
            && a.y<b.y+b.height+gap && a.y+a.height+gap>b.y;
    }
    function fits(box) {
        return inOutput(box) && !collides(box,occluder,2)
            && !heads.some(head=>collides(box,head,2));
    }
    visible: fullFits || smallFits || (shortInOutput && !collides(smallBox,occluder))
    x: (mount?.x ?? 0) - width / 2
    y: (mount?.y ?? 0) - height / 2
    z: dragging || (!fullFits && !smallFits) ? -.25 : 0
    width: 40
    height: 17
    readonly property rect pointerBounds: canPick ? (compressed ? smallBox : fullBox) : Qt.rect(0,0,0,0)
    Rectangle {
        anchors.fill: parent
        rotation: {
            const a = control.mount?.angle ?? 0;
            return a > 90 ? a - 180 : a < -90 ? a + 180 : a;
        }
        objectName: "mediaDeckInlineModeBarrel"
        scale: control.visualScale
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
                width: control.trailingSelected ? parent.width - 14 : 14
                height: parent.height - 2
                x: control.trailingSelected ? parent.width - width - 1 : 1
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
            mark: control.leadingLabel
            selected: !control.trailingSelected
        }
        Engraving {
            objectName: "mediaDeckInlineMonoEtch"
            x: 16
            width: parent.width - x - 2
            mark: control.trailingLabel
            selected: control.trailingSelected
        }
        MouseArea {
            id: switchHit
            objectName: "mediaDeckInlineModeGrip"
            anchors.fill: parent
            hoverEnabled: true
            enabled: control.canPick
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            onClicked: control.switchRequested(control.trailingSelected ? control.leadingMode : control.trailingMode)
            Accessible.role: Accessible.CheckBox
            Accessible.name: control.switchLabel
            Accessible.checked: control.trailingSelected
            Accessible.onPressAction: if (enabled) control.switchRequested(control.trailingSelected ? control.leadingMode : control.trailingMode)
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
