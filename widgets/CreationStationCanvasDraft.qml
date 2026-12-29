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
    property int chamferCut: 0
    property int lastRadius: 24
    property int lastChamfer: 24
    property var appliedTexture: null
    function applyTexture(recipe) {
        if(!recipe||Object.keys(recipe).sort().join(",")!=="density,mottle,strength") return false;
        for(const key of ["density","strength","mottle"]) {
            const value=recipe[key];
            if(!Number.isInteger(value)||value<0||value>1000) return false;
        }
        // Snapshot the selected texture recipe. Future Magick edits do not
        // alter this Canvas specimen until the operator explicitly applies.
        appliedTexture={density:recipe.density,strength:recipe.strength,mottle:recipe.mottle};
        return true;
    }
    readonly property int maxRadius: Math.floor(Math.min(logicalWidth,logicalHeight)/2)
    readonly property string cornerMode: chamferCut>0?"chamfered":cornerRadius>0?"rounded":"square"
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
        chamferCut=Math.min(chamferCut,maxRadius);
        lastRadius=Math.min(lastRadius,maxRadius);
        lastChamfer=Math.min(lastChamfer,maxRadius);
        return true;
    }
    function setRadius(value) {
        if(!Number.isInteger(value)||value<0||value>maxRadius) return false;
        chamferCut=0;
        cornerRadius=value;
        if(value>0) lastRadius=value;
        return true;
    }
    function setChamfer(value) {
        if(!Number.isInteger(value)||value<0||value>maxRadius) return false;
        cornerRadius=0;
        chamferCut=value;
        if(value>0) lastChamfer=value;
        return true;
    }
    function chooseCorners(mode) {
        if(mode==="square") return setRadius(0);
        if(mode==="rounded") return setRadius(Math.max(1,Math.min(lastRadius,maxRadius)));
        if(mode==="chamfered") return setChamfer(Math.max(1,Math.min(lastChamfer,maxRadius)));
        return false;
    }
}
