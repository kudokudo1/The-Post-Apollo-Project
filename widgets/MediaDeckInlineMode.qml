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
    property string lockedReason: ""
    property bool chooseByPosition: false
    property var rejectsMode: mode => false
    property bool directionFault: false
    property bool rejectionEnabled: false
    property string rejectedMode: ""
    readonly property bool directionRejected: !!rejectedMode && rejectsMode(rejectedMode)
    readonly property bool canReject: visible && !dragging && rejectionEnabled && adapterInstalled
        && !adapterHolding && (rejectsMode(leadingMode) || rejectsMode(trailingMode))
    onChannelModeChanged: rejectedMode = ""
    onAdapterInstalledChanged: rejectedMode = ""
    onDirectionRejectedChanged: if (!directionRejected) rejectedMode = ""
    function rejectPosition(mode) {
        if (canReject && rejectsMode(mode)) { rejectedMode=mode; return true; }
        rejectedMode="";
        return false;
    }
    property bool adapterManaged: false
    property bool adapterInstalled: true
    property bool adapterHolding: false
    property bool adapterChangeAllowed: false
    property var fixedMount: null
    signal adapterRequested()
    property rect occluder: Qt.rect(0, 0, 0, 0)
    property var heads: []
    property size outputSize: Qt.size(0, 0)
    signal switchRequested(string mode)
    readonly property real labelBoundary: 16
    readonly property bool trailingSelected: channelMode === trailingMode
    // A labelled direction selector is a two-position control, not a toggle
    // that unexpectedly reverses when the already selected label is clicked.
    function requestPosition(x) {
        if (!canPick && !canReject) return;
        if (adapterManaged && adapterHolding) { if (adapterChangeAllowed) adapterRequested(); return; }
        if (!adapterInstalled) return;
        const next = chooseByPosition
            ? (x < labelBoundary ? leadingMode : trailingMode)
            : (trailingSelected ? leadingMode : trailingMode);
        if (!rejectPosition(next) && interactive && next !== channelMode) switchRequested(next);
    }
    function requestOther() {
        if (adapterManaged && adapterHolding && adapterChangeAllowed) adapterRequested();
        else if ((canPick || canReject) && adapterInstalled && !adapterHolding) {
            const next=trailingSelected ? leadingMode : trailingMode;
            if (!rejectPosition(next) && interactive) switchRequested(next);
        }
    }
    readonly property var mount: fixedMount ?? (exposed
        ? Cord.inlineBerthMount(route,outputSize.width,outputSize.height,heads,occluder) : null)
    readonly property var box: Cord.inlineBox(mount)
    readonly property bool canPick: visible && !dragging && (adapterManaged && adapterHolding
        ? adapterChangeAllowed : (adapterInstalled && interactive || adapterChangeAllowed))
    visible: !!mount
    x: (mount?.x ?? 0) - width / 2
    y: (mount?.y ?? 0) - height / 2
    z: dragging ? -.25 : 0
    width: Cord.inlineWidth
    height: Cord.inlineHeight
    readonly property rect pointerBounds: canPick
        ? Qt.rect(box.x,box.y,box.width,box.height) : canReject
            ? Qt.rect(box.x,box.y,box.width,box.height) : Qt.rect(0,0,0,0)
    Rectangle {
        anchors.fill: parent
        rotation: {
            const a = control.mount?.angle ?? 0;
            return a > 90 ? a - 180 : a < -90 ? a + 180 : a;
        }
        objectName: "mediaDeckInlineModeBarrel"
        radius: 4
        color: control.adapterInstalled ? "#30153e" : "#16051f"
        border.color: (control.directionFault || control.directionRejected) ? Colors.red : switchHit.pressed ? Colors.magenta : switchHit.containsMouse ? Colors.orange
            : control.interactive ? "#79637f" : "#514358"
        // Same molded shell palette as hifi-underbody-jack.svg and the
        // same fine material grain as MediaDeckJackBarrel.
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#16051f" }
            GradientStop { position: .25; color: "#472b56" }
            GradientStop { position: .61; color: "#30153e" }
            GradientStop { position: 1; color: "#16051f" }
        }
        Loader {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: -4
            width: parent.width+4; height: 8
            active: control.adapterInstalled && (control.directionRejected || control.directionFault)
            visible: active
            sourceComponent: MediaDeckSocketSeamLight { lamp: Colors.red }
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: 2
            visible: control.adapterInstalled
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
            visible: control.adapterInstalled
            anchors.fill: parent
            strength: .11
            density: .075
            mottleStrength: .040
            clipPolygons: [[[4,1],[36,1],[39,4],[39,13],[36,16],[4,16],[1,13],[1,4]]]
        }
        Engraving {
            objectName: "mediaDeckInlineStereoEtch"
            visible: control.adapterInstalled
            x: 2
            width: 14
            mark: control.leadingLabel
            selected: !control.trailingSelected
        }
        Engraving {
            objectName: "mediaDeckInlineMonoEtch"
            visible: control.adapterInstalled
            x: control.labelBoundary
            width: parent.width - x - 2
            mark: control.trailingLabel
            selected: control.trailingSelected
        }
        Rectangle {
            objectName: "mediaDeckInlineEmptyAdapterBerth"
            visible: !control.adapterInstalled
            anchors.fill: parent; anchors.margins: 2
            color: "#16051f"; radius: 2
            border.color: control.adapterChangeAllowed ? Colors.cyan : "#514358"
            Text { anchors.centerIn: parent; text: "FIT"; color: "#b6a0be"; font.pixelSize: 8 }
        }
        MouseArea {
            id: switchHit
            objectName: "mediaDeckInlineModeGrip"
            anchors.fill: parent
            hoverEnabled: true
            enabled: control.canPick || control.canReject
            acceptedButtons: Qt.LeftButton | (control.adapterManaged ? Qt.MiddleButton : Qt.NoButton)
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                if (mouse.button===Qt.MiddleButton) {
                    if (control.adapterManaged && control.adapterChangeAllowed) control.adapterRequested();
                } else control.requestPosition(mouse.x);
            }
            Accessible.role: Accessible.CheckBox
            Accessible.name: control.switchLabel
            Accessible.checked: control.trailingSelected
            Accessible.description: control.adapterManaged && control.adapterChangeAllowed
                ? (control.adapterHolding ? "Click to fit carried adapter" : "Middle-click to remove adapter")
                : control.interactive ? "" : control.lockedReason
            Accessible.onPressAction: control.requestOther()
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
            color: control.directionRejected || control.directionFault ? Colors.red : lettering.selected ? "#e6cfe9" : "#b6a0be"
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
