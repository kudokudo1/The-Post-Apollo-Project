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
 property string artworkId:""
 property string rasterId:""
 property string folderId:""
 property int alphaExpected:0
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
    SoulSkyGuideSettings{id:guideControl;doc:document;width:240;visible:h.step>=16;anchors.right:parent.right;anchors.top:parent.top;z:20}
    SoulWorkspace{id:work;objectName:"soulWidgetFrame";anchors.fill:parent;draft:layout;artboardDraft:document;canvasArchive:archiveOwner;editorOpen:false;artboardOpen:false;helpOpen:false}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(work,n);}
 function check(ok,label){if(!ok){console.error("SOUL_LAYER_OPACITY_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function key(view,k,mods=Qt.ControlModifier){view.forceActiveFocus();return pointer.keyClick(k,mods,0);}
 function point(view,b,x,y){const p=view.screenAt(b.x+x,b.y+y);return pointer.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}

 function rect(x,y,w,hh){return Array.from({length:hh},(_,i)=>({x:x,y:y+i,w:w}));}
 function sample(a,raw=false){pixels=null;return proof.start(step,a.selectedBoard,raw?[a.selectedLayer(a.selectedBoard)]:a.layerList(a.selectedBoard),100,100,!raw);}
 function rgba(x,y,bytes=pixels){const i=(y*100+x)*4;return bytes?.slice(i,i+4)??[];}
 function decode(s){const chars="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";let out=[];for(let i=0;i<s.length;i+=4){const n=(chars.indexOf(s[i])<<18)|(chars.indexOf(s[i+1])<<12)|((s[i+2]==="="?0:chars.indexOf(s[i+2]))<<6)|(s[i+3]==="="?0:chars.indexOf(s[i+3]));out.push((n>>16)&255);if(s[i+2]!=="=")out.push((n>>8)&255);if(s[i+3]!=="=")out.push(n&255);}return out;}
 function layer(a,id){return a.layerList(a.selectedBoard).find(l=>l.id===id);}


 function setMiddle(slider){return pointer.mouseClick(slider,slider.width/2,slider.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function sampleVisible(a){sampleData=null;return proof.start(step,a.selectedBoard,a.layerList(a.selectedBoard),100,100,true);}
 function alphaAt(x,y){return sampleData?.[(y*sampleW+x)*4+3]??-1;}
 function close(v,w){return Math.abs(v-w)<=2;}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
  if(h.busy)return;if(++h.ticks>280){h.check(false,"timeout "+h.step+" "+document.notice);return;}
  const a=document,d=layout,view=h.get("soulWorkspaceViewport"),slider=h.get("soulPane6OpacitySlider");if(!view)return;
  if(h.step===0){window.requestActivate();view.forceActiveFocus();if(!window.active)return;h.step++;return;}
  if(h.step===1){const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};if(!h.check(a.spawnCanvas(480,360,100,100,meta,"Opacity")&&a.setGuideOpacity(37),"actual board"))return;
   d.setExtent("right-inner",260);d.setPaneExtent(6,600);h.artworkId=a.selectedLayer(a.selectedBoard).id;
   if(!h.check(a.commitRegion(h.rect(20,20,30,30),{kind:"solid",color:"#ff0000",opacity:100}),"Artwork mark"))return;h.step++;return;}
  if(!slider)return;
  if(h.step===2){if(a.pendingRaster||view.rasterJob||view.sampleBinding)return;
   if(!h.check(slider.currentValue===100&&h.setMiddle(slider),"native layer slider"))return;h.step++;return;}
  if(h.step===3){const l=a.selectedLayer(a.selectedBoard);if(!h.check(l.opacity>30&&l.opacity<70&&a.selectedBoard.guideOpacity===37&&d.activeStroke.opacity===100,"actual layer opacity independently set"))return;h.alphaExpected=Math.round(l.opacity*2.55);if(h.sampleVisible(a))h.step++;return;}
  if(h.step===4){if(!h.sampleData)return;if(!h.check(h.close(h.alphaAt(30,30),h.alphaExpected)&&h.alphaAt(5,5)===0&&h.alphaAt(80,80)===0,"Artwork exact alpha"))return;
   if(!h.check(a.addRasterLayer()&&a.commitRegion(h.rect(60,60,20,20),{kind:"solid",color:"#0000ff",opacity:50}),"actual raster mark"))return;h.rasterId=a.selectedLayer(a.selectedBoard).id;h.step++;return;}
  if(h.step===5){if(a.pendingRaster||view.rasterJob||view.sampleBinding)return;if(!h.check(h.setMiddle(slider),"Raster pointer"))return;h.step++;return;}
  if(h.step===6){const l=a.selectedLayer(a.selectedBoard);if(!h.check(l.opacity>30&&l.opacity<70&&a.selectedBoard.guideOpacity===37,"raster opacity owner"))return;h.alphaExpected=Math.round(l.opacity*1.275);if(h.sampleVisible(a))h.step++;return;}
  if(h.step===7){if(!h.sampleData)return;if(!h.check(h.close(h.alphaAt(65,65),h.alphaExpected)&&h.alphaAt(5,5)===0,"Raster exact alpha"))return;
   if(!h.check(a.createFolderForSelectedLayer()&&a.selectFolder(a.selectedLayer(a.selectedBoard).folderId),"actual group"))return;h.step++;return;}
  if(h.step===8){const folder=a.selectedFolder(a.selectedBoard);if(!h.check(!!folder&&h.setMiddle(slider),"native folder opacity slider"))return;h.folderId=folder.id;h.step++;return;}
  if(h.step===9){const folder=a.selectedFolder(a.selectedBoard);if(!h.check(folder.opacity>30&&folder.opacity<70&&a.selectedBoard.guideOpacity===37,"independent folder setting"))return;h.alphaExpected=Math.round(h.alphaExpected*folder.opacity/100);if(h.sampleVisible(a))h.step++;return;}
  if(h.step===10){if(!h.sampleData)return;if(!h.check(h.close(h.alphaAt(65,65),h.alphaExpected)&&h.alphaAt(5,5)===0,"group alpha exact"))return;
    if(!h.check(a.addLayer(),"empty layer"))return;h.step++;return;}
  if(h.step===11){if(!h.check(h.setMiddle(slider),"empty slider"))return;h.step++;return;}
  if(h.step===12){if(!h.check(a.selectedLayer(a.selectedBoard).opacity<70&&a.selectedBoard.guideOpacity===37,"empty layer no guide mutation"))return;if(h.sampleVisible(a))h.step++;return;}
  if(h.step===13){if(!h.sampleData)return;if(!h.check(h.alphaAt(5,5)===0&&h.alphaAt(80,80)===0,"transparent cells stay clear"))return;h.step=16;return;}
  if(h.step===16){const density=h.find(guideControl,"soulSkyGuideDensity");if(!h.check(density&&h.setMiddle(density),"actual separate guide density pointer"))return;h.step++;return;}
  if(h.step===17){if(!h.check(a.selectedBoard.guideOpacity!==37&&a.selectedLayer(a.selectedBoard).opacity<70,"separate guide owner"))return;console.warn("SOUL_LAYER_OPACITY_PASS");Qt.quit();}
 }}
}
