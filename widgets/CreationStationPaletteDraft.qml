import QtQuick
import "../components" as Shared
import "../services/hologram/PalettePolicy.js" as PalettePolicy
import "CreationStationColorMath.js" as ColorMath

// In-memory editing only. The Hologram v2 role list and canonical Colors
// fallback already have an exact parity contract; no new palette owner,
// filesystem, subscription, active theme, or alpha/material authority.
QtObject {
    id: draft
    objectName: "creationStationPaletteDraft"
    readonly property var roleNames: PalettePolicy.names
    property var document: originalDraft()
    property var catalogSnapshot: null
    property string catalogReadState: "unavailable"
    readonly property string newDraftCatalogKey:"draft:new-palette"
    readonly property bool hasSessionCatalogDraft:selectedCatalogKey===newDraftCatalogKey&&newSourceDraft
    readonly property var catalogEntries: [{key:"original",id:"original-post-apollo",name:"Original Post Apollo",kind:"original"}]
        .concat(catalogSnapshot && catalogSnapshot.ok===true && Array.isArray(catalogSnapshot.bundled)
            ? catalogSnapshot.bundled.map(entry=>Object.assign({key:"bundled:"+entry.id},entry)) : [])
        .concat(catalogSnapshot && catalogSnapshot.ok===true && Array.isArray(catalogSnapshot.user)
            ? catalogSnapshot.user.map(entry=>Object.assign({key:"user:"+entry.id},entry)) : [])
        .concat(hasSessionCatalogDraft?[{key:newDraftCatalogKey,id:"new-palette-draft",name:"New Palette / Draft",kind:"draft"}]:[])
    property string selectedCatalogKey: "original"
    property string catalogTargetKey: "original"
    readonly property var catalogTarget: catalogEntries.find(entry=>entry.key===catalogTargetKey)||null
    readonly property bool catalogTargetIsSource:!!catalogTarget&&catalogTarget.kind!=="draft"
    property var discardBaseline: null
    readonly property int maxExtraSwatches: 128
    readonly property int maxAuthoringBytes: 16384
    property string sourceKind: "original"
    readonly property bool loadoutBound:sourceKind==="loadout"
    property string sourceName: "Original Post Apollo"
    property var sourceReceipt: null
    property var authoringRef: null
    readonly property bool needsAuthoringArchive: authoringRef!==null
        || ["bundled","picture"].includes(sourceKind) || customSwatches.length>0
    property bool draftDirty: false
    property var openingCoreColors: ({})
    property var openingSwatches: []
    property var swatchBaselines: ({})
    // Exact continuous HSV intent is local to each swatch, including latent
    // hue/saturation under black and grey. These maps never enter Archive.
    property var swatchHsv: ({})
    property var channelBaselines: ({})
    property var channelHistories: ({})
    readonly property var channelKeys: ["h","s","v"]
    property bool newSourceDraft: false
    // Session-local bounded actions, not a durable revision journal.
    readonly property int historyLimit: 32
    property var undoActions: []
    property var redoActions: []
    property var gestureBefore: null
    readonly property bool canUndoEdit: gestureBefore===null && undoActions.length>0
    readonly property bool canRedoEdit: gestureBefore===null && redoActions.length>0
    readonly property bool canResetSelected: channelKeys.some((key,index)=>canResetChannel(index))
    Component.onCompleted: captureOpeningBaseline(false)
    property string catalogNotice: ""
    readonly property string catalogStateLabel: catalogNotice.length ? catalogNotice
        : draftDirty ? "UNSAVED DRAFT"
        : authoringRef!==null ? "AUTHORING PRESET // NOT ACTIVE"
        : sourceKind==="bundled" ? "SOURCE SWATCHES // UNMAPPED"
        : sourceKind==="user" ? "USER PRESET DRAFT"
        : "ORIGINAL // DRAFT"
    readonly property string userCatalogLabel: catalogSnapshot && catalogSnapshot.userStatus==="ready"
        ? "USER PRESETS // ARCHIVE SAVE" : "USER STORE NOT CONNECTED"
    // Extras are independent draft-only swatches, not a change to the
    // thirteen required Hologram roles or its canonical document schema.
    property var customSwatches: []
    property var customSwatchIds: []
    property int nextCustomSwatch: 1
    // Presentation order is independent of Hologram's required role order.
    readonly property var railRoleOrder: [
        "red","orange","yellow","green","omnitrix","cyan","blue",
        "purple","magenta","rose","black","dark","white"
    ]
    readonly property var swatchNames: (sourceKind==="bundled" || sourceKind==="picture")?customSwatchIds:railRoleOrder.concat(customSwatchIds)
    readonly property bool selectedIsExtra: !!customSwatches.find(swatch=>swatch.id===selectedRole)
    readonly property bool canRemoveSelected: selectedIsExtra && swatchNames.length>1
    property string selectedRole: roleNames[0]
    property var hsv: ColorMath.fromHex(String(Shared.Colors.red),0)
    property string pickerShape: "star"
    readonly property string selectedHex: colorFor(selectedRole)
    readonly property color selectedColor: selectedHex
    readonly property real hue: hsv.h
    readonly property real saturation: hsv.s
    readonly property real brightness: hsv.v
    function originalDraft() {
        let colors={};
        for (const name of PalettePolicy.names) colors[name]=String(Shared.Colors[name]).toUpperCase();
        const validated=PalettePolicy.normalize({version:2,id:"creation-station-draft",revision:0,palette:colors});
        return validated.ok ? validated.document : null;
    }
    function selectCatalogEntry(key) {
        if(loadoutBound||key===newDraftCatalogKey)return false;
        if(draftDirty || gestureBefore!==null) {
            catalogNotice="UNSAVED DRAFT // SWITCH REFUSED";
            return false;
        }
        if(key===selectedCatalogKey) {catalogTargetKey=key;return true;}
        const candidate=catalogDraft(key);
        if(!candidate) return false;
        installCatalogDraft(candidate,key,false);
        return true;
    }
    function chooseCatalogEntry(key) {
        if(loadoutBound)return false;
        if(!catalogEntries.some(entry=>entry.key===key))return false;
        catalogTargetKey=key;catalogNotice="";return true;
    }
    function loadCatalogTarget() { return catalogTargetIsSource&&selectCatalogEntry(catalogTargetKey); }
    function catalogDraft(key) {
        const entry=catalogEntries.find(candidate=>candidate.key===key);
        if(!entry) return null;
        let next=originalDraft(), extras=[], receipt=null, authorRef=null;
        let kind=entry.kind, name=entry.name, sequence=1;
        if(entry.kind==="bundled") {
            if(!Array.isArray(entry.swatches) || !entry.swatches.length || entry.swatches.length>64
                    || !/^[0-9a-f]{64}$/.test(entry.entrySha256)
                    || !/^[0-9a-f]{64}$/.test(catalogSnapshot.catalogSha256)) return false;
            const used={};
            for(let i=0;i<entry.swatches.length;i++) {
                const swatch=entry.swatches[i];
                if(!swatch || typeof swatch.name!=="string" || !/^[A-Za-z][A-Za-z0-9 _-]{0,39}$/.test(swatch.name)
                        || used[swatch.name] || !PalettePolicy.validColor(swatch.hex)) return false;
                used[swatch.name]=true;
                extras.push({id:"source-"+i,label:swatch.name,hex:swatch.hex.toUpperCase()});
            }
            // Explicitly *not* a semantic derivation: upstream names stay
            // upstream; all thirteen semantic roles stay in the separate
            // draft document until reviewed, not in the visible source rail.
            receipt={catalogId:entry.id,catalogSha256:catalogSnapshot.catalogSha256,
                entrySha256:entry.entrySha256,provenance:entry.provenance};
        } else if(entry.kind==="user") {
            const normalized=PalettePolicy.normalize(entry.document);
            if(!normalized.ok || normalized.document.version!==2 || entry.selectable!==true
                    || !entry.ref || entry.ref.id!==normalized.document.id
                    || entry.id!==normalized.document.id || entry.ref.version!==normalized.document.version
                    || entry.ref.revision!==normalized.document.revision
                    || entry.ref.domain!=="colors" || !/^[0-9a-f]{64}$/.test(entry.ref.sha256)) {
                catalogNotice="PRESET REQUIRES REVIEW";
                return false;
            }
            next=normalized.document;
            receipt=entry.ref;
        } else if(entry.kind==="authoring") {
            const record=JSON.parse(JSON.stringify(entry.document));
            const normalized=PalettePolicy.normalize(record?.semanticDraft);
            if(!normalized.ok || normalized.document.version!==2 || entry.selectable!==true
                    || !record.source || !["original","user","bundled","picture"].includes(record.source.kind)
                    || typeof record.source.name!=="string" || !Array.isArray(record.swatches)
                    || record.swatches.length>128 || !Number.isInteger(record.nextCustomSwatch)
                    || record.nextCustomSwatch<1 || entry.ref?.domain!=="authoring-colors"
                    || entry.ref.id!==record.id || entry.id!==record.id || entry.ref.version!==record.version
                    || entry.ref.revision!==record.revision || !/^[0-9a-f]{64}$/.test(entry.ref.sha256))
                return false;
            let used=new Set();
            for(const swatch of record.swatches) {
                if(!swatch || typeof swatch.id!=="string" || used.has(swatch.id)
                        || !PalettePolicy.validColor(swatch.hex)) return false;
                used.add(swatch.id);extras.push(Object.assign({},swatch));
            }
            next=normalized.document; receipt=record.source.receipt; kind=record.source.kind;
            name=record.source.name; sequence=record.nextCustomSwatch; authorRef=entry.ref;
        } else if(entry.kind!=="original") return false;
        return {document:next,extras:extras,kind:kind,name:name,receipt:receipt,authorRef:authorRef,sequence:sequence,entry:entry};
    }
    function installCatalogDraft(candidate,key,created) {
        document=candidate.document;
        customSwatches=candidate.extras;
        customSwatchIds=customSwatches.map(swatch=>swatch.id);
        sourceKind=candidate.kind;
        sourceName=candidate.name;
        sourceReceipt=candidate.receipt;
        authoringRef=candidate.authorRef;
        nextCustomSwatch=candidate.sequence;
        selectedCatalogKey=key;
        if(key.length)catalogTargetKey=key;
        catalogNotice="";
        selectedRole=customSwatches.length?customSwatches[0].id:railRoleOrder[0];
        captureOpeningBaseline(created);
        draftDirty=created;
        selectRole(selectedRole);
    }
    function newPaletteDraft() {
        if(loadoutBound)return false;
        if(draftDirty||gestureBefore!==null) {catalogNotice="UNSAVED DRAFT // NEW REFUSED";return false;}
        const candidate=catalogDraft("original"); if(!candidate)return false;
        candidate.name="New Palette";
        installCatalogDraft(candidate,newDraftCatalogKey,true);
        return true;
    }
    function rememberDiscardBaseline() {
        discardBaseline={document:document,extras:customSwatches.map(s=>Object.assign({},s)),kind:sourceKind,
            name:sourceName,receipt:sourceReceipt,authorRef:authoringRef,sequence:nextCustomSwatch,key:selectedCatalogKey,
            selected:selectedRole,targetKey:catalogTargetKey,hsvValues:swatchHsv};
    }
    function discardCatalogDraft() {
        if(!discardBaseline||gestureBefore!==null)return false;
        const prior=discardBaseline, target=catalogTargetKey;
        installCatalogDraft(prior,prior.key,false);
        if(catalogEntries.some(e=>e.key===target))catalogTargetKey=target;
        else if(catalogEntries.some(e=>e.key===prior.key))catalogTargetKey=prior.key;
        else catalogTargetKey=catalogEntries.some(e=>e.key===prior.targetKey)?prior.targetKey:"original";
        swatchHsv=Object.assign({},prior.hsvValues);
        channelBaselines=Object.assign({},prior.hsvValues);
        selectRole(prior.selected);
        rememberDiscardBaseline();
        return true;
    }
    function sourceColors(candidate) {
        const entry=candidate.entry, kind=entry.kind;
        let rows=[];
        if(kind==="original"||kind==="user"||(kind==="authoring"&&!(["bundled","picture"].includes(candidate.kind)))) {
            rows=railRoleOrder.map(id=>({id:id,label:id.toUpperCase(),hex:candidate.document.palette[id]}));
        }
        rows=rows.concat(candidate.extras.map(row=>({id:row.id,label:row.label||("COLOR "+row.id.slice(7)),hex:row.hex})));
        return rows.map(row=>{
            let origin={kind:kind,swatchId:row.id,hex:row.hex};
            if(kind==="bundled") {
                origin.catalogId=candidate.receipt.catalogId;
                origin.catalogSha256=candidate.receipt.catalogSha256;
                origin.entrySha256=candidate.receipt.entrySha256;
            } else if(kind==="user"||kind==="authoring")origin.ref=entry.ref;
            return {label:row.label,hex:row.hex,origin:origin};
        });
    }
    function addCatalogTarget() {
        if(loadoutBound)return false;
        if(gestureBefore!==null||!catalogTargetIsSource)return false;
        const candidate=catalogDraft(catalogTargetKey); if(!candidate)return false;
        const incoming=sourceColors(candidate);
        if(!incoming.length||customSwatches.length+incoming.length>maxExtraSwatches||nextCustomSwatch+incoming.length>2147483647) {
            catalogNotice="PALETTE CAPACITY // ADD REFUSED";return false;
        }
        const additions=incoming.map((row,index)=>Object.assign({id:"custom-"+(nextCustomSwatch+index)},row));
        const combined=customSwatches.concat(additions);
        const preview=Object.assign({},authoringDocument(),{swatches:combined,nextCustomSwatch:nextCustomSwatch+incoming.length});
        // Conservative UTF-8 bound; never create an Add draft knowingly too large to archive.
        if(!fitsAuthoring(preview)) {
            catalogNotice="ARCHIVE CAPACITY // ADD REFUSED";return false;
        }
        const before=editSnapshot();
        let colors=Object.assign({},swatchBaselines),values=Object.assign({},swatchHsv),channels=Object.assign({},channelBaselines);
        for(const row of additions) {
            colors[row.id]=row.hex;values[row.id]=ColorMath.fromHex(row.hex,0);channels[row.id]=values[row.id];
        }
        nextCustomSwatch+=additions.length;
        customSwatches=combined;customSwatchIds=combined.map(row=>row.id);
        swatchBaselines=colors;swatchHsv=values;channelBaselines=channels;
        selectRole(additions[0].id);draftDirty=true;catalogNotice="SOURCE SWATCHES ADDED // UNSAVED";
        recordEdit(before);return true;
    }
    function fitsAuthoring(preview) {
        try {return encodeURIComponent(canonicalJson(preview)).replace(/%[0-9A-Fa-f]{2}/g,"x").length<=maxAuthoringBytes-256;}
        catch (_) {return false;}
    }
    function validPictureCandidate(preview) {
        return !!preview && preview.kind==="hologram-picture-color-source-v1"
            && !!preview.generator && preview.generator.id==="local-rgb-histogram"
            && preview.generator.version===1 && !!preview.source
            && /^[0-9a-f]{64}$/.test(preview.source.imageSha256)
            && /^[0-9a-f]{64}$/.test(preview.previewSha256)
            && ["PNG","JPEG","WEBP"].indexOf(preview.source.format)>=0
            && Number.isInteger(preview.source.width) && Number.isInteger(preview.source.height)
            && preview.source.width>0 && preview.source.height>0
            && preview.source.width<=8192 && preview.source.height<=8192
            && preview.source.width*preview.source.height<=16000000
            && Array.isArray(preview.swatches) && preview.swatches.length>0
            && preview.swatches.length<=12 && preview.swatches.every((swatch,index)=>
                !!swatch && swatch.id==="s"+String(index+1).padStart(2,"0")
                && PalettePolicy.validColor(swatch.color));
    }
    function importPictureCandidate(preview) {
        if(loadoutBound)return false;
        if (draftDirty || gestureBefore!==null || !validPictureCandidate(preview)) return false;
        const extras=preview.swatches.map((swatch,index)=>({
            id:"picture-"+swatch.id,label:"PICTURE "+(index+1),hex:swatch.color.toUpperCase()
        }));
        // Source stays separate from semantic roles; no automatic role mapping.
        sourceReceipt={kind:preview.kind,source:preview.source,generator:preview.generator,
                       previewSha256:preview.previewSha256};
        sourceKind="picture";
        authoringRef=null;
        nextCustomSwatch=1;
        sourceName="Local Picture";
        selectedCatalogKey="";
        customSwatches=extras;
        customSwatchIds=extras.map(swatch=>swatch.id);
        draftDirty=true;
        captureOpeningBaseline(true);
        catalogNotice="";
        selectRole(extras[0].id);
        return true;
    }
    function captureOpeningBaseline(createdSource, keepIntent) {
        if (!document) return;
        openingCoreColors=Object.assign({},document.palette);
        openingSwatches=customSwatches.map(swatch=>Object.assign({},swatch));
        let baselines=Object.assign({},openingCoreColors);
        for (const swatch of openingSwatches) baselines[swatch.id]=swatch.hex;
        swatchBaselines=baselines;
        let values={};
        for(const key of Object.keys(baselines)) {
            const existing=keepIntent===true ? swatchHsv[key] : null;
            values[key]=existing && ColorMath.hex(existing.h,existing.s,existing.v)===baselines[key]
                ? Object.assign({},existing) : ColorMath.fromHex(baselines[key],0);
        }
        swatchHsv=values;
        channelBaselines=Object.assign({},values);
        channelHistories={};
        if (values[selectedRole]) hsv=Object.assign({},values[selectedRole]);
        newSourceDraft=createdSource===true;
        // Opening or acknowledging a different source is a history boundary.
        gestureBefore=null;
        undoActions=[];
        redoActions=[];
        if(!newSourceDraft) rememberDiscardBaseline();
    }
    function editSnapshot() {
        return {palette:Object.assign({},document.palette),
            extras:customSwatches.map(swatch=>Object.assign({},swatch)),
            baselines:Object.assign({},swatchBaselines),selected:selectedRole,
            hsv:Object.assign({},hsv),swatchHsv:swatchHsv,
            channelBaselines:channelBaselines,channelHistories:channelHistories};
    }
    function sameEditState(a,b) {
        return JSON.stringify(a)===JSON.stringify(b);
    }
    function recordEdit(before) {
        if (!before || gestureBefore!==null) return;
        const after=editSnapshot();
        if (sameEditState(before,after)) return;
        undoActions=undoActions.concat([{before:before,after:after}]).slice(-historyLimit);
        redoActions=[];
    }
    function beginEditGesture() {
        if (gestureBefore===null && document) gestureBefore=editSnapshot();
    }
    function endEditGesture() {
        if (gestureBefore===null) return;
        const before=gestureBefore;
        gestureBefore=null;
        if (before.selected===selectedRole) recordChannelChanges(before.hsv,hsv);
        recomputeDirtyAfterReset();
        recordEdit(before);
    }
    function restoreEditSnapshot(snapshot) {
        // Keep revision monotonic. Only actual semantic-color changes consume
        // a local document revision, never the traversal of source swatches.
        if (roleNames.some(role=>document.palette[role]!==snapshot.palette[role])) {
            if (document.revision>=Number.MAX_SAFE_INTEGER) return false;
            const next=PalettePolicy.normalize(Object.assign({},document,{
                palette:snapshot.palette,revision:document.revision+1}));
            if (!next.ok) return false;
            document=next.document;
        }
        customSwatches=snapshot.extras.map(swatch=>Object.assign({},swatch));
        customSwatchIds=customSwatches.map(swatch=>swatch.id);
        swatchBaselines=Object.assign({},snapshot.baselines);
        swatchHsv=snapshot.swatchHsv;
        channelBaselines=snapshot.channelBaselines;
        channelHistories=snapshot.channelHistories;
        selectedRole=snapshot.selected;
        hsv=Object.assign({},snapshot.hsv);
        recomputeDirtyAfterReset();
        return true;
    }
    function undoEdit() {
        if (!canUndoEdit) return false;
        const action=undoActions[undoActions.length-1];
        if (!restoreEditSnapshot(action.before)) return false;
        undoActions=undoActions.slice(0,-1);
        redoActions=redoActions.concat([action]).slice(-historyLimit);
        return true;
    }
    function redoEdit() {
        if (!canRedoEdit) return false;
        const action=redoActions[redoActions.length-1];
        if (!restoreEditSnapshot(action.after)) return false;
        redoActions=redoActions.slice(0,-1);
        undoActions=undoActions.concat([action]).slice(-historyLimit);
        return true;
    }
    function recomputeDirtyAfterReset() {
        draftDirty=newSourceDraft
            || roleNames.some(role=>document.palette[role]!==openingCoreColors[role])
            || customSwatches.length!==openingSwatches.length
            || customSwatches.some((swatch,i)=>swatch.id!==openingSwatches[i].id
                || swatch.hex!==openingSwatches[i].hex || swatch.label!==openingSwatches[i].label);
        if (!draftDirty) catalogNotice="";
    }
    function channelState(key) {
        return channelHistories[selectedRole]?.[key] || {undo:[],redo:[]};
    }
    function canResetChannel(index) {
        const key=channelKeys[index], baseline=channelBaselines[selectedRole];
        return gestureBefore===null && !!key && !!baseline
            && Math.abs(hsv[key]-baseline[key])>1e-10;
    }
    function canUndoChannel(index) {
        const key=channelKeys[index];
        return gestureBefore===null && !!key && channelState(key).undo.length>0;
    }
    function canRedoChannel(index) {
        const key=channelKeys[index];
        return gestureBefore===null && !!key && channelState(key).redo.length>0;
    }
    function setChannelState(key,state) {
        // Immutable replacement allows global snapshots to restore exact
        // channel stacks without replaying actions or duplicating all arrays.
        const perSwatch=Object.assign({},channelHistories[selectedRole] || {},{[key]:state});
        channelHistories=Object.assign({},channelHistories,{[selectedRole]:perSwatch});
    }
    function recordChannelChanges(before,after) {
        for(const key of channelKeys) {
            if(Math.abs(before[key]-after[key])<=1e-10) continue;
            const state=channelState(key);
            setChannelState(key,{undo:state.undo.concat([{before:before[key],after:after[key]}]).slice(-historyLimit),redo:[]});
        }
    }
    function resetChannel(index) {
        if(!canResetChannel(index)) return false;
        const next=Object.assign({},hsv,{[channelKeys[index]]:channelBaselines[selectedRole][channelKeys[index]]});
        return editHsv(next.h,next.s,next.v);
    }
    function traverseChannel(index,forward) {
        if(forward?!canRedoChannel(index):!canUndoChannel(index)) return false;
        const key=channelKeys[index], state=channelState(key);
        const action=forward?state.redo[state.redo.length-1]:state.undo[state.undo.length-1];
        const before=editSnapshot();
        const next=Object.assign({},hsv,{[key]:forward?action.after:action.before});
        if(!applyHsv(next)) return false;
        setChannelState(key,forward
            ? {undo:state.undo.concat([action]).slice(-historyLimit),redo:state.redo.slice(0,-1)}
            : {undo:state.undo.slice(0,-1),redo:state.redo.concat([action]).slice(-historyLimit)});
        recordEdit(before);
        return true;
    }
    function undoChannel(index) { return traverseChannel(index,false); }
    function redoChannel(index) { return traverseChannel(index,true); }
    function resetSelectedSwatch() {
        if (!canResetSelected) return false;
        const baseline=channelBaselines[selectedRole];
        return editHsv(baseline.h,baseline.s,baseline.v);
    }
    function authoringDocument() {
        return {version:1,id:authoringRef?.id ?? "creation-station-draft",revision:authoringRef?.revision ?? 0,
            semanticDraft:document,source:{kind:sourceKind,name:sourceName,receipt:sourceReceipt},
            swatches:customSwatches.map(swatch=>Object.assign({},swatch)),
            nextCustomSwatch:nextCustomSwatch};
    }
    function canonicalJson(value) {
        if (value===null || value===undefined) return "null";
        return sortedJson(JSON.parse(JSON.stringify(value)));
    }
    function sortedJson(value) {
        if (Array.isArray(value)) return "["+value.map(item=>sortedJson(item)).join(",")+"]";
        if (value!==null && typeof value==="object")
            return "{"+Object.keys(value).sort().map(key=>JSON.stringify(key)+":"+sortedJson(value[key])).join(",")+"}";
        return JSON.stringify(value);
    }
    function acceptAuthoringArchived(result,submitted) {
        if(!result?.published || gestureBefore!==null || !submitted
                || canonicalJson(authoringDocument())!==canonicalJson(submitted.draft)
                || canonicalJson(authoringRef)!==canonicalJson(submitted.sourceRef)) return false;
        const saved=result.document, ref=result.published;
        if(ref.domain!=="authoring-colors" || ref.id!==saved?.id || ref.revision!==saved?.revision
                || canonicalJson(Object.assign({},JSON.parse(JSON.stringify(saved)),{id:submitted.draft.id,revision:submitted.draft.revision}))
                    !==canonicalJson(submitted.draft)) return false;
        authoringRef=ref;
        selectedCatalogKey="user:"+ref.id;catalogTargetKey=selectedCatalogKey;
        draftDirty=false; catalogNotice="";
        captureOpeningBaseline(false,true);
        return true;
    }
    function acceptArchived(result, submitted) {
        if (submitted?.operation==="save-authoring") return acceptAuthoringArchived(result,submitted);
        // Preserve edits made while a writer was running. Only the exact
        // submitted authoring draft can become the acknowledged saved one.
        if (!result?.published || !submitted || gestureBefore!==null || customSwatches.length!==0
                || sourceKind!==submitted.sourceKind
                || document.id!==submitted.draft.id
                || document.version!==submitted.draft.version
                || document.revision!==submitted.draft.revision
                || !roleNames.every(name=>document.palette[name]===submitted.draft.palette[name])
                || (sourceKind==="user" && (!submitted.sourceRef || !sourceReceipt
                    || !["domain","id","version","revision","sha256"].every(key=>sourceReceipt[key]===submitted.sourceRef[key]))))
            return false;
        const normalized=PalettePolicy.normalize(result.document);
        if(!normalized.ok || normalized.document.version!==2
                || result.published.id!==normalized.document.id
                || result.published.revision!==normalized.document.revision
                || result.published.domain!=="colors") return false;
        document=normalized.document;
        sourceKind="user"; sourceName=result.displayName ?? document.id; sourceReceipt=result.published; authoringRef=null;
        selectedCatalogKey="user:"+document.id;catalogTargetKey=selectedCatalogKey; draftDirty=false; catalogNotice="";
        captureOpeningBaseline(false,true);
        return true;
    }
    // Only the existing Archive owner supplies this verified palette package.
    // A look's internal color revision is not a separate user palette row.
    function loadLoadoutPalette(entry) {
        if(gestureBefore!==null||!entry?.ref||entry.ref.domain!=="authoring-loadout"
                ||entry.ref.id!==entry.document?.id||entry.ref.revision!==entry.document?.revision
                ||entry.ref.version!==entry.document?.version||!/^[0-9a-f]{64}$/.test(entry.ref.sha256))return false;
        const normalized=PalettePolicy.normalize({version:2,id:"loadout-palette-draft",revision:0,palette:entry.document.version===3?entry.document.sharedLook.sections.color.document.palette:entry.document.palette});
        if(!normalized.ok)return false;
        installCatalogDraft({document:normalized.document,extras:[],kind:"loadout",
            name:entry.name+" // Loadout",receipt:entry.ref,authorRef:null,sequence:1},"",false);
        catalogNotice="LOADOUT // SHARED PALETTE";
        return true;
    }
    function leaveLoadoutPalette(){
        if(!loadoutBound||gestureBefore!==null)return false;
        const original=catalogDraft("original");if(!original)return false;
        installCatalogDraft(original,"original",false);return true;
    }
    function loadLookPalette(ref, value, name, acknowledgeExactDraft) {
        if (gestureBefore!==null || (draftDirty && acknowledgeExactDraft!==true)) return false;
        const normalized=PalettePolicy.normalize(value);
        if(!normalized.ok || normalized.document.version!==2 || !ref || ref.domain!=="colors" ||
            ref.id!==normalized.document.id || ref.version!==normalized.document.version ||
            ref.revision!==normalized.document.revision || !/^[0-9a-f]{64}$/.test(ref.sha256)) return false;
        const isOriginal=ref.id==="original-post-apollo" && ref.revision===0;
        document=normalized.document;
        sourceKind=isOriginal?"original":"user";
        sourceName=isOriginal?"Original Post Apollo":name+" // Palette";
        sourceReceipt=isOriginal?null:ref;
        authoringRef=null;
        customSwatches=[];customSwatchIds=[];nextCustomSwatch=1;
        selectedCatalogKey=isOriginal?"original":"";
        if(isOriginal)catalogTargetKey="original";
        draftDirty=false;catalogNotice="";
        captureOpeningBaseline(false,acknowledgeExactDraft===true);
        selectRole(railRoleOrder.includes(selectedRole)?selectedRole:railRoleOrder[0]);
        return true;
    }
    function colorFor(name) {
        if (roleNames.indexOf(name)>=0) return document.palette[name];
        const extra=customSwatches.find(swatch=>swatch.id===name);
        return extra?extra.hex:"#000000";
    }
    function labelFor(name) {
        if(roleNames.indexOf(name)>=0) return name.toUpperCase();
        const extra=customSwatches.find(swatch=>swatch.id===name);
        return extra && extra.label ? extra.label : "COLOR "+name.slice(7);
    }
    function addSwatch() {
        if(loadoutBound)return "";
        if (gestureBefore!==null||customSwatches.length>=maxExtraSwatches||nextCustomSwatch>=2147483647) return "";
        const before=editSnapshot();
        const id="custom-"+nextCustomSwatch;
        const next=customSwatches.concat([{id:id,hex:selectedHex}]);
        if(!fitsAuthoring(Object.assign({},authoringDocument(),{swatches:next,nextCustomSwatch:nextCustomSwatch+1}))) {
            catalogNotice="ARCHIVE CAPACITY // ADD REFUSED";return "";
        }
        nextCustomSwatch++;
        customSwatches=next;
        swatchBaselines=Object.assign({},swatchBaselines,{[id]:selectedHex});
        swatchHsv=Object.assign({},swatchHsv,{[id]:Object.assign({},hsv)});
        channelBaselines=Object.assign({},channelBaselines,{[id]:Object.assign({},hsv)});
        customSwatchIds=customSwatchIds.concat([id]);
        selectedRole=id;
        draftDirty=true;
        // Preserve continuous HSV of the duplicated current selection.
        recordEdit(before);
        return id;
    }
    function removeSelectedSwatch() {
        if (!canRemoveSelected || gestureBefore!==null) return false;
        const before=editSnapshot();
        const index=swatchNames.indexOf(selectedRole);
        const previous=index>0?swatchNames[index-1]:swatchNames[index+1];
        const removed=selectedRole;
        const next=customSwatches.filter(swatch=>swatch.id!==selectedRole);
        selectRole(previous);
        customSwatches=next;
        customSwatchIds=customSwatchIds.filter(id=>id!==removed);
        let retained=Object.assign({},swatchBaselines);
        delete retained[removed];
        swatchBaselines=retained;
        let remainingValues=Object.assign({},swatchHsv);
        let remainingBaselines=Object.assign({},channelBaselines);
        let remainingHistory=Object.assign({},channelHistories);
        delete remainingValues[removed];
        delete remainingBaselines[removed];
        delete remainingHistory[removed];
        swatchHsv=remainingValues;
        channelBaselines=remainingBaselines;
        channelHistories=remainingHistory;
        recomputeDirtyAfterReset();
        recordEdit(before);
        return true;
    }
    function selectRole(name) {
        if (!document || gestureBefore!==null || swatchNames.indexOf(name)<0) return false;
        selectedRole=name;
        hsv=Object.assign({},swatchHsv[name] || ColorMath.fromHex(colorFor(name),hue));
        return true;
    }
    function selectShape(shape) {
        if (ColorMath.shapes.indexOf(shape)<0) return false;
        pickerShape=shape;
        return true;
    }
    function applyHsv(next) {
        const color=ColorMath.hex(next.h,next.s,next.v);
        if(selectedIsExtra) {
            if(color!==selectedHex) {
                customSwatches=customSwatches.map(swatch=>swatch.id===selectedRole?Object.assign({},swatch,{hex:color}):swatch);
                recomputeDirtyAfterReset();
            }
        } else {
            const result=PalettePolicy.editColor(document,document.revision,selectedRole,color);
            if (!result.ok) return false;
            if (result.changed) { document=result.document; recomputeDirtyAfterReset(); }
        }
        // Preserve exact continuous values even when quantized RGB is equal.
        hsv=Object.assign({},next);
        swatchHsv=Object.assign({},swatchHsv,{[selectedRole]:hsv});
        return true;
    }
    function applyScreenSample(hex) {
        if(!document||gestureBefore!==null||typeof hex!=="string"||!/^#[0-9A-F]{6}$/.test(hex))return false;
        if(hex===selectedHex)return true;
        const next=ColorMath.fromHex(hex,hue);
        return !!next && editHsv(next.h,next.s,next.v);
    }
    function editHsv(h,s,v) {
        if (!document || !ColorMath.validHsv(h,s,v)) return false;
        const before=gestureBefore===null?editSnapshot():null;
        const next={h:ColorMath.hueTurn(h),s:ColorMath.unit(s),v:ColorMath.unit(v)};
        if (!applyHsv(next)) return false;
        if(before) recordChannelChanges(before.hsv,hsv);
        recordEdit(before);
        return true;
    }
}
