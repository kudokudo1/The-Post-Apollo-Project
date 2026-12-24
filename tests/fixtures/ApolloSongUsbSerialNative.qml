import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id:test
    TestEvent {id:pointer}
    TestCase {id:pause; when:false}
    ApolloSongGearWorkspace {id:workspace}
    property int step:0
    property int ticks:0
    property bool stepping:false
    property var firstPose:null
    property var secondPose:null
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
    Timer {
        interval:350;repeat:true;running:true
        onTriggered: {
          if(test.stepping)return;
          test.stepping=true;
          try {
            test.need(++test.ticks<40,"timeout step "+test.step);
            if(test.step===0){
                if(!workspace.loadedDesktopGear || !Quickshell.screens.length)return;
                test.need(workspace.spawn("usb-c-rs232",Quickshell.screens[0],Qt.rect(400,300,280,200)),"gear factory");
                test.step++;return;
            }
            const c=workspace.spawnedSerialCords[0];
            if(!c?.visible || !c.endpointA.visible || !c.endpointB.visible)return;
            const a=c.endpointA,b=c.endpointB;
            if(test.step===1){
                test.need(!a.hasClaim&&!b.hasClaim&&!a.socketKey&&!b.socketKey&&c.policyRows.length===0,"loose/no authority");
                test.need(!!test.find(a,"serialUsbCMetalPlug")&&!test.find(a,"serialDE9Face"),"actual first USB-C art");
                test.need(!!test.find(b,"serialDE9Face")&&!test.find(b,"serialUsbCMetalPlug"),"actual second DE9 art");
                for(let i=0;i<9;i++)test.need(!!test.find(b,"serialDE9Pin"+i),"nine exact pins "+i);
                const flange=test.find(b,"serialDE9MountingFlange"),face=test.find(b,"serialDE9Face");
                const rim=test.find(b,"serialDE9CollarRim");
                test.need(rim && rim.width>flange.width && rim.width<b.sleeveWidth,"raised cyan perimeter stays within head");
                test.need(!!flange && flange.width>face.width && flange.y<face.y
                    && flange.y+flange.height<face.y+face.height,"separate broad mounting flange behind projecting D shell");
                test.need(!test.find(b,"serialDE9LowerMoldedLip"),"continuous lower lip removed");
                for(let i=0;i<2;i++){
                    const corner=test.find(b,"serialDE9MetalCorner"+i);
                    const shell=test.find(b,"serialDE9MetalShell"),insert=test.find(b,"serialDE9DarkInsert");
                    test.need(corner && corner.width===shell.width && corner.height===shell.height
                        && corner.lowerY-corner.inkWidth/2>insert.y+insert.height
                        && corner.lowerY+corner.inkWidth/2<shell.height
                        && Math.abs(corner.bevelX(corner.upperY)-shell.width*.16*corner.upperY/shell.height-corner.edgeInset)<.01,
                        "cyan corner follows actual tapered metal border without entering pin field "+i);
                    test.need(!!test.find(b,"serialDE9Thumbscrew"+i),"two fasteners");
                    test.need(!!test.find(b,"serialDE9ScrewMount"+i),"two distinct mounting collars");
                }
                test.need(a.headFrame.span<b.headFrame.span&&c.route,"actual asymmetric geometry and common body");
                console.info("USB_SERIAL_RENDER_READY");
                pause.wait(650);
                test.firstPose=a.restSeat;test.secondPose=b.restSeat;
                test.drag(a,40,24);test.step++;return;
            }
            if(test.step===2){
                test.need(!a.hasClaim&&!b.hasClaim&&Math.hypot(a.restSeat.x-test.firstPose.x,a.restSeat.y-test.firstPose.y)>5,"USB-C independently drags");
                test.need(c.endpointB===b && Number.isFinite(b.restSeat.x) && Number.isFinite(b.restSeat.y) && !b.socketKey,"mate retains exact loose identity while cable follows");
                test.secondPose=b.restSeat;
                test.drag(b,50,40);test.step++;return;
            }
            if(test.step===3){
                test.need(!a.hasClaim&&!b.hasClaim&&Math.hypot(b.restSeat.x-test.secondPose.x,b.restSeat.y-test.secondPose.y)>5,"DE9 independently drags");
                const pose=c.desktopPose();test.need(pose?.length===2 && c.desktopPark(pose),"exact two-end desktop save");
                test.step++;return;
            }
            if(test.step===4){
                if(!c.desktopParked)return;
                test.need(workspace.ownsDesktop(c.cordId)&&c.desktopPose()?.length===2&&!a.hasClaim&&!b.hasClaim,"parked without port privileges");
                console.info("USB_SERIAL_NATIVE_PASS");Qt.quit();return;
            }
        }catch(e){console.error("USB_SERIAL_NATIVE_FAIL",String(e));Qt.exit(1)}finally{test.stepping=false}
        }
    }
}
