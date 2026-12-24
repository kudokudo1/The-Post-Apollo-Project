import QtQuick
import QtTest
import Quickshell
import "widgets"
import "widgets/ApolloSongGearCatalog.js" as Catalog

ShellRoot {
    id: h
    TestCase { id: pointer; when:false }
    property int phase:0
    property int ticks:0
    property var calls:[]
    property bool admit:false
    property var initialLayout:null
    ApolloHubW {
        id: hub
        screen:Quickshell.screens[0]
        gearAvailable:true
        gearSpawnRequest: type=>{h.calls=[...h.calls,type];return h.admit;}
    }
    Component.onCompleted: {hub.menuOpen=true; initialLayout=JSON.stringify(hub.layout)}
    function find(item,name) {
        if (!item) return null;
        if(item.objectName===name)return item;
        for(const child of item.children??[]){const hit=find(child,name);if(hit)return hit;}
        return null;
    }
    function click(item){pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function check(ok,label){if(!ok){timer.stop();console.error("HUB_GEAR_FAIL",phase,label);Qt.exit(1);}return ok}
    Timer {
        id: timer
        interval:250;running:true;repeat:true
        onTriggered: {
            if(++h.ticks>70)return h.check(false,"timeout");
            const button=h.find(hub.contentItem,"apolloHubGearDrawerButton");
            const drawer=h.find(hub.contentItem,"apolloHubGearDrawer");
            if(!button?.visible || !button.width)return;
            if(!h.check(JSON.stringify(hub.layout)===h.initialLayout,"layout changed"))return;
            switch(h.phase) {
            case 0:
                if(!h.check(!drawer.active&&!drawer.visible&&drawer.height===0,"closed drawer has layout or instantiated content"))return;
                h.click(button); h.phase++; return;
            case 1:
                if(!drawer.item)return;
                if(!h.check(drawer.visible&&drawer.height>0&&hub.gearDrawerOpen,"header button did not open drawer"))return;
                for(const entry of Catalog.entries) {
                    const key=h.find(drawer,"apolloHubGear-"+entry.type);
                    if(!h.check(key&&key.visible&&key.available&&key.width>0,"missing "+entry.type))return;
                }
                if(!h.check(!hub.requestGear("invented") && h.calls.length===0,"invalid gear escaped validation"))return;
                h.click(h.find(drawer,"apolloHubGear-hdmi"));
                if(!h.check(h.calls.length===1&&h.calls[0]==="hdmi"&&hub.menuOpen&&hub.gearDrawerOpen
                   &&hub.gearNotice.length>0,"refused spawn dismissed drawer or wrong intent"))return;
                h.phase++;return;
            case 2:
                hub.handleEscape(); h.phase++;return;
            case 3:
                if(!h.check(!hub.gearDrawerOpen&&hub.menuOpen&&!drawer.active,"Escape closed Hub or retained gear"))return;
                hub.gearAvailable=false; h.click(button);h.phase++;return;
            case 4:
                if(!drawer.item)return;
                h.click(h.find(drawer,"apolloHubGear-hdmi"));
                if(!h.check(h.calls.length===1,"disabled owner emitted another spawn"))return;
                hub.gearAvailable=true; h.admit=true;h.phase++;return;
            case 5:
                h.click(h.find(drawer,"apolloHubGear-rca:video"));
                if(!h.check(h.calls.length===2&&h.calls[1]==="rca:video"&&!hub.menuOpen&&!hub.gearDrawerOpen,"exact catalog spawn did not close overlay"))return;
                timer.stop();console.info("HUB_GEAR_PASS",Catalog.entries.length);Qt.exit(0);
            }
        }
    }
}
