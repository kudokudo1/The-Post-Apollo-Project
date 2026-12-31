import QtQuick
import "NetworkTextInk.js" as Ink

// Network observation captions. Raw data remains the public text/selection;
// only explicitly admitted telemetry separators get a different face color.
// The canonical hash mask samples a separate hidden glyph, never the UI,
// document selection overlay, or an editable (possibly secret) input.
Item {
    id: root
    property string text: ""
    property int textFormat: Text.AutoText
    property bool telemetry: false
    property bool speedNotation:false
    property color notationGlowColor:"transparent"
    property bool hyphenNotation:false // only admitted UI punctuation, never arbitrary identity data
    property bool glowEnabled:true
    property bool literalText:false
    property var literalValues:[]
    property color percentageColor: color
    property alias color: glyph.color
    property alias font: glyph.font
    property alias fontSizeMode: glyph.fontSizeMode
    property alias minimumPixelSize: glyph.minimumPixelSize
    property int elide: Text.ElideNone
    property alias wrapMode: glyph.wrapMode
    property alias horizontalAlignment: glyph.horizontalAlignment
    property alias verticalAlignment: glyph.verticalAlignment
    readonly property alias face: glyph
    readonly property alias contentWidth: glyph.contentWidth
    readonly property alias contentHeight: glyph.contentHeight
    implicitWidth: measureRight ? Math.ceil(natural.advanceWidth) : glyph.implicitWidth
    implicitHeight: glyph.implicitHeight
    baselineOffset: glyph.baselineOffset

    function halo(ink) {return Ink.halo(ink,Colors.white,Colors.cyan);}
    // Qt's native TextMetrics performs the actual width-constrained right
    // elision. Paint the measured final glyph explicitly, so it cannot inherit
    // a neighboring semantic face. Raw selection and Accessible text stay whole.
    readonly property bool measureRight:elide===Text.ElideRight&&wrapMode===Text.NoWrap
        &&fontSizeMode===Text.FixedSize&&text.indexOf("\n")<0
    TextMetrics{id:natural;font:glyph.font;text:root.text}
    TextMetrics{id:metrics;font:glyph.font;text:root.text;elide:Text.ElideRight;elideWidth:root.width}
    readonly property string renderedPlain:measureRight&&width>0?metrics.elidedText:text
    function layout(mask){return Ink.runs(text,renderedPlain,literalValues,literalText,telemetry,String(color),String(percentageColor),String(Colors.white),String(Colors.cyan),mask,hyphenNotation,speedNotation,notationGlowColor.a>0?String(notationGlowColor):null);}
    function runs(mask){return layout(mask).markup;}
    readonly property bool mixed:layout(false).mixed
    readonly property bool glowReady: glowEnabled && visible && text.length>0 && width>0 && height>0
        && width*height<=64000 && GraphicsInfo.api!==GraphicsInfo.Software
    GohuText {
        id:glyph
        anchors.fill:parent
        textFormat:root.mixed?Text.StyledText:Text.PlainText
        elide:root.measureRight?Text.ElideNone:root.elide
        text:root.mixed?root.runs(false):root.renderedPlain
        documentSelectionValue:root.text
    }
    // Once allocated, keep the mask host stable. Hiding or retiring a row
    // disconnects its actual sampled source, rather than destroying the
    // shader subtree during the same list geometry polish.
    property bool glowAllocated:false
    onGlowReadyChanged:if(glowReady)glowAllocated=true
    Component.onCompleted:if(glowReady)glowAllocated=true
    Loader {
        anchors.fill:parent
        z:-1
        active:root.glowAllocated
        sourceComponent:TextHashInkMask {
            glowActive:root.glowReady
            glyph:root.face
            markup:root.mixed?root.runs(true):root.renderedPlain
            ink:root.halo(root.color)
        }
    }
}
