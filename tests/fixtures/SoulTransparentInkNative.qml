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
 function check(ok,label){if(!ok){console.error("SOUL_TRANSPARENT_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function key(view,k,mods=Qt.ControlModifier){view.forceActiveFocus();return pointer.keyClick(k,mods,0);}
 function point(view,b,x,y){const p=view.screenAt(b.x+x,b.y+y);return pointer.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}

 function sample(a,w=320,h=240){pixels=null;return proof.start(step,a.selectedBoard,[a.selectedLayer(a.selectedBoard)],w,h,false);}
 function rgba(x,y){const i=(y*sampleWidth+x)*4;return pixels?.slice(i,i+4)??[];}
 function alpha(x,y){return rgba(x,y)[3];}
 function tool(section,n){return click(get("soulPaneOneSection_"+section+"_button_"+n));}
 function clearInk(d){d.colorDraft.selectSlot("transparent");return d.colorDraft.selectedAlpha===0;}
 function drag(view,b,x,y,xx,yy){const p=view.screenAt(b.x+x,b.y+y),q=view.screenAt(b.x+xx,b.y+yy);pointer.mousePress(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(view,q.x,q.y,75,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(view,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.busy)return;if(++h.ticks>250){h.check(false,"timeout "+h.step+" "+document.notice);return;}
    const a=document,d=layout,archive=archiveOwner,view=h.get("soulWorkspaceViewport");if(!view)return;
    if(h.step===0){window.requestActivate();view.forceActiveFocus();if(!window.active)return;h.step++;return;}
    if(h.step===1){
      if(Quickshell.env("SOUL_TRANSPARENT_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
      const receipt=JSON.parse(Quickshell.env("SOUL_IMPORTED_IMAGE"));if(!h.check(receipt.ok&&a.importImage(receipt.image,receipt.source,480,360,"Transparent pigment"),"actual original image"))return;
      d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.setPaneExtent(2,320);view.centerSelected();
      if(!h.check(a.beginLasso(40,40)&&a.appendLasso(50,40)&&a.appendLasso(50,60)&&a.appendLasso(40,60)&&a.finishLasso()&&h.tool(2,1)&&h.clearInk(d)&&view.drawingTool==="pen","real selection and transparent Pen"))return;
      d.setStroke("1:0","thickness",24);d.setStroke("1:0","opacity",100);h.point(view,a.selectedBoard,50,50);h.step++;return;}
    if(h.step===2){const l=a.selectedLayer(a.selectedBoard);if(!h.check(l.content[1]?.tool==="pen"&&l.content[1].erase&&l.content[1].clip?.runs.length&&view.drawingTool==="pen","real Pen retained and clipped erase mark"))return;if(!h.sample(a))return;h.step++;return;}
    if(h.step===3){if(!h.pixels)return;if(!h.check(h.alpha(45,50)===0&&h.alpha(55,50)===255,"transparent actual alpha removal only inside selection"))return;
      if(!h.check(a.undoStroke()&&a.redoStroke()&&a.clearRegion(),"Undo/Redo transparent mark"))return;
      if(!h.check(h.tool(2,2)&&h.clearInk(d),"Pencil transparent"))return;d.setStroke("1:1","thickness",20);d.setStroke("1:1","opacity",50);h.point(view,a.selectedBoard,80,50);
      if(!h.check(h.tool(2,3)&&h.clearInk(d),"Brush transparent"))return;d.setStroke("1:2","thickness",24);d.setStroke("1:2","opacity",100);h.point(view,a.selectedBoard,110,50);
      if(!h.check(h.tool(2,5)&&h.clearInk(d),"Spray transparent"))return;d.setStroke("1:4","thickness",24);d.setStroke("1:4","opacity",100);h.drag(view,a.selectedBoard,40,90,120,90);
      if(!h.check(h.tool(2,6)&&h.clearInk(d),"Effects stamp transparent"))return;d.stampShape="circle";d.stampDensity=1;d.stampScatter=0;d.setStroke("1:5","thickness",20);d.setStroke("1:5","opacity",100);h.point(view,a.selectedBoard,80,130);h.step++;return;}
    if(h.step===4){const l=a.selectedLayer(a.selectedBoard);if(!h.check(l.content.slice(-4).map(m=>m.tool).join(",")==="pencil,brush,spray,stamp"&&l.content.slice(-4).every(m=>m.erase),"retained exact all four tool geometries"))return;if(!h.sample(a))return;h.step++;return;}
    if(h.step===5){if(!h.pixels)return;let spray=0;for(let y=78;y<102;y++)for(let x=36;x<124;x++)if(h.alpha(x,y)<255)spray++;if(!h.check(h.alpha(80,50)>100&&h.alpha(80,50)<150&&h.alpha(110,50)<3&&h.alpha(80,130)===0&&spray>20&&spray<1500,"actual half-alpha pencil, soft brush, spray scatter and stamp erase"))return;
      if(!h.check(h.tool(4,2)&&d.setFigureMode("rectangle")&&h.clearInk(d),"transparent Figure"))return;d.colorDraft.selectSlot("secondary");d.colorDraft.editHsv(1/3,1,1);d.colorDraft.selectSlot("primary");h.clearInk(d);d.figureFill=true;d.setStroke("3:1","thickness",8);d.setStroke("3:1","opacity",100);h.drag(view,a.selectedBoard,170,25,225,75);h.step++;return;}
    if(h.step===6){if(!h.sample(a))return;h.step++;return;}
    if(h.step===7){if(!h.pixels)return;let fill=h.rgba(195,50);if(!h.check(h.alpha(170,50)===0&&fill[1]>240&&fill[3]===255,"Figure erases outline but preserves independent green secondary fill"))return;
      if(!h.check(a.beginLasso(20,150)&&a.appendLasso(40,150)&&a.appendLasso(40,170)&&a.appendLasso(20,170)&&a.finishLasso()&&h.tool(3,3)&&h.clearInk(d),"selected transparency Bucket"))return;d.setStroke("2:2","opacity",100);h.point(view,a.selectedBoard,30,160);h.step++;return;}
    if(h.step===8){if(!h.sample(a))return;h.step++;return;}
    if(h.step===9){if(!h.pixels)return;if(!h.check(h.alpha(30,160)===0&&h.alpha(45,160)===255&&a.selectedLayer(a.selectedBoard).content.slice(-1)[0].paint.kind==="erase","selected Bucket actual clear, no remembered RGB"))return;
      if(!h.check(a.clearRegion()&&a.resizeSelectedDimensions(700,600)&&h.clearInk(d),"unselected page-scale tiled Bucket"))return;view.centerSelected();h.point(view,a.selectedBoard,280,200);h.step++;return;}
    if(h.step===10){if(view.sampleBinding||view.regionJob)return;if(!h.sample(a))return;h.step++;return;}
    if(h.step===11){if(!h.pixels)return;if(!h.check(h.alpha(280,200)===0&&h.alpha(120,200)===255,"actual tiled contiguous Bucket clears blue not separate red"))return;
      if(!h.check(a.addRasterLayer()&&h.tool(2,1),"actual independent Raster layer"))return;d.colorDraft.selectSlot("primary");d.colorDraft.editHsv(0,1,1);d.setStroke("1:0","thickness",24);d.setStroke("1:0","opacity",100);h.drag(view,a.selectedBoard,60,200,120,200);h.step++;return;}
    if(h.step===12){if(view.rasterJob||view.sampleBinding)return;if(!h.check(a.selectedLayer(a.selectedBoard).content.length>0&&h.clearInk(d),"actual raster pigment, transparent mode"))return;h.point(view,a.selectedBoard,90,200);h.step++;return;}
    if(h.step===13){if(view.rasterJob||view.sampleBinding)return;if(!h.sample(a))return;h.step++;return;}
    if(h.step===14){if(!h.pixels)return;if(!h.check(h.alpha(90,200)===0&&h.alpha(65,200)===255&&a.selectedLayer(a.selectedBoard).content.every(m=>m.kind.startsWith("raster-")),"actual Raster transparent Pen leaves exact raster-only content"))return;
      const l=a.selectedLayer(a.selectedBoard),n=l.content.length;if(!h.check(a.setLayerLocked(l.id,true)&&!a.beginStroke(65,200,"#ff0000",20,100,"pen",null,null,true)&&a.selectedLayer(a.selectedBoard).content.length===n&&a.setLayerLocked(l.id,false),"locked layer refuses transparent pigment edits"))return;console.warn("SOUL_TRANSPARENT_RECORDS",JSON.stringify(a.layerList(a.selectedBoard)));if(!h.check(archive.saveSelected(false),"actual save typed transparent artwork"))return;h.step++;return;}
    if(h.step===15){if(archive.busy)return;if(!h.check(a.selectedBoard.archiveRef,"archive ref"))return;h.capture(work,"soul-transparent-ink",16);return;}
    if(h.step===16){console.warn("SOUL_TRANSPARENT_WRITE_PASS");Qt.quit();}
    if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold reopen"))return;h.step++;return;}
    if(h.step===21){if(archive.busy)return;const ls=a.layerList(a.selectedBoard);if(!h.check(ls.length===2&&ls[0].content.some(m=>m.erase&&m.clip)&&ls[0].content.some(m=>m.paint?.kind==="erase")&&ls[1].content.every(m=>m.kind.startsWith("raster-")),"cold exact typed transparent ink"))return;console.warn("SOUL_TRANSPARENT_RECORDS",JSON.stringify(ls));console.warn("SOUL_TRANSPARENT_READ_PASS");Qt.quit();}
 }}
}
