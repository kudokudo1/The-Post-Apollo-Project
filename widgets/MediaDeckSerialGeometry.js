.pragma library
// One physical DE-9 family, independent of signal authority.  The socket
// displays the same measured face in a compressed panel perspective.
var connectorKind="rs232-de9-female";
var signature="apollo-de9-male-female-v1";
var headWidth=44;
var headLength=54;
var faceXRatio=.20;
var faceWidthRatio=.60;
var faceYUnits=41;
var faceHeightUnits=21;
var flangeBottomUnits=57;
var perspective=.55;
var socketWidth=headWidth;
var socketHeight=13;
var mouthTop=1.5;
function faceY(length){return faceYUnits*(length/62);}
function faceHeight(length){return faceHeightUnits*(length/62);}
function seatTravel(){return headLength-flangeBottomUnits*(headLength/62);}
function pinX(index){return index<5 ? .17+.165*index : .25+.165*(index-5);}
function pinY(index){return index<5 ? .35 : .67;}
function screwX(index){return index===0?.115:.885;}
function screwY(){return (49-41+6.5)/21;}
function visualRows(rows,scale){
    return rows.filter(row=>row?.kind===connectorKind && row.serialGeometry===signature
        && row.visualOnly===true && row.sessionOnly===true && !row.role
        && Number.isFinite(row.portScale) && Math.abs(row.portScale-scale)<.001
        && Number.isFinite(row.angle));
}

// Ordinary USB-C geometry is shared with its existing portable visual
// receivers. Never admit a fixed USB/data/power role on the serial adapter.
function usbVisualRows(rows){
    return rows.filter(row=>row?.kind==="usb-c" && row.visualOnly===true
        && row.sessionOnly===true && !row.role && Number.isFinite(row.angle));
}
