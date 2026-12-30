.pragma library

// Safe exact QML Rectangle/Item properties and real shared-button input
// flags. No owner calls or executable expressions enter this authoring map.
var ranges={height:[24,100],radius:[0,32],hoverScale:[75,125],pressScale:[65,120],
    pressOffsetX:[-10,10],pressOffsetY:[-10,10],motionDuration:[0,300]};
var choices={shape:["reference","square","rounded","circle"],activationPolicy:["reference","observe"]};
var booleans=["interactive","available","leftHoldEnabled","leftDoubleClickEnabled"];
function actionFamily(family){return ["close","size","help"].includes(family);}
function valid(family,key,value){
    if(!["close","size","help","mode","trash"].includes(family))return false;
    if(["available","leftHoldEnabled","leftDoubleClickEnabled"].includes(key)&&!actionFamily(family))return false;
    if(Object.prototype.hasOwnProperty.call(ranges,key))
        return Number.isInteger(value)&&value>=ranges[key][0]&&value<=ranges[key][1];
    if(Object.prototype.hasOwnProperty.call(choices,key))return choices[key].includes(value);
    return booleans.includes(key)&&typeof value==="boolean";
}
function defaultValue(family,key){
    if(key==="shape"||key==="activationPolicy")return "reference";
    if(key==="radius")return 8;
    if(key==="hoverScale"||key==="pressScale")return 100;
    if(key==="motionDuration"||key==="pressOffsetX"||key==="pressOffsetY")return 0;
    if(key==="interactive"||key==="available")return true;
    if(key==="leftHoldEnabled")return family==="size";
    if(key==="leftDoubleClickEnabled")return false;
    return undefined;
}
function value(settings,family,key){return settings?.[key]??defaultValue(family,key);}
