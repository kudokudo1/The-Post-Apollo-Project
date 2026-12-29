import QtQuick
import "../components"
import "CreationStationCanvasFormatPolicy.js" as Format

// The actual shared WidgetHashText used by WidgetChrome. This is a
// presentation specimen only: no close/reload/management buttons or actions.
// WidgetChrome's real 12px inset, 34px row, 6px divider gap and 1px divider
// are scaled with the assembly; large corners keep ink inside the contour.
Item {
    id: decoration
    required property var shape
    required property real previewScale
    required property color ink
    readonly property var format: Format.normalize(shape?.format)
    readonly property string placement: format?.headerPlacement ?? "off"
    readonly property bool headerVisible: placement!=="off"
    readonly property real safeX: Math.min(width/2,Math.max(12*previewScale,
        (shape.cornerRadius ?? 0)*previewScale,(shape.chamferCut ?? 0)*previewScale,
        Format.borderWidth(shape,previewScale,1)))
    readonly property real safeY: Math.min(height/2,Math.max(12*previewScale,
        Format.borderWidth(shape,previewScale,1)))
    readonly property real rowHeight: Math.max(0,Math.min(34*previewScale,height-2*safeY))
    readonly property real rowTop: placement==="bottom"?height-safeY-rowHeight:safeY
    readonly property real separatorY: Math.max(safeY,Math.min(height-safeY-1,
        !headerVisible?height/2:placement==="bottom"?rowTop-6*previewScale:rowTop+rowHeight+6*previewScale))
    visible: !!format && (headerVisible || format.dividerVisible)
    z: 5
    clip: true
    WidgetHashText {
        objectName:"creationStationFormatHeading_"+decoration.shape.id
        x: decoration.safeX; y: decoration.rowTop
        width: Math.max(0,decoration.width-2*x)
        height: decoration.rowHeight
        visible: decoration.headerVisible && width>0 && height>0
        ownerGlowActive: visible
        text: "WIDGET //"
        textFormat: Text.PlainText
        color: decoration.ink
        font.pixelSize: Math.max(1,Math.round(16*decoration.previewScale))
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    Rectangle {
        objectName:"creationStationFormatDivider_"+decoration.shape.id
        x: decoration.safeX; y: decoration.separatorY
        width: Math.max(0,decoration.width-2*x)
        height: Math.max(1,decoration.previewScale)
        visible: !!decoration.format && decoration.format.dividerVisible && width>0
        color: decoration.ink
    }
}
