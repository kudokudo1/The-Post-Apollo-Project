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
    SoulWorkspace{id:work;objectName:"soulWidgetFrame";anchors.fill:parent;draft:layout;artboardDraft:document;canvasArchive:archiveOwner;editorOpen:false;artboardOpen:false;helpOpen:false}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(work,n);}
 function check(ok,label){if(!ok){console.error("SOUL_COVERAGE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function key(view,k,mods=Qt.ControlModifier){view.forceActiveFocus();return pointer.keyClick(k,mods,0);}
 function point(view,b,x,y){const p=view.screenAt(b.x+x,b.y+y);return pointer.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}

 function rect(x,y,w,hh){return Array.from({length:hh},(_,i)=>({x:x,y:y+i,w:w}));}
 function sample(a,raw=false){pixels=null;return proof.start(step,a.selectedBoard,raw?[a.selectedLayer(a.selectedBoard)]:a.layerList(a.selectedBoard),100,100,!raw);}
 function rgba(x,y,bytes=pixels){const i=(y*100+x)*4;return bytes?.slice(i,i+4)??[];}
 function decode(s){const chars="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";let out=[];for(let i=0;i<s.length;i+=4){const n=(chars.indexOf(s[i])<<18)|(chars.indexOf(s[i+1])<<12)|((s[i+2]==="="?0:chars.indexOf(s[i+2]))<<6)|(s[i+3]==="="?0:chars.indexOf(s[i+3]));out.push((n>>16)&255);if(s[i+2]!=="=")out.push((n>>8)&255);if(s[i+3]!=="=")out.push(n&255);}return out;}
 function layer(a,id){return a.layerList(a.selectedBoard).find(l=>l.id===id);}


 function request(a){sampleData=null;return proof.start(step,a.selectedBoard,a.layerList(a.selectedBoard),100,100,true);}
 function pixel(x,y){let i=(y*sampleW+x)*4;return Array.from(sampleData.slice(i,i+4));}
 function commit(a,x,color){return a.commitRegion(h.rect(x,10,10,10),{kind:"solid",color:color,opacity:100});}
 function inactive(a,v){return !a.pendingRaster&&!v.rasterJob&&!v.sampleBinding;}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
  if(h.busy)return;if(++h.ticks>250){h.check(false,"timeout "+h.step+" "+document.notice);return;}
  const a=document,d=layout,v=h.get("soulWorkspaceViewport");if(!v)return;
  if(h.step===0){window.requestActivate();v.forceActiveFocus();if(!window.active)return;h.step++;return;}
  if(h.step===1){const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};if(!h.check(a.spawnCanvas(480,360,100,100,meta,"Coverage") ,"new typed canvas"))return;d.setExtent("right-inner",260);d.setPaneExtent(6,600);h.step=101;return;}
  if(h.step===101){const button=h.get("soulPane6SecondLeft");if(!button||!button.visible)return;if(!h.check(h.click(button),"actual coverage menu button"))return;h.step++;return;}
  if(h.step===102){const menu=h.get("soulPane6SecondLeft").coverageMenuPopup,item=h.find(menu.contentItem,"soulNew8BitLayer");if(!h.check(menu.visible&&item&&h.click(item)&&a.selectedLayer(a.selectedBoard).storageType==="coverage8","actual 8-bit menu option"))return;h.artworkId=a.selectedLayer(a.selectedBoard).id;if(!h.check(h.commit(a,10,"#000000"),"black coverage"))return;h.step=2;return;}
  if(h.step===2){if(!h.inactive(a,v))return;if(!h.check(h.commit(a,30,"#808080"),"gray coverage"))return;h.step++;return;}
  if(h.step===3){if(!h.inactive(a,v))return;if(!h.check(h.commit(a,10,"#ffffff"),"white clears"))return;h.step++;return;}
  if(h.step===4){if(!h.inactive(a,v))return;if(!h.check(a.selectedLayer(a.selectedBoard).storageType==="coverage8"&&a.setCoverageTint(h.artworkId,"#ff0000"),"8 bit retained and tint"))return;if(h.request(a))h.step++;return;}
  if(h.step===5){if(!h.sampleData)return;let p=h.pixel(33,13),q=h.pixel(13,13);if(!h.check(q[3]===0&&p[0]>250&&p[1]===0&&p[2]===0&&Math.abs(p[3]-127)<=2,"8 bit exact gray coverage, white clear and red tint: "+p+" / "+q))return;let l=a.selectedLayer(a.selectedBoard);if(!h.check(l.content.filter(m=>m.kind==="raster-patch").every(m=>m.runs.every(r=>r[3]===0&&r[4]===0&&r[5]===0))&&a.undoEdit()&&a.selectedLayer(a.selectedBoard).coverageTint==="#000000"&&a.redoEdit()&&a.selectedLayer(a.selectedBoard).coverageTint==="#ff0000","canonical storage and tint Undo/Redo"))return;
   if(!h.check(h.click(h.get("soulPane6SecondLeft")),"actual second coverage menu"))return;h.step=103;return;}
  if(h.step===103){const menu=h.get("soulPane6SecondLeft").coverageMenuPopup,item=h.find(menu.contentItem,"soulNew1BitLayer");if(!h.check(menu.visible&&item&&h.click(item)&&a.selectedLayer(a.selectedBoard).storageType==="coverage1"&&h.commit(a,50,"#404040"),"actual 1-bit menu option and dark source"))return;h.rasterId=a.selectedLayer(a.selectedBoard).id;h.step=6;return;}
  if(h.step===6){if(!h.inactive(a,v))return;if(!h.check(h.commit(a,70,"#b0b0b0"),"light source"))return;h.step++;return;}
  if(h.step===7){if(!h.inactive(a,v))return;if(!h.check(a.setCoverageTint(h.rasterId,"#0000ff"),"binary tint"))return;if(h.request(a))h.step++;return;}
  if(h.step===8){if(!h.sampleData)return;const p=h.pixel(53,13),q=h.pixel(73,13);let l=a.selectedLayer(a.selectedBoard);if(!h.check(p[2]===255&&p[3]===255&&q[3]===0&&l.storageType==="coverage1"&&l.content.filter(m=>m.kind==="raster-patch").every(m=>m.runs.every(r=>r[6]===255&&r[3]===0&&r[4]===0&&r[5]===0)),"actual binary mask and blue tint: "+p+" / "+q))return;v.centerSelected();v.zoomCenter(2);v.centerSelected();if(!h.check(h.click(h.get("soulPixelBrushButton"))&&d.colorDraft.selectHex("#000000")&&d.setStroke("pixel","thickness",1),"actual Pixel Brush setup"))return;h.step++;return;}
  if(h.step===9){const b=a.selectedBoard;if(!h.check(h.point(v,b,90.5,90.5),"actual Pixel Brush point"))return;h.step++;return;}
  if(h.step===10){if(!h.inactive(a,v))return;if(h.request(a))h.step++;return;}
  if(h.step===11){if(!h.sampleData)return;const p=h.pixel(90,90),q=h.pixel(89,90),r=h.pixel(91,90);if(!h.check(p[2]===255&&p[3]===255&&q[3]===0&&r[3]===0,"single true binary pixel: "+p+" neighbors "+q+" "+r))return;if(!h.check(a.setTimelapseEnabled(true),"explicit local test recorder"))return;const frame=a.timelapseFrame(0);if(!h.check(frame.layers.some(l=>l.storageType==="coverage8"&&l.coverageTint==="#ff0000")&&frame.layers.some(l=>l.storageType==="coverage1"&&l.coverageTint==="#0000ff"),"exact checkpoint tint"))return;h.sampleData=null;if(proof.start(h.step,frame,frame.layers,100,100,true))h.step++;return;}
  if(h.step===12){if(!h.sampleData)return;const p=h.pixel(90,90),r=h.pixel(33,13);if(!h.check(p[2]===255&&p[3]===255&&r[0]>250&&Math.abs(r[3]-127)<=2,"actual timelapse frame shared renderer"))return;console.warn("SOUL_COVERAGE_PASS");Qt.quit();}
 }}
}
