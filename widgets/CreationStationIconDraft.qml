import QtQuick
import "CreationStationIconInventory.js" as Inventory

// Explicit, vetted existing artwork sources, never a directory scan.
// This is a session preview inventory, not an icon-theme install or Loadout edit.
QtObject {
    id:draft
    objectName:"creationStationIconDraft"
    readonly property var catalog:Inventory.rows
    readonly property var groups:[{id:"artwork",label:"Artwork"},{id:"glyph",label:"Glyphs"},{id:"emoji",label:"Emoji"},{id:"animated",label:"Animated"}]
    property string selectedGroup:"artwork"
    property var groupSelection:({"artwork":"chair"})
    readonly property var groupRows:catalog.filter(row=>row.group===selectedGroup)
    property string selectedId:"chair"
    property var importedIcon:null
    property bool importedSelected:false
    property string importNotice:"LOCAL ICON // CHOOSE"
    readonly property var selectedRow:catalog.find(row=>row.id===selectedId)||null
    readonly property url previewSource:importedSelected&&importedIcon
        ?"data:image/png;base64,"+importedIcon.png:selectedRow?.path?Qt.resolvedUrl("../assets/"+selectedRow.path):""
    readonly property string previewLabel:importedSelected&&importedIcon?"Imported PNG":selectedRow?.label??""
    function selectGroup(group){
        if(!groups.some(row=>row.id===group))return false;
        const rows=catalog.filter(row=>row.group===group);
        if(!rows.length)return false;
        selectedGroup=group;
        return selectIcon(rows.some(row=>row.id===groupSelection[group])?groupSelection[group]:rows[0].id);
    }
    function selectIcon(id){
        const row=catalog.find(row=>row.id===id);
        if(!row)return false;
        selectedGroup=row.group;selectedId=id;
        groupSelection=Object.assign({},groupSelection,{[row.group]:id});
        importedSelected=false;return true;
    }
    function validReceipt(value){
        if(!value||value.version!==1||value.kind!=="hologram-local-icon-preview-v1"||!value.source||!value.preview)return false;
        if(Object.keys(value).sort().join(",")!=="kind,png,preview,source,version")return false;
        const s=value.source,p=value.preview;
        return Object.keys(s).sort().join(",")==="format,height,sha256,width"
            &&Object.keys(p).sort().join(",")==="height,sha256,width"
            &&s.format==="PNG"&&/^[0-9a-f]{64}$/.test(s.sha256)&&/^[0-9a-f]{64}$/.test(p.sha256)
            &&Number.isInteger(s.width)&&Number.isInteger(s.height)&&s.width>0&&s.height>0
            &&s.width<=8192&&s.height<=8192&&s.width*s.height<=16000000
            &&Number.isInteger(p.width)&&Number.isInteger(p.height)&&p.width>0&&p.height>0
            &&p.width<=256&&p.height<=256&&p.width<=s.width&&p.height<=s.height
            &&typeof value.png==="string"&&value.png.length<=400000&&/^iVBORw0KGgo[A-Za-z0-9+/]+={0,2}$/.test(value.png);
    }
    function acceptImport(value){
        if(!validReceipt(value))return false;
        importedIcon=JSON.parse(JSON.stringify(value));importedSelected=true;
        importNotice="PNG // "+value.source.width+" × "+value.source.height;return true;
    }
    function previewImport(){
        if(!importedIcon)return false;
        importedSelected=true;return true;
    }
    function clearImport(){
        if(!importedIcon)return false;
        importedIcon=null;importedSelected=false;importNotice="LOCAL ICON // CHOOSE";return true;
    }
}
