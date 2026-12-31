import QtQuick
import QtTest
import Quickshell
import "widgets/weather"
ShellRoot {
    id:root
    property bool active:false
    property bool newsActive:false
    property string route:"earth/maps/events"
    property double start:0
    property int phase:0
    property int ticks:0
    property bool pending:false
    property var selectedOwner:null
    PanelWindow {
        id:window
        screen:Quickshell.screens[0]
        anchors{top:true;left:true}
        visible:true;implicitWidth:1280;implicitHeight:950
        StationEarthSubjectPane{id:earth;anchors.fill:parent;visible:root.active;subjectRoute:root.route}
        Loader{id:newsLoader;anchors.fill:parent;active:root.newsActive;sourceComponent:StationDiscovery{
            domain:"news";stationOpen:false;newsSubjectRoute:"media/news/full";mediaNewsServicesSplit:true;pinReportsToolbar:true
        }}
    }
    Item{parent:window.contentItem;visible:false;TestEvent{id:pointer}}
    function find(item,predicate){
        if(!item)return null;
        if(predicate(item))return item;
        for(const c of item.children||[]){const r=find(c,predicate);if(r)return r}
        return null;
    }
    function map(){return find(earth,i=>i.earthPinnedMap!==undefined&&i.mapZoom!==undefined)}
    function plot(){return find(earth,i=>i.objectName==="earth-e2-single-map-plot")}
    function marker(){return find(plot(),i=>i.modelData?.id==="FL:M26D:1"&&i.alertRadius!==undefined)}
    function inspector(){return find(map(),i=>i.eventContext!==undefined&&i.dossierPreview!==undefined)}
    function check(ok,why){if(!ok){console.error("EARTH_FAST_NATIVE_FAIL",phase,why);Qt.exit(1)}return ok}
    function capture(name,next){
        pending=true;
        plot().grabToImage(img=>{
            if(!img.saveToFile(Quickshell.env("PA_OUT")+"/"+name+".png"))return check(false,"PNG write failed");
            pending=false;phase=next
        })
    }
    Timer {
        interval:120;repeat:true;running:true
        onTriggered:{
            if(root.pending)return;
            if(++root.ticks>200){root.check(false,"timeout");return}
            if(root.phase===0){
                root.start=Date.now();root.active=true;root.phase++;
                return;
            }
            if(root.phase===1){
                const plot=root.plot(),map=root.map();
                if(!plot||!plot.baseReady)return;
                if(!root.check(plot.visible&&plot.width>100&&plot.height>100&&plot.parent.objectName==="earth-e2-pinned-map-host","actual pinned first painted map"))return;
                if(!root.check(!root.inspector()&&!root.find(map,i=>i.objectName==="media-m7-source-input"),"unselected inspector and hidden news controls not instantiated"))return;
                console.info("EARTH_FAST_NATIVE_FIRST_MS",Date.now()-root.start);
                root.selectedOwner=map;root.capture("earth-first",2);return;
            }
            if(root.phase===2){
                const m=root.marker();
                if(!m||!m.visible)return;
                if(!root.check(pointer.mouseClick(m,m.width/2,m.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual GDACS marker click"))return;
                root.phase++;return;
            }
            if(root.phase===3){
                if(!root.inspector())return;
                if(!root.check(root.map().selectedMapGdacsEvent?.id==="FL:M26D:1"&&root.inspector().eventContext?.id==="FL:M26D:1","lazy actual event inspector selected"))return;
                const plot=root.plot();
                pointer.mouseWheel(plot,plot.width*.40,plot.height*.40,Qt.NoButton,Qt.NoModifier,0,120,0);
                root.phase++;return;
            }
            if(root.phase===4){
                if(!root.check(root.map().mapZoom>1,"actual map-wheel zoom"))return;
                root.capture("earth-zoom",5);return;
            }
            if(root.phase===5){
                const zoom=root.map().mapZoom;
                root.route="earth/investigations/context";
                if(!root.check(root.map()===root.selectedOwner&&root.map().mapZoom===zoom&&root.map().selectedMapGdacsEvent?.id==="FL:M26D:1","same owner/zoom/selection across route"))return;
                root.route="earth/maps/events";root.phase++;return;
            }
            if(root.phase===6){
                if(!root.check(root.plot().visible&&root.plot().parent.objectName==="earth-e2-pinned-map-host"&&root.plot().width>100&&root.plot().height>100,"map visible after route return"))return;
                root.active=false;root.phase++;return;
            }
            if(root.phase===7){
                if(!root.check(!root.map(),"closed Earth releases map renderer"))return;
                root.start=Date.now();root.active=true;root.phase++;return;
            }
            if(root.phase===8){
                const plot=root.plot();
                if(!plot||!plot.baseReady)return;
                if(!root.check(plot.visible&&root.map().mapZoom===1&&!root.inspector(),"reopen paints fresh map without eager inspector"))return;
                console.info("EARTH_FAST_NATIVE_REOPEN_MS",Date.now()-root.start);
                root.capture("earth-reopen",9);return;
            }
            if(root.phase===9){root.active=false;root.newsActive=true;root.phase++;return}
            if(root.phase===10){
                const news=newsLoader.item;
                const toolbar=root.find(news,i=>i.objectName==="media-m7-reports-pinned-toolbar")
                const retry=root.find(news,i=>i.objectName==="media-m7-retry-news")
                const field=root.find(news,i=>i.objectName==="media-m7-source-input")
                const publisher=root.find(news,i=>i.objectName==="media-m6-reports-publisher-feeds")
                if(!toolbar||!retry||!field||!publisher)return;
                const scroll=root.find(news,i=>i.objectName==="earth-e2-event-scroll");
                if(!root.check(toolbar.visible&&toolbar.height>100&&field.visible&&retry.visible&&retry.available===false&&scroll.y>=toolbar.y+toolbar.height&&!publisher.bbcBackend.active&&!publisher.alJazeeraBackend.active,"NEWS retains pinned native controls and inactive source owner"))return;
                root.phase++;return;
            }
            if(root.phase===11){console.info("EARTH_FAST_NATIVE_PASS");Qt.quit()}
        }
    }
}
