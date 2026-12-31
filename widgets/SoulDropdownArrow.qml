import QtQuick
import "../components"

// ResizeButton's actual PA arrowheads (not ▾/▴), with the same measured
// ink-centering principle. Fit the real silhouette to the indicator cell.
Item {
    id:arrow
    objectName:"soulComboArrow"
    property bool expanded:false
    property color ink:Colors.yellow
    readonly property string glyph:expanded?"⮝":"⮟"
    readonly property rect glyphBounds:measure.tightBoundingRect
    readonly property real opticalScale:Math.max(0,Math.min((width-2)/Math.max(1,glyphBounds.width),(height-4)/Math.max(1,glyphBounds.height)))
    readonly property real opticalWidth:glyphBounds.width*opticalScale
    readonly property real opticalHeight:glyphBounds.height*opticalScale
    enabled:false
    TextMetrics{id:measure;font:face.font;text:face.text}
    GohuText{
        id:face;text:arrow.glyph;color:arrow.ink
        font.pixelSize:24;elide:Text.ElideNone
        width:Math.max(1,measure.advanceWidth);height:Math.max(1,implicitHeight)
        scale:arrow.opticalScale;transformOrigin:Item.Center
        x:(arrow.width-width)/2+scale*(width/2-arrow.glyphBounds.x-arrow.glyphBounds.width/2)
        y:(arrow.height-height)/2+scale*(height/2-baselineOffset-arrow.glyphBounds.y-arrow.glyphBounds.height/2)
        horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
    }
}
