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
    property string preview:""
    property string four:""
    property string straight:""
    property int priorMarks:0
    TestEvent{id:pointer}
    SoulW{id:w;screen:Quickshell.screens[0];menuOpen:true;WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive;TestEvent{id:keys}}
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const q=find(c,name);if(q)return q}return null}
    function get(name){return find(w.contentItem,name)}
    function check(ok,why){if(!ok){console.error("SOUL_CURVILINEAR_FAIL",step,why);waiting=true;Qt.callLater(()=>Qt.exit(1))}return ok}
    function click(i){return !!i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function move(v,x,y){const p=v.screenAt(x,y);return check(p.x>1&&p.x<v.width-1&&p.y>1&&p.y<v.height-1,"off-page point reachable "+p)&&pointer.mouseMove(v,p.x,p.y,20,Qt.NoButton,Qt.NoModifier)}
    function lock(v,x,y){const p=v.screenAt(x,y);return pointer.mouseClick(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0)}
    function draw(v,x,y,xx,yy){const a=v.screenAt(x,y),b=v.screenAt(xx,yy);pointer.mousePress(v,a.x,a.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(v,b.x,b.y,20,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(v,b.x,b.y,Qt.LeftButton,Qt.NoModifier,0)}
    function geometry(){const g=get("soulSnapGuide");if(!g?.spec)return [];return Snap.guideSegments(g.spec,g.documentWidth,g.documentHeight,[g.offsetX/g.zoom,g.offsetY/g.zoom,(g.offsetX+g.width)/g.zoom,(g.offsetY+g.height)/g.zoom],g.zoom)}
    function capture(name,next){waiting=true;get("soulSnapGuide").grabToImage(i=>{if(!i.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"))return h.check(false,"capture");waiting=false;step=next})}
    function marks(a){return a.selectedLayer(a.selectedBoard).content}
    function last(a){return marks(a)[marks(a).length-1]}
    function curvedStroke(v,points){
        const raw=[100,90],pair=points.slice(0,2).map(p=>p.map(x=>x*300));
        const curve=Snap.poleCurve(pair[0],pair[1],raw,300,300).curve;
        const t=Math.atan2(raw[1]-curve.o[1],raw[0]-curve.o[0]);
        draw(v,500+raw[0],500+raw[1],500+raw[0]-Math.sin(t)*70,500+raw[1]+Math.cos(t)*70)
    }
    function curvedMark(mark,points){
        if(!mark||mark.points.length<5)return false;
        const pair=points.slice(0,2).map(p=>p.map(x=>x*300)),start=mark.points[0],fit=Snap.poleCurve(pair[0],pair[1],start,300,300)?.curve;
        if(!fit)return false;
        const curved=mark.points.every(p=>Math.abs(Math.hypot(p[0]-fit.o[0],p[1]-fit.o[1])-fit.r)<2);
        // A real curved witness has non-collinear interior points.
        const end=mark.points[mark.points.length-1],u=[end[0]-start[0],end[1]-start[1]];
        return curved&&mark.points.some(p=>Math.abs((p[0]-start[0])*u[1]-(p[1]-start[1])*u[0])>8);
    }
    Timer{interval:180;repeat:true;running:true;onTriggered:{
      if(h.waiting)return;if(++h.ticks>250){h.check(false,"timeout");return}
      const d=w.layoutDraft,a=w.artboardDraft,v=h.get("soulWorkspaceViewport"),p=w.layoutPreferences;
      if(h.step===18){if(p.saving)return;if(!h.check(!p.dirty&&p.confirmedText===d.layoutSnapshotText,"actual saved curve receipt"))return;console.info("SOUL_CURVILINEAR_PASS write");Qt.quit();return}
      if(!p.loaded||!v||!h.get("soulSnapRail"))return;
      if(h.phase==="read"){
        if(!h.check(p.ready&&d.snapGrid.mode===8&&d.snapGrid.perspectiveKind==="five"&&d.snapGrid.curve4.points.length===4&&d.snapGrid.curve5.points.length===5&&d.snapGrid.curve4.points[0][0]<0&&d.snapGrid.curve5.points[1][0]>1&&!d.snapCalibration&&JSON.stringify(d.snapGrid.perspective.points)===JSON.stringify([[.1,.25],[.9,.25]]),"cold independent four/five/straight exact calibration"))return;
        console.info("SOUL_CURVILINEAR_PASS read");Qt.quit();return;
      }
      if(h.step===0){a.boards={"square-1":{id:"square-1",x:500,y:500,width:300,height:300,metadata:{paperColor:null},skySeed:1,guideOpacity:40}};v.zoomCenter(.3);v.centerSelected();h.step++;return}
      if(h.step===1){
        if(!h.check(h.click(h.get("soulSnapMode_8"))&&h.click(h.get("soulSnapReservedStar"))&&h.get("soulSnapPerspectiveKind_four")?.visible,"actual point star variant selector"))return;
        h.straight=JSON.stringify(d.snapGrid.perspective);h.click(h.get("soulSnapPerspectiveKind_four"));h.move(v,450,650);h.step++;return;
      }
      if(h.step===2){
        if(!h.check(d.snapCalibration?.kind==="four"&&d.snapCalibration.points.length===0&&h.geometry().length>40,"first four-pole preview live"))return;
        h.lock(v,450,650);h.move(v,850,650);h.step++;return;
      }
      if(h.step===3){if(!h.check(d.snapCalibration.points.length===1&&h.geometry().length>40,"second pole preview"))return;h.lock(v,850,650);h.move(v,650,450);h.step++;return}
      if(h.step===4){if(!h.check(d.snapCalibration.points.length===2&&h.geometry().length>40,"third pole preview"))return;h.lock(v,650,450);h.move(v,650,850);h.step++;return}
      if(h.step===5){if(!h.check(d.snapCalibration.points.length===3&&h.geometry().length>40,"fourth pole actual curved preview"))return;h.preview=JSON.stringify(h.geometry());h.capture("snap-four-curved",6);return}
      if(h.step===6){h.lock(v,650,850);h.step++;return}
      if(h.step===7){
        if(!h.check(!d.snapCalibration&&d.snapGrid.perspectiveKind==="four"&&JSON.stringify(h.geometry())===h.preview&&JSON.stringify(d.snapGrid.perspective)===h.straight,"four commit exact preview, straight untouched"))return;
        h.four=JSON.stringify(d.snapGrid.curve4);h.priorMarks=h.marks(a).length;h.curvedStroke(v,d.snapGrid.curve4.points);h.step++;return;
      }
      if(h.step===8){
        if(!h.check(h.marks(a).length===h.priorMarks+1&&h.curvedMark(h.last(a),d.snapGrid.curve4.points),"four-point actual Pencil curved path "+JSON.stringify(h.last(a))))return;
        if(!h.check(h.click(h.get("soulSnapReservedStar"))&&h.click(h.get("soulSnapPerspectiveKind_five")),"five variant explicit star"))return;
        h.move(v,460,640);h.lock(v,460,640);h.move(v,840,640);h.lock(v,840,640);h.move(v,660,460);h.lock(v,660,460);h.move(v,660,840);h.step++;return;
      }
      if(h.step===9){
        if(!h.check(d.snapCalibration?.kind==="five"&&d.snapCalibration.points.length===3&&h.geometry().length>40,"five fourth pole live"))return;
        h.lock(v,660,840);h.move(v,650,650);h.step++;return;
      }
      if(h.step===10){
        if(!h.check(d.snapCalibration.points.length===4&&h.geometry().length>40&&JSON.stringify(d.snapGrid.curve4)===h.four,"five central ray live, four preserved"))return;
        h.preview=JSON.stringify(h.geometry());h.capture("snap-five-curved",11);return;
      }
      if(h.step===11){h.lock(v,650,650);h.step++;return}
      if(h.step===12){
        if(!h.check(!d.snapCalibration&&d.snapGrid.perspectiveKind==="five"&&JSON.stringify(h.geometry())===h.preview&&JSON.stringify(d.snapGrid.curve4)===h.four&&JSON.stringify(d.snapGrid.perspective)===h.straight,"five independent commit exact preview"))return;
        h.priorMarks=h.marks(a).length;h.draw(v,580,610,635,647);h.step++;return;
      }
      if(h.step===13){
        const mark=h.last(a),start=mark?.points?.[0],center=d.snapGrid.curve5.points[4].map(x=>x*300);
        if(!h.check(h.marks(a).length===h.priorMarks+1&&mark.points.length>1&&mark.points.every(p=>Math.abs((p[0]-center[0])*(start[1]-center[1])-(p[1]-center[1])*(start[0]-center[0]))<180),"five center ray actual Pencil "+JSON.stringify(mark)))return;
        h.priorMarks=h.marks(a).length;h.curvedStroke(v,d.snapGrid.curve5.points);h.step++;return;
      }
      if(h.step===14){
        if(!h.check(h.marks(a).length===h.priorMarks+1&&h.curvedMark(h.last(a),d.snapGrid.curve5.points),"five retains actual curved family Pencil "+JSON.stringify(h.last(a))))return;
        h.click(h.get("soulSnapReservedStar"));h.click(h.get("soulSnapPerspectiveKind_four"));keys.keyClick(Qt.Key_Escape,Qt.NoModifier,0);h.step++;return;
      }
      if(h.step===15){
        if(!h.check(!d.snapCalibration&&d.snapGrid.perspectiveKind==="four"&&JSON.stringify(d.snapGrid.curve4)===h.four&&d.snapSpec(a.selectedId).kind==="four","return saved Four without recalibration"))return;
        h.click(h.get("soulSnapReservedStar"));h.click(h.get("soulSnapPerspectiveKind_five"));keys.keyClick(Qt.Key_Escape,Qt.NoModifier,0);h.step++;return;
      }
      if(h.step===16){if(!h.check(!d.snapCalibration&&d.snapGrid.perspectiveKind==="five"&&d.snapGrid.curve5.points.length===5,"return stored Five"))return;h.step++;return}
      if(h.step===17){w.requestClose();h.step++;return}
    }}
}
