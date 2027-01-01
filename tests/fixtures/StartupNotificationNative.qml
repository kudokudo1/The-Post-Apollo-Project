import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import qs.services.notifications
import "widgets/notifications"
ShellRoot{
    id:r
    property string phase:Quickshell.env("PA_STARTUP_FIXTURE_PHASE")
    property int step:0
    property int ticks:0
    property double delivered:0
    property string a:"apollo-startup-"+("a".repeat(32))
    property string b:"apollo-startup-"+("b".repeat(32))
    property string c:"apollo-startup-"+("c".repeat(32))
    property string d:"apollo-startup-"+("d".repeat(32))
    StartupNotificationProducer{id:producer}
    NotificationsHubW{id:hub;screen:Quickshell.screens[0];menuOpen:true;activeFilter:"manager"}
    TestEvent{id:pointer}
    Process{id:extra;command:["/usr/bin/python3",Quickshell.shellPath("tests/startup/create_startup_notification_fixture.py"),"extra"]
        onExited:(code,status)=>{if(code!==0||status!==0){r.fail("extra receipt");return;}producer.scanned=false;producer.pump();r.step=2;}
    }
    function find(item,name){if(item.objectName===name)return item;for(const child of item.children||[]){const hit=find(child,name);if(hit)return hit;}return null;}
    function fail(text){console.error("STARTUP_NATIVE_FAIL",text);Qt.exit(1);}
    function row(id,active=false){const m=active?NotificationsService.activeNotifications:NotificationsService.notifications;const i=NotificationsService.indexOfNotification(m,id);return i<0?null:m.get(i);}
    Timer{interval:250;repeat:true;running:true;onTriggered:{
        const s=NotificationsService;if(++r.ticks>260){r.fail("timeout "+r.step);return;}
        if(!s.historyReady||!s.policyReady)return;
        if(r.phase==="read"){
            if(!producer.scanned||producer.pending.length)return;
            if(s.startupPopupSeconds!==15||!r.row(r.a)||r.row(r.a)?.context?.milestones?.[1]?.elapsedMs!==1200||!r.row(r.b)||!r.row(r.c)||!r.row(r.d)||[r.a,r.b,r.c,r.d].some(id=>r.row(id,true))){r.fail("cold settings/history or popup replay");return;}
            console.info("STARTUP_NATIVE_COLD_PASS exact persisted settings and 4 retained receipts");Qt.quit();return;
        }
        if(r.step===0){
            const a=r.row(r.a),b=r.row(r.b),c=r.row(r.c),active=r.row(r.a,true);
            if(!a||!b||!c||!active)return;
            if(s.startupPopupSeconds!==60||active.expiresAt<Date.now()+45000||active.expiresAt>Date.now()+61000||a.context.elapsedMs!==3000||a.context.milestones?.[0]?.id!=="camera"||a.context.milestones?.[1]?.elapsedMs!==1200||a.context.outcome!=="ready"||c.context.outcome!=="failed"||r.row(r.b,true)||r.row(r.c,true)){r.fail("default lifetime or hidden/stale/actual receipt");return;}
            const field=r.find(hub.contentItem,"startupPopupSecondsInput"),slider=r.find(hub.contentItem,"startupPopupSecondsFader");if(!field||!field.visible||!slider||!slider.visible)return;
            if(!s.dismissPopup(r.a)||r.row(r.a,true)||!r.row(r.a)){r.fail("manual popup close deletes history");return;}
            pointer.mouseClick(slider,slider.width/2,slider.height/2,Qt.LeftButton,Qt.NoModifier,0);
            if(s.startupPopupSeconds===60){r.fail("actual slider control");return;}
            pointer.mouseClick(field,field.width/2,field.height/2,Qt.LeftButton,Qt.NoModifier,0);
            field.selectAll();for(let i=0;i<4;i++)pointer.keyClick(Qt.Key_9,Qt.NoModifier,0);pointer.keyClick(Qt.Key_Return,Qt.NoModifier,0);
            if(s.startupPopupSeconds!==1000||field.text!=="1000"||s.timeoutFor(a)!==1000000){r.fail("numeric clamp max");return;}
            field.selectAll();pointer.keyClick(Qt.Key_0,Qt.NoModifier,0);pointer.keyClick(Qt.Key_Return,Qt.NoModifier,0);
            if(s.startupPopupSeconds!==5||field.text!=="5"){r.fail("numeric clamp min");return;}
            field.selectAll();pointer.keyClick(Qt.Key_1,Qt.NoModifier,0);pointer.keyClick(Qt.Key_5,Qt.NoModifier,0);pointer.keyClick(Qt.Key_Return,Qt.NoModifier,0);
            if(s.startupPopupSeconds!==15){r.fail("actual manager numeric control");return;}
            r.step=1;
        }else if(r.step===1){
            if(producer.pending.length||s.historyStatus!=="saved"||s.policyStatus!=="saved")return;
            extra.running=true;r.step=10;
        }else if(r.step===2){
            const active=r.row(r.d,true);if(!active)return;
            if(active.expiresAt<Date.now()+13000||active.expiresAt>Date.now()+16000){r.fail("central configured lifetime");return;}
            r.delivered=Date.now();r.step=3;
        }else if(r.step===3){
            if(Date.now()-r.delivered<16000)return;
            if(r.row(r.d,true)||!r.row(r.d)||producer.pending.length){r.fail("central automatic expiry/history/receipt acknowledgement");return;}
            console.info("STARTUP_NATIVE_PASS actual service receipt and history, 60s default, Manager pointer setting, manual dismiss and actual timed 15s expiration");Qt.quit();
        }
    }}
}
