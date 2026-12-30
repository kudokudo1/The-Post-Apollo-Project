import QtQuick
import "../components"
import "CreationStationTextureRecipe.js" as Recipe
import "CreationStationMaterialRelief.js" as Relief

// Session-only bounded pattern layers. No appearance admission or apply.
QtObject {
    id:draft
    objectName:"creationStationTextureDraft"
    readonly property var original:Colors.forestPlastic("original-crt").grain
    readonly property var patterns:Recipe.patterns
    readonly property int maxLayers:Recipe.maxLayers
    readonly property var presets:Recipe.presets
    property string selectedPresetId:"plastic"
    property string originPresetId:"plastic"
    readonly property var originPreset:presets.find(p=>p.id===originPresetId)||null
    // Imported 2D assets are process-local preview receipts, independent of
    // the typed procedural recipe. No implied material Apply, save or 3D mesh.
    property string importType:"2d"
    property var importedTexture:null
    property string importNotice:"LOCAL TEXTURE // CHOOSE"
    function selectImportType(type) {
        if(type!=="2d"&&type!=="3d")return false;
        importType=type;return true;
    }
    function validTextureImport(value) {
        if(!value||value.version!==1||value.kind!=="hologram-local-texture-preview-v1"||!value.source||!value.preview)return false;
        const src=value.source, p=value.preview;
        return /^[0-9a-f]{64}$/.test(src.sha256)&&["PNG","JPEG","WEBP"].includes(src.format)
            && Number.isInteger(src.width)&&Number.isInteger(src.height)&&src.width>0&&src.height>0
            && src.width<=8192&&src.height<=8192&&src.width*src.height<=16000000
            && Number.isInteger(p.width)&&Number.isInteger(p.height)&&p.width>0&&p.height>0
            && p.width<=256&&p.height<=256&&p.width<=src.width&&p.height<=src.height
            && /^[0-9a-f]{64}$/.test(p.sha256)&&typeof value.png==="string"&&value.png.length<=400000
            && /^iVBORw0KGgo[A-Za-z0-9+/]+={0,2}$/.test(value.png);
    }
    function acceptTextureImport(value) {
        if(!validTextureImport(value))return false;
        importedTexture=JSON.parse(JSON.stringify(value));
        importNotice=value.source.format+" // "+value.source.width+" × "+value.source.height;
        return true;
    }
    function clearTextureImport() {
        if(!importedTexture)return false;
        importedTexture=null;importNotice="LOCAL TEXTURE // CHOOSE";return true;
    }
    property bool detailsOpen:false
    property bool reliefEnabled:false
    property var reliefSettings:Object.assign({},Relief.defaults)
    // Inspection-only animated surface. Its state is deliberately outside
    // the durable flat material recipe and has no authority to apply.
    property bool waterMotionEnabled:false
    property string waterGeometry:"surface"
    function setWaterGeometry(mode) {
        if(pattern!=="waves"||!["surface","body"].includes(mode))return false;
        waterGeometry=mode;return true;
    }
    property bool waterPlaying:false
    property real waterPhase:0
    property var waterSettings:Object.assign({},Relief.waterDefaults)
    function setWaterParameter(key,value) {
        if(!Relief.validWaterParameter(key,value))return false;
        waterSettings=Object.assign({},waterSettings,{[key]:value});
        return true;
    }
    function setWaterMode(enabled) {
        if(typeof enabled!=="boolean"||pattern!=="waves")return false;
        waterMotionEnabled=enabled;
        if(!enabled)waterPlaying=false;
        return true;
    }
    function toggleWaterPlaying() {
        if(pattern!=="waves")return false;
        waterMotionEnabled=true;
        waterPlaying=!waterPlaying;
        return true;
    }
    function advanceWater(delta) {
        if(!waterMotionEnabled||!waterPlaying||pattern!=="waves"||!Number.isFinite(delta)||delta<=0)return false;
        waterPhase=(waterPhase+Math.min(.25,delta)*waterSettings.speed/100)%100000;
        return true;
    }
    function setReliefParameter(key,value) {
        if(!Relief.validParameter(key,value))return false;
        reliefSettings=Object.assign({},reliefSettings,{[key]:value});
        return true;
    }
    // Independent optical appearance state, not a second 3D water body.
    property bool causticMotionEnabled:false
    property bool causticPlaying:false
    property real causticPhase:0
    property var causticSettings:Object.assign({},Relief.waterDefaults,{amplitude:85,flow:65})
    function setCausticParameter(key,value) {
        if(!Relief.validWaterParameter(key,value))return false;
        causticSettings=Object.assign({},causticSettings,{[key]:value});return true;
    }
    function setCausticMode(enabled) {
        if(typeof enabled!=="boolean"||pattern!=="caustics")return false;
        causticMotionEnabled=enabled;if(!enabled)causticPlaying=false;return true;
    }
    function toggleCausticPlaying() {
        if(pattern!=="caustics")return false;
        causticMotionEnabled=true;causticPlaying=!causticPlaying;return true;
    }
    function advanceCaustics(delta) {
        if(!causticMotionEnabled||!causticPlaying||pattern!=="caustics"||!Number.isFinite(delta)||delta<=0)return false;
        causticPhase=(causticPhase+Math.min(.25,delta)*causticSettings.speed/100)%100000;return true;
    }
    property int nextLayer:2
    property var layers:[originalLayer()]
    property string selectedLayerId:"layer-1"
    readonly property var selectedLayer:layers.find(item=>item.id===selectedLayerId)||layers[0]
    readonly property int oxidation:selectedLayer.oxidation??0
    readonly property bool pixelArt:selectedLayer.pixelArt===true
    readonly property int density:selectedLayer.density
    readonly property int strength:selectedLayer.strength
    readonly property int mottle:selectedLayer.mottle
    readonly property int angle:selectedLayer.angle
    readonly property int opacity:selectedLayer.opacity
    readonly property string pattern:selectedLayer.pattern
    readonly property int scale:selectedLayer.scale
    readonly property int bend:selectedLayer.bend
    readonly property int seed:selectedLayer.seed
    readonly property int tintHue:selectedLayer.tintHue
    readonly property int tintStrength:selectedLayer.tintStrength
    readonly property bool directional:Recipe.directional(pattern)
    readonly property bool bendable:Recipe.bendable(pattern)
    readonly property bool grainLike:Recipe.isGrainLike(pattern)
    readonly property var recipe:Recipe.normalize({version:Recipe.version,layers:layers})
    function originalLayer() {
        return Recipe.layer("layer-1","grain",Math.round(original.density*1000),
            Math.round(original.strength*1000),Math.round(original.mottle*1000),0,1000);
    }
    function selectLayer(id) {
        if(!layers.some(item=>item.id===id))return false;
        selectedLayerId=id;
        return true;
    }
    function addLayer() {
        if(layers.length>=maxLayers||nextLayer>=1000000000)return false;
        const id="layer-"+nextLayer++;
        selectedPresetId="";
        layers=layers.concat([Object.assign({},selectedLayer,{id:id,opacity:500})]);
        selectedLayerId=id;
        return true;
    }
    function removeLayer() {
        if(layers.length<=1)return false;
        const i=layers.findIndex(item=>item.id===selectedLayerId), id=selectedLayerId;
        selectedLayerId=layers[i>0?i-1:i+1].id;
        selectedPresetId="";
        layers=layers.filter(item=>item.id!==id);
        return true;
    }
    function setPattern(value) {
        if(patterns.indexOf(value)<0)return false;
        if(value!==pattern)selectedPresetId="";
        layers=layers.map(item=>{
            if(item.id!==selectedLayerId)return item;
            const next=Object.assign({},item,{pattern:value});
            if(value==="copper"){next.oxidation=item.oxidation??0;next.pixelArt=item.pixelArt??false;}
            else{delete next.oxidation;delete next.pixelArt;}
            return next;
        });
        return true;
    }
    function setParameter(key,value) {
        if(!Recipe.parameter(key,value)||(["oxidation","pixelArt"].includes(key)&&pattern!=="copper"))return false;
        if(selectedLayer[key]!==value)selectedPresetId="";
        layers=layers.map(item=>item.id===selectedLayerId?Object.assign({},item,{[key]:value}):item);
        return true;
    }
    function loadPreset(id) {
        const candidate=Recipe.preset(id,originalLayer());
        if(!candidate)return false;
        layers=candidate.layers;
        selectedLayerId=layers[0].id;
        nextLayer=Math.max(nextLayer,layers.length+1);
        selectedPresetId=id;
        originPresetId=id;
        return true;
    }
    function loadRecipe(recipe) {
        const candidate=Recipe.normalize(recipe);
        if (!candidate) return false;
        layers=candidate.layers;
        selectedLayerId=layers[0].id;
        nextLayer=Math.max(...layers.map(layer=>Number(layer.id.slice(6))))+1;
        selectedPresetId="";
        originPresetId="";
        return true;
    }
    function reset() { loadPreset("plastic"); }
}
