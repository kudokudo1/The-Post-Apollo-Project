import QtQuick
import Qt5Compat.GraphicalEffects

// Shared TimeHashText mixed-ink hash recipe. The actual foreground is
// caller-owned and remains the sole visible/selectable text run.
Item {
    id:root
    required property Item glyph
    required property string markup
    required property color ink
    GohuText {
        id:mask
        anchors.fill:parent
        visible:false
        documentSelectionRole:"exclude"
        text:root.markup
        textFormat:root.glyph.textFormat
        color:root.ink
        font:root.glyph.font
        fontSizeMode:root.glyph.fontSizeMode
        minimumPixelSize:root.glyph.minimumPixelSize
        elide:root.glyph.elide
        wrapMode:root.glyph.wrapMode
        horizontalAlignment:root.glyph.horizontalAlignment
        verticalAlignment:root.glyph.verticalAlignment
    }
    GaussianBlur {
        anchors.fill:mask
        source:mask.Window.window!==null?mask:null
        radius:VisualLanguage.textHashRadius
        samples:VisualLanguage.textHashSamples
        opacity:VisualLanguage.textHashOpacity
        transparentBorder:true
    }
}
