import QtQuick

// One temporary Canvas shape document for all four views. It has no
// geometry-store, theme or actual window authority.
QtObject {
    id: draft
    objectName: "creationStationCanvasDraft"
    readonly property int minWidth: 80
    readonly property int maxWidth: 640
    readonly property int minHeight: 60
    readonly property int maxHeight: 420
    property int logicalWidth: 320
    property int logicalHeight: 180
    property int cornerRadius: 0
    readonly property int maxRadius: Math.floor(Math.min(logicalWidth,logicalHeight)/2)
    readonly property string cornerMode: cornerRadius===0?"square":"rounded"
    function setDimension(which,value) {
        if(!Number.isFinite(value)||!Number.isInteger(value)) return false;
        if(which==="width") {
            if(value<minWidth||value>maxWidth) return false;
            logicalWidth=value;
        } else if(which==="height") {
            if(value<minHeight||value>maxHeight) return false;
            logicalHeight=value;
        } else return false;
        cornerRadius=Math.min(cornerRadius,maxRadius);
        return true;
    }
    function setRadius(value) {
        if(!Number.isInteger(value)||value<0||value>maxRadius) return false;
        cornerRadius=value;
        return true;
    }
    function chooseCorners(mode) {
        if(mode==="square") return setRadius(0);
        if(mode==="rounded") return setRadius(cornerRadius>0?cornerRadius:Math.min(24,maxRadius));
        return false;
    }
}
