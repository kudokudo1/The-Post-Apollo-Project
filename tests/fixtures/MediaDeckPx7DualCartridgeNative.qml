import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id: root
    TestEvent { id:pointer }
    MediaDeckPx7MiniDisc {
      id:m; output:Quickshell.screens[0]; ready:true; mechanismClear:true; transportIdle:true
      width:150; height:8; pixelsPerMm:1.5; portOnOutput:Qt.rect(500,600,150,8)
      opticalIntakeReady:false; opticalPortOnOutput:Qt.rect(0,0,0,0); confirmOpticalSource:()=>false
      playbackDevice:null; gainPercent:10; muted:true; captureOwner:null
    }
    property int phase:0
    property var a:null
    property var b:null
    function need(v,msg){if(!v)throw Error(msg)}
    function drag(s){
      const r=s.pose, target=Qt.point(m.portOnOutput.x+m.portOnOutput.width/2,m.portOnOutput.y-s.token.height*.3);
      pointer.mousePress(s.contentItem,r.x+r.width/2,r.y+r.height/2,Qt.LeftButton,Qt.NoModifier,0);
      pointer.mouseMove(s.contentItem,target.x,target.y,20,Qt.LeftButton,Qt.NoModifier);
      pointer.mouseRelease(s.contentItem,target.x,target.y,Qt.LeftButton,Qt.NoModifier,0);
    }
    function eject(){
      const w=m.mountedMouthSurface,r=w.effectiveMountedGrip;
      pointer.mouseClick(w.contentItem,r.x+r.width/2,r.y+r.height/2,Qt.RightButton,Qt.NoModifier,0)
    }
    Timer {
      interval:400; repeat:true; running:true
      onTriggered: try{
        const x=m.looseSurfaces[0],y=m.looseSurfaces[1];
        if (!m.output || !x.visible || !y.visible || !m.mountedMouthSurface.visible) return;
        console.info("STATE",root.phase,x.departureProgress,x.departureClipped,x.visible,y.departureProgress,y.departureClipped,y.visible,x.pose,y.pose);
        switch(root.phase++){
        case 0: root.need(m.setOutGlassStock("stock:blank-minidisc",Qt.point(575,600)),"mini out");root.a=x.token;break;
        case 1: root.need(m.setOutGlassStock("stock:blank-dataplay",Qt.point(575,600)),"data out");root.b=y.token;break;
        case 2: root.need(x.token===root.a&&y.token===root.b,"both exact");root.need(!y.departureClipped&&!x.departureClipped,"both fully emerged");
          root.need(x.pose.y+x.pose.height<=y.pose.y || y.pose.y+y.pose.height<=x.pose.y || x.pose.x+x.pose.width<=y.pose.x || y.pose.x+y.pose.width<=x.pose.x,"both visible without overlap");
          root.need(!m.glassStockAvailable("stock:blank-minidisc")&&!m.glassStockAvailable("stock:blank-dataplay"),"no duplicate stock");
          root.drag(x);break;
        case 3: root.need(m.loaded===root.a && y.token===root.b,"mini seats");root.eject();break;
        case 4: root.need(!m.loaded && x.token===root.a && y.token===root.b,"mini ejects");root.drag(y);break;
        case 5: root.need(m.loaded===root.b && x.token===root.a,"data seats");root.eject();break;
        case 6: root.need(!m.loaded && x.token===root.a && y.token===root.b,"data ejects");console.info("PX7_DUAL_CARTRIDGE_NATIVE_PASS");Qt.quit();break;
        }
       }catch(e){console.error("PX7_DUAL_CARTRIDGE_NATIVE_FAIL",e,e.stack);Qt.exit(1)}
    }
}
