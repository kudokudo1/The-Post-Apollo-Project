import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
ShellRoot{
    id:h
    property int stage:0
    property int ticks:0
    property int actions:0
    property int inventory:0
    readonly property var fictionalRows:Array.from({length:24},(_,i)=>({name:"Fixture network "+i,known:true,connected:false,stateChanging:false,signalStrength:.62}))
    QtObject{id:source;property var wifiActions:null;property var wifiObservedDevice:({name:"fixture-wlan"});property var wifiObservedNetworks:h.fictionalRows;property var wifiObservedActive:null;property bool wifiObservedEnabled:true;property real observedWifiLinkMbps:144;property var wiredObservedDevices:[];property bool ethernetSampleKnown:true;property string ethernetObservedName:"";property bool ethernetObservedConnected:false;property real ethernetObservedMbps:0;property bool connectionEditorBusy:false;property string connectionEditorNotice:"";function requestWifiNetwork(n){h.actions++;return true}}
    QtObject{id:transport;function submit(r,done){if(r.action==="hotspot-list"){done({ok:true,owner:":1.23",devices:[],profiles:[]});return;}if(r.action!=="read-type"){h.actions++;done({ok:false});return;}h.inventory++;done({ok:true,type:r.type,devices:[],savedProfiles:[],trashExcludedCount:0,unavailableTimeCount:0})}}
    NetworkW{id:window;WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive;screen:Quickshell.screens[0];networkSource:source;profileTransport:transport;menuOpen:true;railSettingsPath:Quickshell.env("PA_MANIFEST_OUT")+"/network-rail.json";TestEvent{id:pointer}}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null}
    function get(n){return find(window.contentItem,n)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    // TestEvent's return includes modifier press/release acceptance. The
    // following stage verifies the actual visible navigation/caret receipt.
    function key(k,mods=Qt.NoModifier){pointer.keyClick(k,mods,0);return true}
    function check(ok,msg){if(!ok){console.error("NETWORK_KEYBOARD_FAIL",stage,msg);Qt.exit(1)}return ok}
    Timer{interval:160;repeat:true;running:true;onTriggered:{
        if(++h.ticks>160){h.check(false,"timeout");return}
        const body=get("networkKeyboardBody"),list=get("networkDeviceList");
        if(!body)return;
        if(h.stage===0){const wifi=get("networkMode_wifi");if(!wifi||!list||!window.railPreferences.writable)return;if(!h.check(click(wifi),"actual Wi-Fi pointer"))return;get("networkWindowFrame").forceActiveFocus();h.stage=101;return;}
        if(h.stage===101){if(!h.check(key(Qt.Key_Tab),"actual scoped Tab"))return;h.stage=1;return;}
        if(h.stage===1){if(!h.check(window.selectedMode==="hotspot"&&key(Qt.Key_Tab,Qt.ShiftModifier),"Tab next actual rail mode; ShiftTab "+JSON.stringify([window.selectedMode,window.standardNavigationAvailable])))return;h.stage++;return;}
        if(h.stage===2){if(!h.check(window.selectedMode==="wifi"&&key(Qt.Key_Down),"ShiftTab previous; Down"))return;h.stage++;return;}
        if(h.stage===3){if(!h.check(body.deviceCursor===0&&get("networkDeviceSelect_0")?.activeFocus&&h.actions===0&&key(Qt.Key_J),"Down selects first row, J moves next without Connect "+JSON.stringify([body.deviceCursor,get("networkDeviceSelect_0")?.activeFocus,h.actions,list.currentIndex,window.standardNavigationAvailable])))return;h.stage++;return;}
        if(h.stage===4){if(!h.check(body.deviceCursor===1&&get("networkDeviceSelect_1")?.activeFocus&&h.actions===0&&key(Qt.Key_Return),"Return deliberately opens row information only"))return;h.stage++;return;}
        if(h.stage===5){if(!h.check(window.infoTarget?.name==="Fixture network 1"&&h.actions===0,"actual row info, no connection "+JSON.stringify([window.infoTarget?.name,get("networkDeviceName_1")?.text,h.actions])))return;h.stage=51;return;}
        if(h.stage===51){if(body.deviceCursor>=15){h.stage=6;return;}if(!h.check(key(Qt.Key_Down),"repeated actual Down"))return;return;}
        if(h.stage===6){if(!h.check(body.deviceCursor===15&&list.contentY>0&&get("networkDeviceSelect_15")?.activeFocus&&h.actions===0&&key(Qt.Key_H),"offscreen row reveal; H returns rail "+JSON.stringify([body.deviceCursor,list.contentY,get("networkDeviceSelect_15")?.activeFocus,h.actions])))return;h.stage++;return;}
        if(h.stage===7){if(!h.check(body.zone==="rail"&&body.railCursor==="wifi"&&key(Qt.Key_K)&&key(Qt.Key_K),"K moves to real Hardware folder"))return;h.stage++;return;}
        if(h.stage===8){if(!h.check(body.railCursor==="hardware"&&key(Qt.Key_Return),"Return toggles actual folder"))return;h.stage++;return;}
        if(h.stage===9){const f=window.railPreferences.document.folders.find(x=>x.id==="hardware");if(!h.check(f&&!f.expanded&&key(Qt.Key_Return),"folder collapse, then reopen"))return;h.stage++;return;}
        if(h.stage===10){const f=window.railPreferences.document.folders.find(x=>x.id==="hardware");if(!h.check(f.expanded&&click(get("networkMode_last-used"))&&key(Qt.Key_Right,Qt.ShiftModifier),"Memory pointer and Shift+Right top tabs"))return;h.stage++;return;}
        if(h.stage===11){if(!h.check(window.favoritesMode&&key(Qt.Key_Left,Qt.ShiftModifier),"History/Favorites standard top submode route"))return;h.stage++;return;}
        if(h.stage===12){if(!h.check(window.memoryTab==="history"&&click(get("networkMode_settings")),"restore History; Settings actual pointer"))return;h.stage++;return;}
        if(h.stage===13){const input=get("networkSettingsFolderName");if(!input)return;input.forceActiveFocus();input.text="Native";input.cursorPosition=6;if(!h.check(key(Qt.Key_Left)&&key(Qt.Key_Left,Qt.ShiftModifier)&&key(Qt.Key_J),"native text arrows and J"))return;h.stage++;return;}
        if(h.stage===14){const input=get("networkSettingsFolderName");if(!h.check(window.selectedMode==="settings"&&input.activeFocus&&input.text==="Natije"&&h.actions===0,"native text caret, selection and typing never trigger navigation"))return;console.info("NETWORK_KEYBOARD_PASS");Qt.quit();}
    }}
}
