.pragma library

// The red/yellow/white coding conveys signal intent; all are mechanically
// RCA. No row here advertises a transport capability or a live signal.
var channels = Object.freeze([
    Object.freeze({key:"right", color:"red", ink:"#f0424c", dark:"#7c1623", mark:"R", label:"Right audio"}),
    Object.freeze({key:"video", color:"yellow", ink:"#ffd550", dark:"#876011", mark:"V", label:"Composite video"}),
    Object.freeze({key:"left", color:"white", ink:"#DCF3FA", dark:"#777b8a", mark:"L", label:"Left audio"})
]);
var pitch = 28; // Full-size 24px plugs keep 4px clearance.
var shoulderClearance = 5;

function itemFor(key) {
    return channels.find(row => row.key === key) ?? null;
}
function fittingKind(key) {
    return itemFor(key) ? "rca:" + key : "";
}
function physicalMatch(plugKind, socketKind) {
    return plugKind === "rca" && socketKind === "rca";
}
function bankPlacement(analogRight, nextHardwareLeft, chassisWidth, socketWidth) {
    if (![analogRight,nextHardwareLeft,chassisWidth,socketWidth].every(Number.isFinite)
            || socketWidth <= 0 || socketWidth > pitch || analogRight < 0 || nextHardwareLeft > chassisWidth) return null;
    const left = analogRight + shoulderClearance;
    const right = left + socketWidth + (channels.length - 1) * pitch;
    if (right + shoulderClearance > nextHardwareLeft) return null;
    return {left,right,centers:channels.map((_, i) => left + socketWidth / 2 + i * pitch)};
}
