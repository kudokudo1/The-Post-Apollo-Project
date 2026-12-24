import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id: test
    TestEvent {id: pointer}
    TestCase { id: waitForPaint; when:false }
    MediaDeckTypedCordRegistry {id:bank}
    ApolloSongUsbStorageDesktop { id:observer; output:Quickshell.screens[0]; observing:false; workingMode:true; registry:bank }
    MediaDeckUsbCStorageLead {
        id: factory
        sourceScreen:Quickshell.screens[0]; hardwareScale:1; cordId:"usb-factory-fixture"
        initialA:Qt.point(750,300); initialB:Qt.point(825,350); firstLooseAngle:180; secondLooseAngle:180
        cordsVisible:true
    }
    readonly property string identity:"a".repeat(64)
    property int phase:0
    property int ticks:0
    property point target
    function need(ok,why) {if(!ok) throw Error(why);}
    function row(key,kind,point) {return {key,kind,seat:point,angle:90,visible:true};}
    function drag(item,dx,dy) {
        const x=item.width/2,y=item.height/2;
        pointer.mousePress(item,x,y,Qt.LeftButton,Qt.NoModifier,0);
        pointer.mouseMove(item,x+dx,y+dy,30,Qt.LeftButton,Qt.NoModifier);
        waitForPaint.wait(150);
        pointer.mouseRelease(item,x+dx,y+dy,Qt.LeftButton,Qt.NoModifier,0);
    }
    Timer { interval:300; repeat:true; running:true
        onTriggered:try {
            test.need(++test.ticks<35,"timeout");
            if (test.phase===0) {
                observer.accept({version:1,ok:true,devices:[{id:test.identity,mountState:"unmounted"}]}); test.phase++;return;
            }
            if (test.phase===8) {
                test.need(observer.units.length===0 && observer.visualWindows.length===0 && Object.keys(bank.claims).length===0 && !bank.activeHead,"actual unplug retires visual and exact claim");
                test.need(bank.trayOpticalLink==="" && bank.shelfOpticalLink==="","no signal pair");
                console.warn("USB_STORAGE_PHYSICAL_PASS");Qt.quit();return;
            }
            const win=observer.visualWindows[0], grip=win?.deviceGrip;
            if(!win?.visible || !grip || !factory.endpointA?.visible) return;
            switch(test.phase) {
            case 1:
                test.need(!win.extended,"actual observed starts retracted");
                pointer.mouseClick(grip,5,10,Qt.LeftButton,Qt.NoModifier,0);
                test.need(win.extended,"whole-body click deploys");
                pointer.mouseClick(grip,grip.width-5,grip.height-10,Qt.MiddleButton,Qt.NoModifier,0);
                test.need(!win.extended,"whole-body middle retracts");
                pointer.mouseClick(grip,5,10,Qt.LeftButton,Qt.NoModifier,0);
                const cap=factory.endpointA;
                test.need(factory.storageNoseExtended,"factory starts extended");
                pointer.mouseClick(cap,5,10,Qt.LeftButton,Qt.NoModifier,0);
                test.need(!factory.storageNoseExtended,"factory whole-head click retracts");
                pointer.mouseClick(cap,cap.width-5,cap.height-10,Qt.MiddleButton,Qt.NoModifier,0);
                test.need(factory.storageNoseExtended,"factory whole-head middle deploys");
                test.phase++;return;
            case 2: {
                const center=Qt.point(grip.x+grip.width/2,grip.y+grip.height/2);
                test.target=Qt.point(center.x+131,center.y);
                bank.rows=[test.row("fixture-hdmi","hdmi",test.target)];
                test.drag(grip,100,0); test.phase++;return;
            }
            case 3:
                test.need(Math.abs(win.unit.angle-90)<15 && win.extended && !win.hasClaim,"held body rotates and release keeps pose; wrong typed socket refused "+win.unit.angle+" "+win.extended+" "+win.hasClaim);
                // Aim exact second movement along same axis toward a USB-C seat.
                test.target=Qt.point(win.drawTip.x+100,win.drawTip.y);
                bank.rows=[test.row("fixture-usb","usb-c",test.target)];
                test.drag(grip,100,0); test.phase++;return;
            case 4:
                test.need(win.hasClaim && win.socketKey==="fixture-usb" && bank.claims["fixture-usb"]===win.headId,"exact typed visible USB-C seat");
                test.need(win.seatedPaint && bank.trayOpticalLink==="" && bank.shelfOpticalLink==="","seat hides nose but grants no data pair");
                test.drag(grip,-110,30); test.phase++;return;
            case 5:
                test.need(!win.hasClaim && !bank.claims["fixture-usb"],"pulling out releases own visual claim");
                pointer.mouseClick(grip,grip.width/2,grip.height/2,Qt.MiddleButton,Qt.NoModifier,0);
                test.need(!win.extended,"retracted before attempted fit");
                // Orient right, set next matching row but a retracted nose cannot claim.
                test.target=Qt.point(win.headBounds.x+win.headBounds.width/2+131,win.headBounds.y+win.headBounds.height/2);
                bank.rows=[test.row("fixture-usb","usb-c",test.target)]; test.drag(grip,100,0); test.phase++;return;
            case 6:
                test.need(!win.hasClaim && !bank.claims["fixture-usb"],"retracted physical pose cannot fit");
                pointer.mouseClick(grip,grip.width/2,grip.height/2,Qt.MiddleButton,Qt.NoModifier,0);
                test.target=Qt.point(win.drawTip.x+100,win.drawTip.y);
                bank.rows=[test.row("fixture-usb","usb-c",test.target)];test.drag(grip,100,0);test.phase++;return;
            case 7:
                test.need(win.hasClaim,"reinsert exact device");
                observer.accept({version:1,ok:true,devices:[]});test.phase++;return;
            }
        } catch(e) {console.error("USB_STORAGE_PHYSICAL_FAIL",test.phase,String(e));Qt.exit(1);}
    }
}
