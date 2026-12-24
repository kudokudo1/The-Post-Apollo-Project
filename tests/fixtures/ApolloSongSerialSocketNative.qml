import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
import "widgets/MediaDeckSerialGeometry.js" as Serial
ShellRoot {
    id:test
    TestEvent {id:pointer}
    TestCase {id:pause;when:false}
    property int step:0
    property int ticks:0
    property bool stepping:false
    function need(ok,why){if(!ok)throw Error(why)}
    function find(p,name){if(!p)return null;if(p.objectName===name&&p.visible)return p;
        for(const child of p.children??[]){const result=find(child,name);if(result)return result;}return null;}
    function drag(head,dx,dy){
        const x=head.width/2,y=head.height/2;
        pointer.mousePress(head,x,y,Qt.LeftButton,Qt.NoModifier,0);
        pointer.mouseMove(head,x+dx,y+dy,30,Qt.LeftButton,Qt.NoModifier);
        pause.wait(150);
        pointer.mouseRelease(head,x+dx,y+dy,Qt.LeftButton,Qt.NoModifier,0);
    }
    PanelWindow {
        id:panel
        screen:Quickshell.screens[0]
        anchors {top:true;bottom:true;left:true;right:true}
        exclusionMode:ExclusionMode.Ignore
        color:"transparent"
        mask:Region{}
        WlrLayershell.layer:WlrLayer.Bottom
        MediaDeckSerialSocket {
            id:socket
            x:520;y:355;portScale:.8
            fitted:cord.endpointB?.hasClaim && !cord.endpointB.pulled
        }
        MediaDeckSerialSocket {
            id: turned
            x:680;y:400;rotation:90;portScale:.8
        }
    }
    readonly property var row:socket.visualRow("fixture:serial",panel.contentItem,Qt.point(0,0))
    MediaDeckTypedCordRegistry {
        id:bank
        rows:test.row?[test.row,
            {key:"test:usb",kind:"usb-c",visible:true,seat:Qt.point(680,350),angle:180},
            {key:"test:ethernet",kind:"ethernet",visible:true,seat:Qt.point(700,350),angle:180},
            {key:"test:hdmi",kind:"hdmi",visible:true,seat:Qt.point(720,350),angle:180}]:[]
    }
    MediaDeckUsbSerialLead {
        id:cord
        cordId:"fixture:serial-lead";sourceScreen:panel.screen;hardwareScale:.8
        visualRegistry:bank
        initialA:Qt.point(445,355);initialB:Qt.point(537.6,329)
        firstLooseAngle:180;secondLooseAngle:180
    }
    Timer {
        interval:350;repeat:true;running:true
        onTriggered:{
            if(test.stepping)return;
            test.stepping=true;
            try{
                test.need(++test.ticks<40,"timeout phase "+test.step);
                if(!test.row||!cord.visible||!cord.endpointB?.visible)return;
                const a=cord.endpointA,b=cord.endpointB,r=test.row;
                if(test.step===0){
                    const mouth=test.find(socket,"serialFemaleMouth");
                    test.need(mouth && socket.height/socket.width<.31 && mouth.height<Serial.faceHeight(Serial.headLength)*socket.paintScale,"flattened true DE9 mouth");
                    for(let i=0;i<9;i++){
                        const hole=test.find(socket,"serialFemaleHole"+i);
                        test.need(hole && Math.abs((hole.x+hole.width/2)/mouth.width-Serial.pinX(i))<.001
                            && Math.abs((hole.y+hole.height/2)/mouth.height-Serial.pinY(i))<.001,"matching hole "+i);
                    }
                    for(let i=0;i<2;i++){
                        const screw=test.find(socket,"serialFemaleScrewReceiver"+i);
                        test.need(screw && Math.abs((screw.x+screw.width/2)/socket.width-Serial.screwX(i))<.001,"matched screw "+i);
                    }
                    const t=turned.visualRow("fixture:turned",panel.contentItem,Qt.point(0,0));
                    test.need(r.angle===180&&t?.angle===-90,"mounted contact follows actual rotation");
                    test.need(!cord.portPolicy.commit(r.key,cord.firstId),"USB-C end cannot claim DE9");
                    for(const kind of ["usb-c","ethernet","hdmi"]){
                        test.need(bank.commit(r.key,kind,"wrong")==="","wrong connector denied "+kind);
                        test.need(cord.portPolicy.commit("test:"+kind,cord.secondId)==="","DE9 cannot mate "+kind);
                    }
                    test.need(cord.policyRows.length===1&&cord.policyRows[0]===r,"exact session row only");
                    console.info("USB_SERIAL_SOCKET_RENDER_READY");
                    pause.wait(650);
                    // Drag along the measured mouth normal; shared grip
                    // must commit the exact typed receiver, not the UX proof.
                    test.drag(b,r.seat.x-b.restSeat.x,r.seat.y-b.restSeat.y);
                    test.step++;return;
                }
                if(test.step===1){
                    test.need(b.hasClaim && b.socketKey===r.key && !a.hasClaim && bank.claims[r.key]===cord.secondId,
                        "actual DE9 drag accepted exact socket "+b.socketKey);
                    test.need(Math.hypot(b.restSeat.x-r.seat.x,b.restSeat.y-r.seat.y)<.01,"socket contact exact");
                    test.need(Math.abs(b.headFrame.front.y-r.seat.y-Serial.seatTravel()*cord.scaleFactor)<.01,"flange travel exact");
                    test.need(socket.fitted && !test.find(socket,"serialFemaleHole0") && !test.find(b,"serialDE9Face"),"mated contacts inaccessible visually");
                    test.need(!Object.keys(bank.dataCables).length&&!Object.keys(bank.ethernetCables).length&&!Object.keys(bank.hdmiCables).length,
                        "visual fit confers no data or AV route");
                    test.need(bank.commit(r.key,Serial.connectorKind,"foreign")==="","occupied socket refused");
                    console.info("USB_SERIAL_SOCKET_MATED_READY");
                    pause.wait(650);
                    test.need(bank.retirePortableVisualSocket(r.key,r.seat,r.angle),"session visual socket retirement");
                    test.step++;return;
                }
                if(test.step===2){
                    test.need(!b.hasClaim&&!b.socketKey&&!socket.fitted&&!!test.find(socket,"serialFemaleHole0")
                        && !!test.find(b,"serialDE9Face"),"released exact head and intact open contacts");
                    console.info("USB_SERIAL_SOCKET_NATIVE_PASS");Qt.quit();return;
                }
            }catch(e){console.error("USB_SERIAL_SOCKET_NATIVE_FAIL",String(e));Qt.exit(1)}finally{test.stepping=false}
        }
    }
}
