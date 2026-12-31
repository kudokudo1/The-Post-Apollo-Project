import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
    id:h
    property int stage:0
    property int ticks:0
    property int reads:0
    property int index:0
    readonly property var modeIds:["vpn-anyconnect","vpn-nc","vpn-gp","vpn-pulse","vpn-f5","vpn-fortinet","vpn-array","vpn-openvpn","vpn-ssh","vpn-vpnc"]
    readonly property var labels:["Cisco AnyConnect / OpenConnect","Juniper Network Connect","Palo Alto Networks GlobalProtect","Pulse Connect Secure","F5 BIG-IP SSL VPN","Fortinet SSL VPN","Array SSL VPN","OpenVPN","SSH VPN","Cisco Compatible VPN (vpnc)"]
    QtObject{id:source;property var wifiActions:null;property var wifiObservedDevice:null;property var wifiObservedNetworks:[];property bool wifiObservedEnabled:true;property var wifiObservedActive:null;property real observedWifiLinkMbps:0;property var wiredObservedDevices:[];property bool ethernetSampleKnown:false;property bool ethernetObservedConnected:false;property string ethernetObservedName:"";property real ethernetObservedMbps:0;property bool connectionEditorBusy:false;property string connectionEditorNotice:""}
    QtObject{id:fixture
        function submit(r,done){
            if(r.action!=="read-type"){h.fail("unexpected mutation or editor request "+r.action);return;}
            h.reads++;
            const k=r.type,i=h.modeIds.indexOf(k),plugin=i<7?"openconnect":i===7?"openvpn":i===8?"ssh":"vpnc",protocol=i<7?k.substring(4):"";
            done({ok:true,type:k,devices:[],savedProfiles:[{id:"fixture-"+k,name:"Saved "+k,nativeType:plugin,active:i===2,editable:i!==2&&i!==6&&i!==8,path:"/org/freedesktop/NetworkManager/Settings/"+String(i+1),owner:":1.23",version:"7"}],plugin:{plugin:plugin,protocol:protocol,installed:i!==8,protocolAvailable:i!==8&&i!==6,editorPresent:i!==8},unclassifiedCount:i<7?1:0});
        }
    }
    NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;profileTransport:fixture;menuOpen:true}
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const r=find(x,n);if(r)return r;}return null}
    function get(n){return find(window.contentItem,n)}
    function railY(i){return i.mapToItem(get("networkModeRailView").contentItem,0,0).y;}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function fail(msg){console.error("NETWORK_VPN_RAIL_FAIL",stage,index,msg);Qt.exit(1)}
    function check(ok,msg){if(!ok)fail(msg);return ok}
    property real priorY:0
    property bool capturing:false
    Timer{interval:250;repeat:true;running:true;onTriggered:{
        if(h.capturing)return;if(++h.ticks>100){h.fail("timeout");return;}
        const view=get("networkModeRailView"),bar=get("networkModeRailScrollbar");
        if(h.stage===0){if(!view||!bar)return;
            const first=get("networkMode_bluetooth"),wg=get("networkMode_wireguard"),modes=h.modeIds.map(k=>get("networkMode_"+k));
            if(!h.check(first&&wg&&modes.every((b,i)=>b&&b.labelText===h.labels[i]&&h.railY(b)>(i===0?h.railY(wg):h.railY(modes[i-1]))&&b.height>=36)&&view.contentHeight>view.height&&h.reads===0,"preserved existing 13 plus ten exact ordered labels"))return;
            h.priorY=view.contentY;pointer.mouseWheel(first,first.width/2,first.height/2,Qt.NoButton,Qt.NoModifier,0,-120,0);h.stage=1;return;
        }
        if(h.stage===1){if(!h.check(view.contentY>h.priorY&&view.width+bar.reservedExtent<=bar.geometryHost.width+.5,"actual wheel over first row and reserved gutter"))return;h.stage=2;return;}
        if(h.stage===2){
            const k=h.modeIds[h.index],b=get("networkMode_"+k),label=get("networkTypeLabel_"+k);
            if(!h.check(b&&label&&label.text===h.labels[h.index]&&label.contentWidth<=b.width-5&&label.contentHeight+6<=b.height&&h.get("networkTypeLabelHash_"+k)?.glyph===label&&h.get("networkTypeLabelHash_"+k).maskItem.visible===false&&h.get("networkTypeLabelHash_"+k).ink===b.primaryGlowColor&&h.get("networkTypeLabelHash_"+k).parent===label.parent&&h.get("networkTypeLabelHash_"+k).z<label.z&&!b.labelGlowEnabled&&b.labelGlowSource===null,"full wrapped caption contained, no shrink "+k+JSON.stringify([label?.contentWidth,label?.contentHeight,b?.width,b?.height])))return;
            b.forceActiveFocus();
            if(!h.check(h.railY(b)>=view.contentY-.5&&h.railY(b)+b.height<=view.contentY+view.height+.5&&h.click(b),"actual focus reveal and pointer "+k))return;
            h.stage=3;return;
        }
        if(h.stage===3){
            const k=h.modeIds[h.index],p=get("networkExtraProfile_0"),s=get("networkVpnPluginStatus");if(!p||!s||window.selectedMode!==k)return;
            const status=h.index===8?"PLUGIN NOT INSTALLED OR UNAVAILABLE":h.index===6?"PLUGIN INSTALLED // PROTOCOL UNAVAILABLE":"PLUGIN INSTALLED // ";
            if(!h.check(s.text.startsWith(status)&&p.text.startsWith("Saved "+k+" // ")&&h.reads===h.index+1&&!!get("networkExtraProfileGear_0")===(h.index!==2&&h.index!==6&&h.index!==8)&&get("networkAddProfile")?.interactive===(h.index!==6&&h.index!==8)&&!get("networkSavedProfiles")&&get("networkModeStatus").text==="1 SAVED PROFILE(S)","actual typed plugin state, admitted edit/add and no fake devices "+k))return;
            if(h.index===0||h.index===2||h.index===9){h.capturing=true;h.get("networkWindowFrame").grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/network-"+k+".png");h.capturing=false;h.stage=4;});return;}
            h.stage=4;return;
        }
        if(h.stage===4){if(++h.index<h.modeIds.length){h.stage=2;return;}if(!h.check(h.reads===10,"exact one read per request"))return;console.info("NETWORK_VPN_RAIL_PASS");Qt.quit();}
    }}
}
