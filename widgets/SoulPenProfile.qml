import QtQuick

// Local session only. No host/device configuration or raw key injection.
QtObject {
    id:root
    property bool pressureEnabled:false
    property int sensitivity:100
    property int curve:100
    property string pressureTarget:"width"
    property string rightAction:"none"
    property string middleAction:"none"
    property bool testMode:false
    property var observation:null
    readonly property var actions:["none","undo","redo","swap","hand","pencil"]
    function setAction(button,action){if(!actions.includes(action)||!["right","middle"].includes(button))return false;if(button==="right")rightAction=action;else middleAction=action;return true;}
    function ratio(p){if(!Number.isFinite(p))return 1;return Math.max(.01,Math.min(1,Math.pow(Math.max(0,Math.min(1,p)),curve/100)*sensitivity/100));}
    function observe(point){
        const d=point?.device;if(!d||d.type!==PointerDevice.Stylus&&d.type!==PointerDevice.Airbrush)return false;
        const caps=d.capabilities,hasPressure=!!(caps&PointerDevice.Pressure),hasRotation=!!(caps&PointerDevice.Rotation);
        observation={name:d.name||"Tablet",pressure:hasPressure&&Number.isFinite(point.pressure)?point.pressure:null,
            rotation:hasRotation&&Number.isFinite(point.rotation)?point.rotation:null,tilt:!!(caps&(PointerDevice.XTilt|PointerDevice.YTilt)),buttons:d.buttonCount,pressedButtons:point.pressedButtons};
        return true;
    }
    function stroke(base,point,step=1){
        if(!pressureEnabled||!point?.device||base.thickness<1||base.opacity<1||!(point.device.capabilities&PointerDevice.Pressure))return base;
        const p=ratio(point.pressure);return {thickness:pressureTarget==="width"?Math.min(base.thickness,Math.max(1,Math.round(base.thickness*p/step)*step)):base.thickness,opacity:pressureTarget==="opacity"?Math.min(100,Math.max(1,Math.round(base.opacity*p))):base.opacity};
    }
    function reset(){pressureEnabled=false;sensitivity=100;curve=100;pressureTarget="width";rightAction="none";middleAction="none";}
}
