import QtQuick

// Explicit, vetted existing artwork sources, never a directory scan.
// This is a session preview inventory, not an icon-theme install or Loadout edit.
QtObject {
    id:draft
    objectName:"creationStationIconDraft"
    readonly property var catalog:[
        {id:"chair",label:"Creation Station",path:"creation/creation-station-chair.svg"},
        {id:"wand",label:"Music Creation Station",path:"creation/music/wand-v26-dock.svg"},
        {id:"soul",label:"Soul",path:"prism/soul-kudo-compact.svg"},
        {id:"tomograph",label:"Tomograph",path:"tomograph/tomograph.svg"},
        {id:"tesseract",label:"Tesseract",path:"resize/cube-v14a.svg"},
        {id:"shelf",label:"Shelf",path:"shelf/shelf-s47.svg"},
        {id:"microscope",label:"Local search",path:"icons/local-search-microscope.svg"},
        {id:"telescope",label:"Remote search",path:"icons/remote-search-telescope.svg"},
        {id:"save",label:"Save card",path:"icons/save-card.svg"},
        {id:"weather",label:"Weather sun",path:"icons/hifi-weather-sun.svg"},
        {id:"queue",label:"Hi-Fi queue",path:"icons/hifi-queue.svg"},
        {id:"library",label:"Hi-Fi library",path:"icons/hifi-library-shelf.svg"},
        {id:"ethernet",label:"Ethernet plug",path:"icons/apollosong-rj45-plug.svg"},
        {id:"clock-face",label:"Clock face",path:"time/clock-s14-face.svg"},
        {id:"clock-hour",label:"Clock hour hand",path:"time/clock-s14-hour.svg"},
        {id:"clock-minute",label:"Clock minute hand",path:"time/clock-s14-minute.svg"},
        {id:"picker-star",label:"Palette star",path:"creation/picker/star.svg"},
        {id:"picker-circle",label:"Palette circle",path:"creation/picker/circle.svg"},
        {id:"picker-square",label:"Palette square",path:"creation/picker/square.svg"},
        {id:"picker-triangle",label:"Palette triangle",path:"creation/picker/triangle.svg"}
    ]
    property string selectedId:"chair"
    property var importedIcon:null
    property bool importedSelected:false
    property string importNotice:"LOCAL ICON // CHOOSE"
    readonly property var selectedRow:catalog.find(row=>row.id===selectedId)||null
    readonly property url previewSource:importedSelected&&importedIcon
        ?"data:image/png;base64,"+importedIcon.png:selectedRow?Qt.resolvedUrl("../assets/"+selectedRow.path):""
    readonly property string previewLabel:importedSelected&&importedIcon?"Imported PNG":selectedRow?.label??""
    function selectIcon(id){
        if(!catalog.some(row=>row.id===id))return false;
        selectedId=id;importedSelected=false;return true;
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
