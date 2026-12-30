import QtQuick
import "CreationStationColorMath.js" as ColorMath

// A session-local ink choice. The shared picker can edit it without touching
// canonical Colors, Hologram, artboard/layer content or any guide appearance.
QtObject {
    id: ink
    objectName: "soulColorDraft"
    property var slots: ({primary:{h:0,s:0,v:1},secondary:{h:0,s:0,v:0}})
    property string activeSlot:"primary"
    property string frontSlot:"primary"
    readonly property var hsv:slots[frontSlot]
    readonly property int selectedAlpha:activeSlot==="transparent"?0:255
    function slotHex(slot){const v=slots[slot];return v?ColorMath.hex(v.h,v.s,v.v):null;}
    function selectSlot(slot){if(!["primary","secondary","transparent"].includes(slot))return false;gestureBefore=null;activeSlot=slot;if(slot!=="transparent")frontSlot=slot;return true;}
    function swapSlots(){return selectSlot(frontSlot==="primary"?"secondary":"primary");}
    function toggleTransparency(){return selectSlot(activeSlot==="transparent"?frontSlot:"transparent");}
    property string pickerShape: "star"
    readonly property real hue: hsv.h
    readonly property real saturation: hsv.s
    readonly property real brightness: hsv.v
    readonly property string selectedHex: ColorMath.hex(hue,saturation,brightness)
    readonly property color selectedColor: selectedAlpha===0?"transparent":selectedHex
    property var gestureBefore: null
    function selectShape(shape) {
        if(!ColorMath.shapes.includes(shape))return false;
        pickerShape=shape;return true;
    }
    function beginEditGesture() {
        if(gestureBefore===null)gestureBefore={h:hue,s:saturation,v:brightness};
    }
    function endEditGesture() { gestureBefore=null; }
    function gradientColors(){const first=frontSlot,other=first==="primary"?"secondary":"primary";return [{hex:slotHex(first),alpha:selectedAlpha},{hex:slotHex(activeSlot==="transparent"?first:other),alpha:255}];}
    function sampleRgba(r,g,b,a){
        if(![r,g,b,a].every(v=>Number.isInteger(v)&&v>=0&&v<=255))return false;
        if(a===0)return selectSlot("transparent");
        const value="#"+[r,g,b].map(v=>v.toString(16).padStart(2,"0")).join("");
        const hsv=ColorMath.fromHex(value,hue);return hsv?editHsv(hsv.h,hsv.s,hsv.v):false;
    }
    function editHsv(h,s,v) {
        if(!ColorMath.validHsv(h,s,v))return false;
        if(activeSlot==="transparent")selectSlot(frontSlot);
        const next=Object.assign({},slots);next[frontSlot]={h:ColorMath.hueTurn(h),s:ColorMath.unit(s),v:ColorMath.unit(v)};slots=next;
        return true;
    }
}
