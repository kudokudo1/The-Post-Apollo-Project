import QtQuick
import "CreationStationTypographyPolicy.js" as Policy

// Independent named typography draft metadata and exact revision receipt.
// Existing FontDraft remains the renderer/control authority.
QtObject {
    id:session
    objectName:"creationStationTypographySession"
    required property var fontDraft
    property string selectedFamily:""
    property bool bound:false
    signal familyRequested(string family)
    property var sourceRef:null
    property string sourceName:""
    property var cleanDocument:null
    property string notice:""
    property var pending:null
    readonly property bool historyEligible:!!fontDraft&&!bound&&!fontDraft.headingOnly&&!fontDraft.importedActive&&!fontDraft.importedLoading
    property QtObject editHistory:CreationStationEditHistory {
        capture:()=>session.captureAuthoring()
        restore:value=>session.restoreAuthoring(value)
    }
    readonly property bool canUndoEdit:historyEligible&&editHistory.canUndo
    readonly property bool canRedoEdit:historyEligible&&editHistory.canRedo
    onHistoryEligibleChanged:if(editHistory)editHistory.clearAll()
    function captureAuthoring(){
        if(!historyEligible)return null;
        const f=fontDraft;
        return {family:selectedFamily,size:f.size,glow:f.glow,bold:f.bold,italic:f.italic,
            colorRole:f.colorRole,colorScope:f.colorScope,glowRole:f.glowColorRole,glowScope:f.glowColorScope,
            fixedInk:f.fixedInk,fixedGlow:f.fixedGlow};
    }
    function restoreAuthoring(value){
        const f=fontDraft;
        if(!historyEligible||!value||(value.family&&!f.originalFamilies.includes(value.family)))return false;
        const inkOk=value.colorRole==="preset-ink"?!!value.fixedInk:f.colorChoices.some(c=>c.id===value.colorRole&&c.scope===value.colorScope);
        const haloOk=value.glowRole==="preset-glow"?!!value.fixedGlow:f.colorChoices.some(c=>c.id===value.glowRole&&c.scope===value.glowScope);
        if(!inkOk||!haloOk){notice="UNDO/REDO REFUSED // palette identity no longer available";return false;}
        f.size=value.size;f.glow=value.glow;f.bold=value.bold;f.italic=value.italic;
        f.fixedInk=value.fixedInk;f.fixedGlow=value.fixedGlow;
        f.colorRole=value.colorRole;f.colorScope=value.colorScope;f.glowColorRole=value.glowRole;f.glowColorScope=value.glowScope;
        familyRequested(value.family);notice="TYPOGRAPHY // LOCAL DRAFT";return true;
    }
    function undoEdit(){return historyEligible&&editHistory.traverse(false);}
    function redoEdit(){return historyEligible&&editHistory.traverse(true);}
    function clearHistory(){editHistory.clearAll();}
    function editControl(operation,key,value){
        const before=editHistory.snap(),f=fontDraft;
        let ok=false;
        if(operation==="number")ok=f.setNumber(key,value);
        else if(operation==="style")ok=f.toggleStyle(key);
        else if(operation==="color")ok=f.setColor(key);
        else if(operation==="glow")ok=f.setGlowColor(key);
        if(ok)editHistory.record(before);return ok;
    }
    function chooseFamily(family,notify){
        if(!fontDraft||typeof family!=="string"||(family&&!fontDraft.originalFamilies.includes(family)))return false;
        const before=editHistory.snap();fontDraft.endImportedPreview();
        if(family!==selectedFamily){if(typeof notify==="function")notify(family);else familyRequested(family);}
        editHistory.record(before);return true;
    }
    readonly property string domain:Policy.domain
    readonly property var document:{
        const f=fontDraft;
        if(!f||bound||f.headingOnly||f.importedActive||f.importedLoading
                ||(selectedFamily&&!f.originalFamilies.includes(selectedFamily)))return null;
        return Policy.normalize({version:1,id:"typography-draft",revision:0,kind:Policy.kind,
            font:{kind:selectedFamily?"installed":"system-default",family:selectedFamily,
                pixelSize:f.size,bold:f.bold,italic:f.italic},
            ink:{plain:String(f.plainColor).toUpperCase(),styled:String(f.effectsColor).toUpperCase()},
            halo:{mode:f.solidGlow?"solid":"spectral",color:f.solidGlow?String(f.chosenGlowColor).toUpperCase():null,
                strengthPercent:f.glow}});
    }
    readonly property string currentFingerprint:Policy.fingerprint(document)
    readonly property bool dirty:!bound&&(!document||currentFingerprint!==Policy.fingerprint(cleanDocument))
    function newPreset() {
        if(bound||!fontDraft)return false;
        const f=fontDraft;f.endImportedPreview();f.clearPresetColors();
        f.size=14;f.glow=100;f.bold=false;f.italic=false;
        familyRequested("");sourceRef=null;sourceName="";
        cleanDocument=document;clearHistory();notice="NEW TYPOGRAPHY // NOT SAVED";return true;
    }
    function initialize() {
        if(!cleanDocument&&document)cleanDocument=document;
    }
    onDocumentChanged: initialize()
    function hydrate(entry) {
        const d=Policy.normalize(entry?.document,true);
        const f=fontDraft;
        if(bound||!f||!d||!entry?.ref||entry.ref.domain!==domain
                ||entry.ref.id!==d.id||entry.ref.revision!==d.revision
                ||(d.font.family&&!f.originalFamilies.includes(d.font.family))) {
            notice="FONT UNAVAILABLE OR INVALID // LOAD REFUSED";return false;
        }
        f.endImportedPreview();f.clearPresetColors();
        f.size=d.font.pixelSize;f.bold=d.font.bold;f.italic=d.font.italic;f.glow=d.halo.strengthPercent;
        f.fixedInk=d.ink;f.setColor("preset-ink");
        if(d.halo.mode==="solid"){f.fixedGlow=d.halo.color;f.setGlowColor("preset-glow");}
        familyRequested(d.font.family);
        sourceRef=entry.ref;sourceName=entry.name;cleanDocument=d;clearHistory();
        notice="LOADED // "+entry.name+" R"+entry.ref.revision;return true;
    }
    function editStamp(){
        const f=fontDraft;
        return JSON.stringify([selectedFamily,f.size,f.glow,f.bold,f.italic,f.colorRole,f.colorScope,
            f.glowColorRole,f.glowColorScope,f.fixedInk,f.fixedGlow,f.importedActive,f.importedLoading,f.admittedSha,currentFingerprint]);
    }
    function open(owner,ref,action) {
        if(bound||pending||!owner||owner.busy||!ref||ref.domain!==domain
                ||(action==="load"&&dirty)||!["load","discard-load"].includes(action))return false;
        pending={stamp:editStamp(),action:action,ref:ref};
        if(!owner.openAsset(ref,action)){pending=null;return false;}
        return true;
    }
    function acceptOpened(entry,submitted) {
        if(!pending)return false;
        const sent=pending;pending=null;
        if(bound||editStamp()!==sent.stamp
                ||entry?.ref?.domain!==domain||entry.ref.id!==sent.ref.id||entry.ref.revision!==sent.ref.revision
                ||entry.ref.sha256!==sent.ref.sha256){
            notice="DRAFT CHANGED // LOAD REFUSED";return false;
        }
        return hydrate(entry);
    }
    function acceptSaved(result,submitted) {
        if(submitted?.operation!=="save-asset"||submitted.domain!==domain)return false;
        if(bound||!document||currentFingerprint!==Policy.fingerprint(submitted.draft)){
            notice="SAVED SNAPSHOT // CURRENT DRAFT CHANGED";return false;
        }
        return hydrate({ref:result.published,document:result.document,name:result.displayName});
    }
}
