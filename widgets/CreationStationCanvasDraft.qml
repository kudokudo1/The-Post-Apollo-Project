import QtQuick
import "CreationStationTextureRecipe.js" as TextureRecipe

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
    // Display authority is separate from the retained snapshot. Turning the
    // preview off does not erase either the Canvas snapshot or Magick draft.
    property bool textureEnabled: false
    function applyTexture(recipe) {
        const normalized=TextureRecipe.normalize(recipe);
        if(!normalized) return false;
        // Snapshot the selected recipe; later Magick edits are independent.
        appliedTexture=normalized;
        textureEnabled=true;
        return true;
    }
    function setTextureEnabled(enabled,recipe) {
        if(typeof enabled!=="boolean")return false;
        if(!enabled) {
            textureEnabled=false;
            return true;
        }
        return applyTexture(recipe);
    }
    function toggleTexture(recipe) {
        return setTextureEnabled(!textureEnabled,recipe);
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
