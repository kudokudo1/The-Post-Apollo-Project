import QtQuick
import "CreationStationColorMath.js" as ColorMath

// A session-local ink choice. The shared picker can edit it without touching
// canonical Colors, Hologram, artboard/layer content or any guide appearance.
QtObject {
    id: ink
    objectName: "soulColorDraft"
    property var hsv: ({h:0,s:0,v:1})
    property string pickerShape: "circle"
    readonly property real hue: hsv.h
    readonly property real saturation: hsv.s
    readonly property real brightness: hsv.v
    readonly property string selectedHex: ColorMath.hex(hue,saturation,brightness)
    readonly property color selectedColor: selectedHex
    property var gestureBefore: null
    function selectShape(shape) {
        if(!ColorMath.shapes.includes(shape))return false;
        pickerShape=shape;return true;
    }
    function beginEditGesture() {
        if(gestureBefore===null)gestureBefore={h:hue,s:saturation,v:brightness};
    }
    function endEditGesture() { gestureBefore=null; }
    function editHsv(h,s,v) {
        if(!ColorMath.validHsv(h,s,v))return false;
        hsv={h:ColorMath.hueTurn(h),s:ColorMath.unit(s),v:ColorMath.unit(v)};
        return true;
    }
}
