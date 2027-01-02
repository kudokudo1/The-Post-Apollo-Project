import QtQuick

// A visual-only affirmative symbol. Narrow controls show the icon alone;
// roomy rectangular ones may retain their readable original caption.
Item {
    id: root
    property string caption: "OK"
    property int captionPixelSize: 10
    property color ink: Colors.white
    property color glowInk: Colors.omnitrix
    property bool available: true
    property bool glowEnabled: true
    property bool hovered: false
    property bool pressed: false
    property bool selected: false
    readonly property real artworkSize: Math.max(0,Math.min(width-4,height-4,32))
    readonly property bool captioned: width>height*1.2 && caption.length>0
        && width>=artworkSize+captionLabel.implicitWidth+8
    readonly property real combinedWidth: artworkSize+(captioned?captionLabel.implicitWidth+3:0)
    readonly property alias artworkItem: glyph
    ConfirmationArtwork {
        id: glyph
        objectName: "confirmationStarCuffArtwork"
        x: (parent.width-root.combinedWidth)/2
        anchors.verticalCenter: parent.verticalCenter
        width: root.artworkSize; height: width
        ink: root.ink
        opacity: root.available?1:.4
    }
    TextHashGlow {
        safeSource: root.glowEnabled && root.available?glyph:null
        requestedVisible: root.visible && root.glowEnabled && root.available
        foregroundColor: root.ink
        preferredGlowColor: root.glowInk
        modeButtonRecipe: true
        modeSelected: root.selected
        modeHovered: root.hovered
        modePressed: root.pressed
        z: -1
    }
    GohuText {
        id: captionLabel
        objectName: "confirmationRenderedCaption"
        visible: root.captioned
        text: root.caption
        font.pixelSize: root.captionPixelSize
        color: root.ink
        opacity: root.available?1:.4
        anchors.verticalCenter: parent.verticalCenter
        x: glyph.x+glyph.width+3
        documentSelectionRole: "control"
    }
}
