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
 property var capturedStages:({})
 property point finishPoint:Qt.point(0,0)
 property int caseIndex:0
 property string initialPoints:""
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
    SoulArtworkSampler{id:proof;onCompleted:(token,rgba,w,hh)=>h.pixels=rgba;onRefused:(token,reason)=>h.check(false,reason)}
    SoulCanvasExportCapture{id:exporter;onTileReady:tile=>h.exportPixels=h.decode(tile.rgba);onCompleted:h.exportDone=true;onRefused:reason=>h.check(false,reason)}
    SoulWorkspace{id:work;objectName:"soulWidgetFrame";anchors.fill:parent;draft:layout;artboardDraft:document;canvasArchive:archiveOwner;editorOpen:false;artboardOpen:false;helpOpen:false}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(work,n);}
 function check(ok,label){if(!ok){console.error("SOUL_ERASE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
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
 function grabStage(name,next){
    const ink=layerCanvas(),host=get("soulArtboardLayer_"+layerId);
    if(!ink?.paintReady||!host)return false;
    if(!check(!capturedStages[name],"unique capture "+name))return false;
    busy=true;
    if(!host.grabToImage(img=>{
      if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;
      capturedStages=Object.assign({},capturedStages,{[name]:true});
      step=next;busy=false;
    })){busy=false;check(false,"capture request "+name);return false;}
    return true;
 }
 function touch(view,b,x,y){return view.screenAt(b.x+x,b.y+y);}
 function startCase(view,a,d,mode,size=16){
    busy=true;
    const tool=mode==="pixel"?get("soulPixelBrushButton"):get("soulPaneOneSection_2_button_4");
    if(!tool||(!tool.selected&&!click(tool))){busy=false;return false;}
    const key=mode==="pixel"?"pixel":"1:3";d.setStroke(key,"thickness",size);d.setStroke(key,"opacity",100);if(mode==="pixel")d.colorDraft.selectSlot("transparent");
    const b=a.selectedBoard,p=touch(view,b,25.5,30.5+caseIndex*14),q=touch(view,b,65.5,35.5+caseIndex*14);
    const mid=Qt.point((p.x+q.x)/2,(p.y+q.y)/2);pointer.mousePress(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(view,mid.x,mid.y,75,Qt.LeftButton,Qt.NoModifier);pointer.mouseMove(view,q.x,q.y,75,Qt.LeftButton,Qt.NoModifier);finishPoint=q;const held=!!a.pendingStroke;busy=false;return held;
 }
 Timer{interval:250;repeat:true;running:true;onTriggered:{
   if(h.busy)return;if(++h.ticks>240){h.check(false,"timeout "+h.step+" "+document.notice);return;}
   const a=document,d=layout,view=h.get("soulWorkspaceViewport");if(!view)return;
   if(h.step===0){window.requestActivate();view.forceActiveFocus();if(!window.active)return;h.step++;return;}
   if(h.step===1){const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};if(!h.check(a.spawnCanvas(480,360,100,100,meta,"Eraser parity"),"actual board"))return;
      d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.setExtent("right-inner",240);d.setPaneExtent(2,300);d.setPaneExtent(6,600);view.centerSelected();view.zoomCenter(2.6);view.rotateView();view.centerSelected();
      if(!h.check(a.commitRegion(h.rect(5,5,90,90),{kind:"solid",color:"#ff0000",opacity:100}),"actual artwork fill"))return;h.layerId="layer-1";h.caseName="artwork";h.step++;return;}
   if(h.step===2){if(!h.check(h.startCase(view,a,d,"eraser"),"actual Eraser draw"))return;h.step++;return;}
   if(h.step===3){if(!a.pendingStroke)return;h.initialPoints=JSON.stringify(a.pendingStroke.mark.points);h.grabStage(h.caseName+"-held",4);return;}
   if(h.step===4){if(!h.check(h.capturedStages[h.caseName+"-held"],"held capture committed before release"))return;pointer.mouseRelease(view,h.finishPoint.x,h.finishPoint.y,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;}
   if(h.step===5){if(a.pendingStroke||a.pendingRaster||view.rasterJob||view.sampleBinding)return;if(!h.grabStage(h.caseName+"-settled",6))return;}
   if(h.step===6){
       if(h.caseName==="artwork"){if(!h.check(a.addRasterLayer()&&a.commitRegion(h.rect(5,5,90,90),{kind:"solid",color:"#0000ff",opacity:100}),"actual Raster fill"))return;h.layerId="layer-2";h.caseName="raster";h.step=7;return;}
       if(h.caseName==="raster"){h.caseName="pixel1";h.caseIndex=1;h.step=8;return;}
       if(h.caseName==="pixel1"){if(!h.check(a.beginLasso(35,55)&&a.appendLasso(55,55)&&a.appendLasso(55,70)&&a.appendLasso(35,70)&&a.finishLasso(),"actual selection clip for 3px reverse"))return;h.caseName="pixel3";h.caseIndex=2;h.step=8;return;}
       for(const name of ["artwork","raster","pixel1","pixel3"])
           if(!h.check(h.capturedStages[name+"-held"]&&h.capturedStages[name+"-settled"],"complete exact pair "+name))return;
       console.warn("SOUL_ERASE_PARITY_PASS");Qt.quit();return;}
   if(h.step===7){if(a.pendingRaster||view.rasterJob||view.sampleBinding)return;h.caseIndex=0;h.step=8;return;}
   if(h.step===8){if(!h.check(h.startCase(view,a,d,h.caseName==="raster"?"eraser":"pixel",h.caseName==="pixel1"?1:h.caseName==="pixel3"?3:16),"actual Raster reverse tool"))return;h.step=3;return;}
 }}
}
