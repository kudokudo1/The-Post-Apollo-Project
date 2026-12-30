.pragma library

// Exact bounded public properties of NeonScrollBar. Draft-only values.
// Color defaults are provided by the existing Colors singleton at the caller.
var defaults=Object.freeze({
    railWidth:3,railRadius:1,railOpacity:82,railBorderWidth:0,railGlowEnabled:true,
    handleStyle:"bar",barHandleWidth:7,barHandleRadius:2,minimumHandleHeight:24,maximumBarHandleHeight:0,
    starHandleSize:14,handleCornerRadius:8,handleChamfer:3,handlePolygonSides:6,handleStarPoints:5,handleStarInner:453,handleStarCurved:false,handleOpacity:100,handleBorderWidth:1,handleGlowEnabled:true,
    boxTopInset:2,boxBottomInset:2,trackClickMode:"jump",clickToJump:true,
    interactive:true,keyboardEnabled:true,wheelEnabled:true,preserveDragOffset:false,
    wheelStep:42,useSystemScrollSensitivity:true,reverseWheelDirection:false,
    interactionStyle:"progressive",pressedHandleScale:100
});
var ranges=Object.freeze({
    railWidth:[1,14],railRadius:[0,8],railOpacity:[10,100],railBorderWidth:[0,3],
    barHandleWidth:[3,14],barHandleRadius:[0,8],minimumHandleHeight:[8,90],maximumBarHandleHeight:[0,120],
    starHandleSize:[10,30],handleCornerRadius:[0,15],handleChamfer:[0,15],handlePolygonSides:[3,64],handleStarPoints:[3,32],handleStarInner:[100,950],handleOpacity:[10,100],handleBorderWidth:[0,3],
    boxTopInset:[0,40],boxBottomInset:[0,40],wheelStep:[8,120],pressedHandleScale:[50,125]
});
var options=Object.freeze({handleStyle:["bar","circle","ellipse","radius","chamfer","polygon","star"],trackClickMode:["jump","page"],interactionStyle:["progressive","distinct"]});
var colors=["railColor","railBorderColor","railGlowColor","handleColor","handleBorderColor","pressedHandleColor"];
function valid(key,value){
    if(colors.includes(key))return typeof value==="string"&&/^#[0-9a-fA-F]{6}$/.test(value);
    if(Object.prototype.hasOwnProperty.call(ranges,key))return Number.isInteger(value)&&value>=ranges[key][0]&&value<=ranges[key][1];
    if(Object.prototype.hasOwnProperty.call(options,key))return options[key].includes(value);
    return Object.prototype.hasOwnProperty.call(defaults,key)&&typeof defaults[key]==="boolean"&&typeof value==="boolean";
}
function value(settings,key){return settings?.[key]??defaults[key];}
