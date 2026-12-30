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
 property var exportPixels:null
 property bool exportDone:false
 property string layerId:""
 property string caseName:""
 property point finishPoint:Qt.point(0,0)
 property int caseIndex:0
 property string initialPoints:""
 property int seamX:0
 property int seamY:0
 property int sampleW:0
 property int sampleH:0
 property var sampleData:null
 property string expectedOverlap:""
 property string firstMerged:""
 property string secondMerged:""
 property string hiddenId:""
 TestEvent{id:pointer}
 SoulArtboardDraft{id:document}
 SoulLayoutDraft{id:layout}
 SoulCanvasArchiveReader{id:archiveOwner;doc:document}
 Window{
    id:window;visible:true;width:1400;height:900;color:"#14101f"
    SoulArtworkSampler{id:proof;onCompleted:(token,rgba,w,hh)=>{h.sampleData=rgba;h.sampleW=w;h.sampleH=hh;};onRefused:(token,reason)=>h.check(false,reason)}
    SoulCanvasExportCapture{id:exporter;onTileReady:tile=>h.exportPixels=h.decode(tile.rgba);onCompleted:h.exportDone=true;onRefused:reason=>h.check(false,reason)}
    SoulWorkspace{id:work;objectName:"soulWidgetFrame";anchors.fill:parent;draft:layout;artboardDraft:document;canvasArchive:archiveOwner;editorOpen:false;artboardOpen:false;helpOpen:false}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(work,n);}
 function check(ok,label){if(!ok){console.error("SOUL_ERASE_SEAM_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function key(view,k,mods=Qt.ControlModifier){view.forceActiveFocus();return pointer.keyClick(k,mods,0);}
 function point(view,b,x,y){const p=view.screenAt(b.x+x,b.y+y);return pointer.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}

 function rect(x,y,w,hh){return Array.from({length:hh},(_,i)=>({x:x,y:y+i,w:w}));}
 function sample(a,raw=false){pixels=null;return proof.start(step,a.selectedBoard,raw?[a.selectedLayer(a.selectedBoard)]:a.layerList(a.selectedBoard),100,100,!raw);}
 function rgba(x,y,bytes=pixels){const i=(y*100+x)*4;return bytes?.slice(i,i+4)??[];}
 function decode(s){const chars="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";let out=[];for(let i=0;i<s.length;i+=4){const n=(chars.indexOf(s[i])<<18)|(chars.indexOf(s[i+1])<<12)|((s[i+2]==="="?0:chars.indexOf(s[i+2]))<<6)|(s[i+3]==="="?0:chars.indexOf(s[i+3]));out.push((n>>16)&255);if(s[i+2]!=="=")out.push((n>>8)&255);if(s[i+3]!=="=")out.push(n&255);}return out;}
 function layer(a,id){return a.layerList(a.selectedBoard).find(l=>l.id===id);}


 function layerCanvas(){return get("soulArtboardStrokePaint_"+layerId);}
 function grabStage(name,next){const ink=layerCanvas(),host=get("soulArtboardLayer_"+layerId);if(!ink?.paintReady||!host)return false;busy=true;host.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});return true;}
 function touch(view,b,x,y){return view.screenAt(b.x+x,b.y+y);}
 function startCase(view,a,d,mode,size=16){
    const tool=mode==="pixel"?get("soulPixelBrushButton"):get("soulPaneOneSection_2_button_4");
    if(!tool.selected&&!click(tool))return false;
    const key=mode==="pixel"?"pixel":"1:3";d.setStroke(key,"thickness",size);d.setStroke(key,"opacity",100);if(mode==="pixel")d.colorDraft.selectSlot("transparent");
    const b=a.selectedBoard,p=touch(view,b,25.5,30.5+caseIndex*14),q=touch(view,b,65.5,35.5+caseIndex*14);
    const mid=Qt.point((p.x+q.x)/2,(p.y+q.y)/2);pointer.mousePress(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(view,mid.x,mid.y,75,Qt.LeftButton,Qt.NoModifier);pointer.mouseMove(view,q.x,q.y,75,Qt.LeftButton,Qt.NoModifier);finishPoint=q;return true;
 }

 function request(a,x,y,w,hh){sampleData=null;return proof.start(step,a.selectedBoard,[a.selectedLayer(a.selectedBoard)],w,hh,false,x,y);}
 function alpha(x,y){return sampleData?.[(y*sampleW+x)*4+3]??-1;}
 function dragLine(view,a,d,x,y,xx,yy,width=7,opacity=100,release=true){
    busy=true;const tool=get("soulPaneOneSection_2_button_4");if(!tool.selected&&!click(tool)){busy=false;return false;}
    d.setStroke("1:3","thickness",width);d.setStroke("1:3","opacity",opacity);const b=a.selectedBoard,p=touch(view,b,x,y),q=touch(view,b,xx,yy);
    pointer.mousePress(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(view,(p.x+q.x)/2,(p.y+q.y)/2,75,Qt.LeftButton,Qt.NoModifier);pointer.mouseMove(view,q.x,q.y,75,Qt.LeftButton,Qt.NoModifier);finishPoint=q;
    if(!a.pendingStroke){busy=false;return false;}if(release)pointer.mouseRelease(view,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);busy=false;return true;
 }
 Timer{interval:250;repeat:true;running:true;onTriggered:{
   if(h.busy)return;if(++h.ticks>320){h.check(false,"timeout "+h.step+" "+document.notice);return;}
   const a=document,d=layout,view=h.get("soulWorkspaceViewport");if(!view)return;
   if(h.step===0){window.requestActivate();view.forceActiveFocus();if(!window.active)return;h.step++;return;}
   if(h.step===1){const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};if(!h.check(a.spawnCanvas(480,360,700,120,meta,"Raster seams")&&a.addRasterLayer(),"actual wide Raster board"))return;
      d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.setExtent("right-inner",200);d.setPaneExtent(2,300);d.setPaneExtent(6,600);view.centerSelected();view.zoomCenter(1);view.centerSelected();
      if(!h.check(a.commitRegion(h.rect(0,10,350,100),{kind:"solid",color:"#ff0000",opacity:100}),"actual filled red Raster half"))return;h.layerId=a.selectedLayer(a.selectedBoard).id;h.step++;return;}
   if(h.step===2){if(a.pendingRaster||view.rasterJob||view.sampleBinding)return;if(!h.check(a.commitRegion(h.rect(350,10,350,100),{kind:"solid",color:"#0000ff",opacity:100}),"actual filled blue Raster half"))return;h.step++;return;}
   if(h.step===3){if(a.pendingRaster||view.rasterJob||view.sampleBinding)return;if(!h.check(h.dragLine(view,a,d,20.5,55.5,680.5,55.5,7,100,false),"actual full opacity horizontal eraser across raster tile boundary "+JSON.stringify([h.touch(view,a.selectedBoard,20.5,55.5),h.touch(view,a.selectedBoard,680.5,55.5),view.width,view.height,a.notice,view.zoom])))return;
      h.seamY=Math.floor(a.pendingStroke.mark.points[0][1]);h.step++;return;}
   if(h.step===4){h.grabStage("seam-held",5);return;}
   if(h.step===5){pointer.mouseRelease(view,h.finishPoint.x,h.finishPoint.y,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;}
   if(h.step===6){if(a.pendingRaster||view.rasterJob||view.sampleBinding)return;if(!h.grabStage("seam-settled",7))return;}
   if(h.step===7){if(!h.request(a,0,h.seamY-1,512,3))return;h.step++;return;}
   if(h.step===8){if(!h.sampleData)return;let clean=true;for(let x=24;x<512;x++)clean=clean&&h.alpha(x,1)===0;if(!h.check(clean&&h.alpha(1,1)===255,"first actual tile zero residual full center row, outside retained"))return;if(!h.request(a,512,h.seamY-1,188,3))return;h.step++;return;}
   if(h.step===9){if(!h.sampleData)return;let clean=true;for(let x=0;x<166;x++)clean=clean&&h.alpha(x,1)===0;if(!h.check(clean&&h.alpha(187,1)===255,"second tile zero residual center row across actual seam"))return;
      if(!h.check(h.dragLine(view,a,d,512.5,40.5,512.5,70.5,3,100,false),"perpendicular full opacity pass at seam"))return;h.seamX=Math.floor(a.pendingStroke.mark.points[0][0]);pointer.mouseRelease(view,h.finishPoint.x,h.finishPoint.y,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;}
   if(h.step===10){if(a.pendingRaster||view.rasterJob||view.sampleBinding)return;if(!h.request(a,h.seamX-2,35,5,40))return;h.step++;return;}
   if(h.step===11){if(!h.sampleData)return;let clean=true;for(let y=7;y<34;y++)clean=clean&&h.alpha(2,y)===0;if(!h.check(clean,"perpendicular pass exact alpha zero, no stubborn one-pixel seam"))return;
      if(!h.check(a.beginLasso(500,72)&&a.appendLasso(520,72)&&a.appendLasso(520,92)&&a.appendLasso(500,92)&&a.finishLasso()&&h.dragLine(view,a,d,490.5,82.5,530.5,82.5,10,100,false),"selected normal Eraser preview"))return;
      h.seamY=Math.floor(a.pendingStroke.mark.points[0][1]);h.step++;return;}
   if(h.step===12){h.grabStage("selected-seam-held",13);return;}
   if(h.step===13){pointer.mouseRelease(view,h.finishPoint.x,h.finishPoint.y,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;}
   if(h.step===14){if(a.pendingRaster||view.rasterJob||view.sampleBinding)return;if(!h.grabStage("selected-seam-settled",15))return;}
   if(h.step===15){if(!h.request(a,490,h.seamY-1,41,3))return;h.step++;return;}
   if(h.step===16){if(!h.sampleData)return;if(!h.check(h.alpha(5,1)===255&&h.alpha(20,1)===0&&h.alpha(35,1)===255&&a.clearRegion(),"selection parity: no erase outside actual region"))return;
      if(!h.check(h.dragLine(view,a,d,100.5,95.5,100.5,95.5,5,50,false),"partial opacity actual Eraser"))return;let pt=a.pendingStroke.mark.points[0];h.seamX=Math.floor(pt[0]);h.seamY=Math.floor(pt[1]);pointer.mouseRelease(view,h.finishPoint.x,h.finishPoint.y,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;}
   if(h.step===17){if(a.pendingRaster||view.rasterJob||view.sampleBinding)return;if(!h.request(a,h.seamX,h.seamY,1,1))return;h.step++;return;}
   if(h.step===18){if(!h.sampleData)return;if(!h.check(h.alpha(0,0)>=126&&h.alpha(0,0)<=129,"partial opacity intentionally leaves half alpha"))return;
      if(!h.check(h.dragLine(view,a,d,h.seamX+.5,h.seamY+.5,h.seamX+.5,h.seamY+.5,7,100),"same location full opacity cleanup"))return;h.step++;return;}
   if(h.step===19){if(a.pendingRaster||view.rasterJob||view.sampleBinding)return;if(!h.request(a,h.seamX,h.seamY,1,1))return;h.step++;return;}
   if(h.step===20){if(!h.sampleData)return;if(!h.check(h.alpha(0,0)===0&&a.addRasterLayer(),"full opacity cleans previous partial alpha"))return;h.layerId=a.selectedLayer(a.selectedBoard).id;
      const pen=h.get("soulPaneOneSection_2_button_1");if(!h.check(h.click(pen),"actual antialiased Pen"))return;d.colorDraft.selectSlot("primary");d.colorDraft.editHsv(0,1,1);d.setStroke("1:0","thickness",9);d.setStroke("1:0","opacity",80);const b=a.selectedBoard,p=h.touch(view,b,300.5,20.5),q=h.touch(view,b,350.5,45.5);pointer.mousePress(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(view,q.x,q.y,75,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(view,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;}
   if(h.step===21){if(a.pendingRaster||view.rasterJob||view.sampleBinding)return;if(!h.request(a,290,10,71,47))return;h.step++;return;}
   if(h.step===22){if(!h.sampleData)return;let partial=false;for(let i=3;i<h.sampleData.length;i+=4)if(h.sampleData[i]>0&&h.sampleData[i]<255)partial=true;if(!h.check(partial,"actual antialiased translucent Raster edge exists"))return;
      if(!h.check(h.dragLine(view,a,d,300.5,20.5,350.5,45.5,15,100),"full opacity Eraser over old antialiased pixels"))return;h.step++;return;}
   if(h.step===23){if(a.pendingRaster||view.rasterJob||view.sampleBinding)return;if(!h.request(a,290,10,71,47))return;h.step++;return;}
   if(h.step===24){if(!h.sampleData)return;let clean=true;for(let i=3;i<h.sampleData.length;i+=4)clean=clean&&h.sampleData[i]===0;if(!h.check(clean,"all old antialiased edge pixels fully clear"))return;
      const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};if(!h.check(a.spawnCanvas(3000,3000,5000,5000,meta,"Huge bounded preview")&&a.addRasterLayer(),"huge logical artboard no document allocation"))return;h.layerId=a.selectedLayer(a.selectedBoard).id;view.centerSelected();view.zoomCenter(.15);view.centerSelected();
      if(!h.check(a.commitRegion(h.rect(2400,2400,200,200),{kind:"solid",color:"#00ff00",opacity:100}),"actual sparse huge Raster artwork"))return;h.step++;return;}
   if(h.step===25){if(a.pendingRaster||view.rasterJob||view.sampleBinding)return;const host=h.get("soulArtboardLayer_"+h.layerId);if(!h.check(host&&!host.rasterView&&h.dragLine(view,a,d,2430,2500,2570,2500,80,100,false),"fallback huge viewport uses bounded logical eraser geometry"))return;h.step++;return;}
   if(h.step===26){h.grabStage("huge-held",27);return;}
   if(h.step===27){pointer.mouseRelease(view,h.finishPoint.x,h.finishPoint.y,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;}
   if(h.step===28){if(a.pendingRaster||view.rasterJob||view.sampleBinding)return;if(!h.grabStage("huge-settled",29))return;}
   if(h.step===29){if(!h.request(a,2496,2496,8,8))return;h.step++;return;}
   if(h.step===30){if(!h.sampleData)return;let clean=true;for(let i=3;i<h.sampleData.length;i+=4)clean=clean&&h.sampleData[i]===0;if(!h.check(clean,"actual huge fallback logical center clear"))return;console.warn("SOUL_ERASE_SEAM_PASS");Qt.quit();}
 }}
}
