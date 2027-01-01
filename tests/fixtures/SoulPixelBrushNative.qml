import QtQuick
import QtTest
import Quickshell
import "widgets"
import "widgets/SoulPixelBrushPolicy.js" as Pixel
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool busy:false
 property bool inTick:false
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
 function check(ok,label){if(!ok){console.error("SOUL_PIXEL_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function key(view,k,mods=Qt.ControlModifier){view.forceActiveFocus();return pointer.keyClick(k,mods,0);}
 function point(view,b,x,y){const p=view.screenAt(b.x+x,b.y+y);return pointer.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}


 function sample(a){pixels=null;return proof.start(step,a.selectedBoard,[a.selectedLayer(a.selectedBoard)],80,80,false);}
 function rgba(x,y){const i=(y*sampleWidth+x)*4;return pixels?.slice(i,i+4)??[];}
 function alpha(x,y){return rgba(x,y)[3];}
 function drag(view,b,x,y,xx,yy){const p=view.screenAt(b.x+x,b.y+y),q=view.screenAt(b.x+xx,b.y+yy);pointer.mousePress(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(view,q.x,q.y,75,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(view,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);}
 function solidPixels(){let n=0;for(let i=3;i<pixels.length;i+=4){if(pixels[i]!==0&&pixels[i]!==255)return -1;if(pixels[i]===255)n++;}return n;}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.busy||h.inTick)return;h.inTick=true;try{if(++h.ticks>220){h.check(false,"timeout "+h.step+" "+document.notice);return;}
    const a=document,d=layout,archive=archiveOwner,view=h.get("soulWorkspaceViewport");if(!view)return;
    if(h.step===0){window.requestActivate();view.forceActiveFocus();if(!window.active)return;h.step++;return;}
    if(h.step===1){
        if(Quickshell.env("SOUL_PIXEL_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
        const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};if(!h.check(a.spawnCanvas(480,360,80,80,meta,"Pixel brush"),"actual 80px artboard"))return;
        d.selectOpeningPencil();d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.setPaneExtent(2,320);view.centerSelected();view.zoomCenter(4);view.centerSelected();h.step++;return;}
    if(h.step===2){const p=h.get("soulPixelBrushButton"),normal=h.get("soulPaneOneSection_2_button_2"),eraser=h.get("soulPaneOneSection_2_button_4");
        if(!h.check(p&&p.visible&&normal&&eraser&&(p.mapToItem(work,0,0).y<eraser.mapToItem(work,0,0).y||(p.mapToItem(work,0,0).y===eraser.mapToItem(work,0,0).y&&p.mapToItem(work,0,0).x<eraser.mapToItem(work,0,0).x))&&normal.selected&&view.drawingTool==="pencil","normal Pencil is default; Pixel precedes Eraser"))return;
        d.setStroke("1:1","thickness",12);if(!h.check(h.click(p)&&view.drawingTool==="pixel"&&d.activeStroke.thickness===1&&p.selected&&d.paneMode(2)===1,"actual separate native Pixel tool and P2 options"))return;
        const f=h.get("soulStrokeFader_thickness");if(!h.check(f.minimumValue===1&&f.maximumValue===3&&!d.setStroke("pixel","thickness",4),"actual fader range 1–3"))return;
        d.colorDraft.editHsv(0,1,1);h.drag(view,a.selectedBoard,10.5,10.5,18.5,14.5);h.step++;return;}
    if(h.step===3){const m=a.selectedLayer(a.selectedBoard).content[0];if(!h.check(m?.tool==="pixel"&&m.width===1&&m.points.every(p=>p.every(Number.isInteger))&&m.points[0][0]===10&&m.points[0][1]===10&&m.points.slice(-1)[0][0]===18&&m.points.slice(-1)[0][1]===14,"actual zoomed native snapped endpoints "+JSON.stringify(m)+" zoom "+view.zoom+" notice "+a.notice+" board "+JSON.stringify([a.selectedBoard.x,a.selectedBoard.y,view.screenAt(a.selectedBoard.x+10.5,a.selectedBoard.y+10.5),view.width,view.height])))return;if(!h.sample(a))return;h.step++;return;}
    if(h.step===4){if(!h.pixels)return;const m=a.selectedLayer(a.selectedBoard).content[0],cells=Pixel.cells(m.points);if(!h.check(h.solidPixels()===cells.length&&cells.every(p=>h.alpha(p[0],p[1])===255)&&h.rgba(10,10)[0]===255,"all and only exact Bresenham cells full alpha, no AA "+h.solidPixels()+" expected "+cells.length+" values "+JSON.stringify(cells.map(p=>[p,h.alpha(p[0],p[1])]))))return;
        view.rotateView();view.zoomCenter(3.3);view.centerSelected();h.step++;return;}
    if(h.step===5){if(!h.check(a.beginLasso(30,30)&&a.appendLasso(32,30)&&a.appendLasso(32,33)&&a.appendLasso(30,33)&&a.finishLasso()&&d.setStroke("pixel","thickness",3),"real selection and 3px pixel brush"))return;
        h.point(view,a.selectedBoard,31.5,31.5);h.step++;return;}
    if(h.step===6){const m=a.selectedLayer(a.selectedBoard).content[1];if(!h.check(m?.tool==="pixel"&&m.width===3&&m.clip&&m.points[0][0]===31&&m.points[0][1]===31,"rotated fractional zoom native snapped pixel with clip"))return;if(!h.sample(a))return;h.step++;return;}
    if(h.step===7){if(!h.pixels)return;if(!h.check(h.alpha(30,30)===255&&h.alpha(31,32)===255&&h.alpha(32,31)===0&&h.alpha(29,31)===0&&h.solidPixels()>0,"actual 3px square clipped at logical selection with no AA"))return;
        if(!h.check(a.clearRegion()&&d.setStroke("pixel","thickness",1)&&d.colorDraft.selectSlot("transparent"),"transparent pixel remains same active tool"))return;h.point(view,a.selectedBoard,10.5,10.5);h.step++;return;}
    if(h.step===8){if(!h.sample(a))return;h.step++;return;}
    if(h.step===9){if(!h.pixels)return;if(!h.check(h.alpha(10,10)===0&&h.alpha(11,11)===255&&a.selectedLayer(a.selectedBoard).content.slice(-1)[0].erase&&a.undoStroke()&&a.redoStroke(),"exact 1px alpha removal and Undo/Redo"))return;
        if(!h.check(h.click(h.get("soulPaneOneSection_2_button_2"))&&d.activeStroke.thickness===12&&h.get("soulStrokeFader_thickness").maximumValue===1000&&h.click(h.get("soulPixelBrushButton"))&&d.activeStroke.thickness===1,"ordinary Pencil settings unchanged after pixel mode"))return;
        if(!h.check(a.addRasterLayer()&&d.colorDraft.selectSlot("primary"),"actual independent Raster layer"))return;d.colorDraft.editHsv(2/3,1,1);d.setStroke("pixel","thickness",3);h.point(view,a.selectedBoard,50.5,50.5);h.step++;return;}
    if(h.step===10){if(view.rasterJob||view.sampleBinding)return;if(!h.sample(a))return;h.step++;return;}
    if(h.step===11){if(!h.pixels)return;if(!h.check(h.solidPixels()===9&&h.rgba(50,50)[2]===255&&a.selectedLayer(a.selectedBoard).content.every(m=>m.kind==="raster-patch"),"true raster 3×3 actual square pixels, not vector record"))return;
        d.colorDraft.selectSlot("transparent");d.setStroke("pixel","thickness",1);h.point(view,a.selectedBoard,50.5,50.5);h.step++;return;}
    if(h.step===12){if(view.rasterJob||view.sampleBinding)return;if(!h.sample(a))return;h.step++;return;}
    if(h.step===13){if(!h.pixels)return;if(!h.check(h.solidPixels()===8&&h.alpha(50,50)===0&&h.alpha(49,50)===255&&h.alpha(51,50)===255,"actual raster transparent pixel removes exactly one cell"))return;
        const l=a.selectedLayer(a.selectedBoard);if(!h.check(a.setLayerLocked(l.id,true)&&!a.beginStroke(49,50,"#ff0000",1,100,"pixel",null,null,true)&&a.setLayerLocked(l.id,false),"locked Raster refuses ink"))return;
        console.warn("SOUL_PIXEL_RECORDS",JSON.stringify(a.layerList(a.selectedBoard)));if(!h.check(archive.saveSelected(false),"save actual pixel records"))return;h.step++;return;}
    if(h.step===14){if(archive.busy)return;if(!h.check(a.selectedBoard.archiveRef,"archive exact pixel ref"))return;h.capture(work,"soul-pixel-brush",15);return;}
    if(h.step===15){console.warn("SOUL_PIXEL_WRITE_PASS");Qt.quit();}
    if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold pixel open"))return;h.step++;return;}
    if(h.step===21){if(archive.busy)return;const ls=a.layerList(a.selectedBoard);if(!h.check(ls.length===2&&ls[0].content.every(m=>m.tool==="pixel")&&ls[1].content.every(m=>m.kind.startsWith("raster-")),"cold exact pixel records"))return;console.warn("SOUL_PIXEL_RECORDS",JSON.stringify(ls));if(!h.sample(a))return;h.step++;return;}
    if(h.step===22){if(!h.pixels)return;if(!h.check(h.solidPixels()===8&&h.alpha(50,50)===0,"actual cold raster pixel alpha"))return;console.warn("SOUL_PIXEL_READ_PASS");Qt.quit();}
 }finally{h.inTick=false;}
 }}
}
