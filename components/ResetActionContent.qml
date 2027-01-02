import QtQuick
import QtQuick.Controls as Controls

// Visual only. The owning ActionButton retains all pointer, key, tooltip,
// availability and action semantics. A narrow square is icon-only.
Item {
    id: root
    property string caption: "RESET"
    property color ink: Colors.white
    property int captionPixelSize: 10
    property bool compactIconOnly: false
    property bool glowEnabled: true
    // Null retains the exact established static reset art. A genuine repeat
    // owner may supply its current receipt projection (phase/progress).
    property var repeatLifecycle: null
    property color failureInk: Colors.red
    property bool reducedMotion: false
    property var activationTarget: null
    property string activationMode: "triggered"
    property bool showToolTip: false
    property string tooltipText: caption
    Controls.ToolTip.visible: showToolTip && visible
    Controls.ToolTip.text: tooltipText
    Controls.ToolTip.delay: 500
    readonly property real artworkSize: Math.max(0,Math.min(width-4,height-4,24))
    readonly property bool captioned: !compactIconOnly && width > height*1.2
        && caption.length > 0 && width >= artworkSize + captionLabel.implicitWidth + 8
    readonly property real combinedWidth: artworkSize+(captioned?captionLabel.implicitWidth+3:0)
    readonly property Item artworkItem: repeatLifecycle ? loadingGlyph.item : glyph
    ResetOuroborosArtwork {
        id:glyph
        objectName:"resetOuroborosArtwork"
        visible: !root.repeatLifecycle
        x:(parent.width-root.combinedWidth)/2
        anchors.verticalCenter:parent.verticalCenter
        width:root.artworkSize
        height:width
        ink:root.ink
        activationTarget: root.repeatLifecycle ? null : root.activationTarget
        activationMode: root.activationMode
        reducedMotion: root.reducedMotion
    }
    Loader {
        id:loadingGlyph
        anchors.fill:glyph
        active:!!root.repeatLifecycle
        sourceComponent:LoadingOuroboros {
            objectName:"repeatLoadingOuroborosArtwork"
            phase:root.repeatLifecycle?.phase ?? "idle"
            progress:root.repeatLifecycle?.progress ?? -1
            ink:root.ink
            failureInk:root.failureInk
            reducedMotion:root.reducedMotion || !!root.repeatLifecycle?.reducedMotion
        }
    }
    ArtworkHashGlow {
        anchors.fill:glyph
        safeSource:root.artworkItem
        requestedVisible:root.visible&&root.glowEnabled
        stateOpacity:requestedVisible?1:0
        z:-1
    }
    GohuText {
        id:captionLabel
        objectName:"resetRenderedCaption"
        visible:root.captioned
        text:root.caption
        font.pixelSize:root.captionPixelSize
        color:root.ink
        anchors.verticalCenter:parent.verticalCenter
        x:glyph.x+glyph.width+3
        documentSelectionRole:"control"
    }
    TextHashGlow {
        safeSource:root.glowEnabled&&captionLabel.visible?captionLabel:null
        requestedVisible:root.visible&&root.glowEnabled&&captionLabel.visible
        foregroundColor:root.ink
        z:-1
    }
}
