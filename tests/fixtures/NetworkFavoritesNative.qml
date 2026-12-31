import QtQuick
import QtTest
import Quickshell
import "widgets"
import qs.services.favorites
ShellRoot{
    id:h
    property int stage:0;property int ticks:0;property int reads:0;property int otherActions:0;property bool cold:Quickshell.env("PA_RAIL_COLD")==="1"
    property string uid:"01000000-0000-4000-8000-000000000001"
    property string path:"/org/freedesktop/NetworkManager/Settings/1"
    property var savedRow:({id:uid,name:"Saved fixture",owner:":1.23",path:path,version:"1",nativeType:"802-11-wireless",modeId:"wifi",profileType:"wifi",active:false,editable:true,favoriteEligible:true,timestamp:null})
    property var historyRow:({id:"01000000-0000-4000-8000-000000000002",name:"History fixture",owner:":1.23",path:"/org/freedesktop/NetworkManager/Settings/2",version:"1",nativeType:"802-3-ethernet",modeId:"ethernet",profileType:"ethernet",active:true,editable:true,favoriteEligible:true,timestamp:1760000000})
    property double blinkStarted:0
    QtObject{id:saved;property string name:"Saved fixture";property bool known:true;property bool connected:false;property bool stateChanging:false;property real signalStrength:.7;property var nmSettings:[{uuid:h.uid}]}
    QtObject{id:unsaved;property string name:"Unsaved fixture";property bool known:false;property bool connected:false;property bool stateChanging:false;property real signalStrength:.4;property var nmSettings:[]}
    QtObject{id:third;property string name:"Unhovered fixture";property bool known:false;property bool connected:false;property bool stateChanging:false;property real signalStrength:.5;property var nmSettings:[]}
    QtObject{id:actions;function securityKey(n){return n===saved?"personal":"open"}function canRequest(n){return false;}function validTarget(n){return n===saved||n===unsaved||n===third}function securityLabel(n){return securityKey(n).toUpperCase()}property string status:""}
    QtObject{id:source;property var wifiActions:actions;property var wifiObservedDevice:({name:"fixture-wlan"});property var wifiObservedNetworks:[saved,unsaved,third];property bool wifiObservedEnabled:true;property var wifiObservedActive:null;property real observedWifiLinkMbps:0;property var wiredObservedDevices:[];property bool ethernetSampleKnown:false;property bool ethernetObservedConnected:false;property string ethernetObservedName:"";property real ethernetObservedMbps:0;property bool connectionEditorBusy:false;property string connectionEditorNotice:""}
    QtObject{id:fixture;function submit(r,done){if(r.action!=="read-type"){h.otherActions++;h.fail("unexpected network action");return;}h.reads++;if(r.type==="last-used")done({ok:true,type:r.type,devices:[],savedProfiles:[h.historyRow],trashExcludedCount:0,unavailableTimeCount:1});else if(r.type==="favorites")done({ok:true,type:r.type,devices:[],savedProfiles:[h.savedRow,h.historyRow],trashExcludedCount:0,unavailableTimeCount:1});else h.fail("wrong memory route");}}
    NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;profileTransport:fixture;menuOpen:true;railSettingsPath:Quickshell.env("PA_MANIFEST_OUT")+"/network-rail.json"}
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null}
    function get(n){return find(window.contentItem,n)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function fail(msg){console.error("NETWORK_FAVORITES_FAIL",stage,msg);Qt.exit(1)}
    function check(ok,msg){if(!ok)fail(msg);return ok}
    Timer{interval:50;repeat:true;running:true;onTriggered:{
        if(++h.ticks>450){h.fail("timeout");return;}
        const store=FavoritesDefaultStore;
        if(!store.canEdit)return;
        if(h.cold){if(h.stage===0){const b=get("networkMode_last-used");if(!b)return;if(!h.check(store.storageState==="ready"&&store.favoriteKeys.length===2&&click(b),"cold existing favorites owner exact two entries"))return;h.stage=4;return;}}
        if(h.stage===0){const b=get("networkDeviceFavorite_0");if(!b)return;const g=find(b,"networkFavoriteFace");if(!g)return;
            if(!h.check(!b.favorite&&b.interactive&&g.text==="(˵✧ᴗ✧˵)"&&get("networkDeviceName_0").mapToItem(b,0,0).x>=b.width&&get("networkDeviceName_0").width>0&&h.click(b)&&b.favorite&&g.text==="(˶ˆᗜˆ˵)"&&h.otherActions===0,"actual canonical idle/happy face, saved UUID toggle only"))return;
            h.stage=1;return;}
        if(h.stage===1){const b=get("networkDeviceFavorite_1");if(!b)return;
            if(!h.check(b.interactive&&click(b)&&b.favorite&&store.favoriteKeys.length===2,"actual unsaved Wi-Fi logical favorite without activation"))return;
            const m=get("networkMode_last-used");pointer.mouseMove(m,m.width/2,m.height/2,0,Qt.NoButton,Qt.NoModifier);h.blinkStarted=Date.now();h.stage=2;return;}
        if(h.stage===2){const b=get("networkDeviceFavorite_2"),g=find(b,"networkFavoriteFace"),m=find(b,"networkFavoriteMotion");if(g?.text==="(˵-ᴗ-˵)"&&m?.blinking&&!b.hovered){h.stage=3;return;}if(Date.now()-h.blinkStarted>14500){h.fail("actual unhovered canonical timed blink not observed "+JSON.stringify([b?.motionActive,m?.active,b?.hovered,g?.text]));return;}return;}
        if(h.stage===3){if(store.busy)return;if(!h.check(store.savedRevision>=2&&click(get("networkMode_last-used"))&&h.otherActions===0,"durable exact membership and Memory pointer"))return;h.stage=4;return;}
        if(h.stage===4){const hist=get("networkMemoryHistory"),fav=get("networkMemoryFavorites"),r=get("networkExtraProfile_0");if(!hist||!fav||!r)return;
            if(!h.check(hist.labelText==="History"&&fav.labelText==="Favorites"&&hist.selected&&r.text.includes("History fixture")&&r.text.includes("LAST USED")&&h.reads===1&&click(fav),"History exact activation vs Favorites explicit tab"))return;h.stage=5;return;}
        if(h.stage===5){const a=get("networkExtraProfile_0"),b=get("networkExtraProfile_1");if(!a||!b)return;
            if(!h.check(window.favoritesMode&&get("networkMemoryFavorites").selected&&b.text.includes("Saved fixture")&&a.text.includes("Unsaved fixture")&&get("networkExtraProfileGear_1")&&!get("networkExtraProfileGear_0")&&h.reads===2&&h.otherActions===0,"Never-used saved favorite exact gear plus unsaved observation, no history inference"))return;
            if(h.cold){if(!h.check(click(get("networkExtraFavorite_0")),"explicit remove favorite"))return;h.stage=6;return;}
            console.info("NETWORK_FAVORITES_PASS");Qt.quit();}
        if(h.stage===6){if(store.busy)return;if(!h.check(store.favoriteKeys.length===1&&window.displayExtraProfiles.length===1&&h.otherActions===0,"cold remove updates exact same favorites owner only"))return;console.info("NETWORK_FAVORITES_COLD_PASS");Qt.quit();}
    }}
}
