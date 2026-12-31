import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import qs.services.notifications
import "modules" as Modules
import "widgets/notifications"
import "widgets/hub"
import "services/projects"
ShellRoot{
    id:r
    property int step:0
    property int ticks:0
    property bool captured:false
    property bool taskCaptured:false
    property var original:null
    TaskSharedNativeBridgeR3p4{id:bridge;fixturePath:Quickshell.env("POST_APOLLO_R3M1_FIXTURE")}
    TestEvent{id:pointer}
    PanelWindow{
        id:taskWindow;screen:Quickshell.screens[0];anchors{left:true;top:true} implicitWidth:420;implicitHeight:400
        ApolloHubTodoMini{id:mini;anchors.fill:parent;todoStore:bridge;todoSnapshot:bridge.snapshot;taskScrollbarEnabled:true}
    }
    Modules.Notifications{id:popup;screen:Quickshell.screens[0]}
    NotificationsHubW{id:hub;screen:Quickshell.screens[0];menuOpen:false}
    function fail(message){console.error("BURN_NATIVE_FAIL "+message);Qt.exit(1)}
    function find(item,name,event=""){
        if(item.objectName===name&&item.visible){
            if(!event)return item;
            let n=item;while(n){if(n.notificationId===event)return item;n=n.parent;}
        }
        for(const c of item.children||[]){const result=find(c,name,event);if(result)return result;}
        return null;
    }
    function row(id,active=false){const s=NotificationsService,m=active?s.activeNotifications:s.notifications;return s.indexOfNotification(m,id)>=0}
    function click(item,button=Qt.LeftButton){if(!item||!item.visible)return false;pointer.mouseClick(item,item.width/2,item.height/2,button,Qt.NoModifier,0);return true;}
    Component.onCompleted:{if(!bridge.start())fail("real fixture writer refused")}
    Timer{interval:320;repeat:true;running:true;onTriggered:{
        const s=NotificationsService;
        if(++r.ticks>85){r.fail("timeout step "+r.step+" bridge="+bridge.revision+" store="+mini.storeState+" pending="+mini.pendingWriteKind+" status="+mini.feedback+" history="+s.historyStatus);return;}
        if(bridge.failed){r.fail("writer failure step "+r.step+" "+bridge.snapshot.error);return;}
        if(r.step===0&&bridge.ready&&s.historyReady&&s.policyReady){
            r.original=JSON.parse(JSON.stringify(bridge.snapshot.items));if(!r.original.some(x=>x.id==="t1")){r.fail("target absent");return;}
            s.normalTimeoutMs=60000;s.pushRich({id:"burn-a",source:"Synthetic",title:"Keep",message:"Private fixture"});
            s.pushRich({id:"burn-b",source:"Synthetic",title:"Remove",message:"Private fixture"});
            r.step=1;
        }else if(r.step===1&&popup.visible&&row("burn-b",true)){
            if(!click(popup.contentItem,Qt.RightButton))return;r.step=2;
        }else if(r.step===2){
            if(row("burn-b",true))return;
            if(!row("burn-b")){r.fail("popup dismissal erased history");return;}hub.menuOpen=true;r.step=3;
        }else if(r.step===3){
            const b=find(hub.contentItem,"dismissNotificationButton","burn-b");
            const glyph=b?find(b,"burnGlyph"):null;if(!b||!glyph||glyph.status!==Image.Ready)return;
            if(!b.destructive||b.Accessible.name!=="Delete stored notification"){r.fail("semantics");return;}
            if(!r.captured){r.captured=true;b.grabToImage(g=>{g.saveToFile(Quickshell.env("BURN_PREVIEW_DIR")+"/notification-burn.png");});return;}
            if(!click(b))return;if(!b.burnArmedState||!row("burn-b")){r.fail("first notification click mutated history");return;}r.step=34;
        }else if(r.step===34){
            const b=find(hub.contentItem,"dismissNotificationButton","burn-b");
            if(!b||!b.burnArmedState||!row("burn-b")){r.fail("notification arm missing");return;}
            if(!click(b))return;r.step=4;
        }else if(r.step===4){
            if(row("burn-b")||row("burn-b",true))return;
            if(!row("burn-a")){r.fail("wrong history deletion");return;}
            const layer=find(hub.contentItem,"notificationBurnReceiptLayer");if(!layer||layer.activeCount!==1){r.fail("removed notification has no terminal presentation");return;}
            const ghost=find(layer,"burnReceiptGhost_1");if(!ghost||!click(ghost)||!row("burn-a")){r.fail("terminal visual must not activate next row");return;}
            const close=find(hub.contentItem,"managedHeaderClose");if(!click(close))return;r.step=5;
        }else if(r.step===5){
            if(hub.menuOpen)return;if(!row("burn-a")){r.fail("window close erased history");return;}
            const b=find(mini,"taskBurnButton_t1"),glyph=b?find(b,"burnGlyph"):null;
            if(!b||!glyph||glyph.status!==Image.Ready)return;
            if(!b.destructive){r.fail("task destructive role");return;}
            if(!r.taskCaptured){b.grabToImage(g=>{r.taskCaptured=g.saveToFile(Quickshell.env("BURN_PREVIEW_DIR")+"/task-burn.png");});return;}
            if(!click(b))return;r.step=6;
        }else if(r.step===6){
            const b=find(mini,"taskBurnButton_t1");if(!b||!b.burnArmedState||b.showLabel)return;
            if(bridge.revision!==1||bridge.snapshot.items.length!==r.original.length){r.fail("first click wrote task");return;}
            if(!click(b))return;if(b.burnState==="failure"){r.fail("task owner refused exact deliberate commit");return;}r.step=7;
        }else if(r.step===7&&bridge.ready&&bridge.revision===2){
            if(bridge.snapshot.items.some(x=>x.id==="t1")||JSON.stringify(bridge.snapshot.items)!==JSON.stringify(r.original.filter(x=>x.id!=="t1"))){r.fail("wrong task target");return;}
            if(s.historyStatus!=="saved")return;
            const layer=find(mini,"hubBurnReceiptLayer");if(!layer||layer.activeCount!==1){r.fail("persisted deleted task has no terminal presentation");return;}
            const ghost=find(layer,"burnReceiptGhost_1");if(!ghost||!click(ghost)||bridge.revision!==2){r.fail("terminal task visual triggered another owner write");return;}
            console.info("BURN_NATIVE_PASS actual popup/close retained history, actual Burn deletes stored card, real guarded task remove and revision");Qt.quit();
        }
    }}
}
