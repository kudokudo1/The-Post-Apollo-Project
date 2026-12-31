import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
import "widgets/SoulPerspectiveLayerPolicy.js" as Perspective
import "widgets/SoulSnapGeometry.js" as Snap
ShellRoot {
 id:h;property int step:0;property int ticks:0;property bool busy:false;property string boxId:"";property string stageId:"";property string planeId:"";property var rampOriginal:null;property var raisedOriginal:null;property var original:null;property var boxOriginal:null;property var pagePose:null;property var panPose:null;property var advancedOriginal:null;property point start;property bool running:false
 TestEvent{id:pointer}
 SoulW{id:w;screen:Quickshell.screens[0];menuOpen:true;WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive}
 function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null}
 function get(n){return find(w.contentItem,n)}
 function check(ok,msg){if(!ok){console.error("SOUL_PERSPECTIVE3D_FAIL gestures",step,msg);busy=true;Qt.callLater(()=>Qt.exit(1))}return ok}
 function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
 function reveal(i,s){if(!i||!s)return false;const y=i.mapToItem(s.contentItem,0,0).y;s.contentY=Math.max(0,Math.min(s.contentHeight-s.height,y-8));const p=i.mapToItem(s,0,0);return p.y>=-1&&p.y+i.height<=s.height+1}
 function same(a,b){return JSON.stringify(a)===JSON.stringify(b)}
 function rightStart(v,p,dx,dy){start=p;pointer.mousePress(v,p.x,p.y,Qt.RightButton,Qt.NoModifier,0);pointer.mouseMove(v,p.x+dx,p.y+dy,40,Qt.RightButton,Qt.NoModifier)}
 function rightEnd(v,dx,dy){pointer.mouseRelease(v,start.x+dx,start.y+dy,Qt.RightButton,Qt.NoModifier,0)}
 function capture(i,n,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+n+".png"),"capture"))return;busy=false;step=next})}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
   if(h.running||busy)return;h.running=true;try{
   if(++ticks>170){check(false,"timeout");return}
   const a=w.artboardDraft,d=w.layoutDraft,v=get("soulWorkspaceViewport"),archive=w.canvasArchive;if(step===16){const p=w.layoutPreferences;if(p.saving)return;if(!check(!p.dirty&&p.confirmedText===d.layoutSnapshotText,"advanced pan preference committed"))return;console.info("SOUL_PERSPECTIVE3D_PASS gestures write");Qt.quit();return;}if(!v||!w.layoutPreferences.loaded)return;
   if(Quickshell.env("SOUL_SNAP_PHASE")==="read"){
      if(step===0){if(!archive.busy&&archive.refresh())step=20;return}
      if(step===20){if(archive.busy)return;if(!check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold archive"))return;step++;return}
      if(step===21){if(archive.busy)return;const ls=a.layerList(a.selectedBoard),stage=ls.find(l=>l.perspective3d?.role==="stage"),box=ls.find(l=>l.perspective3d?.role==="box");if(!check(stage?.perspective3d.panRight!==0&&stage?.perspective3d.panUp!==0&&stage.perspective3d.distance===4&&box?.perspective3d.y!==0&&a.classicPerspectiveTarget()?.perspective3d.rotationX===35&&Math.abs(Perspective.lowestY(a.classicPerspectiveTarget().perspective3d))<1e-8&&a.layerList(a.selectedBoard)[0].content[0]?.points.length>=2&&d.perspectiveRig.panRight!==0&&d.perspectiveRig.distance===7,"actual pan, lens dolly, raised box and advanced camera cold"))return;console.info("SOUL_PERSPECTIVE3D_PASS gestures read");Qt.quit();return}
   }
   if(step===0){a.resizeSelected(400);d.setExtent("left-inner",220);d.setPaneExtent(2,500);v.zoomCenter(.8);v.centerSelected();if(!check(a.addPerspectiveLayer()&&d.selectSnapMode(11),"real scene"))return;boxId=a.selectedLayer(a.selectedBoard).id;stageId=a.perspectiveStage().id;original=a.copy(a.perspectiveStage().perspective3d);boxOriginal=a.copy(a.selectedLayer(a.selectedBoard).perspective3d);
       if(!check(a.beginPerspectiveEdit(boxId)&&a.addPerspectivePrimitive("plane"),"same scene actual ramp owner"))return;
       planeId=a.selectedLayer(a.selectedBoard).id;if(!check(a.setPerspectiveParameter(planeId,"rotationX",35)&&a.setPerspectiveParameter(planeId,"rotationY",24)&&a.setClassicPerspectiveTarget(planeId)&&a.endPerspectiveEdit()&&a.selectLayer(boxId),"tilted plane same scene and exact snap selection"))return;
       rampOriginal=a.copy(a.layerList(a.selectedBoard).find(l=>l.id===planeId).perspective3d);pagePose=a.cameraSnapshot();step++;return}
   if(step===1){if(!check(click(get("soulPaneOneSection_4_button_9")),"existing Camera tool"))return;step++;return}
   if(step===2){const b=a.selectedBoard;if(!v.cameraToolActive)return;capture(get("soulPerspectiveLayerWire_"+boxId),"camera-pan-before",3);return}
   if(step===3){const b=a.selectedBoard;rightStart(v,v.screenAt(b.x+180,b.y+180),36,24);step++;return}
   if(step===4){const pose=v.cameraOrbit?.value;if(!check(v.cameraOrbit?.gesture==="pan"&&pose.panRight!==0&&pose.panUp!==0&&same(a.perspectiveStage().perspective3d,original)&&same(a.cameraSnapshot(),pagePose)&&!v.rightEye,"held actual pan preview only, no eyedropper or page pan"))return;rightEnd(v,36,24);step++;return}
   if(step===5){panPose=a.copy(a.perspectiveStage().perspective3d);if(!check(panPose.panRight!==0&&panPose.panUp!==0&&panPose.yaw===original.yaw&&same(a.selectedLayer(a.selectedBoard).perspective3d,boxOriginal)&&same(a.layerList(a.selectedBoard).find(l=>l.id===planeId).perspective3d,rampOriginal)&&a.undoEdit()&&same(a.perspectiveStage().perspective3d,original)&&a.redoEdit()&&same(a.perspectiveStage().perspective3d,panPose),"one pan Undo/Redo exact, no object movement"))return;const b=a.selectedBoard,p=v.screenAt(b.x+180,b.y+180);pointer.mouseWheel(v,p.x,p.y,Qt.NoButton,Qt.NoModifier,0,120,0);step++;return}
   if(step===6){if(!check(a.perspectiveStage().perspective3d.distance===4&&same(a.cameraSnapshot(),pagePose),"wheel dollies camera, not document view"))return;capture(get("soulPerspectiveLayerWire_"+boxId),"camera-pan-dolly",7);return}
   if(step===7){if(!check(click(get("soulLayerGear_"+boxId)),"existing Operation tool"))return;step++;return}
   if(step===8){const body=get("soulPerspectiveLayerMove_"+boxId);if(!check(v.selectActive&&a.selectedLayer(a.selectedBoard).id===boxId&&body,"existing exact Operation target and visible handles"))return;const p=body.mapToItem(v,body.width/2,body.height/2);rightStart(v,p,0,-28);step++;return}
   if(step===9){const wire=get("soulPerspectiveLayerWire_"+boxId),pose=wire.parent.pending;if(!check(pose&&pose.y!==boxOriginal.y&&pose.x===boxOriginal.x&&pose.z===boxOriginal.z&&same(a.selectedLayer(a.selectedBoard).perspective3d,boxOriginal)&&!v.rightEye,"right drag true vertical preview only"))return;rightEnd(v,0,-28);step++;return}
   if(step===10){const raised=a.copy(a.selectedLayer(a.selectedBoard).perspective3d);if(!check(raised.y!==boxOriginal.y&&raised.x===boxOriginal.x&&raised.z===boxOriginal.z&&a.undoEdit()&&same(a.selectedLayer(a.selectedBoard).perspective3d,boxOriginal)&&a.redoEdit()&&same(a.selectedLayer(a.selectedBoard).perspective3d,raised),"exact vertical commit and Undo/Redo"))return;raisedOriginal=raised;capture(get("soulWidgetFrame"),"camera-and-lift",101);return}
   if(step===101){const b=a.selectedBoard,stage=a.perspectiveStage().perspective3d,geo=Perspective.geometry(rampOriginal,stage,400,400);
      let hit=null;for(const seg of geo.ground){const q=seg[0].map((x,i)=>(x+seg[1][i])/2);if(q[0]>16&&q[1]>16&&q[0]<384&&q[1]<384&&a.pickPerspectiveLayer(b,q,5/v.zoom,true)?.id===planeId){hit=q;break}}
      if(!check(!!hit,"actual visible ramp wire target"))return;const p=v.screenAt(b.x+hit[0],b.y+hit[1]);if(!check(pointer.mouseClick(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0),"actual existing Operation canvas pick"))return;step=102;return}
   if(step===102){if(!check(a.selectedLayer(a.selectedBoard).id===planeId&&a.perspectiveEditing,"exact clicked 3D layer active through existing Operation"))return;const button=get("soulPerspectiveGroundObject");if(!check(reveal(button,get("soulPerspectiveLayerControlsScroll"))&&click(button),"actual Ground button pointer"))return;step=103;return}
   if(step===103){const ramp=a.selectedLayer(a.selectedBoard).perspective3d;if(!check(ramp.y!==rampOriginal.y&&Math.abs(Perspective.lowestY(ramp))<1e-8&&ramp.rotationX===rampOriginal.rotationX&&same(a.layerList(a.selectedBoard).find(l=>l.id===boxId).perspective3d,raisedOriginal),"ground actual rotated lower vertex, keep independent lifted box"))return;
      if(!check(a.undoEdit()&&same(a.selectedLayer(a.selectedBoard).perspective3d,rampOriginal)&&a.redoEdit()&&same(a.selectedLayer(a.selectedBoard).perspective3d,ramp),"one exact Ground undo redo"))return;rampOriginal=a.copy(ramp);capture(get("soulWidgetFrame"),"ramp-grounded",11);return}
   if(step===11){if(!check(a.selectLayer("layer-1")&&v.selectSnapMode(11)&&d.togglePaneButton(1,1),"separate artwork Pencil with explicit ramp target"))return;step=111;return}
   if(step===111){const b=a.selectedBoard,axes=Snap.perspectiveDirections(a.classicPerspectiveSpec(),400,400,[120,180]);if(!check(a.classicPerspectiveTarget().id===planeId&&axes.length===2,"actual panned scene rotated plane basis"))return;
      const p=v.screenAt(b.x+120,b.y+180),q=v.screenAt(b.x+120+axes[1][0]*52+2,b.y+180+axes[1][1]*52-2);
      pointer.mousePress(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(v,q.x,q.y,40,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(v,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);step=112;return}
   if(step===112){const m=a.selectedLayer(a.selectedBoard).content[0];if(!check(m?.points.length>=2,"actual ramp-constrained artwork pigment"))return;const s=m.points[0],e=m.points[m.points.length-1],ds=Snap.perspectiveDirections(a.classicPerspectiveSpec(),400,400,s);if(!check(ds.some(dir=>Math.abs((e[0]-s[0])*dir[1]-(e[1]-s[1])*dir[0])<1)&&same(a.layerList(a.selectedBoard).find(l=>l.id===planeId).perspective3d,rampOriginal),"actual local snap after camera pan and box lift"))return;
      if(!check(v.selectSnapMode(10)&&click(get("soulPaneOneSection_4_button_9")),"advanced camera remains distinct"))return;advancedOriginal=a.copy(d.perspectiveRig);step=12;return}
   if(step===12){const b=a.selectedBoard;if(v.cameraTarget?.kind!=="advanced")return;rightStart(v,v.screenAt(b.x+180,b.y+180),28,20);step++;return}
   if(step===13){if(!check(v.cameraOrbit?.gesture==="pan"&&v.cameraOrbit.value.panRight!==0&&same(d.perspectiveRig,advancedOriginal),"advanced pan previews real independent rig"))return;rightEnd(v,28,20);const b=a.selectedBoard,p=v.screenAt(b.x+180,b.y+180);pointer.mouseWheel(v,p.x,p.y,Qt.NoButton,Qt.NoModifier,0,120,0);step++;return}
   if(step===14){if(!check(d.perspectiveRig.panRight!==0&&d.perspectiveRig.distance===7&&a.layerList(a.selectedBoard).find(l=>l.id===stageId).perspective3d.distance===4,"advanced pan/dolly does not modify classic camera"))return;a.setTimelapseEnabled(false);if(!check(archive.saveSelected(false),"save actual scene"))return;step++;return}
   if(step===15){if(archive.busy)return;if(!check(a.selectedBoard.archiveRef,"archive receipt"))return;w.requestClose();step++;return}
   }finally{h.running=false}
 }}
}
