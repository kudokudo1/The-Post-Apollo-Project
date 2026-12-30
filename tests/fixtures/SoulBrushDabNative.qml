import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool busy:false
 property var pixels:null
 property int sampleWidth:0
 property int sampleHeight:0
 TestEvent{id:pointer}
 SoulArtboardDraft{id:document}
 SoulLayoutDraft{id:layout}
 SoulCanvasArchiveReader{id:archiveOwner;doc:document}
 Window{
    id:window;visible:true;width:1400;height:900;color:"#14101f"
    SoulArtworkSampler{id:proof;onCompleted:(token,rgba,w,hh)=>{h.pixels=rgba;h.sampleWidth=w;h.sampleHeight=hh;};onRefused:(token,reason)=>h.check(false,reason)}
    SoulWorkspace{id:work;objectName:"soulWidgetFrame";anchors.fill:parent;draft:layout;artboardDraft:document;canvasArchive:archiveOwner;editorOpen:false;artboardOpen:false;helpOpen:false}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(work,n);}
 function check(ok,label){if(!ok){console.error("SOUL_BRUSH_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function key(view,k,mods=Qt.ControlModifier){view.forceActiveFocus();return pointer.keyClick(k,mods,0);}
 function point(view,b,x,y){const p=view.screenAt(b.x+x,b.y+y);return pointer.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}



 function sample(a){pixels=null;return proof.start(step,a.selectedBoard,[a.selectedLayer(a.selectedBoard)],140,140,false);}
 function alpha(x,y){return pixels?.[(y*sampleWidth+x)*4+3]??-1;}
 function drag(view,b,x,y,xx,yy){const p=view.screenAt(b.x+x,b.y+y),q=view.screenAt(b.x+xx,b.y+yy);pointer.mousePress(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(view,q.x,q.y,75,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(view,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.busy)return;if(++h.ticks>220){h.check(false,"timeout "+h.step+" "+document.notice);return;}
    const a=document,d=layout,archive=archiveOwner,view=h.get("soulWorkspaceViewport");if(!view)return;
    if(h.step===0){window.requestActivate();view.forceActiveFocus();if(!window.active)return;h.step++;return;}
    if(h.step===1){
       if(Quickshell.env("SOUL_BRUSH_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
       const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};if(!h.check(a.spawnCanvas(480,360,140,140,meta,"Brush density and hardness"),"actual test canvas"))return;
       d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.setPaneExtent(2,320);view.centerSelected();view.zoomCenter(2);view.centerSelected();
       if(!h.check(h.click(h.get("soulPaneOneSection_2_button_3"))&&view.drawingTool==="brush"&&d.brushHardness===2&&d.brushDensity===100,"native Brush and original defaults"))return;
       d.colorDraft.editHsv(0,1,1);d.setStroke("1:2","thickness",20);d.setStroke("1:2","opacity",100);h.point(view,a.selectedBoard,20.5,20.5);d.setPaneMode(2,2);h.step++;return;}
    if(h.step===2){const m=a.selectedLayer(a.selectedBoard).content[0],btn=h.get("soulBrushHardness_0");if(!h.check(m?.tool==="brush"&&!m.brush&&btn&&btn.visible&&h.click(btn)&&d.brushHardness===0,"legacy brush exact, actual Soft detent clicked"))return;h.point(view,a.selectedBoard,50.5,20.5);h.step++;return;}
    if(h.step===3){const btn=h.get("soulBrushHardness_4");if(!h.check(btn&&h.click(btn)&&d.brushHardness===4,"actual Hard detent clicked"))return;h.point(view,a.selectedBoard,80.5,20.5);h.step++;return;}
    if(h.step===4){const slider=h.get("soulBrushDensity");if(!h.check(slider&&slider.visible&&slider.minimumValue===0&&slider.maximumValue===100,"actual independent density slider"))return;
       pointer.mouseClick(slider,slider.width*.2,slider.height/2,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;}
    if(h.step===5){if(!h.check(d.brushDensity!==100,"actual density slider adjusts real recipe "+d.brushDensity))return;if(!h.check(d.setBrushDensity(25),"set precise density reference"))return;h.point(view,a.selectedBoard,110.5,20.5);
       d.setStroke("1:2","opacity",50);h.drag(view,a.selectedBoard,30.5,65.5,70.5,65.5);h.step++;return;}
    if(h.step===6){const marks=a.selectedLayer(a.selectedBoard).content;if(!h.check(marks.length===5&&marks[1].brush.hardness===0&&marks[2].brush.hardness===4&&marks[3].brush.density===25&&marks[4].opacity===50,"actual durable independent brush parameters"))return;if(!h.sample(a))return;h.step++;return;}
    if(h.step===7){if(!h.pixels)return;let soft=h.alpha(58,20),hard=h.alpha(88,20),single=h.alpha(110,20),overlap=h.alpha(50,65);if(!h.check(soft<70&&hard>=250&&single>=60&&single<=66&&overlap>32&&overlap<=128,"real edge hardness, single-dab density and overlap capped by stroke opacity "+JSON.stringify([soft,hard,single,overlap])))return;
       d.setStroke("1:2","opacity",100);d.colorDraft.selectSlot("transparent");h.point(view,a.selectedBoard,80.5,20.5);h.step++;return;}
    if(h.step===8){if(!h.sample(a))return;h.step++;return;}
    if(h.step===9){if(!h.pixels)return;let alpha=h.alpha(80,20);if(!h.check(alpha>=188&&alpha<=194&&a.selectedLayer(a.selectedBoard).content.slice(-1)[0].erase&&a.undoStroke()&&a.redoStroke(),"same custom density mask reverse alpha and Undo/Redo "+alpha))return;
       if(!h.check(d.setBrushDensity(0)&&!a.beginStroke(90,90,"#ff0000",20,100,"brush",null,null,false,d.brushSettings()),"density zero produces no false pigment"))return;
       d.setBrushDensity(100);d.setBrushHardness(2);if(!h.check(a.addRasterLayer(),"actual independent Raster layer"))return;d.colorDraft.selectSlot("primary");d.colorDraft.editHsv(2/3,1,1);d.setBrushHardness(4);d.setBrushDensity(25);h.point(view,a.selectedBoard,50.5,110.5);h.step++;return;}
    if(h.step===10){if(view.rasterJob||view.sampleBinding)return;if(!h.sample(a))return;h.step++;return;}
    if(h.step===11){if(!h.pixels)return;if(!h.check(h.alpha(50,110)>=60&&h.alpha(50,110)<=66&&a.selectedLayer(a.selectedBoard).content.every(m=>m.kind==="raster-patch"),"actual Raster brush density exact native alpha"))return;
       console.warn("SOUL_BRUSH_RECORDS",JSON.stringify(a.layerList(a.selectedBoard)));if(!h.check(archive.saveSelected(false),"save custom Brush parameters and true raster pixels"))return;h.step++;return;}
    if(h.step===12){if(archive.busy)return;if(!h.check(a.selectedBoard.archiveRef,"archive ref"))return;h.capture(work,"soul-brush-hardness-density",13);return;}
    if(h.step===13){console.warn("SOUL_BRUSH_WRITE_PASS");Qt.quit();}
    if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold custom Brush open"))return;h.step++;return;}
    if(h.step===21){if(archive.busy)return;const ls=a.layerList(a.selectedBoard);if(!h.check(ls.length===2&&ls[0].content[1].brush.hardness===0&&ls[0].content[3].brush.density===25&&ls[0].content[5].erase&&ls[1].content.every(m=>m.kind==="raster-patch"),"cold exact typed custom Brush"))return;console.warn("SOUL_BRUSH_RECORDS",JSON.stringify(ls));if(!h.sample(a))return;h.step++;return;}
    if(h.step===22){if(!h.pixels)return;if(!h.check(h.alpha(50,110)>=60&&h.alpha(50,110)<=66,"cold actual Raster density alpha"))return;console.warn("SOUL_BRUSH_READ_PASS");Qt.quit();}
 }}
}
