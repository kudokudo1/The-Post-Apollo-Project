import QtQuick
import QtTest
import Quickshell
import "services/weather" as S
import "widgets/weather" as W

ShellRoot {
    id:h
    property int stage:0
    property int ticks:0
    TestEvent{id:pointer}
    S.XrayFluxService{id:provider;active:false}
    PanelWindow {
        id:window;screen:Quickshell.screens[0];implicitWidth:560;implicitHeight:550
        W.StationCosmosSunInstrumentPane{id:pane;anchors.fill:parent;modeRoute:"cosmos/xray";sourceSpace:({xrayObservation:provider})}
    }
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null}
    function get(n){return find(window.contentItem,n)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function check(ok,msg){if(!ok){console.error("WEATHER_READ_LIFECYCLE_FAIL",stage,msg);Qt.exit(1)}return ok}
    Timer{interval:100;repeat:true;running:true;onTriggered:{
        if(++h.ticks>180){h.check(false,"timeout");return}
        const b=get("cosmosXrayRefresh");if(!b)return;
        if(h.stage===0){provider.active=true;h.stage++;return}
        if(h.stage===1){if(provider.loading)return;if(!h.check(provider.refreshLifecycle.phase==="success"&&provider.ready&&b.available&&h.click(b)&&provider.loading,"actual provider successful read then user refresh"))return;h.stage++;return}
        if(h.stage===2){if(!h.check(b.repeatLifecycle.phase==="running"&&!b.available&&!provider.refresh(),"inflight actual provider no duplicate"))return;h.stage++;return}
        if(h.stage===3){if(provider.loading)return;if(!h.check(b.repeatLifecycle.phase==="failure"&&provider.failed&&b.available&&h.click(b),"failed real synthetic curl then retry"))return;h.stage++;return}
        if(h.stage===4){if(provider.loading)return;if(!h.check(b.repeatLifecycle.phase==="success"&&provider.ready&&!provider.failed,"exact readback after retry"))return;
            console.info("WEATHER_READ_LIFECYCLE_PASS");Qt.quit();}
    }}
}
