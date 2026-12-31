import QtQuick
import QtTest
import Quickshell
import "widgets"
import "widgets/SoulSparseRegionPolicy.js" as Sparse
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 TestEvent{id:pointer}
 SoulArtboardDraft{id:doc}
 SoulLayoutDraft{id:layout}
 SoulCanvasArchiveReader{id:archive;doc:doc}
 Window{id:window;visible:true;width:1400;height:900;color:"#14101f"
    SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:archive;editorOpen:false;artboardOpen:false;helpOpen:false}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(work,n);}
 function check(ok,label){if(!ok){console.error("SOUL_LAYER_SELECTION_FAIL",step,label,doc.notice,JSON.stringify(doc.activeRegion));Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function action(id){const i=get("soulSelection_"+id),scroll=get("soulSelectionScroll");if(!i||!scroll||!i.enabled)return false;const at=i.mapToItem(scroll.contentItem,0,0);if(at.y<scroll.contentY||at.y+i.height>scroll.contentY+scroll.height)scroll.contentY=Math.max(0,Math.min(scroll.contentHeight-scroll.height,at.y-2));return click(i);}
 function rect(x,y,w,h){return Array.from({length:h},(_,i)=>({x,y:y+i,w}));}
 Timer{interval:200;repeat:true;running:true;onTriggered:{
    if(++h.ticks>300){h.check(false,"timeout");return;}
    const v=h.get("soulWorkspaceViewport"),menu=h.get("soulSelectionPanel");if(!v)return;
    if(h.step===0){window.requestActivate();v.forceActiveFocus();if(!window.active)return;
       const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ffffff"};
       if(!h.check(doc.spawnCanvas(600,100,1030,32,meta,"Layer selection proof"),"actual logical page wider than tile"))return;
       v.centerSelected();
       if(!h.check(doc.commitRegion(h.rect(508,4,8,4),{kind:"solid",color:"#ff0000",opacity:100})&&doc.commitRegion(h.rect(1022,4,4,4),{kind:"solid",color:"#ffffff",opacity:100})&&doc.commitRegion(h.rect(20,4,4,4),{kind:"solid",color:"#808080",opacity:50})&&doc.setLayerOpacity("layer-1",50),"actual dark, white and partial gray pigment"))return;
       if(!h.check(doc.toggleLayerMask()&&doc.beginStroke(510.5,5.5,"#000000",1,100,"pixel")&&doc.commitStroke()&&doc.toggleLayerMask(),"actual independent one-pixel black mask"))return;
       if(!h.check(doc.addLayer()&&doc.commitRegion(h.rect(40,4,4,4),{kind:"solid",color:"#000000",opacity:100})&&doc.selectLayer("layer-1"),"other layer actual but excluded"))return;
       if(!h.check(h.click(h.get("soulRailTool_selection")),"actual S"))return;h.step++;return;}
    if(h.step===1){if(!menu)return;const i=h.get("soulSelection_opacity");pointer.mouseMove(i,i.width/2,i.height/2,50,Qt.NoButton,Qt.NoModifier);h.step=11;return;}
    if(h.step===11){const i=h.get("soulSelection_opacity");if(!h.check(i.hovered&&i.enabled,"actual layer selection row hovered"))return;if(!h.check(h.action("opacity")&&v.layerSelectionJob,"actual Opacity pointer starts native tile job"))return;h.step=2;return;}
    if(h.step===2){if(v.layerSelectionJob||v.sampleBinding)return;const r=doc.activeRegion;if(!h.check(r?.pixels===63&&Sparse.contains(r.runs,508,4)&&Sparse.contains(r.runs,515,7)&&!Sparse.contains(r.runs,510,5)&&Sparse.contains(r.runs,1024,5)&&!Sparse.contains(r.runs,40,5),"actual selected own layer opacity, mask, white and both seams; no other layer/paper"))return;
       if(!h.check(h.action("brightness")&&v.layerSelectionJob,"actual Brightness pointer starts fresh job"))return;h.step++;return;}
    if(h.step===3){if(v.layerSelectionJob||v.sampleBinding)return;const r=doc.activeRegion;if(!h.check(r?.pixels===47&&!Sparse.contains(r.runs,1024,5)&&Sparse.contains(r.runs,20,5)&&!Sparse.contains(r.runs,510,5),"actual brightness excludes white, retains dark gray and alpha mask"))return;
       if(!h.check(h.action("opacity")&&v.layerSelectionJob&&v.deselectRegion()&&!doc.activeRegion,"Deselect cancels pending async readback"))return;h.step++;return;}
    if(h.step===4){if(v.layerSelectionJob||v.sampleBinding)return;if(!h.check(!doc.activeRegion,"no retired sample resurrects selection"))return;
       if(!h.check(doc.setLayerOpacity("layer-1",0)&&h.action("opacity"),"actual zero-opacity source"))return;h.step++;return;}
    if(h.step===5){if(v.layerSelectionJob||v.sampleBinding)return;if(!h.check(doc.activeRegion?.pixels===0,"zero opacity yields exact empty selection"))return;
       const meta={dpi:300,colorExpression:"RGB",unit:"px",project:1,paperColor:null};
       if(!h.check(doc.spawnCanvas(1500,1800,2480,3508,meta,"A4 selection proof")&&doc.commitRegion(h.rect(510,510,6,6),{kind:"solid",color:"#000000",opacity:100})&&h.action("opacity"),"A4 full logical sample starts"))return;h.step++;return;}
    if(h.step===6){if(v.layerSelectionJob||v.sampleBinding)return;const r=doc.activeRegion;if(!h.check(r?.pixels===36&&r.bounds.x===510&&r.bounds.y===510&&r.bounds.w===6&&r.bounds.h===6,"A4 actual complete 35-tile readback joins both seams, no partial"))return;
       console.info("SOUL_LAYER_SELECTION_NATIVE_PASS actual selected-layer opacity, brightness, own mask, cancellation, A4 complete logical sample");Qt.quit();}
 }}
}
