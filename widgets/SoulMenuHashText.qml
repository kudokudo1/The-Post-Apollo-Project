import QtQuick
import "../components"
import "SoulMenuInk.js" as Ink

// One actual foreground glyph and one lifetime-guarded, separately painted
// halo mask. All layout measurements/padding come from the SAME native glyph.
// Public text remains raw, including exact selectable/copy text.
Item{
    id:root
    property string text:""
    property color contextColor:"transparent"
    property bool glowEnabled:true
    property bool modelInk:false
    property bool colorWordInk:false
    property bool unitLabel:false
    property bool literalText:false
    property var literalValues:[]
    property bool surfaceSelectable:true
    property string surfaceRole:"ordinary"
    property var selectedTextDraftHandoff:null
    property alias color:glyph.color
    property alias font:glyph.font
    property alias fontSizeMode:glyph.fontSizeMode
    property alias minimumPixelSize:glyph.minimumPixelSize
    property alias wrapMode:glyph.wrapMode
    property alias horizontalAlignment:glyph.horizontalAlignment
    property alias verticalAlignment:glyph.verticalAlignment
    property alias leftPadding:glyph.leftPadding
    property alias rightPadding:glyph.rightPadding
    property alias topPadding:glyph.topPadding
    property alias bottomPadding:glyph.bottomPadding
    property alias lineHeight:glyph.lineHeight
    property alias lineHeightMode:glyph.lineHeightMode
    property int elide:Text.ElideNone
    readonly property alias face:glyph
    readonly property alias contentWidth:glyph.contentWidth
    readonly property alias contentHeight:glyph.contentHeight
    readonly property alias lineCount:glyph.lineCount
    readonly property bool truncated:glyph.truncated||renderedPlain!==text
    readonly property var surfaceEditor:glyph.surfaceEditor
    readonly property string documentSelectionValue:text
    readonly property var palette:({white:String(Colors.white),cyan:String(Colors.cyan),yellow:String(Colors.yellow),orange:String(Colors.orange),green:String(Colors.green),omnitrix:String(Colors.omnitrix),red:String(Colors.red),blue:String(Colors.blue),magenta:String(Colors.magenta)})
    readonly property bool measureRight:elide===Text.ElideRight&&wrapMode===Text.NoWrap&&fontSizeMode===Text.FixedSize&&!text.includes("\n")
    TextMetrics{id:natural;font:glyph.font;text:root.text}
    TextMetrics{id:metrics;font:glyph.font;text:root.text;elide:Text.ElideRight;elideWidth:Math.max(0,root.width-root.leftPadding-root.rightPadding)}
    readonly property string renderedPlain:measureRight&&width>0?metrics.elidedText:text
    readonly property var inkLayout:Ink.layout(text,renderedPlain,String(color),contextColor.a>0?String(contextColor):null,palette,modelInk,literalValues,literalText,unitLabel,colorWordInk)
    readonly property color resolvedHalo:inkLayout.glowColor
    readonly property bool glowReady:glowEnabled&&visible&&text.length>0&&width>0&&height>0&&width*height<=64000&&GraphicsInfo.api!==GraphicsInfo.Software
    readonly property alias inkMask:maskLoader.item
    implicitWidth:measureRight?Math.ceil(natural.advanceWidth)+leftPadding+rightPadding:glyph.implicitWidth
    implicitHeight:glyph.implicitHeight
    baselineOffset:glyph.baselineOffset
    SelectableGohuText{
        id:glyph;anchors.fill:parent
        surfaceSelectable:root.surfaceSelectable
        surfaceRole:root.surfaceRole
        selectionUsesDocumentValue:true
        selectedTextDraftHandoff:root.selectedTextDraftHandoff
        selectionPresentationTruncated:root.truncated
        documentSelectionRole:root.truncated?"exclude":selectionAdmitted?"auto":"exclude"
        documentSelectionValue:root.text
        textFormat:root.inkLayout.faceMixed?Text.StyledText:Text.PlainText
        text:root.inkLayout.faceMixed?root.inkLayout.face:root.renderedPlain
        elide:root.measureRight?Text.ElideNone:root.elide
    }
    Loader{id:maskLoader;anchors.fill:parent;z:-1;active:root.glowReady;sourceComponent:TextHashInkMask{
        glyph:root.face;markup:root.inkLayout.mask;ink:root.resolvedHalo;forceMarkup:true
    }}
}
