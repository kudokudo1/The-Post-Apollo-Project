import QtQuick
import QtTest
import Quickshell
import "widgets"
import "widgets/weather" as Weather
import "components"

ShellRoot {
    id:h
    property int stage:0
    property int ticks:0
    property int weatherBacks:0
    property int prismBacks:0
    property bool grabbing:false
    TestEvent{id:pointer}
    Window {
        id:w;visible:true;width:900;height:640;color:Colors.black
        Weather.StationViewerHost{id:news;anchors.fill:parent;visible:h.stage<=1;onBackRequested:h.weatherBacks++}
        Weather.StationCosmosPhotoFocus{id:photo;anchors.fill:parent;visible:h.stage===2;photoTitle:"Synthetic photo";onCloseRequested:h.weatherBacks++}
        Weather.StationMagickAgrippaCorrespondencesPane{id:agrippa;anchors.fill:parent;visible:h.stage===3;onBackRequested:h.weatherBacks++}
        PrismHelpContent{id:atlas;anchors.fill:parent;visible:h.stage>=4&&h.stage<=7;page:"atlas"}
        PrismKnowledgeReader{id:knowledge;anchors.fill:parent;visible:h.stage===8;rules:false;onBackRequested:h.prismBacks++}
    }
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null;}
    function get(n){return find(w.contentItem,n);}
    function check(ok,msg){if(!ok){console.error("CAMERA_HIERARCHY_BACK_FAIL",stage,msg);Qt.exit(1);}return ok;}
    function canonical(b){const glyph=find(b,"backDaggerGlyph");return b&&glyph&&glyph.rotation===90&&Qt.colorEqual(b.accentColor,Colors.red)&&b.backCaption===""&&b.available;}
    function click(b){return !!b&&pointer.mouseClick(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function capture(i,name){grabbing=true;i.grabToImage(img=>{if(!h.check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"actual rendered dagger"))return;h.grabbing=false;h.stage++;});}
    Timer{interval:180;repeat:true;running:true;onTriggered:{
        if(h.grabbing)return;if(++h.ticks>120){h.check(false,"timeout");return;}
        if(h.stage===0){const b=h.get("stationViewerBack");if(!b)return;if(!h.check(h.canonical(b),"real Weather NEWS Back dagger"))return;h.capture(b,"weather-news-back-dagger");return;}
        if(h.stage===1){if(!h.check(h.click(h.get("stationViewerBack"))&&h.weatherBacks===1,"NEWS actual back callback"))return;h.stage++;return;}
        if(h.stage===2){const b=h.get("cosmos-c33-photo-back");if(!b)return;if(!h.check(h.canonical(b)&&h.click(b)&&h.weatherBacks===2,"photo-focus actual hierarchy return"))return;h.stage++;return;}
        if(h.stage===3){const b=h.get("stationAgrippaBack");if(!b)return;if(!h.check(h.canonical(b)&&h.click(b)&&h.weatherBacks===3,"Magick actual parent return"))return;h.stage++;return;}
        if(h.stage===4){atlas.openGuide("AppControlW");atlas.openGuide("app-kill");if(!h.check(atlas.guideKey==="app-kill","real nested Atlas guide"))return;h.stage++;return;}
        if(h.stage===5){const b=h.get("prismAtlasBack");if(!b)return;if(!h.check(h.canonical(b),"Prism Atlas canonical hierarchy Back"))return;h.capture(b,"prism-atlas-back-dagger");return;}
        if(h.stage===6){if(!h.check(h.click(h.get("prismAtlasBack"))&&atlas.guideKey==="AppControlW","real nested guide returns to parent"))return;h.stage++;return;}
        if(h.stage===7){if(!h.check(h.click(h.get("prismAtlasBack"))&&atlas.guideKey==="","actual Atlas Back returns to guide index"))return;h.stage++;return;}
        if(h.stage===8){const b=h.get("prismKnowledgeBack");if(!b)return;if(!h.check(h.canonical(b)&&h.click(b)&&h.prismBacks===1,"actual Soul document library Back callback"))return;console.info("CAMERA_HIERARCHY_BACK_PASS");Qt.quit();}
    }}
}
