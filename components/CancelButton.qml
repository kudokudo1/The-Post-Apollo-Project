import QtQuick
import QtQuick.Controls as Controls

// A universal non-destructive abort action. The caller retains its actual
// transaction and lifecycle; the Hi-Fi transport's exact Stop artwork is
// sampled without creating a media transport or inventing a new glyph.
ActionButton {
    id: button
    property bool cancelActive: true
    accentColor: cancelActive ? Colors.red : Colors.cyan
    redDismissPress: cancelActive
    acceptedButtons: Qt.LeftButton
    label: "CANCEL"
    labelPixelSize: 11
    contentPadding: 2
    keyboardActivationSignal: "triggered"
    showLabel: !cancelActive
    Accessible.name: label.toUpperCase() === "X" ? "Cancel" : label
    Controls.ToolTip.visible: cancelActive && hovered && visible
    Controls.ToolTip.text: Accessible.name
    Controls.ToolTip.delay: 500

    readonly property real artHeight: Math.max(0,Math.min(height-4,24,width*24/32))
    readonly property real artWidth: artHeight*32/24
    readonly property bool captioned: cancelActive && width>height*1.2
        && label.toUpperCase() !== "X" && width>=artWidth+caption.implicitWidth+6
    readonly property real totalWidth: artWidth + (captioned ? caption.implicitWidth+2 : 0)
    contentGlowSource: cancelActive ? glyph : labelItem
    contentGlowBehindInk: true
    contentGlowRadius: VisualLanguage.textHashRadius
    contentGlowSamples: VisualLanguage.textHashSamples
    contentGlowIdleOpacity: VisualLanguage.textHashOpacity
    contentGlowHoverOpacity: VisualLanguage.textHashOpacity
    wideGlowEnabled: false
    MediaTransportGlyph {
        id: glyph
        objectName: "cancelStopArtwork"
        visible: button.cancelActive
        width:button.artWidth
        height:button.artHeight
        anchors.verticalCenter:parent.verticalCenter
        x:(parent.width-button.totalWidth)/2
        symbol:"stop"
        ink:button.foregroundColor
        stopColor:Colors.red
    }
    GohuText {
        id: caption
        objectName:"cancelRenderedCaption"
        visible:button.captioned
        text:button.label
        font.pixelSize:button.labelPixelSize
        color:button.foregroundColor
        anchors.verticalCenter:parent.verticalCenter
        x:glyph.x+glyph.width+2
        documentSelectionRole:"control"
    }
}
