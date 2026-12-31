import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components"
import "services/tesseract" as Spatial
ShellRoot {
    id: h
    property int stage:0
    property int ticks:0
    Spatial.WidgetGeometryStore{id:store}
    AppControlW{id:app;screen:Quickshell.screens[0];geometryStore:store;systemTelemetry:null;fanControl:null;menuOpen:true}
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null}
    function get(n){return find(app.contentItem,n)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function check(ok,msg){if(!ok){console.error("APP_ENTRY_STAR_FAIL",stage,msg);Qt.exit(1);}return ok}
    Timer{interval:180;repeat:true;running:true;onTriggered:{
        if(++h.ticks>100){h.check(false,"timeout");return}
        if(h.stage===0){const search=get("appControlSearchInput");if(!search)return;search.text="PA Settings Fixture";h.stage++;return}
        const row=app.selectedResult();
        if(!row||String(row.id||"").toLowerCase().replace(/\.desktop$/,"")!=="org.gnome.settings"){if(app.resultCount()>0)app.selectedResultIndex=0;return}
        const b=get("appControlResultFavoriteStar_0"),g=find(b,"favoriteEntryStarGlyph");
        if(!b||!g)return;
        if(h.stage===1){if(!h.check(g.text==="✧"&&b.width===30&&b.height===30&&g.font.pixelSize===19&&h.click(b)&&b.favorite&&g.text==="✦","actual AppControl result pointer hollow→filled"))return;h.stage++;return}
        if(h.stage===2){if(!h.check(h.click(b)&&!b.favorite&&g.text==="✧"&&b.removalFlash,"actual AppControl result pointer removal flash"))return;h.stage++;return}
        if(h.stage===3){if(b.removalFlash)return;if(!h.check(app.menuOpen&&g.text==="✧","removal returns original hollow geometry without launching"))return;console.info("APP_ENTRY_STAR_PASS");Qt.quit()}
    }}
}
