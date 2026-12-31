import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components"
ShellRoot{
    id:h
    property int stage:0
    property int ticks:0
    property int connectionCalls:0
    property int reads:0
    property var deletes:[]
    readonly property string a:"01000000-0000-4000-8000-000000000001"
    readonly property string a2:"02000000-0000-4000-8000-000000000002"
    readonly property string b:"03000000-0000-4000-8000-000000000003"
    property var records:[
        {id:a,path:"/org/freedesktop/NetworkManager/Settings/1",version:"3",owner:":1.23",type:"wifi",name:"Exact A1",ssid:"Same name",active:false},
        {id:a2,path:"/org/freedesktop/NetworkManager/Settings/2",version:"4",owner:":1.23",type:"wifi",name:"Exact A2",ssid:"Same name",active:false},
        {id:b,path:"/org/freedesktop/NetworkManager/Settings/3",version:"5",owner:":1.23",type:"wifi",name:"Exact B",ssid:"Same name",active:true}
    ]
    TestEvent{id:pointer}
    QtObject{id:one;property string name:"Same name";property bool known:true;property bool connected:false;property bool stateChanging:false;property real signalStrength:.42;property var nmSettings:[{uuid:h.a},{uuid:h.a2}]}
    QtObject{id:two;property string name:"Same name";property bool known:true;property bool connected:true;property bool stateChanging:false;property real signalStrength:.80;property var nmSettings:[{uuid:h.b}]}
    QtObject{id:unsaved;property string name:"Not saved";property bool known:false;property bool connected:false;property bool stateChanging:false;property real signalStrength:.50;property var nmSettings:[]}
    QtObject{
        id:source;property var wifiActions:null;property var wifiObservedDevice:({name:"fixturewifi"});property var wifiObservedNetworks:[one,two,unsaved];property bool wifiObservedEnabled:true;property var wifiObservedActive:two.connected?two:null;property real observedWifiLinkMbps:300;property var wiredObservedDevices:[];property bool ethernetSampleKnown:true;property string ethernetObservedName:"";property bool ethernetObservedConnected:false;property real ethernetObservedMbps:-1
        function requestConnectionManager(){throw Error("standalone editor unexpectedly launched")}
        function requestWifiNetwork(row){h.connectionCalls++;if(row!==two)return false;row.connected=false;h.records=h.records.map(r=>r.id===h.b?Object.assign({},r,{active:false,version:"6"}):r);return true;}
    }
    QtObject{
        id:transport
        function submit(r,done){
            if(r.action==="list"){h.reads++;done({ok:true,owner:":1.23",profiles:h.records.map(r=>Object.assign({autoconnect:true,priority:0,ipv4:{editable:true,method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false},ipv6:{editable:true,method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false}},r)),devices:[]});return;}
            const exact=h.records.find(x=>x.id===r.id&&x.path===r.path&&x.version===r.version&&x.owner===r.owner&&!x.active);
            if(r.action==="delete"&&r.confirmed&&exact){
                h.deletes=h.deletes.concat([r.id]);h.records=h.records.filter(x=>x.id!==r.id);
                if(r.id===h.a2)one.nmSettings=[{uuid:h.a}];
                if(r.id===h.b){two.nmSettings=[];two.known=false;}
                done({ok:true,id:r.id,notice:"PROFILE DELETED"});return;
            }
            done({ok:false,notice:"REFUSED"});
        }
    }
    NetworkW{id:network;screen:Quickshell.screens[0];networkSource:source;profileTransport:transport;menuOpen:true}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const a of i.children??[]){const b=find(a,n);if(b)return b;}return null}
    function get(n){return find(network.contentItem,n)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function check(ok,why){if(!ok){console.error("NETWORK_INFO_BURN_FAIL",stage,why);Qt.exit(1)}return ok}
    function reveal(i){const list=get("networkProfileEditor")??get("networkDeviceList");if(!i||!list)return false;const pt=i.mapToItem(list.contentItem,0,0);list.contentY=Math.max(list.originY,Math.min(list.originY+Math.max(0,list.contentHeight-list.height),pt.y-list.height/2));return true}
    Timer{interval:200;repeat:true;running:true;onTriggered:{
        if(++h.ticks>120){h.check(false,"timeout");return;}
        const face0=get("networkDeviceSelect_0"),face1=get("networkDeviceSelect_1"),burn0=get("networkDeviceBurn_0"),burn1=get("networkDeviceBurn_1");
        if(h.stage===0){if(!face0||!burn0)return;const pos=face0.mapToItem(network.contentItem,15,15);pointer.mouseMove(network.contentItem,pos.x,pos.y,0,Qt.NoButton,Qt.NoModifier);h.stage++;return;}
        if(h.stage===1){if(!h.check(face0.hovered&&!face0.selected&&!get("networkManageConnections")&&h.connectionCalls===0,"real row hover, no external editor, no connection"))return;
            // Click the text region, not action/gear/Burn.
            if(!h.check(pointer.mouseClick(face0,15,15,Qt.LeftButton,Qt.NoModifier,0),"native row selection pointer"))return;h.stage++;return;}
        if(h.stage===2){const info=get("networkInfoValue_0_SIGNAL");if(!info)return;
            if(!h.check(face0.selected&&String(face0.border.color)===String(Colors.magenta)&&info.text==="SIGNAL // 42%"&&h.connectionCalls===0&&h.reads===0&&h.deletes.length===0,"selected magenta information exact signal, no mutation"))return;
            if(!h.check(h.click(burn0)&&h.reads===1&&h.deletes.length===0,"first real Burn only reads exact saved candidates"))return;h.stage++;return;}
        if(h.stage===3){const choice=get("networkBurnProfile_1");if(!choice)return;
            if(!h.check(!burn0.burnArmedState&&network.burnCandidates.length===2&&!network.burnCandidates.some(r=>r.id===h.b),"two exact candidates only; no SSID guess or automatic delete"))return;
            h.reveal(choice);h.stage++;return;}
        if(h.stage===4){const selected=h.click(get("networkBurnProfile_1"));if(!h.check(selected&&network.burnCandidate?.id===h.a2&&h.deletes.length===0,"select exact second profile"))return;h.reveal(burn0);h.stage++;return;}
        if(h.stage===5){if(!burn0.burnArmedState)return;h.stage=51;return;}
        if(h.stage===51){if(!burn0.burnArmedState)return;h.stage=52;return;}
        if(h.stage===52){if(!burn0.burnArmedState)return;if(!h.check(h.click(burn0)&&h.deletes.length===1&&h.deletes[0]===h.a2&&h.records.some(r=>r.id===h.a)&&h.records.some(r=>r.id===h.b)&&source.wifiObservedNetworks.includes(one),"confirm forget exact profile only; observed physical network remains"))return;h.stage=6;return;}
        if(h.stage===6){if(!burn1)return;h.reveal(burn1);h.stage++;return;}
        if(h.stage===7){if(!h.check(h.click(burn1)&&h.reads===2&&network.burnCandidate?.id===h.b,"active row exact burn review"))return;h.stage++;return;}
        if(h.stage===8){if(!h.check(!burn1.burnArmedState&&h.deletes.length===1,"active profile must not burn"))return;
            h.reveal(get("networkDeviceAction_1"));h.stage++;return;}
        if(h.stage===9){if(!h.check(h.click(get("networkDeviceAction_1"))&&h.connectionCalls===1&&!two.connected,"explicit separate disconnect only"))return;h.reveal(get("networkBurnRefresh"));h.stage++;return;}
        if(h.stage===10){if(!h.check(h.click(get("networkBurnRefresh"))&&h.reads===3&&network.burnCandidate?.version==="6"&&h.deletes.length===1,"fresh inactive receipt after disconnect"))return;h.reveal(burn1);h.stage++;return;}
        if(h.stage===11){if(!burn1.burnArmedState)return;h.stage=111;return;}
        if(h.stage===111){h.stage=112;return;}
        if(h.stage===112){if(!h.check(h.click(burn1)&&h.deletes.length===2&&h.deletes[1]===h.b&&h.connectionCalls===1&&h.records.length===1,"only intended previously active B removed after explicit disconnect and review"))return;h.stage=12;return;}
        if(h.stage===12){const u=get("networkDeviceBurn_2");if(!u)return;h.reveal(u);h.stage++;return;}
        if(h.stage===13){const u=get("networkDeviceBurn_2");if(!h.check(u&&!u.available&&h.click(u)&&h.reads===3&&h.deletes.length===2,"unsaved nearby network cannot burn, no fake disappearance"))return;h.reveal(burn0);h.stage=130;return;}
        if(h.stage===130){if(!h.check(h.click(burn0),"unique exact row first flame click"))return;h.stage=131;return;}
        if(h.stage===131){if(!burn0.burnArmedState)return;if(!h.check(h.deletes.length===2&&!network.isInfoSelected(one,one)&&!get("networkBurnProfile_0"),"single exact profile arms visibly without separate review menu"))return;h.reveal(face0);h.stage=132;return;}
        if(h.stage===132){if(!h.check(pointer.mouseClick(face0,15,15,Qt.LeftButton,Qt.NoModifier,0)&&!burn0.burnArmedState&&h.deletes.length===2,"normal row selection cancels pending flame without deletion"))return;h.stage=14;return;}
        if(h.stage===14){if(!h.check(pointer.mouseDoubleClickSequence(face0,15,15,Qt.LeftButton,Qt.NoModifier,0),"real native double click"))return;h.stage++;return;}
        if(h.stage===15){if(!h.check(network.savedProfilesMode&&network.profileContext&&network.profileContext.ids.includes(h.a)&&!network.infoRecord&&h.connectionCalls===1&&h.deletes.length===2,"double click exact saved profile opens gear, no connection mutation or inline information"))return;
            const tab=get("networkProfileTab_security");if(!tab)return;if(!h.check(tab.labelText==="Security"&&!get("networkProfileTab_dcb"),"Wi-Fi Security label and no DCB"))return;h.reveal(get("networkProfileDelete"));h.stage++;return;}
        if(h.stage===16){const del=get("networkProfileDelete");if(!h.check(del&&del.showLabel===false&&h.click(del)&&h.deletes.length===2&&del.burnArmedState,"gear flame first click arms exact profile"))return;h.reveal(get("networkProfileDeleteCancel"));h.stage++;return;}
        if(h.stage===17){h.reveal(get("networkProfileDeleteCancel"));h.stage=171;return;}
        if(h.stage===171){if(!h.check(h.click(get("networkProfileDeleteCancel"))&&!get("networkProfileDelete").burnArmedState&&h.deletes.length===2,"Cancel disarms without deletion"))return;h.reveal(get("networkProfileDelete"));h.stage=18;return;}
        if(h.stage===18){if(!h.check(h.click(get("networkProfileDelete"))&&h.deletes.length===2,"second review arms again"))return;h.stage++;return;}
        if(h.stage===19){if(!h.check(h.click(get("networkProfileDelete"))&&h.deletes.length===2,"rapid second click refuses"))return;h.stage++;return;}
        if(h.stage===20){h.stage=21;return;}
        if(h.stage===21){if(!h.check(h.click(get("networkProfileDelete"))&&h.deletes.length===3&&h.deletes[2]===h.a&&h.records.length===0,"deliberate same gear flame confirms exact remaining profile"))return;console.info("NETWORK_INFO_BURN_PASS");Qt.quit();}
    }}
}
