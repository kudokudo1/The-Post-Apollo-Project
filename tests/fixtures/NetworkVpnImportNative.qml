import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id: h
    property int stage: 0
    property int ticks: 0
    QtObject { id: source
        property var wifiActions: null
        property var wifiObservedDevice: null
        property var wifiObservedNetworks: []
        property bool wifiObservedEnabled: true
        property var wifiObservedActive: null
        property var wiredObservedDevices: []
        property bool ethernetSampleKnown: false
        property bool ethernetObservedConnected: false
    }
    QtObject { id: fixture
        function submit(req,done) { done({ok:true,type:req.type,devices:[],savedProfiles:[]}) }
    }
    NetworkW { id: window; screen: Quickshell.screens[0]; networkSource: source; profileTransport: fixture; menuOpen: true }
    TestEvent { id: pointer }
    function find(i,n) { if(!i)return null; if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const r=find(x,n);if(r)return r}return null }
    function get(n) { return find(window.contentItem,n) }
    function fail(msg){console.error("NETWORK_VPN_IMPORT_UI_FAIL",stage,msg);Qt.exit(1)}
    Timer {
        interval: 150; repeat: true; running: true
        onTriggered: {
            if(++h.ticks>300){h.fail("timeout");return}
            const a=get("networkVpnImportAction"), b=get("networkImportSavedVpn"), rail=get("networkModeRailView")
            if(!a||!b||!rail)return
            if(h.stage===0){
                rail.contentY=Math.max(0,rail.contentHeight-rail.height)
                h.stage++;return
            }
            if(h.stage===1){
                if(!pointer.mouseClick(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0)){h.fail("rail click");return}
                h.stage++;return
            }
            if(h.stage===2){
                if(!a.busy)return
                if(a.begin()||b.enabled){h.fail("duplicate import");return}
                h.stage++;return
            }
            if(h.stage===3){
                if(a.busy)return
                if(a.status!=="IMPORT CANCELLED"){h.fail(a.status);return}
                rail.contentY=Math.max(0,rail.contentHeight-rail.height)
                h.stage++;return
            }
            if(h.stage===4){
                if(!pointer.mouseClick(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0)){h.fail("restart deliberate import");return}
                h.stage++;return
            }
            if(h.stage===5){
                if(a.busy)return
                if(a.status!=="SAVED // INACTIVE"){h.fail(a.status);return}
                console.info("NETWORK_VPN_IMPORT_UI_PASS");Qt.quit()
            }
        }
    }
}
