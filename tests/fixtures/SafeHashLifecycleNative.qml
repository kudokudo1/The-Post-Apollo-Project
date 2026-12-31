import QtQuick
import Quickshell
import Quickshell.Wayland
import "components"
import "widgets"

ShellRoot {
    id: root
    property int ticks:0
    property int transitions:0
    property var wifiObjects:[]
    property var wiredObjects:[]
    property var btObjects:[]
    property bool complete:false
    Component{id:deviceFactory;QtObject{
        property string name:"fictional device"
        property bool known:true
        property bool connected:false
        property bool stateChanging:false
        property real signalStrength:.65
        property bool paired:true
        property bool blocked:false
        property bool pairing:false
    }}
    QtObject{id:adapter;property string name:"fictional adapter";property bool enabled:true;property var devices:({values:root.btObjects})}
    QtObject{id:blue;property var defaultAdapter:adapter}
    QtObject{id:source
        property var wifiObservedDevice:({name:"fictional wifi"})
        property var wifiObservedNetworks:[]
        property var wifiObservedActive:null
        property bool wifiObservedEnabled:true
        property real observedWifiLinkMbps:144
        property var wiredObservedDevices:[]
        property bool ethernetSampleKnown:true
        property string ethernetObservedName:"fictional wire"
        property bool ethernetObservedConnected:true
        property real ethernetObservedMbps:1000
        function requestWifiNetwork(row){throw new Error("unexpected real action")}
    }
    NetworkW{id:network;screen:Quickshell.screens[0];networkSource:source;bluetoothSource:blue;menuOpen:true}
    Window{id:other;visible:true;width:240;height:150
        Item{id:stage;anchors.fill:parent
            Repeater{model:root.ticks%3===0?10:4
                BurnButton{required property int index;x:index%5*40;y:Math.floor(index/5)*40;width:32;height:32;legacyOwnerConfirmation:true}
            }
            TimeHashText{x:5;y:95;width:220;height:20;color:Colors.magenta;text:"<font color='#ffffff'>12</font> : <font color='#ff00ff'>34</font>";textFormat:Text.StyledText;glowActive:true}
            SoulButton{x:180;y:105;width:32;height:32}
        }
    }
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null}
    function fail(t){console.error("SAFE_HASH_STRESS_FAIL",t);Qt.exit(1)}
    Component.onCompleted:{
        for(let i=0;i<24;i++){wifiObjects.push(deviceFactory.createObject(root,{name:"Fictional AP "+i,signalStrength:(i+1)/25}));wiredObjects.push(deviceFactory.createObject(root,{name:"Fictional wire "+i}));btObjects.push(deviceFactory.createObject(root,{name:"Fictional Bluetooth "+i}));}
        source.wifiObservedNetworks=wifiObjects.slice();source.wiredObservedDevices=wiredObjects.slice();
    }
    Timer{interval:32;repeat:true;running:true;onTriggered:{
        const tick=++root.ticks;
        if(tick%5===0){network.menuOpen=false;network.menuOpen=true;}
        const mode=["wifi","ethernet","bluetooth"][tick%3];
        network.selectMode(mode);
        if(tick%2===0){source.wifiObservedNetworks=wifiObjects.slice(tick%17);source.wiredObservedDevices=wiredObjects.slice(0,1+tick%23);}
        else {source.wifiObservedNetworks=wifiObjects.slice().reverse();source.wiredObservedDevices=wiredObjects.slice().reverse();}
        if(tick%11===0&&wifiObjects.length){const lost=wifiObjects.shift();lost.destroy();wifiObjects.push(deviceFactory.createObject(root,{name:"Replacement Wifi "+tick}));}
        if(tick%7===0)adapter.enabled=!adapter.enabled;
        if(tick%13===0){blue.defaultAdapter=null;blue.defaultAdapter=adapter;}
        root.transitions++;
        if(tick>=180){network.selectMode("wifi");source.wifiObservedNetworks=wifiObjects.slice();stop();settle.start();}
    }}
    Timer{id:settle;interval:500;onTriggered:{
        const row=root.find(network.contentItem,"networkDeviceRow_0");
        if(!row||row.retiring||!row.actionAvailable||root.transitions<180){root.fail("live row unavailable after teardown churn");return;}
        console.info("SAFE_HASH_STRESS_PASS",root.transitions);Qt.quit()
    }}
}

