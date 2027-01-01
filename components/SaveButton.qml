import QtQuick
import QtQuick.Controls as Controls

// Reusable Save control. The host owns the action and its availability.
ActionButton {
    id: root
    implicitWidth: 46
    implicitHeight: 44
    width: implicitWidth
    height: implicitHeight
    showLabel: false
    // Only the caller owning a verified durable receipt can set saved.
    // Momentary writes, draft-only additions and unacknowledged writes stay upright.
    property bool saved:false
    readonly property real cardRotation:saved?180:0
    acceptedButtons: Qt.LeftButton
    keyboardActivationSignal: "leftClicked"

    Accessible.role: Accessible.Button
    Accessible.name: saved?"Saved":actionCaption
    Accessible.onPressAction: {
        if (root.enabled && root.available && root.interactive)
            root.leftClicked(null)
    }

    accentColor: Colors.blue
    idleBorderColor:Colors.blue
    idleFillColor:saved?Colors.yellow:Colors.black
    unavailableOpacity:saved?1:.34
    // Archive consumers can prove the clean draft matches one exact durable
    // revision, not just its name or selected row. Unknown/failed owner
    // outcomes never claim Saved. No new writer or operation is introduced.
    function verifiedArchive(owner,ref,entries,clean) {
        if(!clean||!owner||owner.busy||!ref||!Array.isArray(entries))return false;
        const notice=String(owner.notice??"");
        if(notice!==""&&!notice.startsWith("SAVED // ")&&notice!=="UNCHANGED // ALREADY SAVED")return false;
        if(typeof ref.id!=="string"||!ref.id||typeof ref.domain!=="string"||!ref.domain||!Number.isSafeInteger(ref.version)||ref.version<1||!Number.isSafeInteger(ref.revision)||ref.revision<1||typeof ref.sha256!=="string"||!(/^[0-9a-f]{64}$/).test(ref.sha256))return false;
        return entries.some(entry=>entry.ref&&["id","domain","version","revision","sha256"].every(key=>entry.ref[key]===ref[key]));
    }
    // Normal action hover illuminates the face; durable receipt alone still
    // owns the resting yellow state and rotation.
    hoverFillColor: Colors.yellow
    pressedFillColor: Colors.dark
    selectedFillColor: saved?Colors.yellow:Colors.dark
    keyboardSelectedFillColor: saved?Colors.yellow:Colors.dark
    contentGlowEnabled: false

    signal saveRequested()
    onLeftClicked: saveRequested()

    // Compact hardware is icon-only by default; rectangular menus may
    // explicitly opt into a full readable action caption.
    property string actionCaption:"Save"
    property bool compactIconOnly:true
    Controls.ToolTip.visible:root.hovered
    Controls.ToolTip.text:root.actionCaption
    Controls.ToolTip.delay:600
    SaveActionContent {
        anchors.fill:parent
        caption:root.actionCaption
        compactIconOnly:root.compactIconOnly
        captionColor:Qt.colorEqual(root.fillColor,Colors.yellow)?Colors.black:root.foregroundColor
        lightFace:Qt.colorEqual(root.fillColor,Colors.yellow)
        cardRotation:root.cardRotation
        horizontalPadding:8
        verticalPadding:6
    }
}
