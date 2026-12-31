import QtQuick

// Shared TimeHashText mixed-ink hash recipe. The actual foreground is
// caller-owned and remains the sole visible/selectable text run.
Item {
    id:root
    required property Item glyph
    required property string markup
    required property color ink
    property bool forceMarkup:false
    property bool glowActive:true
    readonly property alias maskItem:mask
    GohuText {
        id:mask
        anchors.fill:parent
        visible:false
        documentSelectionRole:"exclude"
        text:root.markup
        textFormat:root.forceMarkup?Text.StyledText:root.glyph.textFormat
        color:root.ink
        font:root.glyph.font
        fontSizeMode:root.glyph.fontSizeMode
        minimumPixelSize:root.glyph.minimumPixelSize
        elide:root.glyph.elide
        wrapMode:root.glyph.wrapMode
        horizontalAlignment:root.glyph.horizontalAlignment
        verticalAlignment:root.glyph.verticalAlignment
        leftPadding:root.glyph.leftPadding
        rightPadding:root.glyph.rightPadding
        topPadding:root.glyph.topPadding
        bottomPadding:root.glyph.bottomPadding
        lineHeight:root.glyph.lineHeight
        lineHeightMode:root.glyph.lineHeightMode
    }
    SafeGaussianBlur {
        anchors.fill:mask
        safeSource:mask
        requestedVisible:root.visible&&root.glowActive
        radius:VisualLanguage.textHashRadius
        samples:VisualLanguage.textHashSamples
        opacity:VisualLanguage.textHashOpacity
        transparentBorder:true
    }
}
