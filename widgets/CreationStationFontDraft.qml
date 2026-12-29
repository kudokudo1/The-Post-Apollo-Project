import QtQuick
import "../components"

QtObject {
    objectName: "creationStationFontDraft"
    property int size: 14
    property int glow: 100
    property bool bold: false
    property bool italic: false
    required property var paletteDraft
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
        const choices=[{id:"default",scope:"default",label:"Original",color:Colors.white}];
        if (!paletteDraft) return choices;
        for (const id of paletteDraft.swatchNames) {
            choices.push({id:id,scope:scopeFor(id),
                label:paletteDraft.labelFor(id),color:paletteDraft.colorFor(id)});
        }
        return choices;
    }
    readonly property var inkChoice: colorChoices.find(choice => choice.id===colorRole && choice.scope===colorScope)
    readonly property var glowChoice: colorChoices.find(choice => choice.id===glowColorRole && choice.scope===glowColorScope)
    readonly property color chosenColor: inkChoice?.color ?? Colors.white
    readonly property color chosenGlowColor: glowChoice?.color ?? Colors.white
    readonly property bool solidGlow: !!glowChoice && glowColorRole!=="default"
    readonly property color plainColor: colorRole==="default" || !inkChoice?Colors.white:chosenColor
    readonly property color effectsColor: colorRole==="default" || !inkChoice?Colors.cyan:chosenColor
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
        const choice=colorChoices.find(candidate=>candidate.id===role);
        if (!choice) return false;
        glowColorRole=role; glowColorScope=choice.scope; return true;
    }
    function setNumber(key,value) {
        if (!Number.isInteger(value)) return false;
        if (key==="size" && value>=8 && value<=48) size=value;
        else if (key==="glow" && value>=0 && value<=200) glow=value;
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
