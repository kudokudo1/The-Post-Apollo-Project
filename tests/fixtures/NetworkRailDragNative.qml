import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id:h
    property int stage:0;property bool capturing:false;property bool ticking:false;property int ticks:0;property int reads:0;property bool cold:Quickshell.env("PA_RAIL_COLD")==="1"
    property point sourcePoint:Qt.point(0,0);property point targetPoint:Qt.point(0,0)
    QtObject{id:source;property var wifiActions:null;property var wifiObservedDevice:null;property var wifiObservedNetworks:[];property bool wifiObservedEnabled:true;property var wifiObservedActive:null;property real observedWifiLinkMbps:0;property var wiredObservedDevices:[];property bool ethernetSampleKnown:false;property bool ethernetObservedConnected:false;property string ethernetObservedName:"";property real ethernetObservedMbps:0;property bool connectionEditorBusy:false;property string connectionEditorNotice:""}
    QtObject{id:fixture;function submit(r,done){if(r.action!=="read-type"){h.fail("unexpected network command");return;}h.reads++;done({ok:true,type:r.type,devices:[],savedProfiles:[]})}}
    NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;profileTransport:fixture;menuOpen:true;railSettingsPath:Quickshell.env("PA_MANIFEST_OUT")+"/network-rail.json"}
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null}
    function get(n){return find(window.contentItem,n)}
    function fail(msg){console.error("NETWORK_RAIL_DRAG_FAIL",stage,msg);Qt.exit(1)}
    function check(ok,msg){if(!ok)fail(msg);return ok}
    function capture(item,name,next){h.capturing=true;item.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"actual capture "+name))return;h.capturing=false;h.stage=next})}
    function center(v,i){return i.mapToItem(v,i.width/2,i.height/2)}
    function centerScroll(v,i){const y=i.mapToItem(v.contentItem,0,0).y;v.contentY=Math.max(0,Math.min(v.contentHeight-v.height,y+i.height/2-v.height/2));}
    function inside(v,p){return p.x>=0&&p.x<v.width&&p.y>=0&&p.y<v.height}
    function start(v,src,dst){sourcePoint=center(v,src);targetPoint=center(v,dst);if(!check(inside(v,sourcePoint)&&inside(v,targetPoint),"actual visible source and target"))return false;pointer.mousePress(v,sourcePoint.x,sourcePoint.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(v,sourcePoint.x,sourcePoint.y+(targetPoint.y>sourcePoint.y?8:-8),20,Qt.LeftButton,Qt.NoModifier);return true}
    function move(v,p){pointer.mouseMove(v,p.x,p.y,20,Qt.LeftButton,Qt.NoModifier)}
    function release(v,p){pointer.mouseRelease(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0)}
    Timer{interval:180;repeat:true;running:true;onTriggered:{
        if(h.capturing||h.ticking)return;h.ticking=true;try{if(++h.ticks>150){h.fail("timeout");return;}
        const pref=window.railPreferences,v=get("networkModeRailView");if(!pref.writable||!v)return;
        const vpn=pref.document.folders.find(f=>f.id==="vpn"),virt=pref.document.folders.find(f=>f.id==="virtual");
        if(h.cold){if(!h.check(vpn.modeIds.includes("wireguard")&&!virt.modeIds.includes("wireguard")&&vpn.modeIds.indexOf("vpn-pulse")<vpn.modeIds.indexOf("vpn-gp"),"cold exact cross-folder and ordered drop receipts"))return;console.info("NETWORK_RAIL_DRAG_COLD_PASS");Qt.quit();return;}
        if(h.stage===0){const target=get("networkFolder_vpn");if(!target)return;h.centerScroll(v,target);h.stage=90;return;}
        if(h.stage===90){const f=get("networkFolder_vpn"),pt=h.center(v,f);pointer.mouseClick(v,pt.x,pt.y,Qt.LeftButton,Qt.NoModifier,0);h.stage=91;return;}
        if(h.stage===91){if(pref.state==="saving")return;if(!h.check(!vpn.expanded&&!get("networkMode_vpn-gp"),"actual collapsed drop target"))return;h.centerScroll(v,get("networkFolder_vpn"));h.stage=1;return;}
        if(h.stage===1){if(!h.start(v,get("networkMode_wireguard"),get("networkFolder_vpn")))return;h.stage++;return;}
        if(h.stage===2){if(!h.check(v.dragMode==="wireguard"&&h.reads===0&&window.selectedMode==="wifi","actual drag grab is not a mode click"))return;h.move(v,h.targetPoint);h.stage++;return;}
        if(h.stage===3){if(!h.check(v.dropTarget?.folderId==="vpn"&&v.dropTarget?.side==="append","actual folder highlight target "+JSON.stringify([v.dragPoint,h.targetPoint,v.contentY,v.dropTarget,v.targetAt(h.targetPoint),h.center(v,get("networkFolder_vpn"))])))return;const b=get("networkMode_wireguard");if(!h.check(b.heldHoverPaint&&b.hovered&&!b.pressed&&b.color===b.hoveredFillColor&&b.primaryColor===b.hoverPrimaryColor,"actual held Network source hover paint, not fake press"))return;h.capture(b,"network-held-mode",31);return;}
        if(h.stage===31){h.capture(v,"network-held-rail",32);return;}
        if(h.stage===32){h.release(v,h.targetPoint);h.stage=4;return;}
        if(h.stage===4){if(pref.state==="saving")return;if(!h.check(vpn.modeIds[vpn.modeIds.length-1]==="wireguard"&&!vpn.expanded&&!virt.modeIds.includes("wireguard")&&h.reads===0&&window.selectedMode==="wifi","cross-folder pointer drop persisted only layout"))return;h.centerScroll(v,get("networkFolder_vpn"));h.stage=92;return;}
        if(h.stage===92){const f=get("networkFolder_vpn"),pt=h.center(v,f);pointer.mouseClick(v,pt.x,pt.y,Qt.LeftButton,Qt.NoModifier,0);h.stage=93;return;}
        if(h.stage===93){if(pref.state==="saving")return;const target=get("networkMode_vpn-pulse");if(!target)return;h.centerScroll(v,target);h.stage=5;return;}
        if(h.stage===5){const src=get("networkMode_vpn-pulse"),dst=get("networkMode_vpn-gp");if(!h.start(v,src,dst))return;h.targetPoint=Qt.point(h.targetPoint.x,h.targetPoint.y-dst.height/4);h.stage++;return;}
        if(h.stage===6){if(!h.check(v.dragMode==="vpn-pulse","actual reorder gesture"))return;h.move(v,h.targetPoint);h.stage++;return;}
        if(h.stage===7){if(!h.check(v.dropTarget?.anchor==="vpn-gp"&&v.dropTarget?.side==="before","real insertion target"))return;h.release(v,h.targetPoint);h.stage++;return;}
        if(h.stage===8){if(pref.state==="saving")return;if(!h.check(vpn.modeIds.indexOf("vpn-pulse")<vpn.modeIds.indexOf("vpn-gp")&&h.reads===0,"same-folder reorder persisted"))return;const p=get("networkMode_vpn-pulse");h.centerScroll(v,p);h.stage++;return;}
        if(h.stage===9){if(!h.start(v,get("networkMode_vpn-pulse"),get("networkMode_vpn-gp")))return;h.stage++;return;}
        if(h.stage===10){h.move(v,Qt.point(v.width+40,h.sourcePoint.y));h.stage++;return;}
        if(h.stage===11){if(!h.check(v.dropTarget===null,"outside rail has no target"))return;h.release(v,Qt.point(v.width+40,h.sourcePoint.y));h.stage++;return;}
        if(h.stage===12){if(!h.check(vpn.modeIds.indexOf("vpn-pulse")<vpn.modeIds.indexOf("vpn-gp")&&h.reads===0&&!v.dragMode&&!get("networkMode_vpn-pulse").heldHoverPaint&&get("networkMode_vpn-pulse").color!==get("networkMode_vpn-pulse").hoveredFillColor,"cancel no mutation or network action, paint restored"))return;h.capture(get("networkMode_vpn-pulse"),"network-canceled-mode",121);return;}
        if(h.stage===121){
            const b=get("networkMode_wireguard");v.reveal(b);h.stage=13;return;}
        if(h.stage===13){const b=get("networkMode_wireguard"),p=h.center(v,b);pointer.mouseClick(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);h.stage++;return;}
        if(h.stage===14){if(!h.check(window.selectedMode==="wireguard"&&h.reads===1,"short normal click still dispatches exact mode"))return;console.info("NETWORK_RAIL_DRAG_PASS");Qt.quit();}
    }finally{h.ticking=false}}}
}
