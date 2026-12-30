import QtQuick
import "CreationStationMaterialRelief.js" as Relief
import "CreationStationTextureRecipe.js" as Texture

// Light source authoring only. No compositor, runtime FX event, material
// pigment, or global theme writes.
QtObject {
    id:draft
    objectName:"creationStationLightDraft"
    required property var paletteDraft
    property var recipe:Object.assign({},Relief.lightDefaults)
    property string specimenId:"material"
    property string target:""
    function setParameter(key,value) {
        if(!["kind","color","azimuth","elevation","intensity","distance"].includes(key))return false;
        const next=Relief.normalizeLight(Object.assign({},recipe,{[key]:value}));
        if(!next)return false;recipe=next;return true;
    }
    function chooseColor(id){
        const color=Texture.paletteColor(paletteDraft,id);
        return !!color&&setParameter("color",color);
    }
    function setSpecimen(id){if(!["material","alloy"].includes(id))return false;specimenId=id;return true;}
    function setTarget(id){if(!["","shape","form"].includes(id))return false;target=id;return true;}
    function reset(){recipe=Object.assign({},Relief.lightDefaults);}
}
