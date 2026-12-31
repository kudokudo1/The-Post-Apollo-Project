import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
import "widgets/SoulSnapGeometry.js" as Snap
ShellRoot {
    id:h
    property string phase:Quickshell.env("SOUL_SNAP_PHASE")||"write"
    property int step:0
    property int ticks:0
    property bool waiting:false
    property bool executing:false
    property string initial:""
    property string other:""
    property string preview:""
    property string originalRig:""
    TestEvent{id:pointer}
    SoulW{id:w;screen:Quickshell.screens[0];menuOpen:true;WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive;TestEvent{id:keys}}
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const q=find(c,name);if(q)return q}return null}
    function get(name){return find(w.contentItem,name)}
    function check(ok,why){if(!ok){console.error("SOUL_PERSPECTIVE3D_FAIL",step,why);waiting=true;Qt.callLater(()=>Qt.exit(1))}return ok}
    function reveal(i){const s=get("soulPerspectiveScroll");if(!s||!i)return !!i;let p=i,inside=false;while(p){if(p===s.contentItem){inside=true;break;}p=p.parent;}if(!inside)return true;const y=i.mapToItem(s.contentItem,0,0).y;s.contentY=Math.max(0,Math.min(s.contentHeight-s.height,y< s.contentY?y:y+i.height>s.contentY+s.height?y+i.height-s.height:s.contentY));const q=i.mapToItem(s,0,0);return q.y>=-1&&q.y+i.height<=s.height+1;}
    function click(i){return !!i&&i.visible&&reveal(i)&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function move(v,x,y){const p=v.screenAt(x,y);return check(p.x>1&&p.x<v.width-1&&p.y>1&&p.y<v.height-1,"origin reachable "+p)&&pointer.mouseMove(v,p.x,p.y,20,Qt.NoButton,Qt.NoModifier)}
    function lock(v,x,y){const p=v.screenAt(x,y);return pointer.mouseClick(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0)}
    function draw(v,x,y,xx,yy){const a=v.screenAt(x,y),b=v.screenAt(xx,yy);pointer.mousePress(v,a.x,a.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(v,b.x,b.y,20,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(v,b.x,b.y,Qt.LeftButton,Qt.NoModifier,0)}
    function geometry(){const g=get("soulSnapGuide");if(!g?.spec)return [];return Snap.guideSegments(g.spec,g.documentWidth,g.documentHeight,[g.offsetX/g.zoom,g.offsetY/g.zoom,(g.offsetX+g.width)/g.zoom,(g.offsetY+g.height)/g.zoom],g.zoom)}
    function capture(item,name,next){waiting=true;item.grabToImage(i=>{if(!i.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"))return h.check(false,"capture");waiting=false;step=next})}
    function marks(a){return a.selectedLayer(a.selectedBoard).content}
    function savedOther(d){const s=JSON.parse(JSON.stringify(d.snapGrid));delete s.mode;delete s.perspective3d;return JSON.stringify(s)}
    Timer{interval:200;repeat:true;running:true;onTriggered:{
      if(h.waiting||h.executing)return;h.executing=true;
      try {
        if(++h.ticks>240){h.check(false,"timeout");return}
        const d=w.layoutDraft,a=w.artboardDraft,v=h.get("soulWorkspaceViewport"),p=w.layoutPreferences;
        if(h.step===15){if(p.saving)return;if(!h.check(!p.dirty&&p.confirmedText===d.layoutSnapshotText,"saved"))return;console.info("SOUL_PERSPECTIVE3D_PASS write");Qt.quit();return}
        if(!p.loaded||!v||!h.get("soulSnapRail"))return;
        if(h.phase==="read"){
          if(!h.check(p.ready&&d.snapGrid.mode===10&&d.perspectiveRig.id===2&&d.perspectiveRig.yaw!==35&&d.perspectiveRig.x<0&&d.snapGrid.perspective3d.rigs.length===2&&d.snapGrid.perspective3d.rigs[0].yaw===35&&!d.snapCalibration&&d.location("perspective")==="upper-1","cold exact active rig/independent prior/P"))return;
          console.info("SOUL_PERSPECTIVE3D_PASS read");Qt.quit();return
        }
        if(h.step===0){a.boards={"square-1":{id:"square-1",x:500,y:500,width:300,height:300,metadata:{paperColor:null},skySeed:1,guideOpacity:40}};v.zoomCenter(.6);v.centerSelected();h.other=h.savedOther(d);h.originalRig=JSON.stringify(d.perspectiveRig);h.step++;return}
        if(h.step===1){const s=h.get("soulRailTool_selection"),button=h.get("soulRailTool_perspective");if(!h.check(s&&button&&button.mapToItem(s,0,0).x>s.width-1&&h.click(button),"actual P alongside S opens"))return;h.step++;return}
        if(h.step===2){const menu=h.get("soulPerspectivePanel");if(!menu)return;if(!h.check(h.click(h.get("soulPerspectiveAdd"))&&d.snapGrid.mode===10&&d.perspectiveRig.id===2&&d.snapGrid.perspective3d.rigs.length===2,"Add creates independent actual grid"))return;h.step++;return}
        if(h.step===3){if(!h.check(h.geometry().length>25,"live true XYZ grid"))return;h.initial=JSON.stringify(h.geometry());h.capture(h.get("soulPerspectivePanel"),"soul-perspective-menu",4);return}
        if(h.step===4){const slider=h.get("soulPerspective_yaw");if(!h.check(slider&&slider.visible&&h.reveal(slider)&&pointer.mouseClick(slider,slider.width*.18,slider.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual yaw slider pointer"))return;h.step++;return}
        if(h.step===5){if(!h.check(d.perspectiveRig.yaw!==35&&JSON.stringify(h.geometry())!==h.initial&&JSON.stringify(d.snapGrid.perspective3d.rigs[0])===h.originalRig,"camera changes projected pixels, old rig untouched"))return;h.initial=JSON.stringify(h.geometry());if(!h.check(h.click(h.get("soulPerspectivePlane_yz"))&&d.perspectiveRig.yz,"third real plane"))return;h.step++;return}
        if(h.step===6){if(!h.check(JSON.stringify(h.geometry())!==h.initial&&h.marks(a).length===0,"plane toggle changes real grid only"))return;if(!h.check(h.click(h.get("soulPerspectiveBack")),"shared Back"))return;h.step++;return}
        if(h.step===7){if(!h.check(!h.get("soulPerspectivePanel")&&h.get("soulSnapGuide"),"menu closes, guide remains"))return;h.capture(h.get("soulSnapGuide"),"soul-perspective-3d",8);return}
        if(h.step===8){const rig=d.perspectiveRig,ds=Snap.perspectiveDirections(rig,300,300,[120,170]),axis=ds[0];h.draw(v,620,670,620+axis[0]*70,670+axis[1]*70);h.step++;return}
        if(h.step===9){const m=h.marks(a)[0];if(!h.check(m?.points?.length>=2,"actual Pencil through grid axis"))return;const start=m.points[0],end=m.points[m.points.length-1],dirs=Snap.perspectiveDirections(d.perspectiveRig,300,300,start);if(!h.check(dirs.some(axis=>Math.abs((end[0]-start[0])*axis[1]-(end[1]-start[1])*axis[0])<1),"actual axis constrained stroke"))return;
          if(!h.check(h.click(h.get("soulSnapReservedStar"))&&d.snapCalibration?.mode===10,"explicit star places new origin"))return;h.move(v,450,650);h.step++;return}
        if(h.step===10){if(!h.check(d.snapCalibration.previewValue.x<0&&d.snapCalibration.ready&&h.get("soulSnapOffpageAnchor_0")&&h.marks(a).length===1,"offpage origin preview no ink"))return;h.preview=JSON.stringify(h.geometry());h.lock(v,450,650);h.step++;return}
        if(h.step===11){if(!h.check(!d.snapCalibration&&d.perspectiveRig.x<0&&JSON.stringify(h.geometry())===h.preview&&h.savedOther(d)===h.other,"exact origin commit and old modes unchanged"))return;
          if(!h.check(h.click(h.get("soulSnapMode_1"))&&d.snapGrid.mode===1 ,"Off"))return;h.step=110;return}
        if(h.step===110){
          const bank=h.get("soulSnapModeBank"),button=h.get("soulSnapMode_10"),q=button.mapToItem(bank,0,0);
          if(q.x+button.width>bank.width){pointer.mouseWheel(bank,bank.width-3,bank.height/2,Qt.NoButton,Qt.NoModifier,0,-120,0);h.step=111;return;}
          h.step=111;return;
        }
        if(h.step===111){const bank=h.get("soulSnapModeBank"),button=h.get("soulSnapMode_10"),q=button.mapToItem(bank,0,0);if(!h.check(q.x>=0&&q.x+button.width<=bank.width+1&&h.click(button)&&d.snapGrid.mode===10,"actual provisional 3D snap bank button"))return;h.step=112;return;}
        if(h.step===112){const bank=h.get("soulSnapModeBank"),off=h.get("soulSnapMode_1"),q=off.mapToItem(bank,0,0);if(q.x<0){pointer.mouseWheel(bank,3,bank.height/2,Qt.NoButton,Qt.NoModifier,0,120,0);}h.step=113;return;}
        if(h.step===113){if(!h.check(h.click(h.get("soulSnapMode_1"))&&d.snapGrid.mode===1,"back to Off"))return;h.step=12;return;}
        if(h.step===12){const b=h.get("soulRailTool_selection");pointer.mouseMove(b,b.width/2,b.height/2,20,Qt.NoButton,Qt.NoModifier);h.step=120;return;}
        if(h.step===120){const b=h.get("soulRailTool_selection");pointer.mouseClick(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0);h.step=122;return;}
        if(h.step===122){if(!h.check(!!h.get("soulSelectionPanel")&&h.click(h.get("soulSelectionBack")),"existing S menu remains functional after origin placement"))return;h.step=123;return;}
        if(h.step===123){const b=h.get("soulRailTool_perspective");b.forceActiveFocus();keys.keyClick(Qt.Key_Return,Qt.NoModifier,0);h.step=121;return;}
        if(h.step===121){if(!h.check(!!h.get("soulPerspectivePanel"),"P opens native focused keyboard"))return;if(!h.check(h.click(h.get("soulPerspectiveSnap"))&&d.snapGrid.mode===10&&d.perspectiveRig.id===2,"restore active rig from P"))return;if(!h.check(h.click(h.get("soulPerspectiveBack")),"Back"))return;h.step=13;return;}
        if(h.step===13){if(!h.check(d.perspectiveRig.x<0&&h.marks(a).length===1,"restored without changes"))return;h.step++;return}
        if(h.step===14){w.requestClose();h.step++;return}
      } finally { h.executing=false; }
    }}
}
