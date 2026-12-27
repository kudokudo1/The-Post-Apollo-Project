import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id:proof
    TestEvent {id:pointer}
    TestCase {id:pause;when:false}
    MediaDeckTypedCordRegistry {
        id:bank
        rows:[{key:"fixed",kind:"usb-c",seat:Qt.point(850,350),angle:90,visible:true}]
        portableVisualRows:[{key:"rear",kind:"usb-c",seat:Qt.point(400,400),angle:180,visible:true,visualOnly:true,sessionOnly:true}]
    }
    MediaDeckUsbCStorageLead {
        id:cable
        sourceScreen:Quickshell.screens[0]; hardwareScale:1; cordId:"pigtail-fixture"
        registry:bank; cordsVisible:true
        initialA:Qt.point(770,350); initialB:Qt.point(400,300)
        firstLooseAngle:90; secondLooseAngle:180
    }
    property int phase:0
    property int ticks:0
    function need(ok,why){if(!ok)throw Error(why)}
    function drag(item,dx,dy){const x=item.width/2,y=item.height/2;
        pointer.mousePress(item,x,y,Qt.LeftButton,Qt.NoModifier,0);
        pointer.mouseMove(item,x+dx,y+dy,30,Qt.LeftButton,Qt.NoModifier);pause.wait(150);
        pointer.mouseRelease(item,x+dx,y+dy,Qt.LeftButton,Qt.NoModifier,0);}
    Timer {interval:300; repeat:true; running:true
        onTriggered:try {
            proof.need(++proof.ticks<35,"timeout phase "+proof.phase);
            if(!cable.endpointA.visible||!cable.endpointB.visible){if(proof.phase===0)return;}
            switch(proof.phase){
            case 0:
                proof.need(bank.commit("fixed","usb-c",cable.firstId)==="fixed","exact fixed seat admitted");
                cable.endpointA.socketKey="fixed";
                proof.drag(cable.endpointB,0,100);proof.phase++;return;
            case 1:
                proof.need(cable.endpointA.hasClaim && cable.endpointB.hasClaim && cable.endpointB.socketKey==="rear","actual pointer mates captive head to portable rear: "+cable.endpointB.socketKey);
                proof.need(bank.portableVisualClaims.rear===cable.secondId,"exact portable receipt");
                proof.need(!bank.retirePortableVisualSocket("fixed",Qt.point(850,350),90),"fixed device refuses portable removal");
                proof.need(bank.retirePortableVisualSocket("rear",Qt.point(400,400),180),"exact rear retirement");
                bank.portableVisualRows=[];proof.phase++;return;
            case 2:
                proof.need(cable.endpointA.hasClaim && bank.claims.fixed===cable.firstId,"other end remains exactly seated");
                proof.need(!bank.claims.rear && !bank.portableVisualClaims.rear,"portable claim retired");
                proof.need(!cable.endpointB.socketKey && cable.endpointB.parked && cable.endpointB.paintHead,"retired captive mate must be loose and grabbable, not orphaned "+cable.endpointB.socketKey);
                proof.need(Math.hypot(cable.endpointB.restSeat.x-400,cable.endpointB.restSeat.y-400)<20,"retired end stays near exact former mouth");
                proof.need(!Object.keys(bank.dataCables).length,"no data authority");
                console.info("USB_STORAGE_PIGTAIL_RETIREMENT_PASS");Qt.quit();return;
            }
        }catch(e){console.error("USB_STORAGE_PIGTAIL_RETIREMENT_FAIL",proof.phase,String(e));Qt.exit(1)}
    }
}
