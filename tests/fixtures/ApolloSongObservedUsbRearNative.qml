import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id: test
    TestEvent {id:pointer}
    TestCase {id:waitForPaint; when:false}
    QtObject {
        id: deckHost
        property var screen:Quickshell.screens[0]
        property var digitalCordRegistry:bank
        function mediaWorkOn(output) {return true;}
    }
    ApolloSongGearWorkspace {id:gear; deck:deckHost; hostUsbStorageOutput:Quickshell.screens[0]; observeHostUsbStorage:false}
    readonly property var observer:gear.hostStorageObserver
    MediaDeckTypedCordRegistry {
        id:bank
        portableVisualRows:gear.portableUsbRows
        rows:[{key:"fixture-fixed-usb",kind:"usb-c",visible:true,seat:Qt.point(850,350),angle:90}]
    }
    MediaDeckUsbCLead {
        id:cable
        sourceScreen:Quickshell.screens[0]; hardwareScale:1; cordId:"rear-exact-fixture"
        registry:bank; cordsVisible:true
        initialA:Qt.point(516.5,300); initialB:Qt.point(760,350)
        firstLooseAngle:180; secondLooseAngle:90
    }
    readonly property string identity:"a".repeat(64)
    property int phase:0
    property int ticks:0
    property point beforeRear
    property var beforeObserved:null
    property var beforeSpawned:null
    function need(ok,why) {if(!ok) throw Error(why);}
    function find(parent,name) { if(!parent) return null; if(parent.objectName===name)return parent;
        for(const child of parent.children??[]){const got=find(child,name);if(got)return got;} return null; }
    function row(key,kind,point){return {key,kind,seat:point,angle:90,visible:true};}
    function near(a,b) {return Math.hypot(a.x-b.x,a.y-b.y)<.5;}
    function drag(item,dx,dy) {const x=item.width/2,y=item.height/2;
        pointer.mousePress(item,x,y,Qt.LeftButton,Qt.NoModifier,0);
        pointer.mouseMove(item,x+dx,y+dy,30,Qt.LeftButton,Qt.NoModifier);
        waitForPaint.wait(150);
        pointer.mouseRelease(item,x+dx,y+dy,Qt.LeftButton,Qt.NoModifier,0);}
    function verifyMouth(win) {
        const art=find(win.deviceGrip,"portableStorageRearSocket");
        const physical=art?.poseIn(win.contentItem,Qt.point(0,0));
        need(art?.visible && physical && near(physical.point,win.rearPort.seat),"actual rotated socket mouth and typed row diverge "+JSON.stringify(physical)+" "+JSON.stringify(win.rearPort));
        const r=win.rearPort.angle*Math.PI/180;
        need(near(physical.outward,Qt.point(-Math.sin(r),Math.cos(r))),"actual socket normal diverges");
    }
    Timer {interval:350; repeat:true; running:true
        onTriggered:try {
            test.need(++test.ticks<45,"timeout phase "+test.phase);
            if(test.phase===0){if(!gear.loadedDesktopGear)return; test.need(gear.spawn("usb-c-storage",gear.hostUsbStorageOutput,null),"actual factory spawn"); observer.accept({version:1,ok:true,devices:[{id:test.identity,mountState:"unmounted"}]});
                observer.units[0].position=Qt.point(500,400);test.phase++;return;}
            if(test.phase===5){test.need(observer.units.length===0 && bank.portableVisualRows.length===1 && !bank.claims[test.beforeRearKey],"actual device removal clears registered socket");
                test.need(cable.endpointA.visible && !cable.endpointA.socketKey && cable.endpointA.parked,"ordinary cable end remains loose and grabbable after unplug");
                test.need(cable.endpointB.hasClaim && bank.claims["fixture-fixed-usb"]===cable.secondId && Object.keys(bank.dataCables).length===0,"other end remains exact, no phantom data pair");
                const spawned=gear.spawnedUsbWindows[0];
                test.need(spawned?.unit.observedDevice===false && spawned.mountCaption==="UNASSIGNED" && spawned.rearPort.visualOnly && spawned.rearPort.sessionOnly,"factory remains same passive body with explicit unassigned backing");
                test.verifyMouth(spawned);
                // Move the factory body so rear aligns near the same loose end.
                const axis=Qt.point(-Math.sin(endAngle()*Math.PI/180),Math.cos(endAngle()*Math.PI/180));
                spawned.unit.angle=endAngle();
                spawned.unit.tip=Qt.point(cable.endpointA.restSeat.x-axis.x*132,cable.endpointA.restSeat.y-axis.y*132);
                test.phase++;return;}
            if(test.phase===6){
                const spawned=gear.spawnedUsbWindows[0], end=cable.endpointA;
                const axis=Qt.point(-Math.sin(end.restAngle*Math.PI/180),Math.cos(end.restAngle*Math.PI/180));
                test.drag(end,-axis.x*70,-axis.y*70);test.phase++;return;
            }
            if(test.phase===7){
                const spawned=gear.spawnedUsbWindows[0];
                test.need(cable.endpointA.hasClaim && cable.endpointA.socketKey===spawned.rearKey && Object.keys(bank.dataCables).length===0,"same ordinary USB cable fits exact factory rear");
                pointer.mouseClick(spawned.deviceGrip,5,5,Qt.MiddleButton,Qt.NoModifier,0);
                test.need(spawned.extended,"same whole-body factory trigger");
                // The same standalone body may also connect its extended
                // front to a fixed USB port while the ordinary lead remains rear-seated.
                const front=Qt.point(spawned.drawTip.x+80,spawned.drawTip.y);
                bank.rows=bank.rows.concat([test.row("fixture-second-fixed","usb-c",front)]);
                test.drag(spawned.deviceGrip,80,0);test.phase++;return;}
            if(test.phase===8){
                const spawned=gear.spawnedUsbWindows[0];
                test.need(spawned.hasClaim && spawned.socketKey==="fixture-second-fixed", "same actual factory front mates a fixed typed USB socket");
                test.need(cable.endpointA.hasClaim && test.near(cable.endpointA.restSeat,spawned.rearPort.seat),"rear stays attached when front is seated");
                test.need(Object.keys(bank.dataCables).length===0,"no chain data authority");
                test.beforeSpawned=spawned;
                test.need(gear.spawn("usb-c-storage",gear.hostUsbStorageOutput,null),"another factory spawn");
                test.phase++;return;}
            if(test.phase===9){
                test.need(gear.spawnedUsbWindows.length===2 && gear.spawnedUsbWindows[0]===test.beforeSpawned && test.beforeSpawned.hasClaim && cable.endpointA.hasClaim,"new factory unit must not replace the connected existing body");
                console.warn("USB_STORAGE_REAR_PASS");Qt.quit();return;}

            const win=observer.visualWindows[0], grip=win?.deviceGrip, end=cable.endpointA;
            if(!win?.visible||!end?.visible)return;
            switch(test.phase){
            case 1:
                test.verifyMouth(win);
                test.need(bank.portableVisualRows.length===2 && bank.portableVisualRows.some(row=>row.key===win.rearKey),"one exact rear port");
                test.need(bank.commit(win.rearKey,"hdmi","wrong") === "","wrong connector refused");
                test.need(cable.endpointB.installVisualLayout({socket:"fixture-fixed-usb"}),"ordinary mate exact fixed seat");
                test.need(!bank.retirePortableVisualSocket("fixture-fixed-usb",Qt.point(850,350),90) && cable.endpointB.hasClaim,"portable retirement cannot release fixed socket");
                test.drag(end,0,100);test.phase++;return;
            case 2:
                test.need(end.hasClaim && end.socketKey===win.rearKey && bank.claims[win.rearKey]===cable.firstId,"ordinary USB-C real drag seats exact rear "+end.socketKey);
                test.need(!bank.commit(win.rearKey,"usb-c","other"),"occupied rear refuses another head");
                test.need(cable.acceptedDataPath==="" && Object.keys(bank.dataCables).length===0,"rear connection grants no data pair");
                test.need(!cable.layoutRecord(false,"output:private") && !cable.layoutSockets("output:private").some(row=>row.id===win.rearKey),"session-only hardware identity never enters saved layout");
                test.beforeRear=win.rearPort.seat;test.beforeRearKey=win.rearKey;test.beforeObserved=win;
                observer.accept({version:1,ok:true,devices:[{id:test.identity,mountState:"mounted"},{id:"b".repeat(64),mountState:"unmounted"}]});
                test.phase=20;return;
            case 20:
                test.need(observer.visualWindows.length===2 && observer.visualWindows[0]===test.beforeObserved && end.hasClaim,"new observed identity/status update must not replace connected original");
                observer.accept({version:1,ok:true,devices:[{id:test.identity,mountState:"mounted"}]});
                test.phase=21;return;
            case 21:
                test.need(observer.visualWindows.length===1 && observer.visualWindows[0]===test.beforeObserved && end.hasClaim,"other observed unplug must not drop connected original");
                test.drag(grip,90,0);test.phase=3;return;
            case 3:
                test.verifyMouth(win);
                test.need(!test.near(test.beforeRear,win.rearPort.seat)&& Math.abs(win.unit.angle-90)<10,"real drive rotates and moves rear");
                test.need(end.hasClaim && test.near(end.restSeat,win.rearPort.seat) && Math.abs(end.restAngle-win.rearPort.angle)<.5,"attached regular USB end follows exact moving rear");
                test.need(Object.keys(bank.dataCables).length===0,"movement cannot create data route");test.phase++;return;
            case 4:
                observer.accept({version:1,ok:true,devices:[]});test.phase++;return;
            }
        }catch(e){console.error("USB_STORAGE_REAR_FAIL",test.phase,String(e));Qt.exit(1);}
    }
    function endAngle(){return cable.endpointA.restAngle;}
    property string beforeRearKey:""
}
