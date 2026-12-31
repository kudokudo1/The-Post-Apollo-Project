import QtQuick

// Network observation captions. Raw data remains the public text/selection;
// only explicitly admitted telemetry separators get a different face color.
// The canonical hash mask samples a separate hidden glyph, never the UI,
// document selection overlay, or an editable (possibly secret) input.
Item {
    id: root
    property string text: ""
    property int textFormat: Text.AutoText
    property bool telemetry: false
    property color percentageColor: color
    property alias color: glyph.color
    property alias font: glyph.font
    property alias fontSizeMode: glyph.fontSizeMode
    property alias minimumPixelSize: glyph.minimumPixelSize
    property alias elide: glyph.elide
    property alias wrapMode: glyph.wrapMode
    property alias horizontalAlignment: glyph.horizontalAlignment
    property alias verticalAlignment: glyph.verticalAlignment
    readonly property alias face: glyph
    readonly property alias contentWidth: glyph.contentWidth
    readonly property alias contentHeight: glyph.contentHeight
    implicitWidth: glyph.implicitWidth
    implicitHeight: glyph.implicitHeight
    baselineOffset: glyph.baselineOffset

    function escaped(value) {
        return value.replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;");
    }
    function halo(ink) {
        return ink === Colors.white || String(ink).toLowerCase() === "#ffffff" ? Colors.cyan : ink;
    }
    function colored(value,ink) {
        return '<font color="'+String(ink)+'">'+escaped(value)+'</font>';
    }
    function runs(mask) {
        const bits = text.split(/(\d+%|%|•)/g);
        return bits.map((token,i)=>{
            if(i%2===0)return colored(token,mask?halo(color):color);
            if(token==="%"||token==="•")return colored(token,mask?Colors.cyan:Colors.white);
            return colored(token.slice(0,-1),mask?halo(percentageColor):percentageColor)
                +colored("%",mask?Colors.cyan:Colors.white);
        }).join("");
    }
    readonly property bool mixed: telemetry && /[%•]/.test(text)
    readonly property bool glowReady: visible && text.length>0 && width>0 && height>0
        && width*height<=64000 && GraphicsInfo.api!==GraphicsInfo.Software
    GohuText {
        id:glyph
        anchors.fill:parent
        textFormat:root.mixed?Text.StyledText:Text.PlainText
        text:root.mixed?root.runs(false):root.text
        documentSelectionValue:root.text
    }
    Loader {
        anchors.fill:parent
        z:-1
        active:root.glowReady
        sourceComponent:TextHashInkMask {
            glyph:root.face
            markup:root.mixed?root.runs(true):root.text
            ink:root.halo(root.color)
        }
    }
}
