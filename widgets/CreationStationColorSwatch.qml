import QtQuick
import "CreationStationPickerIcons.js" as PickerIcons

// The already-authored 16px Post Apollo pixel star is the actual ink. A
// neutral backing is presentation only, never a modified source color.
Item {
    id: swatch
    required property color ink
    property real maximumGlyphSize: 16
    readonly property color contrastColor: "#C7D0D2"
    readonly property real luminance: .2126*linear(ink.r)+.7152*linear(ink.g)+.0722*linear(ink.b)
    // Against a near-black chassis, these colors have insufficient contrast.
    readonly property bool contrastNeeded: ink.a>0 && luminance<.10
    readonly property alias glyphItem: glyph
    function linear(channel) {
        return channel<=.04045 ? channel/12.92 : Math.pow((channel+.055)/1.055,2.4);
    }
    Rectangle {
        objectName:"creationStationSwatchBacking"
        anchors.centerIn:parent
        width:glyph.width;height:glyph.height
        color:swatch.contrastColor
        radius:1
        visible:swatch.contrastNeeded
    }
    Image {
        id:glyph
        objectName:"creationStationSwatchInk"
        anchors.centerIn:parent
        width:Math.max(0,Math.min(swatch.maximumGlyphSize,swatch.width,swatch.height))
        height:width
        sourceSize:Qt.size(16,16)
        smooth:false
        visible:swatch.ink.a>0
        source:"data:image/svg+xml;base64,"+Qt.btoa(PickerIcons.svg("star",String(swatch.ink)))
    }
}
