import QtQuick

// A real navigation Back variant of the canonical X-dagger. Rotate only
// the glyph inside an untransformed sampled host, never the hit/rim/glow.
// The actual dagger points down; +90 in Qt screen space points it left.
CrossCloseButton {
    id: button
    property string backCaption: ""
    property bool elideBackCaption: false
    signal backRequested()
    Accessible.name: backCaption || "Back"
    showLabel: false
    labelPixelSize: Math.round(Math.min(width,height*17/16)*20/34)
    contentGlowSource: backArt
    trackCustomGlowLocally: true
    onCloseRequested: backRequested()
    Item {
        id: backArt
        objectName: "backDaggerArtwork"
        anchors.centerIn: parent
        width: button.backCaption.length ? Math.max(0,button.width-6) : Math.min(button.width,button.height)
        height: Math.min(button.width,button.height)
        GohuText {
            objectName: "backDaggerGlyph"
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: button.backCaption.length ? 0 : -button.labelCenterOffsetY
            width: parent.width
            text: button.backCaption || button.label
            textFormat: Text.PlainText
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: button.backCaption.length ? 10 : button.labelPixelSize
            minimumPixelSize: 7
            fontSizeMode: Text.HorizontalFit
            elide: button.elideBackCaption && button.backCaption.length ? Text.ElideRight : Text.ElideNone
            rotation: button.backCaption.length ? 0 : 90
            color: button.foregroundColor
        }
    }
}
