import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
 id:h
 property int stage:0
 property int ticks:0
 property bool stepping:false
 property var requests:[]
 property var callbacks:[]
 TestEvent{id:pointer}
 QtObject{id:source;property var wifiActions:null;property var wifiObservedNetworks:[];property var wiredObservedDevices:[];property var wifiObservedActive:null;property bool wifiObservedEnabled:false;property real observedWifiLinkMbps:0;property bool ethernetSampleKnown:false;property string ethernetObservedName:"";property bool ethernetObservedConnected:false;property real ethernetObservedMbps:0}
 QtObject{id:transport
    function submit(request,done){
        h.requests=h.requests.concat([request]);h.callbacks=h.callbacks.concat([done]);
    }
 }
 NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;profileTransport:transport;menuOpen:true}
 function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const r=find(x,n);if(r)return r;}return null}
 function get(n){return find(window.contentItem,n)}
 function click(i){if(!i)return false;if(i.objectName.startsWith("networkMode_")){const rail=get("networkModeRailView");if(rail)rail.reveal(i);}return pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
 function need(ok,msg){if(!ok)throw Error(msg)}
 function phase(button){return find(button,"repeatLoadingOuroborosArtwork")?.phase??""}
 function complete(i,ok,type=""){
    const req=requests[i];need(req!==undefined,"no receipt "+i);
    callbacks[i](req.action==="hotspot-list"?{ok:ok,owner:":fixture",devices:[],profiles:[]}:{ok:ok,type:type||req.type,devices:[],savedProfiles:[]});
 }
 Timer{interval:200;repeat:true;running:true;onTriggered:{
    if(h.stepping)return;h.stepping=true;
    try{
        if(++h.ticks>110)throw Error("timeout "+h.stage);
        const hot=h.get("networkHotspotRefresh"),extra=h.get("networkExtraRefresh");
        switch(h.stage){
          case 0: if(!h.get("networkMode_hotspot"))return;h.need(h.click(h.get("networkMode_hotspot")),"actual hotspot selection");break;
          case 1: if(!hot||h.requests.length!==1)return;h.need(h.phase(hot)==="running"&&!hot.available,"first real inventory running");h.complete(0,true);break;
          case 2: h.need(h.phase(hot)==="success"&&hot.available&&h.click(hot),"explicit hotspot refresh");break;
          case 3: h.need(h.requests.length===2&&h.phase(hot)==="running"&&!hot.available,"second pending read");h.complete(0,true);h.need(h.phase(hot)==="running","old callback ignored");h.complete(1,false);break;
          case 4: h.need(h.phase(hot)==="failure"&&hot.available,"failed read, repeat available");h.need(h.click(h.get("networkMode_bond")),"actual bond selection");break;
          case 5: if(!extra||h.requests.length!==3)return;h.need(h.phase(extra)==="running","bond inventory in progress");h.need(h.click(h.get("networkMode_bridge"))&&h.click(h.get("networkMode_bond")),"away and back");h.complete(2,true);break;
          case 6: if(h.requests.length!==4)return;h.need(h.phase(extra)==="running"&&!extra.available,"old same-type request cannot settle current view");h.complete(3,true,"bridge");break;
          case 7: h.need(h.phase(extra)==="failure"&&extra.available&&h.click(extra),"wrong type never succeeds; explicit retry");break;
          case 8: h.need(h.requests.length===5&&h.phase(extra)==="running","fresh correlated retry");h.complete(4,true);break;
          case 9: h.need(h.phase(extra)==="success"&&extra.available&&window.extraReceipt?.type==="bond","exact accepted receipt");h.need(h.requests.every(r=>r.action==="read-type"||r.action==="hotspot-list"),"read only");console.info("NETWORK_REPEAT_LIFECYCLE_NATIVE_PASS");Qt.callLater(()=>Qt.exit(0));return;
        }
        h.stage++;
    }catch(e){console.error("NETWORK_REPEAT_LIFECYCLE_NATIVE_FAIL",h.stage,String(e));Qt.callLater(()=>Qt.exit(1));}
    finally{h.stepping=false}
 }}
}
