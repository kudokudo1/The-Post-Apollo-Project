import QtQuick
import QtTest
import Quickshell
import "widgets"
import "widgets/SoulRulerFramePolicy.js" as Guide
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool busy:false
 property var original:null
 property var moved:null
 TestEvent{id:pointer}
 SoulArtboardDraft{id:doc}
 SoulLayoutDraft{id:layout}
 SoulCanvasArchiveReader{id:archive;doc:doc}
 Window{id:window;visible:true;width:1400;height:900;color:"#14101f"
    SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:archive;editorOpen:false;artboardOpen:false;helpOpen:false}
    SoulArtworkSampler{id:proofSampler;onCompleted:(token,rgba,w,heightValue)=>{if(h.check(rgba.every((v,i)=>i%4!==3||v===0),"actual artwork sampler excludes both guide layers"))h.step=16;};onRefused:(token,why)=>h.check(false,why)}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(work,n);}
 function check(ok,label){if(!ok){console.error("SOUL_RULER_FRAME_FAIL",step,label,doc.notice);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function action(id){const i=get("soulLayer_"+id),scroll=get("soulLayerScroll");if(!i||!scroll)return false;const at=i.mapToItem(scroll.contentItem,0,0);scroll.contentY=Math.max(0,Math.min(scroll.contentHeight-scroll.height,at.y-2));return click(i);}
 function drag(v,i,dx,dy){const p=i.mapToItem(v,i.width/2,i.height/2);pointer.mousePress(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(v,p.x+dx,p.y+dy,40,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(v,p.x+dx,p.y+dy,Qt.LeftButton,Qt.NoModifier,0);}
 function ink(v,x,y,x2,y2){const b=doc.selectedBoard,p=v.screenAt(b.x+x,b.y+y),q=v.screenAt(b.x+x2,b.y+y2);pointer.mousePress(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(v,q.x,q.y,40,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(v,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.busy)return;h.busy=true;try{
    if(++h.ticks>160){h.check(false,"timeout");return;}
    const v=h.get("soulWorkspaceViewport");if(!v)return;
    if(h.step===0){window.requestActivate();v.forceActiveFocus();if(!window.active)return;
       if(Quickshell.env("SOUL_SNAP_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
       if(!h.check(doc.spawn(300,300,240,"Guide proof"),"actual page"))return;v.centerSelected();
       if(!h.check(h.click(h.get("soulRailTool_layer")),"L opens"))return;h.step++;return;}
    if(h.step===1){if(!h.check(h.action("ruler"),"actual Ruler/Frame submenu"))return;h.step++;return;}
    if(h.step===2){if(!h.check(h.action("ruler-new")&&!work.layerOpen,"new actual ruler, existing Operation selected"))return;h.step++;return;}
    if(h.step===3){const l=doc.selectedLayer(doc.selectedBoard),i=h.get("soulRulerFrameHandle_1_layer-2");
       if(!h.check(l.storageType==="ruler-frame"&&l.rulerFrame.kind==="ruler"&&l.content.length===0&&layout.paneOneActiveButton==="3:0"&&i,"actual visible handle and nonpaintable layer"))return;
       h.original=doc.copy(l.rulerFrame);h.drag(v,i,24,-18);h.step++;return;}
    if(h.step===4){const l=doc.selectedLayer(doc.selectedBoard);h.moved=doc.copy(l.rulerFrame);
       if(!h.check(JSON.stringify(h.moved)!==JSON.stringify(h.original)&&doc.undoEdit()&&JSON.stringify(doc.selectedLayer(doc.selectedBoard).rulerFrame)===JSON.stringify(h.original)&&doc.redoEdit()&&JSON.stringify(doc.selectedLayer(doc.selectedBoard).rulerFrame)===JSON.stringify(h.moved),"actual pointer point edit and Undo/Redo"))return;
       if(!h.check(!doc.beginStroke(20,20,"#ff0000",3,100,"pencil")&&h.click(h.get("soulRailTool_layer")),"guide refuses pigment"))return;h.step++;return;}
    if(h.step===5){if(!h.check(h.action("ruler"),"open ruler commands"))return;h.step++;return;}
    if(h.step===6){if(!h.check(h.action("guide-snap")&&doc.rulerFrameTarget()?.id==="layer-2"&&h.click(h.get("soulLayerBack"))&&doc.selectLayer("layer-1")&&layout.togglePaneButton(1,1),"explicit ruler snap, choose existing Pencil on artwork"))return;h.step++;return;}
    if(h.step===7){h.ink(v,65,80,185,160);h.step++;return;}
    if(h.step===8){const l=doc.selectedLayer(doc.selectedBoard),m=l.content[0],seg=h.moved.points,d=[seg[1][0]-seg[0][0],seg[1][1]-seg[0][1]];
       if(!h.check(m?.points?.length>=2&&m.points.every(p=>Math.abs((p[0]-seg[0][0])*d[1]-(p[1]-seg[0][1])*d[0])<Math.hypot(...d)*1.5),"actual Pencil constrained to calibrated finite guide"))return;
       if(!h.check(h.click(h.get("soulRailTool_layer")),"reopen L"))return;h.step++;return;}
    if(h.step===9){if(!h.check(h.action("ruler"),"reopen guide submenu"))return;h.step++;return;}
    if(h.step===10){if(!h.check(h.action("frame-new")&&!work.layerOpen,"actual independent Frame guide layer"))return;h.step++;return;}
    if(h.step===11){const l=doc.selectedLayer(doc.selectedBoard);
       if(!h.check(l.id==="layer-3"&&l.rulerFrame.kind==="frame"&&Guide.segments(l.rulerFrame).length===4&&h.get("soulRulerFrameWire_layer-3")&&h.get("soulRulerFrameHandle_1_layer-3"),"actual frame four edges and editable handles"))return;
       h.drag(v,h.get("soulRulerFrameHandle_1_layer-3"),18,14);h.step++;return;}
    if(h.step===12){const l=doc.selectedLayer(doc.selectedBoard);
       if(!h.check(doc.toggleRulerFrameSnap()&&doc.rulerFrameTarget()?.id===l.id&&!doc.layerList(doc.selectedBoard)[1].rulerFrame.snap&&doc.setLayerVisible(l.id,false)&&!doc.rulerFrameTarget()&&doc.setLayerVisible(l.id,true),"one target, hidden guide disables snap; frame active restored"))return;
       h.busy=true;v.grabToImage(img=>{h.check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/ruler-frame.png"),"native guide raster");h.step=13;h.busy=false;});return;}
    if(h.step===13){if(!h.check(doc.selectLayer("layer-1")&&layout.togglePaneButton(1,1),"paint separate artwork using actual frame target"))return;h.step++;return;}
    if(h.step===14){const f=doc.rulerFrameTarget().rulerFrame,top=Math.min(f.points[0][1],f.points[1][1]),left=Math.min(f.points[0][0],f.points[1][0]);h.ink(v,left+15,top+3,left+60,top+15);h.step++;return;}
    if(h.step===15){const m=doc.selectedLayer(doc.selectedBoard).content[1],f=doc.rulerFrameTarget().rulerFrame,top=Math.min(f.points[0][1],f.points[1][1]);
       if(!h.check(m?.points?.length>=2&&m.points.every(p=>Math.abs(p[1]-top)<1.5),"actual frame edge snaps Pencil pigment"))return;
       if(proofSampler.busy)return;if(!h.check(proofSampler.start(1,doc.selectedBoard,doc.layerList(doc.selectedBoard).filter(l=>doc.isRulerFrame(l)),64,64,true,40,40),"actual guide-only artwork sample"))return;h.step=150;return;}
    if(h.step===16){if(!h.check(archive.saveSelected(false),"archive guide layer save"))return;h.step++;return;}
    if(h.step===17){if(archive.busy)return;if(!h.check(doc.selectedBoard.archiveRef,"persisted"))return;console.info("SOUL_RULER_FRAME_PASS");Qt.quit();}
    if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold open"))return;h.step++;return;}
    if(h.step===21){if(archive.busy)return;const ls=doc.layerList(doc.selectedBoard);
       if(!h.check(ls.length===3&&ls[0].content.length===2&&ls[1].rulerFrame.kind==="ruler"&&!ls[1].rulerFrame.snap&&ls[2].rulerFrame.kind==="frame"&&ls[2].rulerFrame.snap&&ls[1].content.length===0&&ls[2].content.length===0&&doc.rulerFrameTarget()?.id===ls[2].id,"cold exact separate guides and artwork"))return;
       console.info("SOUL_RULER_FRAME_PASS");Qt.quit();}
    }finally{h.busy=false;}
 }}
}
