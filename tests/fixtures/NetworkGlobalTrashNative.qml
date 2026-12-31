import QtQuick
import QtTest
import Quickshell
import "modules" as Modules
ShellRoot{
    id:h
    property int step:0
    property int ticks:0
    property bool executing:false
    property int restores:0
    property int burns:0
    property int reads:0
    property bool waiting:false
    readonly property string idC:"01000000-0000-4000-8000-000000000003"
    readonly property string idA:"01000000-0000-4000-8000-000000000001"
    readonly property string idB:"01000000-0000-4000-8000-000000000002"
    function row(id,version,path,type){return {id,version,path,type,owner:":1.23",name:"Synthetic "+type,trashState:"TRASHED",trashCanRestore:true,trashCanBurn:true}}
    property var remaining:[row(idA,"43","/org/freedesktop/NetworkManager/Settings/23","wifi"),row(idB,"51","/org/freedesktop/NetworkManager/Settings/24","ethernet"),row(idC,"61","/org/freedesktop/NetworkManager/Settings/25","wifi")]
    QtObject{
        id:transport
        function submit(request,callback){
            if(request.action==="list-trash"){h.reads++;callback({ok:true,owner:":1.23",trashedProfiles:h.remaining,trashMissingCount:0});return;}
            const exact=h.remaining.find(r=>r.id===request.id&&r.path===request.path&&r.owner===request.owner&&r.version===request.version);
            if(!exact||request.confirmed!==true){h.fail("invalid source-owner target");callback({ok:false});return;}
            if(request.action==="restore"){h.restores++;const restored=Object.assign({},exact,{version:String(Number(exact.version)+1)});delete restored.trashState;delete restored.trashCanRestore;delete restored.trashCanBurn;h.remaining=h.remaining.filter(r=>r.id!==exact.id);callback({ok:true,profile:restored,notice:"RESTORED"});return;}
            if(request.action==="burn-trashed"){if(exact.id===h.idC){callback({ok:false,notice:"SYNTHETIC OWNER REFUSAL"});return;}h.burns++;h.remaining=h.remaining.filter(r=>r.id!==exact.id);callback({ok:true,id:exact.id,notice:"BURN VERIFIED"});return;}
            h.fail("wrong owner action");callback({ok:false});
        }
    }
    Modules.Trash{id:panel;screen:Quickshell.screens[0];menuOpen:true;activeMode:"trash";networkProfileTransport:transport}
    Item{parent:panel.contentItem;visible:false;TestEvent{id:pointer}}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
    function get(n){return find(panel.contentItem,n)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function fail(reason){console.error("NETWORK_TRASH_NATIVE_FAIL",step,reason);Qt.callLater(()=>Qt.exit(1))}
    function check(ok,why){if(!ok)fail(why);return ok;}
    Timer{interval:360;repeat:true;running:true;onTriggered:{
        if(h.executing||h.waiting)return;h.executing=true;
        try{
          if(++h.ticks>160){h.fail("timeout");return}
          if(h.step===0){if(!panel.networkLoaded||!h.get("trashSourceFilter_network"))return;if(!h.check(h.click(h.get("trashSourceFilter_network"))&&panel.trashViewFilter==="network","actual NET filter"))return;h.step++;return}
          if(h.step===1){if(!h.check(panel.trashDisplayRows.length===3&&panel.trashDisplayRows.every(r=>r.entryType==="network"),"typed source rows only"))return;
            if(!h.check(h.click(h.get("trashNetworkRestore_"+h.idA))&&h.restores===0&&panel.networkArm?.id===h.idA,"first restore review no mutation"))return;h.step++;return}
          if(h.step===2){if(!h.check(h.click(h.get("trashNetworkRestore_"+h.idA))&&h.restores===1&&h.remaining.length===2,"second exact actual restore"))return;h.step++;return}
          if(h.step===3){const button=h.get("trashNetworkBurn_"+h.idB);
            if(!h.check(panel.trashDisplayRows.length===2&&panel.trashDisplayRows[0].record.id===h.idB&&h.click(button)&&h.burns===0&&button.burnArmedState,"canonical same-icon first burn lit, no mutation"))return;
            if(!h.check(button.activateBurn()===false&&h.burns===0,"rapid activation cannot commit"))return;
            button.cancelBurn();if(!h.check(!button.burnArmedState&&h.burns===0,"canonical cancel leaves row"))return;h.step++;return;}
          if(h.step===4){const button=h.get("trashNetworkBurn_"+h.idB);if(!h.check(h.click(button)&&button.burnArmedState&&h.burns===0,"re-arm same flame"))return;h.step++;return;}
          if(h.step===5){const button=h.get("trashNetworkBurn_"+h.idB);if(!h.check(h.click(button)&&h.burns===1&&h.remaining.length===1&&button.burnState==="success"&&h.find(button,"burnAshFeedback")&&panel.trashDisplayRows.length===2,"exact actual Burn receipt and terminal Ash retained burns="+h.burns+" rows="+panel.trashDisplayRows.length+" state="+button.burnState+" pending="+JSON.stringify(panel.networkBurnPending)))return;h.step++;return;}
          if(h.step===6){if(panel.trashDisplayRows.length>1)return;if(!h.check(h.burns===1&&h.restores===1&&panel.trashDisplayRows[0].record.id===h.idC,"terminal retires only verified burned row"))return;
              const button=h.get("trashNetworkBurn_"+h.idC);if(!h.check(h.click(button)&&button.burnArmedState,"third exact source row arms"))return;h.step++;return;}
          if(h.step===7){const button=h.get("trashNetworkBurn_"+h.idC);if(!h.check(h.click(button)&&button.burnState==="failure"&&h.burns===1&&panel.trashDisplayRows.length===1&&h.remaining[0].id===h.idC,"owner refusal leaves actual row and failure state"))return;console.info("NETWORK_TRASH_NATIVE_PASS");Qt.quit();}

        }finally{h.executing=false;}
    }}
}
