import QtQuick
import QtQuick.Window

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
    Accessible.name: saved?"Saved":"Save"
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

    Image {
        anchors.centerIn: parent
        objectName: "saveButtonCardArtwork"
        rotation:root.cardRotation
        readonly property real fitWidth: Math.max(0, Math.min(root.artworkFaceWidth - 8, 36))
        readonly property real fitHeight: Math.max(0, Math.min(root.artworkFaceHeight - 6, 36))
        readonly property real cardAspect: 56 / 72
        readonly property real scaleFactor: Math.max(1, Screen.devicePixelRatio)
        readonly property int pixelWidth: Math.floor(Math.min(fitWidth, fitHeight * cardAspect) * scaleFactor + .000001)
        readonly property int pixelHeight: Math.floor(Math.min(fitHeight, fitWidth / cardAspect) * scaleFactor + .000001)
        width: pixelWidth / scaleFactor
        height: pixelHeight / scaleFactor
        visible: width > 0 && height > 0
        // A dark card body protects the exact white/cyan/magenta art on
        // the lit face, without altering the ordinary portable card asset.
        source: Qt.colorEqual(root.fillColor, Colors.yellow)
            ? "../assets/icons/save-card-light-face.svg"
            : "../assets/icons/save-card.svg"
        // Rasterize the actual SVG at the device-pixel size of its fitted
        // face. Fixed 128px raster + bilinear downsample drops subpixel
        // silhouette strokes differently at each compact button width.
        sourceSize.width: Math.max(1, pixelWidth)
        sourceSize.height: Math.max(1, pixelHeight)
        fillMode: Image.PreserveAspectFit
        smooth: true
    }
}
