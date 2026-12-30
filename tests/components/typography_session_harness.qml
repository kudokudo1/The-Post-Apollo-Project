import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window {
    id:root
    width:900;height:380;visible:true
    property string family:""
    property bool bound:false
    property alias draft:font
    property alias session:session
    property alias palette:palette
    W.CreationStationPaletteDraft{id:palette}
    W.CreationStationFontDraft{id:font;paletteDraft:palette}
    W.CreationStationTypographySession{id:session;fontDraft:font;selectedFamily:root.family;bound:root.bound;onFamilyRequested:f=>root.family=f}
    W.CreationStationFontCatalog{id:catalog;anchors.fill:parent;draft:font;selectedFamily:root.family;typographySession:session;onFamilySelected:f=>root.family=f}
    function edit(){font.size=23;font.glow=147;font.bold=true;font.fixedInk={plain:"#4231CC",styled:"#1322FF"};font.setColor("preset-ink");font.fixedGlow="#FF3511";font.setGlowColor("preset-glow");}
    property var savedDocument:null
    function accept(){ const d=JSON.parse(JSON.stringify(session.document));d.id="font";d.revision=1;savedDocument=d;
        return session.hydrate({name:"Font",ref:{domain:"authoring-typography",id:d.id,revision:1,sha256:"a".repeat(64)},document:d});}
    function reload(){return session.hydrate({name:"Font",ref:{domain:"authoring-typography",id:"font",revision:1,sha256:"a".repeat(64)},document:savedDocument});}
}
