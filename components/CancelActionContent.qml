import QtQuick

// Passive presentation for specialized physical/contextual action surfaces.
// This is the same exact Stop artwork and caption as ordinary CancelButton.
Item {
    id: content
    property string caption: "CANCEL"
    property color ink: Colors.white
    property int captionPixelSize: 11
    property bool compactIconOnly: false
    property bool glowEnabled: true
    readonly property alias artworkItem: glyph
    readonly property real artHeight: Math.max(0,Math.min(height-4,24,width*24/32))
    readonly property real artWidth: artHeight*32/24
    readonly property string cancelCaption: caption.toUpperCase() === "X" ? ""
        : caption.replace(/^cancel(?:\s*\/\/)?\s*/i, "").trim()
    readonly property bool captioned: !compactIconOnly && width>height*1.2
        && cancelCaption.length>0 && width>=artWidth+captionLabel.implicitWidth+6
    readonly property real totalWidth: artWidth + (captioned ? captionLabel.implicitWidth+2 : 0)
    MediaTransportGlyph {
        id: glyph
        objectName: "cancelStopArtwork"
        width:content.artWidth
        height:content.artHeight
        anchors.verticalCenter:parent.verticalCenter
        x:(parent.width-content.totalWidth)/2
        symbol:"stop"
        ink:content.ink
        stopColor:Colors.red
    }
    // One local blur-only RGB hash, never a second crisp source.
    ArtworkHashGlow {
        objectName:"cancelStopArtworkHash"
        anchors.fill:glyph
        safeSource:glyph
        requestedVisible:content.visible && content.glowEnabled
        stateOpacity:requestedVisible ? 1 : 0
        z:-1
    }
    GohuText {
        id:captionLabel
        objectName:"cancelRenderedCaption"
        visible:content.captioned
        text:content.cancelCaption
        font.pixelSize:content.captionPixelSize
        color:content.ink
        anchors.verticalCenter:parent.verticalCenter
        x:glyph.x+glyph.width+2
        documentSelectionRole:"control"
    }
}
