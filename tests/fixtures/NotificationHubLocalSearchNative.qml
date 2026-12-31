import QtQuick
import Quickshell
import qs.services.notifications
import "widgets/notifications"
ShellRoot {
 id:r
 NotificationsHubW{id:hub;screen:Quickshell.screens[0];menuOpen:false;keyboardActive:true;onKeyboardOwnershipRequested:keyboardActive=true}
 property int phase:0;property int ticks:0;property int serial:0;property bool advancing:false;property bool captured:false
 Component.onCompleted:if(Quickshell.env("PA_HUB_LOCAL_SEARCH_PRIVATE")!=="YES_SYNTHETIC_ONLY")Qt.exit(3)
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const x=find(c,name);if(x)return x;}return null;}
 function fail(msg){console.error("FINANCE_PHYSICAL_FAIL",msg);Qt.exit(1);}
 function clickField(field){const q=field.mapToItem(hub.contentItem,field.width/2,field.height/2);console.info("FINANCE_POINTER_READY "+JSON.stringify({serial:++r.serial,kind:"click",button:272,x:Math.round(1920-hub.implicitWidth-hub.margins.right+q.x),y:Math.round(hub.margins.top+q.y)}));}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(r.advancing)return;r.advancing=true;try{
    if(++r.ticks>90){r.fail("timeout phase "+r.phase);return;}
    const s=NotificationsService,v=r.find(hub.contentItem,"notificationHistoryViewport"),icon=r.find(hub.contentItem,"notificationHubLocalSearchIcon"),field=r.find(hub.contentItem,"notificationHubSearchInput");if(!s.historyReady||!s.policyReady||!v||!icon||!field)return;
    if(r.phase===0){s.pushConverted({id:"local-search-apple",source:"Synthetic",sourceId:"synthetic",title:"Apple fixture",message:"first local card",category:"im.received"});s.pushConverted({id:"local-search-banana",source:"Synthetic",sourceId:"synthetic",title:"Banana fixture",message:"second local card",category:"im.received"});hub.menuOpen=true;r.phase++;return;}
    if(r.phase===1){if(v.count!==2||!icon.visible||icon.status!==Image.Ready)return;if(!icon.source.toString().endsWith("/assets/icons/local-search-microscope.svg")||icon.width!==18||icon.height!==18){r.fail("wrong local artwork");return;}icon.grabToImage(result=>{r.captured=result?.saveToFile(Quickshell.env("PA_HUB_SEARCH_OUT")+"/hub-local-search.png")===true;});r.clickField(field);r.phase++;return;}
    if(r.phase===2){if(!field.activeFocus)return;console.info("FINANCE_POINTER_READY "+JSON.stringify({serial:++r.serial,kind:"typing",keys:[48,30,49,30,49,30],x:0,y:0}));r.phase++;return;}
    if(r.phase===3){if(r.ticks%8===0)console.info("HUB_SEARCH_STATE",JSON.stringify(field.text),JSON.stringify(hub.searchQuery),v.count,field.activeFocus,hub.filterBuildInProgress);if(hub.searchQuery.toLowerCase()!=="banana"||hub.filterBuildInProgress||hub.pendingHistoryRows||v.count!==1)return;if(hub.searchQuery.toLowerCase()!=="banana"||v.model.get(0).notificationId!=="local-search-banana"||!field.activeFocus){r.fail("actual keyboard query or focus");return;}console.info("FINANCE_POINTER_READY "+JSON.stringify({serial:++r.serial,kind:"key",key:30,x:0,y:0}));console.info("FINANCE_POINTER_READY "+JSON.stringify({serial:++r.serial,kind:"typing",keys:[14],x:0,y:0}));r.phase++;return;}
    if(r.phase===4){if(hub.filterBuildInProgress||hub.pendingHistoryRows||v.count!==2||!r.captured)return;if(hub.searchQuery!==""||!field.activeFocus){r.fail("clear/search focus changed");return;}console.info("FINANCE_PHYSICAL_NATIVE_PASS exact local microscope artwork, physical search focus and native query/clear filtering");Qt.quit();}
    }finally{r.advancing=false;}
 }}
}
