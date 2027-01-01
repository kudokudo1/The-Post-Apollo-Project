import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool busy:false
 property bool inTick:false
 TestEvent{id:pointer}
 SoulArtboardDraft{id:document}
 SoulLayoutDraft{id:layout}
 SoulCanvasArchiveReader{id:archiveOwner;doc:document}
 Window{
    id:window;visible:true;width:1400;height:900;color:"#14101f"
    SoulWorkspace{id:work;objectName:"soulWidgetFrame";anchors.fill:parent;draft:layout;artboardDraft:document;canvasArchive:archiveOwner;editorOpen:false;artboardOpen:false;helpOpen:false}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(work,n);}
 function check(ok,label){if(!ok){console.error("SOUL_RASTER_LAYER_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function key(view,k,mods=Qt.ControlModifier){view.forceActiveFocus();return pointer.keyClick(k,mods,0);}
 function point(view,b,x,y){const p=view.screenAt(b.x+x,b.y+y);return pointer.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.busy||h.inTick)return;h.inTick=true;try{if(++h.ticks>200){h.check(false,"timeout "+h.step+" "+document.notice);return;}
    const a=document,d=layout,archive=archiveOwner,view=h.get("soulWorkspaceViewport"),sampler=h.get("soulArtworkSampler");
    if(!view||!sampler)return;
    if(h.step===0){window.requestActivate();view.forceActiveFocus();if(!window.active)return;h.step++;return;}
    if(h.step===1){
        if(Quickshell.env("SOUL_RASTER_LAYER_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
        const meta={dpi:300,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ffffff"};
        if(!h.check(a.spawnCanvas(480,360,700,600,meta,"True Raster"),"actual tiled raster page"))return;
        d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.setPaneExtent(2,320);view.centerSelected();
        if(!h.check(h.key(view,Qt.Key_N,Qt.ControlModifier|Qt.ShiftModifier)&&a.selectedLayer(a.selectedBoard).storageType==="raster"&&a.layerType(a.selectedLayer(a.selectedBoard))==="Raster"&&a.selectedLayer(a.selectedBoard).content.length===0,"actual Ctrl+Shift+N typed empty Raster layer"))return;
        h.step=101;return;}
    if(h.step===101){if(!h.check(h.key(view,Qt.Key_Z),"actual Raster creation Undo pointer-focused key"))return;h.step=102;return;}
    if(h.step===102){if(!h.check(a.layerList(a.selectedBoard).length===1&&a.selectedBoard.nextLayerId===3&&h.key(view,Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier),"actual Undo removes Raster and retains monotonic identity, Redo key"))return;h.step=103;return;}
    if(h.step===103){if(!h.check(a.layerList(a.selectedBoard).length===2&&a.selectedLayer(a.selectedBoard).id==="layer-2"&&a.selectedBoard.nextLayerId===3,"actual reversible Raster creation and monotonic identity"))return;
        if(!h.check(h.click(h.get("soulPaneOneSection_2_button_1"))&&view.drawingTool==="pen","actual Raster Pen"))return;d.colorDraft.editHsv(0,1,1);d.setStroke("1:0","thickness",12);d.setStroke("1:0","opacity",100);h.step=2;return;}
    if(h.step===2){const b=a.selectedBoard,p=view.screenAt(b.x+70,b.y+220),q=view.screenAt(b.x+650,b.y+220);pointer.mousePress(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(view,(p.x+q.x)/2,p.y,50,Qt.LeftButton,Qt.NoModifier);pointer.mouseMove(view,q.x,q.y,50,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(view,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);
        if(!h.check(view.rasterJob&&a.pendingRaster&&a.selectedLayer(a.selectedBoard).content.length===0,"held native renderer preview, no vector mark committed"))return;h.step++;return;}
    if(h.step===3){if(view.rasterJob||view.sampleBinding)return;const l=a.selectedLayer(a.selectedBoard);if(!h.check(l.storageType==="raster"&&l.content.length===2&&l.content.every(m=>m.kind==="raster-patch"),"actual page-scale stroke converted to exact pixel patches"))return;
        if(!h.check(h.key(view,Qt.Key_Z)&&a.selectedLayer(a.selectedBoard).content.length===0&&h.key(view,Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier)&&a.selectedLayer(a.selectedBoard).content.length===2,"actual raster gesture Undo/Redo"))return;
        if(!h.check(h.click(h.get("soulPaneOneSection_4_button_8"))&&view.eyedropperActive,"actual raster Eyedropper"))return;h.point(view,a.selectedBoard,350,220);h.step++;return;}
    if(h.step===4){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#ff0000","actual raster red"))return;
        if(!h.check(h.click(h.get("soulPaneOneSection_2_button_4"))&&view.drawingTool==="eraser","actual Raster Eraser"))return;d.setStroke("1:3","thickness",24);d.setStroke("1:3","opacity",100);h.point(view,a.selectedBoard,350,220);h.step++;return;}
    if(h.step===5){if(view.rasterJob||view.sampleBinding)return;const l=a.selectedLayer(a.selectedBoard);if(!h.check(l.content.length>=3&&l.content.every(m=>m.kind.startsWith("raster-"))&&h.click(h.get("soulPaneOneSection_4_button_8"))&&view.eyedropperActive,"actual eraser rasterizes alpha change, no vector eraser mark"))return;h.point(view,a.selectedBoard,350,220);h.step++;return;}
    if(h.step===6){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedAlpha===0,"actual erased raster alpha"))return;h.point(view,a.selectedBoard,400,220);h.step++;return;}
    if(h.step===7){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#ff0000"&&a.beginLasso(400,300)&&a.appendLasso(420,300)&&a.appendLasso(420,320)&&a.appendLasso(400,320)&&a.finishLasso()&&h.click(h.get("soulPaneOneSection_3_button_3"))&&view.bucketActive,"actual remaining raster and selected Bucket"))return;d.colorDraft.selectSlot("primary");d.colorDraft.editHsv(1/3,1,1);d.setStroke("2:2","opacity",100);h.point(view,a.selectedBoard,410,310);h.step++;return;}
    if(h.step===8){if(view.rasterJob||view.sampleBinding)return;const l=a.selectedLayer(a.selectedBoard);if(!h.check(l.content.every(m=>m.kind.startsWith("raster-"))&&h.click(h.get("soulPaneOneSection_4_button_8"))&&view.eyedropperActive,"actual Bucket stored raster pixels, no region vector mark"))return;h.point(view,a.selectedBoard,410,310);h.step++;return;}
    if(h.step===9){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#00ff00"&&h.click(h.get("soulPaneOneSection_3_button_4"))&&view.gradientActive,"actual raster green selection fill, then Gradient"))return;d.colorDraft.selectSlot("secondary");d.colorDraft.editHsv(2/3,1,1);d.colorDraft.selectSlot("primary");d.colorDraft.editHsv(0,1,1);d.setStroke("2:3","opacity",100);const b=a.selectedBoard,p=view.screenAt(b.x+400,b.y+310),q=view.screenAt(b.x+420,b.y+310);pointer.mousePress(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(view,q.x,q.y,75,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(view,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);h.step=30;return;}
    if(h.step===30){if(view.rasterJob||view.sampleBinding)return;if(!h.check(a.selectedLayer(a.selectedBoard).content.every(m=>m.kind.startsWith("raster-"))&&h.click(h.get("soulPaneOneSection_4_button_8"))&&view.eyedropperActive,"actual Gradient converted to pixel-only patches"))return;h.point(view,a.selectedBoard,401,310);h.step=31;return;}
    if(h.step===31){if(view.sampleBinding)return;const c=d.colorDraft.selectedHex;if(!h.check(parseInt(c.slice(1,3),16)>parseInt(c.slice(5,7),16),"actual gradient red side"))return;h.point(view,a.selectedBoard,418,310);h.step=32;return;}
    if(h.step===32){if(view.sampleBinding)return;const c=d.colorDraft.selectedHex;if(!h.check(parseInt(c.slice(5,7),16)>parseInt(c.slice(1,3),16)&&a.clearRegion()&&h.click(h.get("soulPaneOneSection_4_button_2"))&&d.setFigureMode("rectangle"),"actual gradient blue side; then Figure"))return;d.colorDraft.selectSlot("secondary");d.colorDraft.editHsv(1/6,1,1);d.colorDraft.selectSlot("primary");d.colorDraft.editHsv(.5,1,1);d.figureFill=true;d.setStroke("3:1","thickness",4);d.setStroke("3:1","opacity",100);const b=a.selectedBoard,p=view.screenAt(b.x+50,b.y+350),q=view.screenAt(b.x+100,b.y+390);pointer.mousePress(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(view,q.x,q.y,75,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(view,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);h.step=33;return;}
    if(h.step===33){if(view.rasterJob||view.sampleBinding)return;if(!h.check(a.selectedLayer(a.selectedBoard).content.every(m=>m.kind.startsWith("raster-"))&&h.click(h.get("soulPaneOneSection_4_button_8"))&&view.eyedropperActive,"actual Figure converted to pixel-only patches"))return;h.point(view,a.selectedBoard,75,370);h.step=34;return;}
    if(h.step===34){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#ffff00","actual raster Figure fill"))return;console.warn("SOUL_RASTER_LAYER_RECORDS",JSON.stringify(a.layerList(a.selectedBoard)));if(!h.check(archive.saveSelected(false),"save typed Raster layer"))return;h.step=10;return;}
    if(h.step===10){if(archive.busy)return;if(!h.check(a.selectedBoard.archiveRef,"saved Raster layer"))return;h.capture(work,"soul-raster-layer",11);return;}
    if(h.step===11){console.warn("SOUL_RASTER_LAYER_WRITE_PASS");Qt.quit();}
    if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold open Raster"))return;h.step++;return;}
    if(h.step===21){if(archive.busy)return;const ls=a.layerList(a.selectedBoard),l=ls[1];if(!h.check(ls.length===2&&l.id==="layer-2"&&l.storageType==="raster"&&l.content.every(m=>m.kind.startsWith("raster-")),"exact cold pixel-only Raster type"))return;console.warn("SOUL_RASTER_LAYER_RECORDS",JSON.stringify(ls));view.centerSelected();d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.togglePaneButton(3,7);h.step++;return;}
    if(h.step===22){if(!h.check(view.eyedropperActive,"cold Eyedropper"))return;h.point(view,a.selectedBoard,401,310);h.step++;return;}
    if(h.step===23){if(view.sampleBinding)return;const c=d.colorDraft.selectedHex;if(!h.check(parseInt(c.slice(1,3),16)>parseInt(c.slice(5,7),16),"cold raster gradient red side"))return;h.point(view,a.selectedBoard,350,220);h.step++;return;}
    if(h.step===24){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedAlpha===0,"cold raster alpha hole"))return;console.warn("SOUL_RASTER_LAYER_READ_PASS");Qt.quit();}
 }finally{h.inTick=false;}
 }}
}
