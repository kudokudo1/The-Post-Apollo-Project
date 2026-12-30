import QtQuick
import "../components"

QtObject {
    objectName: "creationStationFontDraft"
    property bool headingOnly:false
    property string capturedHeadingColor:"#FFFFFF"
    property int size: 14
    property int glow: 100
    property bool bold: false
    property bool italic: false
    required property var paletteDraft
    // The selected source is explicit, local font bytes, not a path or
    // durable family. Qt's FontLoader registers only in this process. Never
    // replace an existing family, system default or a saved theme font.
    readonly property var originalFamilies: Qt.fontFamilies()
    property var admittedAliases: []
    property var importedCandidate: null
    property string importedFamily: ""
    property string importedStatus: "NO LOCAL FONT"
    property bool importedActive: false
    property bool importedLoading: false
    property string admittedSha: ""
    property FontLoader previewLoader: FontLoader {
        onStatusChanged: {
            if(!importedLoading)return;
            if(status===FontLoader.Ready){
                importedLoading=false;
                const matches=importedCandidate?.aliases.includes(name);
                if(!matches){importedStatus="FONT FAMILY MISMATCH";return;}
                importedFamily=name;admittedSha=importedCandidate.sha256;
                importedActive=true;importedStatus="SESSION PREVIEW // "+name;
            } else if(status===FontLoader.Error) {
                importedLoading=false;importedStatus="QT FONT REFUSED";
            }
        }
    }
    function validFontReceipt(value) {
        return !!value && Object.keys(value).sort().join(",")==="aliases,data,format,sha256,size,version"
            && value.version===1 && ["TTF","OTF"].includes(value.format)
            && Number.isInteger(value.size) && value.size>0 && value.size<=2097152
            && typeof value.sha256==="string" && /^[a-f0-9]{64}$/.test(value.sha256)
            && Array.isArray(value.aliases) && value.aliases.length>=1 && value.aliases.length<=64
            && value.aliases.every(name=>typeof name==="string" && name.length>0 && name.length<=128)
            && typeof value.data==="string" && value.data.length===4*Math.ceil(value.size/3)
            && /^[A-Za-z0-9+/]+={0,2}$/.test(value.data);
    }
    function acceptFontReceipt(payload) {
        if(typeof payload!=="string" || payload.length>2807000)return false;
        try {return chooseFontReceipt(JSON.parse(payload));}catch(_){return false;}
    }
    function chooseFontReceipt(value) {
        if(importedLoading || !validFontReceipt(value))return false;
        const existing=Qt.fontFamilies().concat(admittedAliases).map(name=>name.toLowerCase());
        if(value.sha256!==admittedSha && value.aliases.some(name=>existing.includes(name.toLowerCase()))) {
            importedStatus="FAMILY ALREADY AVAILABLE // USE CATALOG";return false;
        }
        importedCandidate=value;importedStatus=value.format+" // "+Math.ceil(value.size/1024)+" KB";
        return true;
    }
    function previewImportedFont() {
        if(headingOnly)return false;
        if(importedLoading || !validFontReceipt(importedCandidate))return false;
        if(admittedSha===importedCandidate.sha256 && importedFamily) {
            importedActive=true;importedStatus="SESSION PREVIEW // "+importedFamily;return true;
        }
        // FontLoader can retain admitted families until process exit; cap
        // distinct registrations, even unsuccessful Qt decode attempts.
        if(admittedAliases.length>=64 || admittedCount>=4) {
            importedStatus="SESSION FONT LIMIT // RESTART TO ADMIT MORE";return false;
        }
        const existing=Qt.fontFamilies().concat(admittedAliases).map(name=>name.toLowerCase());
        if(importedCandidate.aliases.some(name=>existing.includes(name.toLowerCase()))) {
            importedStatus="FAMILY ALREADY AVAILABLE // USE CATALOG";return false;
        }
        admittedCount++;
        admittedAliases=admittedAliases.concat(importedCandidate.aliases);
        importedActive=false;importedFamily="";admittedSha="";
        importedLoading=true;importedStatus="QT FONT LOADING";
        previewLoader.source="data:font/"+importedCandidate.format.toLowerCase()+";base64,"+importedCandidate.data;
        return true;
    }
    property int admittedCount:0
    function endImportedPreview(){importedActive=false;}
    // Explicit loaded preset values are local to typography; they never alter Palette.
    property var fixedInk: null
    property string fixedGlow: ""
    function clearPresetColors() { fixedInk=null;fixedGlow="";colorRole="default";colorScope="default";glowColorRole="default";glowColorScope="default"; }
    property string colorRole: "default"
    property string colorScope: "default"
    property string glowColorRole: "default"
    property string glowColorScope: "default"
    // Canonical roles remain semantic identities. Source and custom IDs
    // are local to a particular source/preset, not interchangeable by index.
    function scopeFor(id) {
        if (paletteDraft.roleNames.includes(id)) return "semantic";
        const source=paletteDraft.sourceKind;
        const receipt=paletteDraft.sourceReceipt;
        if (id.startsWith("source-"))
            return "bundled:"+(receipt?.entrySha256 ?? "");
        if (id.startsWith("picture-"))
            return "picture:"+(receipt?.previewSha256 ?? "");
        return "custom:"+source+":"+paletteDraft.selectedCatalogKey;
    }
    readonly property var colorChoices: {
        const choices=[{id:"default",scope:"default",label:"Original",color:headingOnly?capturedHeadingColor:Colors.white}];
        if (!paletteDraft) return choices;
        for (const id of paletteDraft.swatchNames) {
            choices.push({id:id,scope:scopeFor(id),
                label:paletteDraft.labelFor(id),color:paletteDraft.colorFor(id)});
        }
        if(fixedInk) choices.push({id:"preset-ink",scope:"typography",label:"Saved ink",color:fixedInk.plain});
        if(fixedGlow) choices.push({id:"preset-glow",scope:"typography",label:"Saved glow",color:fixedGlow});
        return choices;
    }
    readonly property var inkChoice: colorChoices.find(choice => choice.id===colorRole && choice.scope===colorScope)
    readonly property var glowChoice: colorChoices.find(choice => choice.id===glowColorRole && choice.scope===glowColorScope)
    readonly property color chosenColor: inkChoice?.color ?? Colors.white
    readonly property color chosenGlowColor: glowChoice?.color ?? Colors.white
    readonly property bool solidGlow: !!glowChoice && glowColorRole!=="default"
    readonly property color plainColor: fixedInk&&colorRole==="preset-ink"?fixedInk.plain:colorRole==="default" || !inkChoice?(headingOnly?capturedHeadingColor:Colors.white):chosenColor
    readonly property color effectsColor: fixedInk&&colorRole==="preset-ink"?fixedInk.styled:colorRole==="default" || !inkChoice?(headingOnly?capturedHeadingColor:Colors.cyan):chosenColor
    onColorChoicesChanged: {
        // A removed or replaced source identity never silently maps to
        // another swatch. A changed value of the same ID stays live.
        if (!colorChoices.some(choice=>choice.id===colorRole && choice.scope===colorScope)) {
            colorRole="default"; colorScope="default";
        }
        if (!colorChoices.some(choice=>choice.id===glowColorRole && choice.scope===glowColorScope)) {
            glowColorRole="default"; glowColorScope="default";
        }
    }
    function setColor(role) {
        const choice=colorChoices.find(candidate=>candidate.id===role);
        if (!choice) return false;
        colorRole=role; colorScope=choice.scope; return true;
    }
    function setGlowColor(role) {
        if(headingOnly)return false;
        const choice=colorChoices.find(candidate=>candidate.id===role);
        if (!choice) return false;
        glowColorRole=role; glowColorScope=choice.scope; return true;
    }
    function setNumber(key,value) {
        if (!Number.isInteger(value)) return false;
        if (key==="size" && value>=8 && value<=48) size=value;
        else if (key==="glow" && !headingOnly && value>=0 && value<=200) glow=value;
        else return false;
        return true;
    }
    function toggleStyle(key) {
        if (key==="bold") bold=!bold;
        else if (key==="italic") italic=!italic;
        else return false;
        return true;
    }
}
