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
    property var devices:[]
    property string selectedDeviceId:""
    // Legacy right/middle settings remain fallback defaults only. Physical
    // positions are not implied by Qt's mouse-compatible signal names.
    readonly property var selectedDevice:devices.find(d=>d.id===selectedDeviceId)??null
    function deviceId(d){
        if(!d||d.type!==PointerDevice.Stylus&&d.type!==PointerDevice.Airbrush)return "";
        const sys=d.systemId;
        return sys===undefined||sys===null||!Number.isSafeInteger(Number(sys))||Number(sys)<=0?"":String(d.type)+":"+String(sys);
    }
    function signalId(button){
        const n=Number(button);
        // Exclude tip (left), no button, and multibit combinations.
        return Number.isSafeInteger(n)&&n>=2&&n<=0x08000000&&(n&(n-1))===0?"button-"+n:"";
    }
    function signalLabel(id){
        if(id==="button-2")return "SECONDARY SIGNAL";
        if(id==="button-4")return "AUXILIARY SIGNAL";
        const n=Number(id.slice(7));return Number.isInteger(n)&&n>=8?"SIGNAL "+Math.log2(n):"UNKNOWN SIGNAL";
    }
    function selectDevice(id){if(!devices.some(d=>d.id===id))return false;selectedDeviceId=id;return true;}
    function recordDevice(d,button=0){
        const id=deviceId(d);if(!id)return false;
        const existing=devices.find(v=>v.id===id);
        if(!existing&&devices.length>=16)return false;
        const keys=existing?existing.buttons.slice():[],signal=signalId(button);
        if(existing&&(!signal||keys.includes(signal))&&existing.name===String(d.name||"Tablet").slice(0,128)&&existing.count===(Number(d.buttonCount)||0))return true;
        if(signal&&!keys.includes(signal))keys.push(signal);
        const row={id:id,name:String(d.name||"Tablet").slice(0,128),count:Number(d.buttonCount)||0,buttons:keys,bindings:existing?.bindings??{}};
        devices=existing?devices.map(v=>v.id===id?row:v):devices.concat([row]);
        if(!selectedDeviceId)selectedDeviceId=id;
        return true;
    }
    function actionFor(device,button){
        const id=deviceId(device),signal=signalId(button);
        if(!signal||!device||device.type!==PointerDevice.Stylus&&device.type!==PointerDevice.Airbrush)return "none";
        if(!id)return signal==="button-2"?rightAction:signal==="button-4"?middleAction:"none";
        const row=devices.find(d=>d.id===id);
        if(!row||!row.buttons.includes(signal))return "none";
        return row.bindings[signal]??(signal==="button-2"?rightAction:signal==="button-4"?middleAction:"none");
    }
    function selectedAction(signal){
        const d=selectedDevice;if(!d||!d.buttons.includes(signal))return "none";
        return d.bindings[signal]??(signal==="button-2"?rightAction:signal==="button-4"?middleAction:"none");
    }
    function setDeviceAction(signal,action){
        const d=selectedDevice;if(!d||!d.buttons.includes(signal)||!actions.includes(action))return false;
        const bindings=Object.assign({},d.bindings);bindings[signal]=action;
        devices=devices.map(v=>v.id===d.id?Object.assign({},v,{bindings:bindings}):v);return true;
    }
    readonly property var actions:["none","undo","redo","swap","hand","pencil"]
    function setAction(button,action){if(!actions.includes(action)||!["right","middle"].includes(button))return false;if(button==="right")rightAction=action;else middleAction=action;return true;}
    function ratio(p){if(!Number.isFinite(p))return 1;return Math.max(.01,Math.min(1,Math.pow(Math.max(0,Math.min(1,p)),curve/100)*sensitivity/100));}
    function observe(point){
        const d=point?.device;if(!d||d.type!==PointerDevice.Stylus&&d.type!==PointerDevice.Airbrush)return false;
        recordDevice(d);
        const caps=d.capabilities,hasPressure=!!(caps&PointerDevice.Pressure),hasRotation=!!(caps&PointerDevice.Rotation);
        observation={name:d.name||"Tablet",pressure:hasPressure&&Number.isFinite(point.pressure)?point.pressure:null,
            rotation:hasRotation&&Number.isFinite(point.rotation)?point.rotation:null,tilt:!!(caps&(PointerDevice.XTilt|PointerDevice.YTilt)),buttons:d.buttonCount,pressedButtons:point.pressedButtons};
        return true;
    }
    function stroke(base,point,step=1){
        if(!pressureEnabled||!point?.device||base.thickness<1||base.opacity<1||!(point.device.capabilities&PointerDevice.Pressure))return base;
        const p=ratio(point.pressure);return {thickness:pressureTarget==="width"?Math.min(base.thickness,Math.max(1,Math.round(base.thickness*p/step)*step)):base.thickness,opacity:pressureTarget==="opacity"?Math.min(100,Math.max(1,Math.round(base.opacity*p))):base.opacity};
    }
    function reset(){pressureEnabled=false;sensitivity=100;curve=100;pressureTarget="width";rightAction="none";middleAction="none";devices=devices.map(d=>Object.assign({},d,{bindings:{}}));}
}
