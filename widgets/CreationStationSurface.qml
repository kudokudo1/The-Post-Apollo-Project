import QtQuick
import "../components"
import "../services/hologram/WidgetLookPolicy.js" as LookPolicy
import "CreationStationTextureRecipe.js" as LookTextureRecipe

// General workshop navigation and local draft Palette; no theme application authority.
ProjectorPanelFrame {
    id: surface
    objectName: "creationStationWidgetFrame"
    property bool menuOpen: false
    // The musical workshop inherits the physical chassis, not these modes.
    property bool modeRailEnabled: true
    property var archiveOwner: null
    property var loadoutCapture:null
    property var catalogSnapshot: null
    property string catalogReadState: "unavailable"
    readonly property var workshopModes: [
        {id: "palette", label: "Palette"},
        {id: "surface", label: "Canvas"},
        {id: "actions", label: "Machine"},
        {id: "textures", label: "Magick"},
        {id: "saved", label: "Library"}
    ]
    property string selectedModeId: "palette"
    readonly property var magickModes: [
        {id: "textures", label: "Textures"},
        {id: "effects", label: "FX"},
        {id: "fonts", label: "Fonts"},
        {id: "icons", label: "Icons"}
    ]
    property string selectedMagickModeId: "textures"
    // Session-local preview choice; never edits the system or theme font.
    property string selectedFontFamily: ""
    property var universalStateDraft: ({})
    property var universalDimensionsDraft:({})
    property QtObject universalUndoOwner:QtObject {
        readonly property bool canUndoEdit:history.canUndo
        readonly property bool canRedoEdit:history.canRedo
        property QtObject history:CreationStationEditHistory {
            capture:()=>({state:surface.universalStateDraft,dimensions:surface.universalDimensionsDraft})
            restore:value=>{surface.universalStateDraft=value.state;surface.universalDimensionsDraft=value.dimensions;return true;}
        }
        function undoEdit(){return history.traverse(false);}
        function redoEdit(){return history.traverse(true);}
        function edit(state,dimensions){
            const before=history.snap();surface.universalStateDraft=state;surface.universalDimensionsDraft=dimensions;history.record(before);
        }
        function clearHistory(){history.clearAll();}
    }
    property var visibleFxUndoOwner:null
    readonly property bool universalStateDirty: Object.keys(universalStateDraft).length>0
    property var lookBaseline: null
    property var lookSourceRef: null
    property string lookSourceName: ""
    // A Loadout is a composition of exact captured target receipts. One
    // lifetime session reuses the existing Palette and managed-heading editor.
    property var loadoutEntry:null
    property var loadoutWorking:null
    property var loadoutPrior:null
    property var loadoutTarget:null
    property var loadoutTargetBaseline:null
    property string loadoutNotice:""
    readonly property bool loadoutActive:!!loadoutEntry
    readonly property bool factoryLoadout:loadoutEntry?.document?.version===3
    function stable(value){
        if(value===null||value===undefined)return String(value);
        if(Array.isArray(value))return "["+value.map(v=>stable(v)).join(",")+"]";
        if(typeof value==="object")return "{"+Object.keys(value).sort().map(k=>JSON.stringify(k)+":"+stable(value[k])).join(",")+"}";
        return JSON.stringify(value);
    }
    function starterFingerprint(value){
        if(!value)return "";
        const copy=JSON.parse(JSON.stringify(value));
        copy.sections.color.document.revision=0;
        // QVariant transport can omit explicit nulls in the read-only
        // fixture; null is the sole permitted missing texture value.
        if(copy.sections.textures.recipe===undefined)copy.sections.textures.recipe=null;
        return stable(copy.sections);
    }
    readonly property bool factoryLoadoutDirty:factoryLoadout&&!!currentLookDocument&&
        starterFingerprint(currentLookDocument)!==starterFingerprint(loadoutEntry.document.sharedLook)
    readonly property var loadoutTargets:{
        const rows=[];
        for(const w of loadoutWorking?.widgets??[])for(let i=0;i<w.frames.length;i++){
            const h=w.frames[i].heading;
            rows.push({widgetId:w.id,frameIndex:i,label:w.id+" / "+(i+1),
                fontEditable:h?.kind==="managed-default"&&Number.isInteger(h.font.pixelSize)&&h.font.pixelSize>=8&&h.font.pixelSize<=48});
        }
        return rows;
    }
    readonly property var loadoutTargetFrame:loadoutTarget ? currentLoadoutDocument?.widgets.find(w=>w.id===loadoutTarget.widgetId)?.frames[loadoutTarget.frameIndex]:null
    FontInfo {
        id:loadoutFontInfo
        font:Qt.font({family:surface.selectedFontFamily,pixelSize:surface.fontDraftLoader.item?.size??14,
            bold:surface.fontDraftLoader.item?.bold??false,italic:surface.fontDraftLoader.item?.italic??false})
    }
    readonly property var currentLoadoutDocument: {
        const palette=paletteDraftLoader.item, f=fontDraftLoader.item;
        if(factoryLoadout||!loadoutWorking||!palette?.loadoutBound||palette.gestureBefore!==null||palette.customSwatches.length)return null;
        const doc=JSON.parse(JSON.stringify(loadoutWorking));
        doc.version=2;doc.derivedFrom=loadoutEntry.ref;
        doc.palette=palette.document.palette;
        if(loadoutTarget&&loadoutTargetBaseline&&f){
            const h=doc.widgets.find(w=>w.id===loadoutTarget.widgetId).frames[loadoutTarget.frameIndex].heading;
            const b=loadoutTargetBaseline;
            if(f.size!==b.size||f.bold!==b.bold||f.italic!==b.italic||selectedFontFamily!==b.family){
                h.font.pixelSize=f.size;h.font.bold=f.bold;h.font.italic=f.italic;
                if(selectedFontFamily!==b.family){h.font.family=selectedFontFamily;h.font.resolvedFamily=loadoutFontInfo.family;}
            }
            if(f.colorRole!=="default")h.color=String(f.plainColor).toUpperCase();
        }
        return doc;
    }
    readonly property var currentLoadoutEdit:{
        const d=currentLoadoutDocument,original=loadoutEntry?.document;
        if(!d||!original)return null;
        const headings=[],frames=[];
        for(const w of d.widgets){
            const old=original.widgets.find(item=>item.id===w.id);
            for(let i=0;i<w.frames.length;i++){
                const h=w.frames[i].heading,b=old?.frames[i]?.heading;
                if(h?.kind==="managed-default"&&b?.kind==="managed-default"&&
                        (h.color!==b.color||Object.keys(h.font).some(k=>h.font[k]!==b.font[k])))
                    headings.push({widgetId:w.id,frameIndex:i,font:h.font,color:h.color});
                const sections={};
                for(const name of ["fill","border","surface","halo","optical"]){
                    const v=w.frames[i][name],previous=old?.frames[i]?.[name];
                    if(v&&previous&&Object.keys(v).some(k=>v[k]!==previous[k]))sections[name]=v;
                }
                if(Object.keys(sections).length)frames.push({widgetId:w.id,frameIndex:i,sections:sections});
            }
        }
        return {palette:d.palette,headings:headings,frames:frames};
    }
    readonly property bool loadoutDirty:factoryLoadout?factoryLoadoutDirty:!!currentLoadoutEdit&&
        (Object.keys(currentLoadoutEdit.palette).some(k=>currentLoadoutEdit.palette[k]!==loadoutEntry?.document.palette[k])
        ||currentLoadoutEdit.headings.length>0||currentLoadoutEdit.frames.length>0)
    function selectLoadoutTarget(target){
        if(!loadoutActive||!currentLoadoutDocument||!target)return false;
        const record=currentLoadoutDocument.widgets.find(w=>w.id===target.widgetId)?.frames[target.frameIndex];
        const font=fontDraftLoader.item,h=record?.heading;
        if(!record||!font||!loadoutTargets.some(t=>t.widgetId===target.widgetId&&t.frameIndex===target.frameIndex))return false;
        const next=currentLoadoutDocument;
        loadoutTarget=null;loadoutTargetBaseline=null;loadoutWorking=next;
        if(!target.fontEditable){loadoutTarget=target;return true;}
        const requested=h.font.family, resolved=h.font.resolvedFamily;
        const family=font.originalFamilies.includes(requested)?requested:font.originalFamilies.includes(resolved)?resolved:"";
        font.headingOnly=true;font.capturedHeadingColor=h.color;font.setColor("default");
        font.endImportedPreview();font.size=h.font.pixelSize;font.bold=h.font.bold;font.italic=h.font.italic;
        selectedFontFamily=family;
        loadoutTargetBaseline={size:font.size,bold:font.bold,italic:font.italic,family:family};
        loadoutTarget=target;
        return true;
    }
    function editLoadoutFrame(section,key,value){
        if(!loadoutActive||!loadoutTargetFrame||!currentLoadoutDocument)return false;
        const limits={fill:{opacity:1},border:{opacity:1,width:64},surface:{radius:64},halo:{closeSpread:64,wideSpread:64,closeOpacity:1,wideOpacity:1},optical:{outerStrength:8,innerStrength:8,borderWidth:8}};
        const colorFields={fill:"color",border:"color",halo:"color",optical:"borderColor"};
        if(colorFields[section]===key){if(typeof value!=="string"||!/^#[0-9A-F]{6}$/.test(value))return false;}
        else if(!Number.isFinite(limits[section]?.[key])||!Number.isFinite(value)||value<0||value>limits[section][key])return false;
        const doc=currentLoadoutDocument, f=doc.widgets.find(w=>w.id===loadoutTarget.widgetId).frames[loadoutTarget.frameIndex];
        if(!f[section]||!(key in f[section]))return false;
        if(section==="surface"&&(f.surface.chamferCut||f.surface.ellipse||f.surface.polygonSides||f.surface.starPoints))return false;
        f[section][key]=value;loadoutWorking=doc;return true;
    }
    function beginLoadout(entry){
        const p=paletteDraftLoader.item,f=fontDraftLoader.item,c=canvasDraftLoader.item;
        if(loadoutActive||p?.draftDirty||p?.gestureBefore!==null||c?.formDirty||lookBaseline||universalStateDirty){
            loadoutNotice="FINISH OR DISCARD CURRENT DRAFT FIRST";return false;
        }
        if(!p||!f||!entry?.ref||!entry?.document)return false;
        loadoutPrior={paletteKey:p.selectedCatalogKey,family:selectedFontFamily,size:f.size,bold:f.bold,italic:f.italic,
            color:f.colorRole,glow:f.glow,glowColor:f.glowColorRole,fixedInk:f.fixedInk,fixedGlow:f.fixedGlow,canvas:c.currentFormDocument?.assembly};
        if(!p.loadLoadoutPalette(entry)){loadoutPrior=null;loadoutNotice="CAPTURE PALETTE NOT EDITABLE";return false;}
        f.clearPresetColors();
        loadoutEntry=entry;loadoutWorking=JSON.parse(JSON.stringify(entry.document));
        if(factoryLoadout){
            const sections=entry.document.sharedLook.sections;
            c.selectShape("base");c.setDimension("width",sections.canvas.previewWidth);c.setDimension("height",sections.canvas.previewHeight);
            if(sections.canvas.chamferCut>0)c.setChamfer(sections.canvas.chamferCut);else c.setRadius(sections.canvas.radius);
            if(sections.textures.recipe!==null&&sections.textures.recipe!==undefined){
                textureDraftLoader.item.loadRecipe(sections.textures.recipe);c.applyTexture(sections.textures.recipe);
                if(!sections.textures.applied)c.setTextureEnabled(false);
            }else clearLookTexture(c);
            f.headingOnly=false;f.endImportedPreview();f.setNumber("size",sections.fonts.pixelSize);
            f.setColor(sections.fonts.colorRole);f.bold=sections.fonts.bold;f.italic=sections.fonts.italic;
            f.setNumber("glow",sections.fonts.previewGlow.strengthPercent);f.setGlowColor(sections.fonts.previewGlow.colorRole);
            selectedFontFamily=sections.fonts.family;lookBaseline=LookPolicy.original();c.clearHistory();
        }else if(loadoutTargets.length)selectLoadoutTarget(loadoutTargets[0]);
        selectedModeId="palette";selectedLibraryModeId="archive";archiveKind="loadouts";
        loadoutNotice="LOADED // "+entry.name+" R"+entry.ref.revision+" // NOT ACTIVE";
        return true;
    }
    function endLoadout(){
        if(!loadoutActive||archiveOwner?.busy)return false;
        const p=paletteDraftLoader.item,f=fontDraftLoader.item,prev=loadoutPrior;
        if(!p.leaveLoadoutPalette())return false;
        if(prev?.paletteKey&&prev.paletteKey!=="original")p.selectCatalogEntry(prev.paletteKey);
        if(factoryLoadout){if(prev?.canvas)canvasDraftLoader.item.replaceForm(prev.canvas);lookBaseline=null;}
        loadoutEntry=null;loadoutWorking=null;loadoutTarget=null;loadoutTargetBaseline=null;loadoutPrior=null;
        f.headingOnly=false;f.endImportedPreview();
        if(prev){selectedFontFamily=prev.family;f.size=prev.size;f.bold=prev.bold;f.italic=prev.italic;
            f.fixedInk=prev.fixedInk??null;f.fixedGlow=prev.fixedGlow??"";
            f.setColor(prev.color);f.setNumber("glow",prev.glow);f.setGlowColor(prev.glowColor);}
        loadoutNotice="EDIT SESSION CLOSED // CAPTURE UNCHANGED";return true;
    }
    function acceptLoadout(result,submitted){
        if(!loadoutActive)return false;
        if(submitted?.operation==="save-loadout-starter"&&factoryLoadout){
            if(!currentLookDocument||starterFingerprint(currentLookDocument)!==starterFingerprint(submitted.sharedLook)){
                loadoutNotice="SAVED SNAPSHOT // CURRENT DRAFT CHANGED";return false;
            }
            const entry={kind:"loadout",ref:result.published,id:result.published.id,document:result.document,name:result.displayName};
            loadoutEntry=entry;loadoutWorking=entry.document;paletteDraftLoader.item.loadLoadoutPalette(entry);
            loadoutNotice="SAVED // "+entry.name+" R"+entry.ref.revision+" // NOT ACTIVE";return true;
        }
        if(submitted?.operation!=="save-loadout-edit")return false;
        const now=currentLoadoutEdit, then=submitted.edit;
        if(!now||!then||Object.keys(now.palette).some(k=>now.palette[k]!==then.palette[k])
                ||now.headings.length!==then.headings.length||now.headings.some((h,i)=>{
                    const other=then.headings[i];
                    return h.widgetId!==other.widgetId||h.frameIndex!==other.frameIndex||h.color!==other.color
                        ||Object.keys(h.font).some(k=>h.font[k]!==other.font[k]);
                })||now.frames.length!==then.frames.length||now.frames.some((f,i)=>{
                    const other=then.frames[i];
                    return f.widgetId!==other.widgetId||f.frameIndex!==other.frameIndex
                        ||Object.keys(f.sections).length!==Object.keys(other.sections).length
                        ||Object.keys(f.sections).some(k=>Object.keys(f.sections[k]).some(v=>f.sections[k][v]!==other.sections[k]?.[v]));
                })){
            loadoutNotice="SAVED SNAPSHOT // CURRENT DRAFT CHANGED";return false;
        }
        const target=loadoutTarget;
        loadoutTarget=null;loadoutTargetBaseline=null;
        const entry={kind:"loadout",ref:result.published,id:result.published.id,document:result.document,name:result.displayName};
        loadoutEntry=entry;loadoutWorking=JSON.parse(JSON.stringify(result.document));
        paletteDraftLoader.item.loadLoadoutPalette(entry);
        if(target)selectLoadoutTarget(target);
        loadoutNotice="SAVED // "+entry.name+" R"+entry.ref.revision+" // NOT ACTIVE";
        return true;
    }
    property string archiveKind: "colors"
    readonly property string lookSaveBlock: universalStateDirty ? "UNIVERSAL CONTROL STATES // PREVIEW ONLY" : lookBaseline && fontDraftLoader.item?.importedActive ? "IMPORTED FONT // PREVIEW ONLY" : lookBaseline ? LookPolicy.unsupported(canvasDraftLoader.item,fontDraftLoader.item,paletteDraftLoader.item) : "LOAD A LOOK FIRST"
    property string lookNotice: "BUILT-IN CAPTURE // LOAD INTO SEPARATE DRAFT"
    readonly property var lookPalette: lookBaseline && paletteDraftLoader.item?.document ? paletteDraftLoader.item.document.palette : null
    readonly property var currentLookDocument: universalStateDirty ? null : LookPolicy.derive(lookBaseline, paletteDraftLoader.item?.document,
        canvasDraftLoader.item, fontDraftLoader.item, selectedFontFamily)
    property string cleanLookFingerprint:""
    function lookEditFingerprint(){
        return JSON.stringify({look:currentLookDocument,form:canvasDraftLoader.item?.currentFormDocument,
            material:textureDraftLoader.item?.currentMaterialDocument,typography:typographySessionLoader.item?.editStamp()});
    }
    readonly property bool directLookDirty:!!lookBaseline?lookEditFingerprint()!==cleanLookFingerprint:
        !!(paletteDraftLoader.item?.draftDirty||paletteDraftLoader.item?.gestureBefore!==null
            ||canvasDraftLoader.item?.formDirty||textureDraftLoader.item?.materialDirty||typographySessionLoader.item?.dirty||universalStateDirty)
    function clearLookTexture(canvas) {
        if (typeof canvas.clearTextureSnapshot==="function") return canvas.clearTextureSnapshot();
        if (typeof canvas.updateSelected==="function") return canvas.updateSelected({appliedTexture:null,textureEnabled:false})!==false;
        canvas.appliedTexture=null;
        return typeof canvas.setTextureEnabled==="function"?canvas.setTextureEnabled(false):true;
    }
    function loadOriginalLook() {
        if(loadoutActive)return false;
        const palette=paletteDraftLoader.item, canvas=canvasDraftLoader.item, font=fontDraftLoader.item;
        if (!modeRailEnabled || !palette || !canvas || !font) return false;
        if (palette.draftDirty || palette.gestureBefore!==null || !palette.selectCatalogEntry("original")) {
            lookNotice="UNSAVED PALETTE DRAFT // LOAD REFUSED"; return false;
        }
        const seed=LookPolicy.original();
        if (!LookPolicy.samePalette(palette.document)) {
            lookNotice="ORIGINAL PALETTE MISMATCH // LOAD REFUSED";return false;
        }
        if (typeof canvas.selectShape === "function" && !canvas.selectShape("base")) return false;
        if (!canvas.setRadius(seed.sections.canvas.radius)) return false;
        if (!clearLookTexture(canvas)) return false;
        font.clearPresetColors();
        const typography=seed.sections.fonts;
        if (!font.setNumber("size",typography.pixelSize) || !font.setColor(typography.colorRole)) return false;
        if (typeof font.setGlowColor === "function") font.setGlowColor("default");
        font.setNumber("glow",100);
        font.endImportedPreview();font.bold=typography.bold;font.italic=typography.italic;selectedFontFamily=typography.family;
        universalStateDraft=({});universalDimensionsDraft=({});universalUndoOwner.clearHistory();
        lookBaseline=seed;lookSourceRef=null;lookSourceName="";canvas.clearHistory();
        cleanLookFingerprint=lookEditFingerprint();
        lookNotice="ORIGINAL LOADED // COMPOSED DRAFT NOT ARCHIVED";
        return true;
    }
    function loadSavedLook(entry) {
        if(loadoutActive)return false;
        const palette=paletteDraftLoader.item, canvas=canvasDraftLoader.item, font=fontDraftLoader.item, texture=textureDraftLoader.item;
        if (!modeRailEnabled || !palette || !canvas || !font || !texture || !LookPolicy.validSaved(entry)) return false;
        if (palette.draftDirty || palette.gestureBefore!==null) {
            lookNotice="UNSAVED PALETTE DRAFT // LOAD REFUSED";return false;
        }
        const doc=entry.document, section=doc.sections, recipe=section.textures.recipe;
        if (recipe!==null && !LookTextureRecipe.normalize(recipe)) return false;
        if (typeof canvas.selectShape==="function" && !canvas.selectShape("base")) return false;
        if (!palette.loadLookPalette(entry.colorRef,entry.palette,entry.name,false)) return false;
        if (!canvas.setDimension("width",section.canvas.previewWidth) ||
            !canvas.setDimension("height",section.canvas.previewHeight)) return false;
        if (section.canvas.chamferCut>0 ? !canvas.setChamfer(section.canvas.chamferCut) : !canvas.setRadius(section.canvas.radius)) return false;
        if (recipe!==null) {
            if (!texture.loadRecipe(recipe) || !canvas.applyTexture(recipe)) return false;
            if (!section.textures.applied && !canvas.setTextureEnabled(false)) return false;
        } else if (!clearLookTexture(canvas)) return false;
        font.clearPresetColors();
        const typography=section.fonts;
        if (!font.setNumber("size",typography.pixelSize) || !font.setColor(typography.colorRole) ||
            !font.setNumber("glow",typography.previewGlow.strengthPercent) ||
            !font.setGlowColor(typography.previewGlow.colorRole)) return false;
        font.endImportedPreview();font.bold=typography.bold;font.italic=typography.italic;selectedFontFamily=typography.family;
        universalStateDraft=({});universalDimensionsDraft=({});universalUndoOwner.clearHistory();
        lookBaseline=LookPolicy.original();canvas.clearHistory();
        lookSourceRef=entry.ref;lookSourceName=entry.name;
        cleanLookFingerprint=lookEditFingerprint();
        lookNotice="LOADED // "+entry.name+" R"+entry.ref.revision+" // NOT ACTIVE";
        return true;
    }
    function acceptSavedLook(result,submitted) {
        if (submitted?.operation!=="save-look") return false;
        if (lookSaveBlock || !currentLookDocument ||
                JSON.stringify(currentLookDocument)!==JSON.stringify(submitted.draft)) {
            lookNotice="SAVED SNAPSHOT // CURRENT DRAFT CHANGED; REFRESH AND LOAD";return false;
        }
        const entry={ref:result.published,document:result.document,colorRef:result.colorRef,
            palette:result.palette,name:result.displayName,selectable:true,activeEligible:false};
        if (!LookPolicy.validSaved(entry) || !paletteDraftLoader.item.loadLookPalette(
                entry.colorRef,entry.palette,entry.name,true)) return false;
        lookSourceRef=entry.ref;lookSourceName=entry.name;
        cleanLookFingerprint=lookEditFingerprint();
        lookNotice="SAVED // "+entry.name+" R"+entry.ref.revision+" // NOT ACTIVE";
        return true;
    }
    property Loader iconDraftLoader: Loader {
        active: surface.modeRailEnabled
        sourceComponent: CreationStationIconDraft {}
    }
    property Loader fontDraftLoader: Loader {
        active: surface.modeRailEnabled
        sourceComponent: CreationStationFontDraft { paletteDraft: surface.paletteDraftLoader.item }
    }
    property Loader typographySessionLoader: Loader {
        active:surface.modeRailEnabled
        sourceComponent:CreationStationTypographySession {
            fontDraft:surface.fontDraftLoader.item
            selectedFamily:surface.selectedFontFamily
            bound:surface.loadoutActive||!!surface.lookBaseline
            onFamilyRequested:family=>surface.selectedFontFamily=family
        }
    }
    function selectMagickMode(modeId) {
        if (!modeRailEnabled || selectedModeId !== "textures"
                || !magickModes.some(mode => mode.id === modeId))
            return false;
        selectedMagickModeId=modeId;
        return true;
    }
    readonly property var textureModes: [
        {id: "build", label: "Build"},
        {id: "generate", label: "Generate"},
        {id: "info", label: "Info"}
    ]
    property string selectedTextureModeId: "build"
    function selectTextureMode(modeId) {
        if (!modeRailEnabled || selectedModeId !== "textures"
                || selectedMagickModeId !== "textures"
                || !textureModes.some(mode => mode.id === modeId))
            return false;
        selectedTextureModeId = modeId;
        return true;
    }
    readonly property var effectModes: [
        {id: "animation", label: "Animation"},
        {id: "sound", label: "Sound"},
        {id: "glow", label: "Glow"},
        {id: "glitter", label: "Glitter"},
        {id: "wear", label: "Wear"},
        {id: "interaction", label: "Interaction"},
        {id: "light", label: "Light"},
        {id: "distortion", label: "Distortion"}
    ]
    property string selectedEffectModeId: "animation"
    property bool effectsDraftRequested:false
    property Loader effectsDraftLoader:Loader {
        active:surface.modeRailEnabled&&surface.effectsDraftRequested
        sourceComponent:CreationStationEffectsDraft {animationClock:surface.animationDraftLoader.item}
    }
    property bool animationDraftRequested:false
    property Loader animationDraftLoader:Loader {
        active:surface.modeRailEnabled&&surface.animationDraftRequested
        sourceComponent:CreationStationAnimationDraft {}
    }
    property bool lightDraftRequested:false
    property Loader lightDraftLoader:Loader {
        active:surface.modeRailEnabled&&surface.lightDraftRequested
        sourceComponent:CreationStationLightDraft { paletteDraft:surface.paletteDraftLoader.item }
    }
    property bool wearDraftRequested:false
    property Loader wearDraftLoader:Loader {
        active:surface.modeRailEnabled&&surface.wearDraftRequested
        sourceComponent:CreationStationWearDraft {}
    }
    function selectEffectMode(modeId) {
        if (!modeRailEnabled || selectedModeId !== "textures"
                || selectedMagickModeId !== "effects"
                || !effectModes.some(mode => mode.id === modeId))
            return false;
        if(modeId==="wear")wearDraftRequested=true;
        if(modeId==="light")lightDraftRequested=true;
        if(modeId==="distortion"){animationDraftRequested=true;effectsDraftRequested=true;}
        selectedEffectModeId = modeId;
        return true;
    }
    readonly property var effectEvents: [
        {id:"open",label:"Open"},
        {id:"close",label:"Close"},
        {id:"move",label:"Move"},
        {id:"resize",label:"Resize"}
    ]
    property string selectedEffectEventId: "open"
    function selectEffectEvent(eventId) {
        if (!modeRailEnabled || selectedModeId!=="textures"
                || selectedMagickModeId!=="effects"
                || !effectEvents.some(event=>event.id===eventId))
            return false;
        selectedEffectEventId=eventId;
        return true;
    }
    readonly property var machineModes: [
        {id: "universal", label: "Universal"},
        {id: "action", label: "Action"},
        {id: "special", label: "Special"},
        {id: "actuators", label: "Actuators"},
        {id: "input", label: "Input"},
        {id: "telemetry", label: "Telemetry"}
    ]
    property Loader inputDraftLoader:Loader {
        active:surface.modeRailEnabled
        sourceComponent:CreationStationInputDraft {}
    }
    property string selectedMachineModeId: "universal"
    property bool telemetryDraftRequested:false
    property Loader telemetryDraftLoader:Loader {
        active:surface.modeRailEnabled&&surface.telemetryDraftRequested
        sourceComponent:CreationStationTelemetryDraft {}
    }
    function selectMachineMode(modeId) {
        if (!modeRailEnabled || selectedModeId !== "actions"
                || !machineModes.some(mode => mode.id === modeId))
            return false;
        if(modeId==="telemetry")telemetryDraftRequested=true;
        selectedMachineModeId=modeId;
        return true;
    }
    readonly property var libraryModes: [
        {id: "workshop", label: "Workshop"},
        {id: "archive", label: "Archive"}
    ]
    property string selectedLibraryModeId: "workshop"
    function selectLibraryMode(modeId) {
        if (!modeRailEnabled || selectedModeId !== "saved"
                || !libraryModes.some(mode => mode.id === modeId))
            return false;
        if(loadoutActive&&modeId!=="archive")return false;
        selectedLibraryModeId=modeId;
        return true;
    }
    readonly property var canvasModes: [
        {id: "shape", label: "Shape"},
        {id: "layers", label: "Positive"},
        {id: "holes", label: "Negative"},
        {id: "format", label: "Format"},
        {id: "draw", label: "Draw"},
        {id: "forms", label: "Forms"}
    ]
    property string selectedCanvasModeId: "shape"
    function selectCanvasMode(modeId) {
        if (!modeRailEnabled || selectedModeId !== "surface"
                || !canvasModes.some(mode => mode.id === modeId))
            return false;
        selectedCanvasModeId=modeId;
        return true;
    }
    function selectWorkshopMode(modeId) {
        if (!modeRailEnabled || !workshopModes.some(mode => mode.id === modeId))
            return false;
        selectedModeId = modeId;
        return true;
    }
    // Editor undo is scoped to the active authored menu. Do not use a
    // Window/Application Shortcut: native focused text editors own Ctrl+Z.
    readonly property var activeUndoOwner:!menuOpen||!modeRailEnabled?null:
        selectedModeId==="palette"?paletteDraftLoader.item:
        selectedModeId==="surface"&&(!loadoutActive||factoryLoadout)?canvasDraftLoader.item:
        selectedModeId==="textures"&&selectedMagickModeId==="textures"&&(!loadoutActive||factoryLoadout)?textureDraftLoader.item:
        selectedModeId==="actions"&&(!loadoutActive||factoryLoadout)?(
            selectedMachineModeId==="input"?inputDraftLoader.item:
            selectedMachineModeId==="universal"?universalUndoOwner:
            selectedMachineModeId==="telemetry"?telemetryDraftLoader.item:null):
        selectedModeId==="textures"&&selectedMagickModeId==="effects"&&(!loadoutActive||factoryLoadout)?visibleFxUndoOwner:
        selectedModeId==="textures"&&selectedMagickModeId==="fonts"&&typographySessionLoader.item?.historyEligible?typographySessionLoader.item:null
    function dispatchEditorUndo(event) {
        if(event.key!==Qt.Key_Z||(event.modifiers!==Qt.ControlModifier&&event.modifiers!==Qt.AltModifier
            &&event.modifiers!==(Qt.ControlModifier|Qt.ShiftModifier)))return false;
        const focused=surface.Window.window?.activeFocusItem;
        if(focused&&typeof focused.undo==="function"&&typeof focused.redo==="function")return false;
        const owner=activeUndoOwner;if(!owner)return false;
        const redo=event.modifiers!==Qt.ControlModifier;
        return redo?owner.redoEdit()===true:owner.undoEdit()===true;
    }
    // Syntagma: window-local keyboard grammar. Main, submode and spatial
    // content selection are separate operations; native text/dial focus wins.
    readonly property bool standardNavigationAvailable:menuOpen&&modeRailEnabled&&!managedContextualMenuOpen
        && !!surface.Window.window && focusAllowsNavigation(surface.Window.window.activeFocusItem)
    readonly property alias contentKeyboardSelector:contentKeys
    function focusAllowsNavigation(item) {
        if(!item)return false;
        let p=item;
        while(p){
            if(p===surface)return true;
            if(p.inputMethodComposing!==undefined||p.cursorPosition!==undefined
                ||p.inputMethodHints!==undefined||p.activeDrag===true||p.dragging===true
                ||p.pressed===true||p.selectorProfile!==undefined)return false;
            p=p.parent;
        }
        return false;
    }
    function cycleModes(rows,current,direction,select) {
        if(!rows||rows.length<2)return false;
        const index=rows.findIndex(row=>row.id===current);
        if(index<0)return false;
        return select(rows[(index+direction+rows.length)%rows.length].id)===true;
    }
    readonly property var archiveModes:[{id:"colors",label:"Colors"},{id:"looks",label:"Widget Looks"},
        {id:"forms",label:"Forms"},{id:"materials",label:"Materials"},{id:"typography",label:"Typography"},{id:"loadouts",label:"Loadouts"}]
    function standardModeKey(key,modifiers) {
        if(!standardNavigationAvailable)return false;
        if(key===Qt.Key_Backtab&&(modifiers===Qt.NoModifier||modifiers===Qt.ShiftModifier)||(key===Qt.Key_Tab&&modifiers===Qt.ShiftModifier))
            return cycleModes(workshopModes,selectedModeId,-1,selectWorkshopMode);
        if(key===Qt.Key_Tab&&modifiers===Qt.NoModifier)
            return cycleModes(workshopModes,selectedModeId,1,selectWorkshopMode);
        if(key!==Qt.Key_Left&&key!==Qt.Key_Right)return false;
        const d=key===Qt.Key_Left?-1:1;
        if(modifiers===Qt.ControlModifier){
            if(selectedModeId==="surface"&&(!loadoutActive||factoryLoadout))return cycleModes(canvasModes,selectedCanvasModeId,d,selectCanvasMode);
            if(selectedModeId==="actions"&&(!loadoutActive||factoryLoadout))return cycleModes(machineModes,selectedMachineModeId,d,selectMachineMode);
            if(selectedModeId==="textures"&&(!loadoutActive||factoryLoadout||selectedMagickModeId==="fonts"&&loadoutTarget?.fontEditable))
                return cycleModes(magickModes,selectedMagickModeId,d,selectMagickMode);
            if(selectedModeId==="saved"&&!loadoutActive)return cycleModes(libraryModes,selectedLibraryModeId,d,selectLibraryMode);
        }
        if(modifiers===Qt.ShiftModifier){
            if(selectedModeId==="textures"&&(!loadoutActive||factoryLoadout)){
                if(selectedMagickModeId==="textures")return cycleModes(textureModes,selectedTextureModeId,d,selectTextureMode);
                if(selectedMagickModeId==="effects")return cycleModes(effectModes,selectedEffectModeId,d,selectEffectMode);
            }
            if(selectedModeId==="saved"&&selectedLibraryModeId==="archive"&&!loadoutActive)
                return cycleModes(archiveModes,archiveKind,d,id=>{archiveKind=id;return true;});
        }
        return false;
    }
    function resetContentKeys(){
        contentKeys.reset();
        Qt.callLater(()=>{if(standardNavigationAvailable)contentKeys.selectInitial();});
    }
    onSelectedModeIdChanged:resetContentKeys()
    onSelectedCanvasModeIdChanged:resetContentKeys()
    onSelectedMachineModeIdChanged:resetContentKeys()
    onSelectedMagickModeIdChanged:resetContentKeys()
    onSelectedLibraryModeIdChanged:resetContentKeys()
    onSelectedTextureModeIdChanged:resetContentKeys()
    onSelectedEffectModeIdChanged:resetContentKeys()
    onArchiveKindChanged:resetContentKeys()
    onStandardNavigationAvailableChanged:if(standardNavigationAvailable)resetContentKeys()
    // Forwarding leaves other owner shortcuts (history and zoom) untouched.
    Keys.forwardTo:[keyRouter]
    Item {
        id:keyRouter;parent:surface;visible:surface.menuOpen;focus:false
        Keys.onPressed:event=>{
            if(!surface.standardNavigationAvailable)return;
            if(surface.standardModeKey(event.key,event.modifiers)){
                surface.forceActiveFocus();
                event.accepted=true;return;
            }
            if(event.modifiers===Qt.NoModifier&&(event.key===Qt.Key_Return||event.key===Qt.Key_Enter)){
                event.accepted=contentKeys.activate();return;
            }
            event.accepted=contentKeys.handleDirectionKey(event.key,event.modifiers);
        }
    }
    WidgetContentKeyboardNavigator {
        id:contentKeys;objectName:"creationStationContentKeyboardNavigator";parent:surface;anchors.fill:parent
        contentRoot:surface.managedBodyHost
        navigationActive:surface.standardNavigationAvailable
    }
    signal closeRequested(bool explicitClose)
    visible: menuOpen
    focus: menuOpen
    Keys.priority: Keys.AfterItem
    Keys.onPressed: event => {if(surface.dispatchEditorUndo(event))event.accepted=true;}
    Keys.onEscapePressed: event => {
        if (!surface.dismissMenus()) surface.closeRequested(false);
        event.accepted = true;
    }
    fillColor: Colors.black
    fillOpacity: 0.95
    borderColor: Colors.white
    clipContent: true
    managed: true
    widgetName: "CREATION STATION"
    reloadSupported: false
    currentSize: "compact"
    sizeOptions: [{id: "compact", label: "COMPACT"}]
    soulExplanation: "Creation Station is the workshop for creating Post Apollo instruments and themes. Palette edits are local to an unsaved draft; other creative tools have not been connected yet."
    prismExplanation: "The chair identifies the creative workshop. The shared chassis and header remain reusable."
    onManagedCloseRequested: closeRequested(true)
    // Only the actual visual workshop gets this title; the independent
    // Music chassis retains its existing managed identity.
    managedHeaderTitle: modeRailEnabled ? creationTitle : null
    Component {
        id:creationTitle
        Item {
            PrismTextGlow {
                objectName:"creationStationHeadingGlow"
                labelItem:title
                flameMode:surface.flameSpectrum
                strength:surface.innerSpectralStrength
            }
            GohuText {
                id:title
                objectName:"creationStationHeading"
                anchors.fill:parent
                text:"CREATION STATION //"
                font.pixelSize:16
                // The face and Canvas halo must resolve the same family.
                // Installed Gohu remains unchanged; bare Qt fallback is
                // explicit so the halo cannot measure a different default.
                font.family:Qt.fontFamilies().includes("GohuFont 11 Nerd Font Mono")?"GohuFont 11 Nerd Font Mono":Qt.application.font.family
                color:surface.borderColor
                verticalAlignment:Text.AlignVCenter
                elide:Text.ElideRight
            }
        }
    }
    managedBody: modeRailEnabled ? workshopBody : null
    // Kept for this instrument's lifetime; switching tabs or closing the
    // surface does not discard the unsaved in-memory draft. Music opts out.
    property Loader paletteDraftLoader: Loader {
        active: surface.modeRailEnabled
        sourceComponent: CreationStationPaletteDraft { catalogSnapshot:surface.catalogSnapshot; catalogReadState:surface.catalogReadState }
    }

    Connections {
        target: surface.archiveOwner
        function onPublished(result,submitted) {
            if(submitted?.operation==="save-asset"&&submitted.domain==="authoring-material"){
                surface.textureDraftLoader.item?.acceptSavedMaterial(result,submitted);
            } else if(submitted?.operation==="save-asset"&&submitted.domain==="authoring-typography"){
                surface.typographySessionLoader.item?.acceptSaved(result,submitted);
            } else if(submitted?.operation==="save-asset"&&submitted.domain==="authoring-effects"){
                surface.effectsDraftLoader.item?.acceptArchived(result,submitted);
            } else if(submitted?.operation==="save-asset"&&submitted.domain==="authoring-animation"){
                surface.animationDraftLoader.item?.acceptArchived(result,submitted);
            } else if(submitted?.operation==="save-asset") { /* other typed family owns acknowledgement */ }
            else if (submitted?.operation==="save-form") {
                if(surface.canvasDraftLoader.item?.acceptArchivedForm(result,submitted))surface.formCatalogSelectedId=result.published.id;
            }
            else if (submitted?.operation==="save-look") surface.acceptSavedLook(result,submitted);
            else if (["save-loadout-edit","save-loadout-starter"].includes(submitted?.operation)) surface.acceptLoadout(result,submitted);
            else surface.paletteDraftLoader.item?.acceptArchived(result,submitted);
        }
        function onFormOpened(entry,submitted){surface.acceptOpenedForm(entry,submitted);}
        function onAssetOpened(entry,submitted){
            if(entry.ref?.domain==="authoring-material")surface.acceptOpenedMaterial(entry,submitted);
            else if(entry.ref?.domain==="authoring-animation")surface.acceptOpenedAnimation(entry,submitted);
            else if(entry.ref?.domain==="authoring-effects")surface.acceptOpenedEffects(entry,submitted);
            else if(entry.ref?.domain==="authoring-typography"&&surface.typographySessionLoader.item?.acceptOpened(entry,submitted)){
                if(surface.selectedModeId==="saved"){surface.selectedModeId="textures";surface.selectedMagickModeId="fonts";}
            }
        }
        function onBusyChanged(){
            if(!surface.archiveOwner?.busy)Qt.callLater(()=>{
                const t=surface.typographySessionLoader.item;
                if(t?.pending&&!surface.archiveOwner?.busy){t.pending=null;t.notice="ARCHIVE OPEN REFUSED // REFRESH";}
                if(surface.pendingEffectsSnapshot&&!surface.archiveOwner?.busy){surface.pendingEffectsSnapshot=null;if(surface.effectsDraftLoader.item)surface.effectsDraftLoader.item.notice="ARCHIVE OPEN REFUSED // REFRESH";}
                if(surface.pendingAnimationSnapshot&&!surface.archiveOwner?.busy){
                    surface.pendingAnimationSnapshot=null;
                    if(surface.animationDraftLoader.item)surface.animationDraftLoader.item.notice="ARCHIVE OPEN REFUSED // REFRESH";
                }
            });
        }
    }
    // Archive opens verified Form references through the same Canvas owner.
    // The immutable Form recipe must remain compatible with QML JS imports;
    // a late read never overwrites edits made after the requested action.
    property string formCatalogSelectedId:""
    property var pendingFormSnapshot:null
    function requestForm(ref,action) {
        const canvas=canvasDraftLoader.item;
        if(!canvas||!archiveOwner||archiveOwner.busy||!canvas.currentFormDocument
            ||(action==="load"&&canvas.formDirty))return false;
        pendingFormSnapshot=JSON.parse(JSON.stringify(canvas.currentFormDocument));
        if(!archiveOwner.openForm(ref,action)){pendingFormSnapshot=null;return false;}
        return true;
    }
    function acceptOpenedForm(entry,submitted) {
        const canvas=canvasDraftLoader.item, snapshot=pendingFormSnapshot;
        pendingFormSnapshot=null;
        if(!canvas||!snapshot||!canvas.sameFormSnapshot(snapshot)){
            if(canvas)canvas.formNotice="FORM CHANGED WHILE OPENING // REFRESH";
            return false;
        }
        if(submitted.action==="combine")return canvas.combineForm(entry);
        if(submitted.action==="load"||submitted.action==="discard-load")
            return canvas.loadForm(entry,submitted.action==="discard-load");
        return false;
    }
    property Loader canvasDraftLoader: Loader {
        active: surface.modeRailEnabled
        sourceComponent: CreationStationCanvasDraft { paletteDraft:surface.paletteDraftLoader.item }
    }

    property var pendingEffectsSnapshot:null
    function requestEffects(ref,action){
        const d=effectsDraftLoader.item;
        if(!d||!archiveOwner||archiveOwner.busy||d.playing||!d.currentDocument||ref?.domain!=="authoring-effects"
            ||!["load","discard-load"].includes(action)||(action==="load"&&d.dirty))return false;
        d.catalogTarget="effects-asset:"+ref.id;
        pendingEffectsSnapshot={token:d.snapshotToken(),ref:JSON.stringify(ref),action:action};
        if(!archiveOwner.openAsset(ref,action)){pendingEffectsSnapshot=null;return false;}return true;
    }
    function acceptOpenedEffects(entry,submitted){
        const d=effectsDraftLoader.item,snapshot=pendingEffectsSnapshot;pendingEffectsSnapshot=null;
        if(!d||!snapshot||d.playing||snapshot.token!==d.snapshotToken()||snapshot.ref!==JSON.stringify(submitted.ref)||snapshot.action!==submitted.action){
            if(d)d.notice="EFFECTS CHANGED WHILE OPENING // REFRESH";return false;
        }
        return d.loadAsset(entry,submitted.action);
    }
    property var pendingAnimationSnapshot:null
    function requestAnimation(ref,action){
        const d=animationDraftLoader.item;
        if(!d||!archiveOwner||archiveOwner.busy||d.playing||!d.currentDocument||ref?.domain!=="authoring-animation"
            ||!["load","discard-load"].includes(action)||(action==="load"&&d.dirty))return false;
        d.catalogTarget="animation-asset:"+ref.id;
        pendingAnimationSnapshot={token:d.snapshotToken(),ref:JSON.stringify(ref),action:action};
        if(!archiveOwner.openAsset(ref,action)){pendingAnimationSnapshot=null;return false;}
        return true;
    }
    function acceptOpenedAnimation(entry,submitted){
        const d=animationDraftLoader.item,snapshot=pendingAnimationSnapshot;
        pendingAnimationSnapshot=null;
        if(!d||!snapshot||d.playing||snapshot.token!==d.snapshotToken()
            ||snapshot.ref!==JSON.stringify(submitted.ref)||snapshot.action!==submitted.action){
            if(d)d.notice="ANIMATION CHANGED WHILE OPENING // REFRESH";
            return false;
        }
        return d.loadAsset(entry,submitted.action);
    }

    property var pendingMaterialSnapshot:null
    function requestMaterial(ref,action){
        const d=textureDraftLoader.item;
        if(!d||!archiveOwner||archiveOwner.busy||d.playing||!d.currentMaterialDocument
            ||(action==="load"&&d.materialDirty)||d.importedTexture&&action==="combine")return false;
        pendingMaterialSnapshot={document:d.copy(d.currentMaterialDocument),source:d.copy(d.materialSourceRef),
            imported:d.importedTexture,selection:d.materialCatalogId,name:d.materialName};
        if(!archiveOwner.openAsset(ref,action)){pendingMaterialSnapshot=null;return false;}
        return true;
    }
    function acceptOpenedMaterial(entry,submitted){
        const d=textureDraftLoader.item,snapshot=pendingMaterialSnapshot;
        pendingMaterialSnapshot=null;
        if(!d||!snapshot||d.playing||!d.sameDocument(snapshot.document,d.currentMaterialDocument)
            ||!d.sameDocument(snapshot.source,d.materialSourceRef)||snapshot.imported!==d.importedTexture
            ||snapshot.selection!==d.materialCatalogId||snapshot.name!==d.materialName){
            if(d)d.materialNotice="MATERIAL CHANGED WHILE OPENING // REFRESH";
            return false;
        }
        if(submitted.action==="combine")return d.combineMaterial(entry.document.recipe,{kind:"asset",ref:entry.ref});
        if(submitted.action==="load"||submitted.action==="discard-load")return d.openMaterial(entry);
        return false;
    }
    property Loader textureDraftLoader: Loader {
        active: surface.modeRailEnabled
        sourceComponent: CreationStationTextureDraft { paletteDraft:surface.paletteDraftLoader.item }
    }

    Component {
        id: workshopBody
        Item {
            id: workspace
            objectName: "creationStationWorkshopBody"
            Flickable {
                id: rail
                objectName: "creationStationMainModeRail"
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: Math.min(38, workspace.height)
                contentWidth: Math.max(width, surface.workshopModes.length * 72
                                                + modeRow.spacing * (surface.workshopModes.length - 1))
                contentHeight: height
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.HorizontalFlick
                interactive: contentWidth > width
                clip: interactive // keep ordinary mode-button halos uncut at normal width
                Row {
                    id: modeRow
                    width: rail.contentWidth
                    height: rail.height
                    spacing: 6
                    Repeater {
                        model: surface.workshopModes
                        // Same main-mode grammar and ordinary selection feedback
                        // as Projector. No bespoke hardware or action buttons.
                        ModeButton {
                            required property var modelData
                            objectName: "creationStationMode_" + modelData.id
                            width: Math.max(0, (modeRow.width - modeRow.spacing *
                                               (surface.workshopModes.length - 1))
                                               / surface.workshopModes.length)
                            height: rail.height
                            textOnly: true
                            magickArtwork:modelData.id==="textures"
                            horizontalContent:magickArtwork
                            magickArtworkAnimationAllowed:surface.menuOpen&&x+width>rail.contentX&&x<rail.contentX+rail.width
                            labelText: modelData.label
                            labelFontSize: 12
                            bordered: false
                            selected: surface.selectedModeId === modelData.id
                            activeFocusOnTab: visible && enabled
                            keyboardActive: activeFocus
                            keyboardSelected: activeFocus
                            Accessible.name: modelData.label
                            function revealKeyboardMode() {
                                // Keep focused modes in view on narrow panels.
                                if (x < rail.contentX) rail.contentX = x;
                                else if (x + width > rail.contentX + rail.width)
                                    rail.contentX = x + width - rail.width;
                            }
                            onActiveFocusChanged:if(activeFocus)revealKeyboardMode()
                            onSelectedChanged:if(selected)revealKeyboardMode()
                            Keys.onReturnPressed: surface.selectWorkshopMode(modelData.id)
                            Keys.onSpacePressed: surface.selectWorkshopMode(modelData.id)
                            onTriggered: surface.selectWorkshopMode(modelData.id)
                        }
                    }
                }
            }
            // Palette has local draft tools. Canvas, Machine, Magick and Library have navigation only;
            // all other views remain empty. No saving/theme application.
            Item {
                objectName: "creationStationModeContent"
                anchors.top: rail.bottom
                anchors.topMargin: 8
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                readonly property string modeId: surface.selectedModeId
                Loader {
                    anchors.fill: parent
                    active: surface.selectedModeId === "palette" && !!surface.paletteDraftLoader.item
                    sourceComponent: CreationStationPalettePane { draft: surface.paletteDraftLoader.item }
                }
                Loader {
                    anchors.fill: parent
                    active: surface.selectedModeId === "surface"
                    sourceComponent:surface.loadoutActive&&!surface.factoryLoadout?loadoutCanvasBody:canvasBody
                }
                Loader {
                    anchors.fill: parent
                    active: surface.selectedModeId === "actions"
                    sourceComponent:surface.loadoutActive&&!surface.factoryLoadout?loadoutMachineBody:machineBody
                }
                Loader {
                    anchors.fill: parent
                    active: surface.selectedModeId === "textures"
                    sourceComponent:surface.loadoutActive&&!surface.factoryLoadout&&(surface.selectedMagickModeId!=="fonts"||!surface.loadoutTarget?.fontEditable)?loadoutMagickBody:magickBody
                }
                Loader {
                    anchors.fill: parent
                    active: surface.selectedModeId === "saved"
                    sourceComponent: libraryBody
                }
            }
        }
    }

    Component {
        id:loadoutCanvasBody
        CreationStationLoadoutWorkspace {session:surface;workspaceKind:"canvas"}
    }
    Component {
        id:loadoutMachineBody
        CreationStationLoadoutWorkspace {session:surface;workspaceKind:"machine"}
    }
    Component {
        id:loadoutMagickBody
        CreationStationLoadoutWorkspace {session:surface;workspaceKind:"magick"}
    }
    Component {
        id: canvasBody
        Item {
            id: canvasWorkspace
            objectName: "creationStationCanvasBody"
            Flickable {
                id: canvasRail
                objectName: "creationStationCanvasSubModeRail"
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: Math.min(28,canvasWorkspace.height)
                contentWidth: Math.max(width,surface.canvasModes.length*78+canvasRow.spacing*(surface.canvasModes.length-1))
                contentHeight: height
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.HorizontalFlick
                interactive: contentWidth>width
                clip: interactive
                Row {
                    id: canvasRow
                    width: canvasRail.contentWidth
                    height: canvasRail.height
                    spacing: 5
                    Repeater {
                        model: surface.canvasModes
                        // Same compact text-only mode controls as Projector's
                        // actual Syntagma/Atlas and Soul submode rails.
                        ModeButton {
                            required property var modelData
                            objectName: "creationStationCanvasMode_"+modelData.id
                            width: (canvasRow.width-canvasRow.spacing*(surface.canvasModes.length-1))/surface.canvasModes.length
                            height: canvasRail.height
                            textOnly: true
                            labelText: modelData.label
                            labelFontSize: 10
                            bordered: false
                            selected: surface.selectedCanvasModeId===modelData.id
                            activeFocusOnTab: visible&&enabled
                            keyboardActive: activeFocus
                            keyboardSelected: activeFocus
                            Accessible.name: modelData.label
                            function revealKeyboardMode() {
                                if (x<canvasRail.contentX) canvasRail.contentX=x;
                                else if (x+width>canvasRail.contentX+canvasRail.width)
                                    canvasRail.contentX=x+width-canvasRail.width;
                            }
                            onActiveFocusChanged:if(activeFocus)revealKeyboardMode()
                            onSelectedChanged:if(selected)revealKeyboardMode()
                            Keys.onReturnPressed: surface.selectCanvasMode(modelData.id)
                            Keys.onSpacePressed: surface.selectCanvasMode(modelData.id)
                            onTriggered: surface.selectCanvasMode(modelData.id)
                        }
                    }
                }
            }
            // A single shared specimen and draft across all four modes.
            Item {
                objectName: "creationStationCanvasModeContent"
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: canvasRail.top
                anchors.bottomMargin: 8
                readonly property string modeId: surface.selectedCanvasModeId
                // Keep this exact catalog mount and its scroll position across
                // Shape/Positive/Negative/Format. Only the right editor changes.
                Flickable {
                    id:canvasArrangement
                    objectName:"creationStationCanvasArrangement"
                    anchors.fill:parent
                    visible:surface.selectedCanvasModeId!=="forms"
                    contentWidth:Math.max(width,780)
                    contentHeight:height
                    clip:interactive
                    interactive:visible&&contentWidth>width
                    boundsBehavior:Flickable.StopAtBounds
                    flickableDirection:Flickable.HorizontalFlick
                    // Keep the normal right editor near its existing 900px cap
                    // before growing the left catalog beyond its minimum.
                    readonly property real catalogWidth:Math.max(190,Math.min(238,contentWidth-880-gutter))
                    readonly property real gutter:10
                    Loader {
                        objectName:"creationStationCanvasFormSidebar"
                        width:canvasArrangement.catalogWidth;height:canvasArrangement.height
                        active:canvasArrangement.visible
                        sourceComponent:CreationStationFormArchivePane {
                            sidebar:true
                            owner:surface.archiveOwner;draft:surface.canvasDraftLoader.item
                            selectedId:surface.formCatalogSelectedId
                            onSelectionRequested:id=>surface.formCatalogSelectedId=id
                            onOpenRequested:(ref,action)=>surface.requestForm(ref,action)
                        }
                    }
                    Loader {
                        objectName:"creationStationCanvasEditorWorkspace"
                        x:canvasArrangement.catalogWidth+canvasArrangement.gutter
                        width:canvasArrangement.contentWidth-x;height:canvasArrangement.height
                        active:canvasArrangement.visible
                        sourceComponent:CreationStationCanvasPane {
                            draft:surface.canvasDraftLoader.item
                            textureDraft:surface.textureDraftLoader.item
                            modeId:surface.selectedCanvasModeId
                            look:surface.lookBaseline
                            lookPalette:surface.lookPalette
                            paletteDraft:surface.paletteDraftLoader.item
                        }
                    }
                }
                Loader {
                    anchors.fill:parent
                    active:surface.selectedCanvasModeId==="forms"
                    sourceComponent:CreationStationFormArchivePane {
                        owner:surface.archiveOwner;draft:surface.canvasDraftLoader.item
                        selectedId:surface.formCatalogSelectedId
                        onSelectionRequested:id=>surface.formCatalogSelectedId=id
                        onOpenRequested:(ref,action)=>surface.requestForm(ref,action)
                    }
                }
            }
        }
    }

    Component {
        id: machineBody
        Item {
            id: machineWorkspace
            objectName: "creationStationMachineBody"
            Flickable {
                id: machineRail
                objectName: "creationStationMachineSubModeRail"
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: Math.min(28,machineWorkspace.height)
                contentWidth: Math.max(width,surface.machineModes.length*78+machineRow.spacing*(surface.machineModes.length-1))
                contentHeight: height
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.HorizontalFlick
                interactive: contentWidth>width
                clip: interactive
                Row {
                    id: machineRow
                    width: machineRail.contentWidth
                    height: machineRail.height
                    spacing: 5
                    Repeater {
                        model: surface.machineModes
                        // Same compact text-only mode controls as Projector's
                        // actual Syntagma/Atlas and Soul submode rails.
                        ModeButton {
                            required property var modelData
                            objectName: "creationStationMachineMode_"+modelData.id
                            width: (machineRow.width-machineRow.spacing*(surface.machineModes.length-1))/surface.machineModes.length
                            height: machineRail.height
                            textOnly: true
                            labelText: modelData.label
                            labelFontSize: 10
                            bordered: false
                            selected: surface.selectedMachineModeId===modelData.id
                            activeFocusOnTab: visible&&enabled
                            keyboardActive: activeFocus
                            keyboardSelected: activeFocus
                            Accessible.name: modelData.label
                            function revealKeyboardMode() {
                                if (x<machineRail.contentX) machineRail.contentX=x;
                                else if (x+width>machineRail.contentX+machineRail.width)
                                    machineRail.contentX=x+width-machineRail.width;
                            }
                            onActiveFocusChanged:if(activeFocus)revealKeyboardMode()
                            onSelectedChanged:if(selected)revealKeyboardMode()
                            Keys.onReturnPressed: surface.selectMachineMode(modelData.id)
                            Keys.onSpacePressed: surface.selectMachineMode(modelData.id)
                            onTriggered: surface.selectMachineMode(modelData.id)
                        }
                    }
                }
            }
            // Universal is an isolated shared-component specimen; other modes are separate.
            Item {
                objectName: "creationStationMachineModeContent"
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: machineRail.top
                anchors.bottomMargin: 8
                readonly property string modeId: surface.selectedMachineModeId
                Loader {
                    anchors.fill:parent
                    active:surface.menuOpen && surface.selectedMachineModeId==="universal"
                    sourceComponent: CreationStationUniversalPane {
                        paletteDraft:surface.paletteDraftLoader.item
                        stateDraft:surface.universalStateDraft
                        dimensions:surface.universalDimensionsDraft
                        historyOwner:surface.universalUndoOwner
                        onStateDraftRequested:value=>surface.universalUndoOwner.edit(value,surface.universalDimensionsDraft)
                        onDimensionsRequested:value=>surface.universalUndoOwner.edit(surface.universalStateDraft,value)
                    }
                }
                Loader {
                    anchors.fill:parent
                    active:surface.menuOpen && surface.selectedMachineModeId==="input"
                    sourceComponent:CreationStationInputPane {
                        draft:surface.inputDraftLoader.item
                        paletteDraft:surface.paletteDraftLoader.item
                        magickFontFamily:surface.selectedFontFamily
                    }
                }
                Loader {
                    anchors.fill:parent
                    active:surface.menuOpen&&surface.selectedMachineModeId==="telemetry"&&!!surface.telemetryDraftLoader.item
                    sourceComponent:CreationStationTelemetryPane {draft:surface.telemetryDraftLoader.item;paletteDraft:surface.paletteDraftLoader.item}
                }
            }
        }
    }

    Component {
        id: libraryBody
        Item {
            id: libraryWorkspace
            objectName: "creationStationLibraryBody"
            Flickable {
                id: libraryRail
                objectName: "creationStationLibrarySubModeRail"
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: Math.min(28,libraryWorkspace.height)
                contentWidth: Math.max(width,surface.libraryModes.length*78+libraryRow.spacing*(surface.libraryModes.length-1))
                contentHeight: height
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.HorizontalFlick
                interactive: contentWidth>width
                clip: interactive
                Row {
                    id: libraryRow
                    width: libraryRail.contentWidth
                    height: libraryRail.height
                    spacing: 5
                    Repeater {
                        model: surface.libraryModes
                        // Same compact text-only mode controls as Projector's
                        // actual Syntagma/Atlas and Soul submode rails.
                        ModeButton {
                            required property var modelData
                            objectName: "creationStationLibraryMode_"+modelData.id
                            width: (libraryRow.width-libraryRow.spacing*(surface.libraryModes.length-1))/surface.libraryModes.length
                            height: libraryRail.height
                            textOnly: true
                            labelText: modelData.label
                            labelFontSize: 10
                            bordered: false
                            selected: surface.selectedLibraryModeId===modelData.id
                            activeFocusOnTab: visible&&enabled
                            keyboardActive: activeFocus
                            keyboardSelected: activeFocus
                            Accessible.name: modelData.label
                            function revealKeyboardMode() {
                                if (x<libraryRail.contentX) libraryRail.contentX=x;
                                else if (x+width>libraryRail.contentX+libraryRail.width)
                                    libraryRail.contentX=x+width-libraryRail.width;
                            }
                            onActiveFocusChanged:if(activeFocus)revealKeyboardMode()
                            onSelectedChanged:if(selected)revealKeyboardMode()
                            Keys.onReturnPressed: surface.selectLibraryMode(modelData.id)
                            Keys.onSpacePressed: surface.selectLibraryMode(modelData.id)
                            onTriggered: surface.selectLibraryMode(modelData.id)
                        }
                    }
                }
            }
            // Built-in composed appearance is editable locally; Archive still
            // publishes only compatible color/authoring drafts through its owner.
            Item {
                objectName: "creationStationLibraryModeContent"
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: libraryRail.top
                anchors.bottomMargin: 8
                readonly property string modeId: surface.selectedLibraryModeId
                Loader {
                    anchors.fill:parent
                    active:surface.menuOpen && surface.selectedLibraryModeId==="workshop"
                    sourceComponent:CreationStationAppearancePane {
                        look:surface.lookBaseline
                        notice:surface.lookNotice
                        onLoadRequested:surface.loadOriginalLook()
                    }
                }
                Loader {
                    anchors.fill:parent
                    active:surface.menuOpen && surface.selectedLibraryModeId==="archive"
                    sourceComponent:Item {
                        Row {
                            id: archiveKinds
                            anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
                            height:26;spacing:5
                            Repeater {
                                model:surface.archiveModes
                                ModeButton {
                                    required property var modelData
                                    objectName:"creationStationArchiveKind_"+modelData.id
                                    width:(archiveKinds.width-archiveKinds.spacing*5)/6;height:archiveKinds.height
                                    labelText:modelData.label;textOnly:true;labelFontSize:10
                                    selected:surface.archiveKind===modelData.id
                                    enabled:!surface.loadoutActive||modelData.id==="loadouts"
                                    onTriggered:surface.archiveKind=modelData.id
                                }
                            }
                        }
                        Loader {
                            anchors.top:archiveKinds.bottom;anchors.bottom:parent.bottom
                            anchors.left:parent.left;anchors.right:parent.right
                            active:surface.archiveKind==="colors"
                            sourceComponent:CreationStationArchivePane {
                                owner:surface.archiveOwner;draft:surface.paletteDraftLoader.item
                            }
                        }
                        Loader {
                            anchors.top:archiveKinds.bottom;anchors.bottom:parent.bottom
                            anchors.left:parent.left;anchors.right:parent.right
                            active:surface.archiveKind==="forms"
                            sourceComponent:CreationStationFormArchivePane {
                                owner:surface.archiveOwner;draft:surface.canvasDraftLoader.item
                                selectedId:surface.formCatalogSelectedId
                                onSelectionRequested:id=>surface.formCatalogSelectedId=id
                                onOpenRequested:(ref,action)=>surface.requestForm(ref,action)
                            }
                        }
                        Loader {
                            anchors.top:archiveKinds.bottom;anchors.bottom:parent.bottom
                            anchors.left:parent.left;anchors.right:parent.right
                            active:surface.archiveKind==="materials"
                            sourceComponent:CreationStationMaterialCatalog {
                                owner:surface.archiveOwner;draft:surface.textureDraftLoader.item
                                verticalCatalog:true
                                onOpenRequested:(ref,action)=>surface.requestMaterial(ref,action)
                            }
                        }
                        Loader {
                            anchors.top:archiveKinds.bottom;anchors.bottom:parent.bottom
                            anchors.left:parent.left;anchors.right:parent.right
                            active:surface.archiveKind==="typography"
                            sourceComponent:CreationStationTypographyCatalog {owner:surface.archiveOwner;session:surface.typographySessionLoader.item}
                        }
                        Loader {
                            anchors.top:archiveKinds.bottom;anchors.bottom:parent.bottom
                            anchors.left:parent.left;anchors.right:parent.right
                            active:surface.archiveKind==="loadouts"
                            sourceComponent:CreationStationLoadoutPane {
                                owner:surface.archiveOwner
                                captureCurrent:surface.loadoutCapture
                                session:surface
                            }
                        }
                        Loader {
                            anchors.top:archiveKinds.bottom;anchors.bottom:parent.bottom
                            anchors.left:parent.left;anchors.right:parent.right
                            active:surface.archiveKind==="looks"
                            sourceComponent:CreationStationLookArchivePane {
                                owner:surface.archiveOwner;draft:surface.currentLookDocument
                                sourceRef:surface.lookSourceRef;sourceName:surface.lookSourceName
                                blockedReason:surface.lookSaveBlock
                                dirty:surface.directLookDirty
                                notice:surface.lookNotice
                                onLoadRequested:entry=>surface.loadSavedLook(entry)
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: magickBody
        Item {
            id: magickWorkspace
            objectName: "creationStationMagickBody"
            Flickable {
                id: magickRail
                objectName: "creationStationMagickSubModeRail"
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: Math.min(28,magickWorkspace.height)
                contentWidth: Math.max(width,surface.magickModes.length*78+magickRow.spacing*(surface.magickModes.length-1))
                contentHeight: height
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.HorizontalFlick
                interactive: contentWidth>width
                clip: interactive
                Row {
                    id: magickRow
                    width: magickRail.contentWidth
                    height: magickRail.height
                    spacing: 5
                    Repeater {
                        model: surface.magickModes
                        // Same compact text-only mode controls as Projector's
                        // actual Syntagma/Atlas and Soul submode rails.
                        ModeButton {
                            required property var modelData
                            objectName: "creationStationMagickMode_"+modelData.id
                            width: (magickRow.width-magickRow.spacing*(surface.magickModes.length-1))/surface.magickModes.length
                            height: magickRail.height
                            textOnly: true
                            labelText: modelData.label
                            labelFontSize: 10
                            bordered: false
                            selected: surface.selectedMagickModeId===modelData.id
                            activeFocusOnTab: visible&&enabled
                            keyboardActive: activeFocus
                            keyboardSelected: activeFocus
                            Accessible.name: modelData.label
                            function revealKeyboardMode() {
                                if (x<magickRail.contentX) magickRail.contentX=x;
                                else if (x+width>magickRail.contentX+magickRail.width)
                                    magickRail.contentX=x+width-magickRail.width;
                            }
                            onActiveFocusChanged:if(activeFocus)revealKeyboardMode()
                            onSelectedChanged:if(selected)revealKeyboardMode()
                            Keys.onReturnPressed: surface.selectMagickMode(modelData.id)
                            Keys.onSpacePressed: surface.selectMagickMode(modelData.id)
                            onTriggered: surface.selectMagickMode(modelData.id)
                        }
                    }
                }
            }
            // Local Fonts inventory lives above the full-width subrail; other slots remain separate.
            Item {
                objectName: "creationStationMagickModeContent"
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: magickRail.top
                anchors.bottomMargin: 8
                readonly property string modeId: surface.selectedMagickModeId
                Loader {
                    anchors.fill: parent
                    active: surface.menuOpen && surface.selectedMagickModeId === "fonts"
                    sourceComponent: CreationStationFontCatalog {
                        draft: surface.fontDraftLoader.item
                        selectedFamily: surface.selectedFontFamily
                        archiveOwner:surface.archiveOwner
                        typographySession:surface.typographySessionLoader.item
                        lookActive: !!surface.lookBaseline
                        targetLabel:surface.loadoutTarget?.label??""
                        onFamilySelected: family => surface.selectedFontFamily = family
                    }
                }
                Loader {
                    anchors.fill: parent
                    active: surface.menuOpen && surface.selectedMagickModeId === "textures"
                    sourceComponent: Item {
                        GohuText {
                            id: textureLookReceipt
                            objectName:"creationStationLookTextureReceipt"
                            anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
                            visible:!!surface.lookBaseline
                            height:visible?18:0
                            text:surface.currentLookDocument?.sections.textures.applied
                                ?"LOOK DRAFT // TEXTURE APPLIED TO CANVAS"
                                :"ORIGINAL SHARED CHASSIS // NO APPLIED TEXTURE; BUILD DRAFT SEPARATE"
                            font.pixelSize:10;color:Colors.cyan;elide:Text.ElideRight
                        }
                        CreationStationTexturePane {
                            anchors.top:textureLookReceipt.bottom;anchors.bottom:parent.bottom
                            anchors.left:parent.left;anchors.right:parent.right
                            draft: surface.textureDraftLoader.item
                            archiveOwner:surface.archiveOwner
                            onMaterialOpenRequested:(ref,action)=>surface.requestMaterial(ref,action)
                            canvasDraft: surface.canvasDraftLoader.item
                            modes: surface.textureModes
                            selectedModeId: surface.selectedTextureModeId
                            onModeRequested: modeId => surface.selectTextureMode(modeId)
                        }
                    }
                }
                Loader {
                    anchors.fill: parent
                    active: surface.menuOpen && surface.selectedMagickModeId === "icons"
                    sourceComponent: CreationStationIconCatalog {
                        draft: surface.iconDraftLoader.item
                        capturedLook: surface.loadoutActive || !!surface.lookBaseline
                        familyOverride: surface.selectedFontFamily
                    }
                }
                // Separate selectable FX editors. Navigation alone carries no
                // effect execution, audio playback, animation or shader authority.
                Loader {
                    anchors.fill: parent
                    active: surface.menuOpen && surface.selectedMagickModeId === "effects"
                    sourceComponent: Item {
                        GohuText {
                            id: fxLookReceipt
                            objectName:"creationStationLookFxReceipt"
                            anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
                            visible:!!surface.lookBaseline && surface.selectedEffectModeId==="glow"
                            height:visible?28:0
                            readonly property var halo:surface.lookBaseline?.sections.fx.chassisHalo
                            readonly property var hash:surface.lookBaseline?.sections.fx.headingHash
                            text:halo&&hash?"STEADY CHASSIS // "+halo.closeSpread+"px/"+halo.closeOpacity+" + "+halo.wideSpread+"px/"+halo.wideOpacity
                                +"\nTITLE HASH // "+hash.radius+"px / "+hash.samples+" samples / "+hash.opacity+" // READ-ONLY; NOT EVENT FX":""
                            color:Colors.cyan;font.pixelSize:10;wrapMode:Text.Wrap
                        }
                        CreationStationEffectsPane {
                            id:fxEditor
                            Binding {target:surface;property:"visibleFxUndoOwner";value:fxEditor.undoOwner;restoreMode:Binding.RestoreBindingOrValue}
                            anchors.top:fxLookReceipt.bottom;anchors.bottom:parent.bottom
                            anchors.left:parent.left;anchors.right:parent.right
                            wearDraft:surface.wearDraftLoader.item
                            lightDraft:surface.lightDraftLoader.item
                            materialDraft:surface.textureDraftLoader.item
                            canvasDraft:surface.canvasDraftLoader.item
                            animationDraft:surface.animationDraftLoader.item
                            effectsDraft:surface.effectsDraftLoader.item
                            onEffectsStudioRequested:{surface.animationDraftRequested=true;surface.effectsDraftRequested=true}
                            onEffectsOpenRequested:(ref,action)=>surface.requestEffects(ref,action)
                            archiveOwner:surface.archiveOwner
                            onAnimationStudioRequested:surface.animationDraftRequested=true
                            onAnimationOpenRequested:(ref,action)=>surface.requestAnimation(ref,action)
                            modes: surface.effectModes
                            selectedModeId: surface.selectedEffectModeId
                            onModeRequested: modeId => surface.selectEffectMode(modeId)
                            effectEvents: surface.effectEvents
                            selectedEffectEventId: surface.selectedEffectEventId
                            onEffectEventRequested: eventId => surface.selectEffectEvent(eventId)
                        }
                    }
                }
            }
        }
    }
}
