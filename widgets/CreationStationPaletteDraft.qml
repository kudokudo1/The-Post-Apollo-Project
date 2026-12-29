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
    readonly property var catalogEntries: [{key:"original",id:"original-post-apollo",name:"Original Post Apollo",kind:"original"}]
        .concat(catalogSnapshot && catalogSnapshot.ok===true && Array.isArray(catalogSnapshot.bundled)
            ? catalogSnapshot.bundled.map(entry=>Object.assign({key:"bundled:"+entry.id},entry)) : [])
        .concat(catalogSnapshot && catalogSnapshot.ok===true && Array.isArray(catalogSnapshot.user)
            ? catalogSnapshot.user.map(entry=>Object.assign({key:"user:"+entry.id},entry)) : [])
    property string selectedCatalogKey: "original"
    property string sourceKind: "original"
    property string sourceName: "Original Post Apollo"
    property var sourceReceipt: null
    property bool draftDirty: false
    property string catalogNotice: ""
    readonly property string catalogStateLabel: catalogNotice.length ? catalogNotice
        : draftDirty ? "UNSAVED DRAFT"
        : sourceKind==="bundled" ? "SOURCE SWATCHES // UNMAPPED"
        : sourceKind==="user" ? "USER PRESET DRAFT"
        : "ORIGINAL // DRAFT"
    readonly property string userCatalogLabel: catalogSnapshot && catalogSnapshot.userStatus==="ready"
        ? "USER PRESETS // READ ONLY" : "USER STORE NOT CONNECTED"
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
    readonly property var swatchNames: sourceKind==="bundled"?customSwatchIds:railRoleOrder.concat(customSwatchIds)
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
        if(key===selectedCatalogKey) return true;
        if(draftDirty) {
            catalogNotice="UNSAVED DRAFT // SWITCH REFUSED";
            return false;
        }
        const entry=catalogEntries.find(candidate=>candidate.key===key);
        if(!entry) return false;
        let next=originalDraft(), extras=[], receipt=null;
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
        } else if(entry.kind!=="original") return false;
        document=next;
        customSwatches=extras;
        customSwatchIds=extras.map(swatch=>swatch.id);
        sourceKind=entry.kind;
        sourceName=entry.name;
        sourceReceipt=receipt;
        selectedCatalogKey=key;
        catalogNotice="";
        selectRole(extras.length?extras[0].id:railRoleOrder[0]);
        return true;
    }
    function acceptArchived(result, submitted) {
        // Preserve edits made while a writer was running. Only the exact
        // submitted authoring draft can become the acknowledged saved one.
        if (!result?.published || !submitted || customSwatches.length!==0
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
        sourceKind="user"; sourceName=document.id; sourceReceipt=result.published;
        selectedCatalogKey="user:"+document.id; draftDirty=false; catalogNotice="";
        if (typeof draft.captureOpeningBaseline === "function") draft.captureOpeningBaseline(false);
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
        const id="custom-"+nextCustomSwatch++;
        const next=customSwatches.concat([{id:id,hex:selectedHex}]);
        customSwatches=next;
        customSwatchIds=customSwatchIds.concat([id]);
        selectedRole=id;
        draftDirty=true;
        // Preserve continuous HSV of the duplicated current selection.
        return id;
    }
    function removeSelectedSwatch() {
        if (!canRemoveSelected) return false;
        const index=swatchNames.indexOf(selectedRole);
        const previous=index>0?swatchNames[index-1]:swatchNames[index+1];
        const removed=selectedRole;
        const next=customSwatches.filter(swatch=>swatch.id!==selectedRole);
        selectRole(previous);
        customSwatches=next;
        customSwatchIds=customSwatchIds.filter(id=>id!==removed);
        draftDirty=true;
        return true;
    }
    function selectRole(name) {
        if (!document || swatchNames.indexOf(name)<0) return false;
        selectedRole=name;
        hsv=ColorMath.fromHex(colorFor(name),hue);
        return true;
    }
    function selectShape(shape) {
        if (ColorMath.shapes.indexOf(shape)<0) return false;
        pickerShape=shape;
        return true;
    }
    function editHsv(h,s,v) {
        if (!document || !ColorMath.validHsv(h,s,v)) return false;
        const next={h:ColorMath.hueTurn(h),s:ColorMath.unit(s),v:ColorMath.unit(v)};
        if(selectedIsExtra) {
            const color=ColorMath.hex(next.h,next.s,next.v);
            if(color!==selectedHex) {
                customSwatches=customSwatches.map(swatch=>swatch.id===selectedRole?Object.assign({},swatch,{hex:color}):swatch);
                draftDirty=true;
            }
            hsv=next;
            return true;
        }
        const result=PalettePolicy.editColor(document,document.revision,selectedRole,
                                             ColorMath.hex(next.h,next.s,next.v));
        if (!result.ok) return false;
        // Keep the continuous HSV intention even when the quantized opaque
        // RGB value does not change (e.g. hue at zero saturation/value).
        hsv=next;
        if (result.changed) { document=result.document; draftDirty=true; }
        return true;
    }
}
