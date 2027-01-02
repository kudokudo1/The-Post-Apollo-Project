import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id:root
    property int phase:0
    property int ticks:0
    property int cycle:0
    property real scaleFactor:.65
    property var head:null
    property point seatedTip
    property point afterTip
    property point pressPoint
    property var seatRow:null
    property string foreignId:""
    readonly property var output:Quickshell.screens.find(s=>s.name==="HEADLESS-1")
    TestEvent{id:pointer}
    MediaDeckVisualPatchRegistry{id:bank;rows:bay.socketRows.concat(root.foreignRows)}
    readonly property var foreignRows:[
        {id:"fixture:mic-target",point:Qt.point(1000,360),jointPoint:Qt.point(1000,360),angle:0,role:"in",visible:true,painted:true,occupant:""},
        {id:"fixture:speaker-target",point:Qt.point(1000,640),jointPoint:Qt.point(1000,640),angle:180,role:"out",visible:true,painted:true,occupant:"",speakerClear:true},
        {id:"fixture:hidden",point:Qt.point(900,260),jointPoint:Qt.point(900,260),angle:0,role:"in",visible:false,painted:false,occupant:""},
        {id:"fixture:occupied",point:Qt.point(900,420),jointPoint:Qt.point(900,420),angle:0,role:"in",visible:true,painted:true,occupant:"other"}]
    QtObject{id:deckProxy;property var screen:root.output;property real sharedJackScale:root.scaleFactor;property real speakerModuleWidth:38;property real speakerModuleHeight:42;property var patchRegistry:bank;property bool cordsVisible:true}
    MediaDeckWidgetPatchBay{id:bay;widgetId:"fixture";sourceScreen:root.output;hostVisible:true;face:Qt.rect(180,140,420,540);speakerOutput:true;deckWindow:deckProxy}
    function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const f=find(c,n);if(f)return f;}return null;}
    function check(ok,msg){if(!ok){console.error("ACCESSORY_FAIL",phase,cycle,msg,head?.tip,head?.parked,head?.seated?.id,JSON.stringify(bank.reservations));Qt.callLater(()=>Qt.exit(1));}return ok;}
    function right(){return pointer.mouseClick(head,head.width/2,head.height/2,Qt.RightButton,Qt.NoModifier,0);}
    function press(){root.pressPoint=Qt.point(head.width/2,head.height/2);return pointer.mousePress(head,pressPoint.x,pressPoint.y,Qt.LeftButton,Qt.NoModifier,0)}
    function move(dx,dy){return pointer.mouseMove(head,pressPoint.x+dx,pressPoint.y+dy,25,Qt.LeftButton,Qt.NoModifier);}
    function release(dx,dy){return pointer.mouseRelease(head,pressPoint.x+dx,pressPoint.y+dy,Qt.LeftButton,Qt.NoModifier,0);}
    function same(a,b){return Math.hypot(a.x-b.x,a.y-b.y)<.5;}
    function dragTip(target){const before=head.tip;press();move(target.x-before.x,target.y-before.y);release(target.x-before.x,target.y-before.y);}
    Timer{interval:120;repeat:true;running:true;onTriggered:{
        if(++root.ticks>340){root.check(false,"timeout");return;}
        if(!root.output||!bay.shown)return;
        if(root.phase===0){root.head=find(bay.contentItem,root.cycle%2===0?"fixturePatchMicGrip":"fixturePatchOutputGrip");if(!root.head?.seated)return;
            root.seatedTip=root.head.tip;root.seatRow=root.head.seated;
            if(!root.check(root.head.unplugAvailable&&root.head.attached&&bank.current(root.seatRow.id).occupant===head.plugId,"exact stock occupant"))return;
            root.right();if(!root.check(root.head.ejecting&&root.head.parked&&!root.head.seated&&bank.current(root.seatRow.id).occupant===""&&(!root.head.microphone||!bay.stockMicrophoneSeated),"right click immediately releases stock route/occupancy"))return;
            root.phase=1;return;}
        if(root.phase===1){if(!root.head.ejecting)return;const v=root.head.tip,a=root.head.direction(root.seatRow.angle),dx=v.x-root.seatedTip.x,dy=v.y-root.seatedTip.y;
            if(!root.check(dx*a.x+dy*a.y>0&&Math.abs(dx*a.y-dy*a.x)<.6,"guide moves only along socket normal mid-animation"))return;root.phase=2;return;}
        if(root.phase===2){if(root.head.ejecting)return;root.afterTip=root.head.tip;
            if(!root.check(root.head.parkedHere&&root.head.tipVisible&&!root.head.unplugAvailable&&Math.hypot(root.afterTip.x-root.seatedTip.x,root.afterTip.y-root.seatedTip.y)>9,"actual loose exposed pin and bounded parking"))return;
            root.right();root.phase=3;return;}
        if(root.phase===3){if(!root.check(root.same(root.afterTip,root.head.tip),"loose right click no new action"))return;
            root.dragTip(root.head.contact(root.seatRow));root.phase=4;return;}
        if(root.phase===4){if(!root.check(root.head.attached&&root.head.seated?.id===root.seatRow.id&&(!root.head.microphone||bay.stockMicrophoneSeated),"actual reattach exact stock"))return;
            const a=root.head.direction(root.seatRow.angle);root.press();root.move(a.x*6+a.y*4,a.y*6-a.x*4);root.phase=5;return;}
        if(root.phase===5){const a=root.head.direction(root.seatRow.angle),dx=root.head.tip.x-root.seatedTip.x,dy=root.head.tip.y-root.seatedTip.y;
            if(!root.check(root.head.extraction&&!root.head.extraction.cleared&&Math.abs(dx*a.y-dy*a.x)<1,"manual early travel is axial, no lateral snag"))return;
            root.release(a.x*6+a.y*4,a.y*6-a.x*4);root.phase=6;return;}
        if(root.phase===6){if(!root.check(root.head.attached&&!!root.head.seated,"small canceled extraction retains exact seat"))return;
            const a=root.head.direction(root.seatRow.angle);root.press();root.move(a.x*32+a.y*8,a.y*32-a.x*8);root.phase=7;return;}
        if(root.phase===7){const a=root.head.direction(root.seatRow.angle);if(!root.check(root.head.extraction?.cleared,"manual clears pin before free movement"))return;
            root.release(a.x*32+a.y*8,a.y*32-a.x*8);root.phase=8;return;}
        if(root.phase===8){if(!root.check(root.head.parked&&!root.head.seated,"manual full pull parks, never resnaps"))return;
            const wrong=root.head.microphone?"fixture:speaker-target":"fixture:mic-target";
            if(!root.check(!bank.available(bank.current(wrong),root.head.plugId,root.head.fitKind)&&!bank.available(bank.current("fixture:hidden"),root.head.plugId,root.head.fitKind)&&!bank.available(bank.current("fixture:occupied"),root.head.plugId,root.head.fitKind),"wrong type, hidden, occupied rejected"))return;
            root.foreignId=root.head.microphone?"fixture:mic-target":"fixture:speaker-target";
            // Actual native drag toward the exact free foreign port.
            root.dragTip(root.head.contact(bank.current(root.foreignId)));root.phase=9;return;}
        if(root.phase===9){if(!root.check(root.head.hasForeignSeat&&bank.reservations[root.head.plugId]===root.foreignId&&root.head.seated?.id===root.foreignId,"foreign exact reservation"))return;
            root.right();if(!root.check(root.head.ejecting&&!bank.reservations[root.head.plugId]&&!root.head.seated,"right-click foreign claim revoked immediately"))return;root.phase=10;return;}
        if(root.phase===10){if(root.head.ejecting)return;if(!root.check(root.head.parkedHere&&!root.head.hasForeignSeat,"foreign ejection settled"))return;
            root.dragTip(root.head.contact(root.seatRow));root.phase=11;return;}
        if(root.phase===11){if(!root.check(root.head.attached&&!!root.head.seated,"second real reattach"))return;
            console.info("ACCESSORY_CAPSULE_NATIVE_PASS",cycle,head.microphone?"mic":"speaker",scaleFactor);root.cycle++;if(root.cycle===4){Qt.quit();return;}if(root.cycle===2)root.scaleFactor=1;root.phase=0;return;}
    }}
}
