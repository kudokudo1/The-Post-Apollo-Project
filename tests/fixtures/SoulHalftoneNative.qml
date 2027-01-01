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
 property var rawBefore:null
 property var toneBefore:null
 property var currentTone:null
 property var tileBefore:null
 property var tileLeft:null
 property string toneId:""
 property point releasedPoint:Qt.point(0,0)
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
 function check(ok,label){if(!ok){console.error("SOUL_HALFTONE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function key(view,k,mods=Qt.ControlModifier){view.forceActiveFocus();return pointer.keyClick(k,mods,0);}
 function point(view,b,x,y){const p=view.screenAt(b.x+x,b.y+y);return pointer.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}

 function rect(x,y,w,hh){return Array.from({length:hh},(_,i)=>({x:x,y:y+i,w:w}));}
 function sample(a,raw=false){pixels=null;return proof.start(step,a.selectedBoard,raw?[a.selectedLayer(a.selectedBoard)]:a.layerList(a.selectedBoard),100,100,!raw);}
 function rgba(x,y,bytes=pixels){const i=(y*100+x)*4;return bytes?.slice(i,i+4)??[];}
 function decode(s){const chars="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";let out=[];for(let i=0;i<s.length;i+=4){const n=(chars.indexOf(s[i])<<18)|(chars.indexOf(s[i+1])<<12)|((s[i+2]==="="?0:chars.indexOf(s[i+2]))<<6)|(s[i+3]==="="?0:chars.indexOf(s[i+3]));out.push((n>>16)&255);if(s[i+2]!=="=")out.push((n>>8)&255);if(s[i+3]!=="=")out.push(n&255);}return out;}
 function layer(a,id){return a.layerList(a.selectedBoard).find(l=>l.id===id);}


 function request(a,raw=false,x=0,y=0,w=100,hh=100,layers=a.layerList(a.selectedBoard)){sampleData=null;return proof.start(step,a.selectedBoard,layers,w,hh,!raw,x,y,raw);}
 function alpha(x,y,bytes=sampleData,w=sampleW){return bytes[(y*w+x)*4+3];}
 function countAlpha(bytes,x,y,w,hh,stride=100){let count=0;for(let j=y;j<y+hh;j++)for(let i=x;i<x+w;i++)if(alpha(i,j,bytes,stride)>0)count++;return count;}
 function same(a,b){return a&&b&&a.length===b.length&&a.every((v,i)=>v===b[i]);}
 function inactive(a,v){return !a.pendingRaster&&!v.rasterJob&&!v.sampleBinding;}
 function snap(name,next){const ink=get("soulArtboardStrokePaint_"+toneId),host=get("soulArtboardLayer_"+toneId);if(!ink?.paintReady||!host)return false;capture(host,name,next);return true;}
 function drag(v,a,x,y,xx,yy){const b=a.selectedBoard,p=v.screenAt(b.x+x,b.y+y),q=v.screenAt(b.x+xx,b.y+yy);busy=true;pointer.mousePress(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(v,(p.x+q.x)/2,(p.y+q.y)/2,60,Qt.LeftButton,Qt.NoModifier);pointer.mouseMove(v,q.x,q.y,60,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(v,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);busy=false;}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
  if(h.busy)return;if(++h.ticks>350){h.check(false,"timeout "+h.step+" "+document.notice);return;}
  const a=document,d=layout,v=h.get("soulWorkspaceViewport");if(!v)return;
  const pane=h.get("soulPane6ModeOne");
  if(h.step===0){window.requestActivate();v.forceActiveFocus();if(!window.active)return;h.step++;return;}
  if(h.step===1){const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};if(!h.check(a.spawnCanvas(480,360,100,100,meta,"Halftone"),"actual board"))return;d.setExtent("right-inner",260);d.setPaneExtent(6,600);h.step++;return;}
  if(h.step===2){const button=h.get("soulNewHalftoneLayer");if(!button?.visible)return;
    if(!h.check(h.click(button)&&a.selectedLayer(a.selectedBoard).storageType==="halftone","actual bottom-row Halftone creation"))return;h.toneId=a.selectedLayer(a.selectedBoard).id;h.step++;return;}
  if(h.step===3){const popup=pane.halftonePopup;if(!popup.visible)return;if(!h.check(h.click(h.find(popup.contentItem,"soulHalftoneCancel")),"actual default recipe dialog cancel"))return;
    if(!h.check(a.commitRegion(h.rect(10,10,35,35),{kind:"solid",color:"#808080",opacity:100}),"actual gray raw coverage"))return;h.step++;return;}
  if(h.step===4){if(!h.inactive(a,v))return;if(!h.check(a.commitRegion(h.rect(55,10,35,35),{kind:"solid",color:"#303030",opacity:100}),"actual dark raw coverage"))return;h.step++;return;}
  if(h.step===5){if(!h.inactive(a,v))return;if(!h.check(a.setCoverageTint(h.toneId,"#ff0000"),"actual nondestructive tint"))return;if(h.request(a,true,0,0,100,100,[a.selectedLayer(a.selectedBoard)]))h.step++;return;}
  if(h.step===6){if(!h.sampleData)return;h.rawBefore=Array.from(h.sampleData);if(!h.check(Math.abs(h.alpha(20,20)-127)<=1&&Math.abs(h.alpha(65,20)-207)<=1&&h.alpha(50,50)===0,"continuous raw alpha, independent of displayed dots"))return;if(h.request(a))h.step++;return;}
  if(h.step===7){if(!h.sampleData)return;h.toneBefore=Array.from(h.sampleData);const gray=h.countAlpha(h.toneBefore,10,10,35,35),dark=h.countAlpha(h.toneBefore,55,10,35,35);
    if(!h.check(gray>0&&gray<1225&&dark>gray&&dark<1225&&h.toneBefore.every((val,i)=>i%4!==3||val===0||val===255),"actual logical darker coverage makes larger red dots "+gray+" "+dark))return;
    const row=h.get("soulLayerEntry_"+h.toneId);if(!h.check(row&&pointer.mouseClick(row,row.width/2,row.height/2,Qt.RightButton,Qt.NoModifier,0),"actual selected row context actions"))return;h.step++;return;}
  if(h.step===8){const menu=h.get("soulLayerActive_"+h.toneId).contextMenu,item=h.find(menu.contentItem,"soulHalftoneLayerSettings");if(!h.check(menu.visible&&item&&h.find(item,"settingsBoardArtwork")&&h.click(item),"actual Halftone Settings menu"))return;h.step++;return;}
  if(h.step===9){const popup=pane.halftonePopup;if(!popup.visible)return;
    const slider=h.find(popup.contentItem,"soulHalftone_spacing"),shape=h.find(popup.contentItem,"soulHalftoneShape_square");if(!h.check(slider&&pointer.mouseClick(slider,slider.width*.55,slider.height/2,Qt.LeftButton,Qt.NoModifier,0)&&h.click(shape)&&popup.value.shape==="square"&&popup.value.spacing>8,"actual spacing and shape controls"))return;
    if(!h.check(h.click(h.find(popup.contentItem,"soulHalftoneApply"))&&a.selectedLayer(a.selectedBoard).halftoneRecipe.shape==="square","actual recipe Apply"))return;h.step++;return;}
  if(h.step===10){if(h.request(a,true,0,0,100,100,[a.selectedLayer(a.selectedBoard)]))h.step++;return;}
  if(h.step===11){if(!h.sampleData)return;if(!h.check(h.same(h.rawBefore,h.sampleData),"recipe edits leave raw coverage byte-identical"))return;if(h.request(a))h.step++;return;}
  if(h.step===12){if(!h.sampleData)return;h.currentTone=Array.from(h.sampleData);if(!h.check(!h.same(h.toneBefore,h.currentTone)&&a.undoEdit()&&a.selectedLayer(a.selectedBoard).halftoneRecipe.shape==="circle"&&a.redoEdit()&&a.selectedLayer(a.selectedBoard).halftoneRecipe.shape==="square","actual dots updated, Undo/Redo settings"))return;
    // A real pointer white Pen removes raw coverage; no opaque white fill.
    v.centerSelected();v.zoomCenter(2);v.centerSelected();if(!h.check(h.click(h.get("soulPaneOneSection_2_button_1"))&&d.colorDraft.selectHex("#ffffff")&&d.setStroke("1:0","thickness",7)&&d.setStroke("1:0","opacity",100),"actual white Pen"))return;h.step++;return;}
  if(h.step===13){h.drag(v,a,15,24,35,24);h.step++;return;}
  if(h.step===14){if(!h.inactive(a,v))return;if(h.request(a,true,0,0,100,100,[a.selectedLayer(a.selectedBoard)]))h.step++;return;}
  if(h.step===15){if(!h.sampleData)return;if(!h.check(h.alpha(25,24)===0&&Math.abs(h.alpha(20,15)-127)<=1,"white erases raw coverage only"))return;if(h.request(a))h.step++;return;}
  if(h.step===16){if(!h.sampleData)return;h.currentTone=Array.from(h.sampleData);if(!h.check(h.alpha(25,24)===0&&a.setTimelapseEnabled(true),"actual clear output and explicit synthetic timelapse"))return;
    h.step=160;return;}
  if(h.step===160){if(a.timelapsePending())return;h.step=161;if(!h.check(a.requestTimelapseFrame(0,frame=>{if(!h.check(frame?.layers.some(l=>l.storageType==="halftone"&&l.halftoneRecipe.shape==="square"&&l.coverageTint==="#ff0000"),"actual timelapse recipe retained"))return;h.sampleData=null;if(proof.start(16,frame,frame.layers,100,100,true))h.step=17;}),"read halftone disk frame"))return;return;}
  if(h.step===17){if(!h.sampleData)return;if(!h.check(h.same(h.currentTone,h.sampleData),"actual timelapse shared raster exact"))return;h.exportPixels=null;h.exportDone=false;if(exporter.start(a.selectedBoard,a.layerList(a.selectedBoard),100,100,null))h.step++;return;}
  if(h.step===18){if(!h.exportDone||!h.exportPixels)return;if(!h.check(h.same(h.currentTone,h.exportPixels),"actual Canvas export RGBA exact"))return;
    if(!h.check(d.colorDraft.selectHex("#606060"),"actual gray Pen ink"))return;v.centerSelected();v.zoomCenter(2.6);v.centerSelected();h.step=180;return;}
  if(h.step===180){const b=a.selectedBoard,p=v.screenAt(b.x+60,b.y+70),q=v.screenAt(b.x+85,b.y+70);h.busy=true;pointer.mousePress(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(v,(p.x+q.x)/2,(p.y+q.y)/2,70,Qt.LeftButton,Qt.NoModifier);pointer.mouseMove(v,q.x,q.y,70,Qt.LeftButton,Qt.NoModifier);h.busy=false;h.releasedPoint=q;if(!h.check(a.pendingStroke,"held real gray Pen"))return;h.step++;return;}
  if(h.step===181){if(h.snap("halftone-held",182))return;}
  if(h.step===182){h.busy=true;pointer.mouseRelease(v,h.releasedPoint.x,h.releasedPoint.y,Qt.LeftButton,Qt.NoModifier,0);h.busy=false;h.step++;return;}
  if(h.step===183){if(!h.inactive(a,v))return;if(h.snap("halftone-settled",184))return;}
  if(h.step===184){if(h.request(a,true,0,0,100,100,[a.selectedLayer(a.selectedBoard)]))h.step++;return;}
  if(h.step===185){if(!h.sampleData)return;if(!h.check(Math.abs(h.alpha(70,70)-159)<=1,"actual gray Pen writes continuous coverage, not dots"))return;
    const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};if(!h.check(a.spawnCanvas(480,360,700,100,meta,"Tone tiles")&&a.addHalftoneLayer()&&a.commitRegion(h.rect(480,20,80,40),{kind:"solid",color:"#606060",opacity:100}),"actual cross-tile Halftone board"))return;h.step=19;return;}
  if(h.step===19){if(!h.inactive(a,v))return;if(h.request(a,false,500,20,24,40))h.step++;return;}
  if(h.step===20){if(!h.sampleData)return;h.tileBefore=Array.from(h.sampleData);if(h.request(a,false,500,20,12,40))h.step++;return;}
  if(h.step===21){if(!h.sampleData)return;h.tileLeft=Array.from(h.sampleData);if(h.request(a,false,512,20,12,40))h.step++;return;}
  if(h.step===22){if(!h.sampleData)return;let merged=[];for(let y=0;y<40;y++)merged=merged.concat(h.tileLeft.slice(y*48,(y+1)*48),Array.from(h.sampleData.slice(y*48,(y+1)*48)));if(!h.check(h.same(merged,h.tileBefore),"actual same logical dots across independent sample tiles at x512"))return;h.busy=true;console.warn("SOUL_HALFTONE_PASS");Qt.quit();}
 }}
}
