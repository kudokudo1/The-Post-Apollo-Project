import QtQuick
import "CreationStationColorMath.js" as ColorMath

// A session-local ink choice. The shared picker can edit it without touching
// canonical Colors, Hologram, artboard/layer content or any guide appearance.
QtObject {
    id: ink
    objectName: "soulColorDraft"
    property var slots: ({primary:{h:0,s:0,v:1},secondary:{h:0,s:0,v:0}})
    property string activeSlot:"primary"
    // Device-channel intent is separate from the existing display RGB ink.
    // The existing renderer remains RGB until a profile-backed document owner
    // is admitted. Scope is the active board identity; no extra palette.
    property var cmykIntents:({})
    property bool preserveCmykIntent:false
    function cmykKey(scope){return JSON.stringify([scope,frontSlot]);}
    function cmykValues(scope){
        const saved=cmykIntents[cmykKey(scope)];
        if(saved&&saved.hex===selectedHex)return saved.value;
        const r=channelValue("r")/255,g=channelValue("g")/255,b=channelValue("b")/255,k=1-Math.max(r,g,b),d=1-k;
        return {c:d?Math.round(100*(1-r-k)/d):0,m:d?Math.round(100*(1-g-k)/d):0,y:d?Math.round(100*(1-b-k)/d):0,k:Math.round(k*100)};
    }
    function setCmykChannel(scope,key,value){
        if(typeof scope!=="string"||!scope||!["c","m","y","k"].includes(key)||!Number.isFinite(value))return false;
        const next=Object.assign({},cmykValues(scope));next[key]=Math.max(0,Math.min(100,Math.round(value)));
        const rgb=["c","m","y"].map(ch=>Math.round(255*(1-next[ch]/100)*(1-next.k/100)));
        preserveCmykIntent=true;const ok=sampleRgba(rgb[0],rgb[1],rgb[2],255);preserveCmykIntent=false;
        if(!ok)return false;const all=Object.assign({},cmykIntents),keyName=cmykKey(scope);delete all[keyName];all[keyName]={hex:selectedHex,value:next};while(Object.keys(all).length>64)delete all[Object.keys(all)[0]];cmykIntents=all;return true;
    }
    function clearCmykIntent(){
        const all=Object.assign({},cmykIntents);let changed=false;
        for(const key of Object.keys(all))if(JSON.parse(key)[1]===frontSlot){delete all[key];changed=true;}
        if(changed)cmykIntents=all;
    }
    property string frontSlot:"primary"
    readonly property var hsv:slots[frontSlot]
    readonly property int selectedAlpha:activeSlot==="transparent"?0:255
    readonly property var rgb:ColorMath.rgb(hue,saturation,brightness)
    function channelValue(key){
        return key==="h"?Math.min(359,Math.round(hue*360)):key==="s"?Math.round(saturation*100):key==="v"?Math.round(brightness*100):Math.round(rgb[key]*255);
    }
    function setChannel(key,value){
        if(!Number.isFinite(value))return false;
        const integer=Math.round(value);
        if(key==="h")return editHsv(Math.max(0,Math.min(359,integer))/360,saturation,brightness);
        if(key==="s")return editHsv(hue,Math.max(0,Math.min(100,integer))/100,brightness);
        if(key==="v")return editHsv(hue,saturation,Math.max(0,Math.min(100,integer))/100);
        if(!["r","g","b"].includes(key))return false;
        const p={r:channelValue("r"),g:channelValue("g"),b:channelValue("b")};p[key]=Math.max(0,Math.min(255,integer));
        return sampleRgba(p.r,p.g,p.b,255);
    }
    function slotHex(slot){const v=slots[slot];return v?ColorMath.hex(v.h,v.s,v.v):null;}
    // Session-local genuine ink commits, newest first. No initial synthetic
    // record and no per-frame intermediate wheel-drag colours.
    readonly property int historyLimit:64
    property var colorHistory:[]
    property bool gestureTouched:false
    function recordSelection(){
        const current={hex:selectedAlpha===0?null:selectedHex,alpha:selectedAlpha,h:hue,s:saturation,v:brightness};
        const first=colorHistory[0];
        if(first&&first.alpha===current.alpha&&first.hex===current.hex){
            // Same rendered colour: refresh latent HSV without a duplicate row.
            if(current.alpha!==0&&(first.h!==current.h||first.s!==current.s||first.v!==current.v))
                colorHistory=[current].concat(colorHistory.slice(1));
            return;
        }
        colorHistory=[current].concat(colorHistory.slice(0,historyLimit-1));
    }
    function selectSlot(slot){
        if(!["primary","secondary","transparent"].includes(slot))return false;
        if(gestureBefore!==null)endEditGesture();
        activeSlot=slot;if(slot!=="transparent")frontSlot=slot;
        recordSelection();return true;
    }
    function selectHex(hex){
        if(typeof hex!=="string"||!/^#[0-9a-fA-F]{6}$/.test(hex))return false;
        const value=ColorMath.fromHex(hex,hue);
        return !!value&&editHsv(value.h,value.s,value.v);
    }
    function recallColor(entry){
        if(!entry||!colorHistory.some(v=>v.alpha===entry.alpha&&v.hex===entry.hex&&v.h===entry.h&&v.s===entry.s&&v.v===entry.v))return false;
        if(entry.alpha===0)return selectSlot("transparent");
        return editHsv(entry.h,entry.s,entry.v);
    }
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
        if(gestureBefore===null){gestureBefore={h:hue,s:saturation,v:brightness};gestureTouched=false;}
    }
    function endEditGesture() { const touched=gestureBefore!==null&&gestureTouched;gestureBefore=null;gestureTouched=false;if(touched)recordSelection(); }
    function gradientColors(){const first=frontSlot,other=first==="primary"?"secondary":"primary";return [{hex:slotHex(first),alpha:selectedAlpha},{hex:slotHex(activeSlot==="transparent"?first:other),alpha:255}];}
    function sampleRgba(r,g,b,a){
        if(![r,g,b,a].every(v=>Number.isInteger(v)&&v>=0&&v<=255))return false;
        if(a===0)return selectSlot("transparent");
        const value="#"+[r,g,b].map(v=>v.toString(16).padStart(2,"0")).join("");
        const hsv=ColorMath.fromHex(value,hue);return hsv?editHsv(hsv.h,hsv.s,hsv.v):false;
    }
    function editHsv(h,s,v) {
        if(!ColorMath.validHsv(h,s,v))return false;
        if(activeSlot==="transparent")activeSlot=frontSlot;
        if(!preserveCmykIntent)clearCmykIntent();
        const next=Object.assign({},slots);next[frontSlot]={h:ColorMath.hueTurn(h),s:ColorMath.unit(s),v:ColorMath.unit(v)};slots=next;
        if(gestureBefore!==null)gestureTouched=true;else recordSelection();
        return true;
    }
}
