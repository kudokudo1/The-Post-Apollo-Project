import QtQuick
import "../components"
import "CreationStationTextureRecipe.js" as Recipe
import "CreationStationMaterialRelief.js" as Relief

// Session-only bounded pattern layers. No appearance admission or apply.
QtObject {
    id:draft
    objectName:"creationStationTextureDraft"
    property var paletteDraft:null
    property QtObject editHistory:CreationStationEditHistory {
        capture:()=>draft.captureMaterialEdit()
        restore:value=>draft.restoreMaterialEdit(value)
        fingerprint:value=>draft.materialEditFingerprint(value)
    }
    readonly property bool canUndoEdit:!importedTexture&&editHistory.canUndo
    readonly property bool canRedoEdit:!importedTexture&&editHistory.canRedo
    function captureMaterialEdit(){
        if(!rawMaterialDocument||importedTexture)return null;
        return {document:copy(rawMaterialDocument),name:materialName,nextLayer:nextLayer,selectedPresetId:selectedPresetId};
    }
    function materialEditFingerprint(value){
        if(!value)return "";
        const v=copy(value);delete v.document.selectedLayerId;
        delete v.document.inspection.water.phase;delete v.document.inspection.caustic.phase;
        return canonical(v);
    }
    function restoreMaterialEdit(value){
        if(importedTexture||!value||!value.document||typeof value.name!=="string"
            ||!Number.isInteger(value.nextLayer)||value.nextLayer<1||value.nextLayer>1000000000)return false;
        const doc=copy(value.document);
        if(!doc.recipe?.layers||value.nextLayer<=Math.max(...doc.recipe.layers.map(l=>Number(l.id.slice(6)))))return false;
        // Authoring history never rewinds an advancing inspection clock or
        // re-resolves a linked tint into its raw fallback slot.
        doc.inspection.water.phase=waterPhase;doc.inspection.caustic.phase=causticPhase;
        if(!admitMaterialDocument(doc))return false;
        nextLayer=value.nextLayer;selectedPresetId=value.selectedPresetId;materialName=value.name;
        materialNotice=materialDirty?"LOCAL MATERIAL DRAFT":"SOURCE MATCH";return true;
    }
    function beginHistoryGesture(){return editHistory.begin();}
    function endHistoryGesture(){return editHistory.end();}
    function clearHistory(){editHistory.clearAll();}
    function undoEdit(){return canUndoEdit&&editHistory.traverse(false);}
    function redoEdit(){return canRedoEdit&&editHistory.traverse(true);}
    function startMaterialEdit(){
        endHistoryGesture();return editHistory.snap();
    }
    function renameMaterial(value,gesture=false){
        if(typeof value!=="string"||value.length>96)return false;
        if(gesture){if(editHistory.gesture===null)beginHistoryGesture();materialName=value;return true;}
        const before=startMaterialEdit();materialName=value;editHistory.record(before);return true;
    }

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
        const before=startMaterialEdit();waterGeometry=mode;editHistory.record(before);return true;
    }
    property bool waterPlaying:false
    property real waterPhase:0
    property var waterSettings:Object.assign({},Relief.waterDefaults)
    function setWaterParameter(key,value) {
        if(!Relief.validWaterParameter(key,value))return false;
        const before=startMaterialEdit();waterSettings=Object.assign({},waterSettings,{[key]:value});
        editHistory.record(before);return true;
    }
    function setWaterMode(enabled) {
        if(typeof enabled!=="boolean"||pattern!=="waves")return false;
        const before=startMaterialEdit();waterMotionEnabled=enabled;
        if(!enabled)waterPlaying=false;
        editHistory.record(before);return true;
    }
    function toggleWaterPlaying() {
        if(pattern!=="waves")return false;
        if(!waterMotionEnabled)setWaterMode(true);
        waterPlaying=!waterPlaying;
        return true;
    }
    function advanceWater(delta) {
        if(!waterMotionEnabled||!waterPlaying||pattern!=="waves"||!Number.isFinite(delta)||delta<=0)return false;
        waterPhase=(waterPhase+Math.min(.25,delta)*waterSettings.speed/100)%100000;
        return true;
    }
    function setReliefEnabled(enabled){if(typeof enabled!=="boolean")return false;const before=startMaterialEdit();reliefEnabled=enabled;editHistory.record(before);return true;}
    function setReliefParameter(key,value) {
        if(!Relief.validParameter(key,value))return false;
        const before=startMaterialEdit();reliefSettings=Object.assign({},reliefSettings,{[key]:value});
        editHistory.record(before);return true;
    }
    // Independent optical appearance state, not a second 3D water body.
    property bool causticMotionEnabled:false
    property bool causticPlaying:false
    property real causticPhase:0
    property var causticSettings:Object.assign({},Relief.waterDefaults,{amplitude:85,flow:65})
    function setCausticParameter(key,value) {
        if(!Relief.validWaterParameter(key,value))return false;
        const before=startMaterialEdit();causticSettings=Object.assign({},causticSettings,{[key]:value});editHistory.record(before);return true;
    }
    function setCausticMode(enabled) {
        if(typeof enabled!=="boolean"||pattern!=="caustics")return false;
        const before=startMaterialEdit();causticMotionEnabled=enabled;if(!enabled)causticPlaying=false;editHistory.record(before);return true;
    }
    function toggleCausticPlaying() {
        if(pattern!=="caustics")return false;
        if(!causticMotionEnabled)setCausticMode(true);causticPlaying=!causticPlaying;return true;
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
    onPatternChanged:{if(pattern!=="waves")waterPlaying=false;if(pattern!=="caustics")causticPlaying=false}
    readonly property int scale:selectedLayer.scale
    readonly property int bend:selectedLayer.bend
    readonly property int seed:selectedLayer.seed
    readonly property int tintHue:selectedLayer.tintHue
    readonly property int tintStrength:selectedLayer.tintStrength
    readonly property bool directional:Recipe.directional(pattern)
    readonly property bool bendable:Recipe.bendable(pattern)
    readonly property bool grainLike:Recipe.isGrainLike(pattern)
    readonly property var recipe:Recipe.resolve(Recipe.fromLayers(layers),paletteDraft)
    readonly property var selectedResolvedLayer:recipe?.layers.find(l=>l.id===selectedLayerId)||selectedLayer
    readonly property var selectedTint:selectedResolvedLayer?.paletteTint||null
    readonly property bool tintSupported:Recipe.supportsPaletteTint(pattern)
    readonly property bool tintSourceAvailable:!!selectedTint&&!!Recipe.paletteColor(paletteDraft,selectedTint.swatchId)
    function changeTint(value){
        if(!tintSupported||!Recipe.validPaletteTint(value))return false;
        const before=startMaterialEdit();selectedPresetId="";
        layers=layers.map(l=>l.id===selectedLayerId?Object.assign({},l,{paletteTint:value}):l);
        editHistory.record(before);return true;
    }
    function chooseTint(id){
        if(!tintSupported)return false;
        const color=Recipe.paletteColor(paletteDraft,id);if(!color)return false;
        return changeTint({mode:selectedTint?.mode==="linked"&&Recipe.isRole(id)?"linked":"fixed",swatchId:id,
            color:color,brightness:selectedTint?.brightness??0,variation:selectedTint?.variation??0});
    }
    function setTintMode(mode){
        if(!selectedTint||!["fixed","linked"].includes(mode)||mode==="linked"&&!Recipe.isRole(selectedTint.swatchId))return false;
        return changeTint(Object.assign({},selectedTint,{mode:mode}));
    }
    function tintCanLink(){return !!selectedTint&&Recipe.isRole(selectedTint.swatchId);}
    function setTintParameter(key,value){
        if(!selectedTint||!["brightness","variation"].includes(key))return false;
        return changeTint(Object.assign({},selectedTint,{[key]:value}));
    }
    function clearTint(){
        if(!selectedTint)return false;
        const before=startMaterialEdit();layers=layers.map(l=>{if(l.id!==selectedLayerId)return l;const next=Object.assign({},l);delete next.paletteTint;return next;});
        selectedPresetId="";editHistory.record(before);return true;
    }
    // Durable authoring metadata is held by the same draft owner across
    // method switches. Imported image receipts remain preview-only.
    readonly property string materialDomain:"authoring-material"
    property var materialSourceRef:null
    property string materialSourceName:""
    property string materialName:""
    property string materialCatalogId:"factory:plastic"
    property bool materialNew:false
    property var materialBeforeNew:null
    property var materialIngredients:[]
    property var materialBaseline:null
    property string materialNotice:""
    readonly property bool playing:waterPlaying||causticPlaying
    readonly property var currentMaterialDocument:recipe?({kind:"hologram-material",version:1,id:"material-draft",revision:0,
        recipe:recipe,origin:originPresetId||null,ingredients:materialIngredients,selectedLayerId:selectedLayerId,
        inspection:{reliefEnabled:reliefEnabled,relief:reliefSettings,
            water:{enabled:waterMotionEnabled,settings:waterSettings,phase:waterPhase,geometry:waterGeometry},
            caustic:{enabled:causticMotionEnabled,settings:causticSettings,phase:causticPhase}}}):null
    readonly property var rawMaterialDocument:currentMaterialDocument?Object.assign({},currentMaterialDocument,{recipe:Recipe.fromLayers(layers)}):null
    readonly property bool materialDirty:materialNew||materialName!==materialSourceName||!materialBaseline||!sameDocument(materialBaseline,rawMaterialDocument)||!!importedTexture
    function copy(v){return v===undefined?null:JSON.parse(JSON.stringify(v))}
    function canonical(v){
        if(Array.isArray(v))return "["+v.map(canonical).join(",")+"]";
        if(v!==null&&typeof v==="object")return "{"+Object.keys(v).sort().map(k=>JSON.stringify(k)+":"+canonical(v[k])).join(",")+"}";
        return JSON.stringify(v);
    }
    function sameDocument(a,b){return canonical(copy(a))===canonical(copy(b))}
    function markMaterialBaseline(){materialBaseline=copy(rawMaterialDocument)}
    function resetInspection(){
        reliefEnabled=false;reliefSettings=Object.assign({},Relief.defaults);
        waterMotionEnabled=false;waterPlaying=false;waterPhase=0;waterGeometry="surface";
        waterSettings=Object.assign({},Relief.waterDefaults);
        causticMotionEnabled=false;causticPlaying=false;causticPhase=0;
        causticSettings=Object.assign({},Relief.waterDefaults,{amplitude:85,flow:65});
    }
    function admitMaterialDocument(doc){
        if(!doc)return false;doc=copy(doc);
        const normalized=Recipe.normalize(doc?.recipe), view=doc?.inspection;
        if(!normalized||!view||!Relief.normalize(view.relief)||typeof view.reliefEnabled!=="boolean"
            ||!normalized.layers.some(l=>l.id===doc.selectedLayerId)
            ||!Array.isArray(doc.ingredients)||doc.ingredients.length>4
            ||(doc.origin!==null&&!presets.some(p=>p.id===doc.origin)))return false;
        for(const m of [view.water,view.caustic])
            if(!m||typeof m.enabled!=="boolean"||!m.settings
                ||!Relief.normalizeWater(Object.assign({},m.settings,{phase:m.phase})))return false;
        if(!["surface","body"].includes(view.water.geometry))return false;
        layers=copy(normalized.layers);selectedLayerId=doc.selectedLayerId;
        nextLayer=Math.max(...layers.map(l=>Number(l.id.slice(6))))+1;
        originPresetId=doc.origin||"";selectedPresetId="";
        materialIngredients=copy(doc.ingredients);
        reliefEnabled=view.reliefEnabled;reliefSettings=copy(view.relief);
        waterPlaying=false;waterMotionEnabled=view.water.enabled;waterSettings=copy(view.water.settings);
        waterPhase=view.water.phase;waterGeometry=view.water.geometry;
        causticPlaying=false;causticMotionEnabled=view.caustic.enabled;causticSettings=copy(view.caustic.settings);
        causticPhase=view.caustic.phase;importedTexture=null;
        return true;
    }
    function loadFactoryMaterial(id,discard=false){
        if(playing||(!discard&&materialDirty)||!Recipe.preset(id,originalLayer()))return false;
        if(!loadPreset(id))return false;
        resetInspection();materialIngredients=[];materialSourceRef=null;materialSourceName="";materialName="";
        materialCatalogId="factory:"+id;materialNew=false;materialBeforeNew=null;importedTexture=null;
        markMaterialBaseline();clearHistory();materialNotice="FACTORY COPY // "+originPreset.source;return true;
    }
    function newMaterial(){
        if(playing||materialDirty)return false;
        materialBeforeNew={document:copy(rawMaterialDocument),ref:copy(materialSourceRef),name:materialSourceName,catalogId:materialCatalogId};
        if(!loadPreset("plastic"))return false;
        originPresetId="";selectedPresetId="";resetInspection();materialIngredients=[];
        materialSourceRef=null;materialSourceName="";materialName="";materialCatalogId="draft:material";materialNew=true;
        markMaterialBaseline();clearHistory();materialNotice="NEW MATERIAL // DRAFT";return true;
    }
    function discardMaterial(){
        if(playing||!materialBaseline)return false;
        if(materialNew){
            const previous=materialBeforeNew;
            if(!previous)return loadFactoryMaterial("plastic",true);
            if(!admitMaterialDocument(previous.document))return false;
            materialSourceRef=copy(previous.ref);materialSourceName=previous.name;materialName=previous.name;
            materialNew=false;materialBeforeNew=null;materialCatalogId=previous.catalogId;
            if(!materialSourceRef&&originPresetId)selectedPresetId=originPresetId;
            markMaterialBaseline();clearHistory();materialNotice="DRAFT DISCARDED";return true;
        }
        if(!admitMaterialDocument(materialBaseline))return false;
        materialName=materialSourceName;
        materialCatalogId=materialSourceRef?"asset:"+materialSourceRef.id:materialNew?"draft:material":"factory:"+(originPresetId||"plastic");
        if(!materialSourceRef&&!materialNew&&originPresetId)selectedPresetId=originPresetId;
        clearHistory();materialNotice="DRAFT RESTORED";return true;
    }
    function openMaterial(entry){
        if(!entry)return false;entry=copy(entry);
        if(!entry?.ref||entry.ref.domain!==materialDomain||!admitMaterialDocument(entry.document))return false;
        materialSourceRef=copy(entry.ref);materialSourceName=entry.name;materialName=entry.name;
        materialCatalogId="asset:"+entry.id;materialNew=false;materialBeforeNew=null;
        materialBaseline=Object.assign({},copy(entry.document),{id:"material-draft",revision:0});
        clearHistory();materialNotice="LOADED // R"+entry.ref.revision+(!sameDocument(rawMaterialDocument,currentMaterialDocument)?" // LINKED PALETTE UPDATED":"");return true;
    }
    function combineMaterial(incoming,ingredient){
        if(!incoming||!ingredient)return false;
        const normalized=Recipe.normalize(copy(incoming));
        if(playing||!!importedTexture||!normalized||layers.length+normalized.layers.length>maxLayers||materialIngredients.length>=4
            ||nextLayer+normalized.layers.length>=1000000000)return false;
        const before=startMaterialEdit(),added=normalized.layers.map(l=>Object.assign({},l,{id:"layer-"+nextLayer++}));
        layers=layers.concat(added);selectedLayerId=added[0].id;selectedPresetId="";
        materialIngredients=materialIngredients.concat([copy(ingredient)]);
        materialNotice="COMBINED // "+added.length+" LAYERS";editHistory.record(before);return true;
    }
    function combineFactory(id){
        const source=Recipe.preset(id,originalLayer());
        return source?combineMaterial(source,{kind:"factory",id:id}):false;
    }
    function acceptSavedMaterial(result,submitted){
        if(!result||!submitted)return false;result=copy(result);submitted=copy(submitted);
        if(submitted?.domain!==materialDomain||!result?.published||result.published.domain!==materialDomain
            ||!result.document)return false;
        if(!sameDocument(currentMaterialDocument,submitted.draft)||!sameDocument(materialSourceRef,submitted.sourceRef)
            ||materialName!==submitted.displayName||importedTexture){
            materialNotice="SAVED EARLIER DRAFT // REFRESH";return false;
        }
        const restored=Object.assign({},result.document,{id:"material-draft",revision:0});
        if(!sameDocument(restored,submitted.draft))return false;
        materialSourceRef=copy(result.published);materialSourceName=result.displayName;materialName=result.displayName;
        materialCatalogId="asset:"+result.published.id;materialNew=false;materialBeforeNew=null;layers=copy(restored.recipe.layers);markMaterialBaseline();
        clearHistory();materialNotice="SAVED // R"+result.published.revision;return true;
    }
    Component.onCompleted:markMaterialBaseline()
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
        const before=startMaterialEdit(),id="layer-"+nextLayer++;
        selectedPresetId="";
        layers=layers.concat([Object.assign({},selectedResolvedLayer,{id:id,opacity:500})]);
        selectedLayerId=id;
        editHistory.record(before);return true;
    }
    function removeLayer() {
        if(layers.length<=1)return false;
        const before=startMaterialEdit(),i=layers.findIndex(item=>item.id===selectedLayerId), id=selectedLayerId;
        selectedLayerId=layers[i>0?i-1:i+1].id;
        selectedPresetId="";
        layers=layers.filter(item=>item.id!==id);
        editHistory.record(before);return true;
    }
    function setPattern(value) {
        if(patterns.indexOf(value)<0)return false;
        if(selectedTint&&!Recipe.supportsPaletteTint(value)){materialNotice="CLEAR PALETTE TINT BEFORE UNSUPPORTED PATTERN";return false;}
        const before=startMaterialEdit();if(value!==pattern)selectedPresetId="";
        layers=layers.map(item=>{
            if(item.id!==selectedLayerId)return item;
            const next=Object.assign({},item,{pattern:value});
            if(value==="copper"){next.oxidation=item.oxidation??0;next.pixelArt=item.pixelArt??false;}
            else{delete next.oxidation;delete next.pixelArt;}
            return next;
        });
        editHistory.record(before);return true;
    }
    function setParameter(key,value) {
        if(!Recipe.parameter(key,value)||(["oxidation","pixelArt"].includes(key)&&pattern!=="copper"))return false;
        const before=startMaterialEdit();if(selectedLayer[key]!==value)selectedPresetId="";
        layers=layers.map(item=>item.id===selectedLayerId?Object.assign({},item,{[key]:value}):item);
        editHistory.record(before);return true;
    }
    function loadPreset(id) {
        const candidate=Recipe.preset(id,originalLayer());
        if(!candidate)return false;
        const before=startMaterialEdit();layers=candidate.layers;
        selectedLayerId=layers[0].id;
        nextLayer=Math.max(nextLayer,layers.length+1);
        selectedPresetId=id;
        originPresetId=id;
        editHistory.record(before);return true;
    }
    function loadRecipe(recipe) {
        const candidate=Recipe.normalize(recipe);
        if (!candidate) return false;
        layers=candidate.layers;
        selectedLayerId=layers[0].id;
        nextLayer=Math.max(...layers.map(layer=>Number(layer.id.slice(6))))+1;
        selectedPresetId="";
        originPresetId="";
        materialSourceRef=null;materialSourceName="";materialName="";materialNew=true;materialCatalogId="draft:material";
        materialIngredients=[];markMaterialBaseline();clearHistory();
        return true;
    }
    function reset() { loadPreset("plastic"); }
}
