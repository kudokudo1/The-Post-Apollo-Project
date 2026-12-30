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
 property var baseline:null
 property point strokeEnd:Qt.point(0,0)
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
 function check(ok,label){if(!ok){console.error("SOUL_PROTECT_ALPHA_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function key(view,k,mods=Qt.ControlModifier){view.forceActiveFocus();return pointer.keyClick(k,mods,0);}
 function point(view,b,x,y){const p=view.screenAt(b.x+x,b.y+y);return pointer.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}

 function rect(x,y,w,hh){return Array.from({length:hh},(_,i)=>({x:x,y:y+i,w:w}));}
 function sample(a,raw=false){pixels=null;return proof.start(step,a.selectedBoard,raw?[a.selectedLayer(a.selectedBoard)]:a.layerList(a.selectedBoard),100,100,!raw);}
 function rgba(x,y,bytes=pixels){const i=(y*100+x)*4;return bytes?.slice(i,i+4)??[];}
 function decode(s){const chars="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";let out=[];for(let i=0;i<s.length;i+=4){const n=(chars.indexOf(s[i])<<18)|(chars.indexOf(s[i+1])<<12)|((s[i+2]==="="?0:chars.indexOf(s[i+2]))<<6)|(s[i+3]==="="?0:chars.indexOf(s[i+3]));out.push((n>>16)&255);if(s[i+2]!=="=")out.push((n>>8)&255);if(s[i+3]!=="=")out.push(n&255);}return out;}
 function layer(a,id){return a.layerList(a.selectedBoard).find(l=>l.id===id);}


 function request(a){sampleData=null;return proof.start(step,a.selectedBoard,[a.selectedLayer(a.selectedBoard)],100,100,false);}
 function pixel(x,y,data=sampleData){let i=(y*sampleW+x)*4;return Array.from(data.slice(i,i+4));}
 function unchangedAlpha(data){if(!data||!baseline||data.length!==baseline.length)return false;for(let i=3;i<data.length;i+=4)if(data[i]!==baseline[i])return false;return true;}
 function inactive(a,v){return !a.pendingRaster&&!v.rasterJob&&!v.sampleBinding;}
 function heldGrab(name,next){const layer=get("soulArtboardLayer_"+layerId),ink=get("soulArtboardStrokePaint_"+layerId);if(!layer||!ink?.paintReady)return false;capture(layer,name,next);return true;}
 Timer{interval:200;repeat:true;running:true;onTriggered:{
   if(h.busy)return;if(++h.ticks>300){h.check(false,"timeout "+h.step+" "+document.notice);return;}
   const a=document,d=layout,v=h.get("soulWorkspaceViewport");if(!v)return;
   if(h.step===0){window.requestActivate();v.forceActiveFocus();if(!window.active)return;h.step++;return;}
   if(h.step===1){const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};if(!h.check(a.spawnCanvas(480,360,100,100,meta,"Protect Alpha")&&a.addRasterLayer(),"explicit color raster"))return;d.setExtent("right-inner",260);d.setPaneExtent(6,600);h.layerId=a.selectedLayer(a.selectedBoard).id;
      if(!h.check(a.commitRegion(h.rect(20,20,30,30),{kind:"solid",color:"#ff0000",opacity:50}),"red half alpha"))return;h.step++;return;}
   if(h.step===2){if(!h.inactive(a,v))return;if(!h.check(a.commitRegion(h.rect(55,20,25,30),{kind:"solid",color:"#0000ff",opacity:100}),"blue full alpha"))return;h.step++;return;}
   if(h.step===3){if(!h.inactive(a,v))return;if(!h.check(a.beginStroke(22.25,60.25,"#ff0000",5,100,"pencil")&&a.appendStroke(48.75,64.25)&&a.commitStroke(),"actual anti-aliased logical Raster pencil edge"))return;h.step=31;return;}
   if(h.step===31){if(!h.inactive(a,v))return;if(h.request(a))h.step=4;return;}
   if(h.step===4){if(!h.sampleData)return;h.baseline=Array.from(h.sampleData);if(!h.check((h.pixel(35,35)[3]===127||h.pixel(35,35)[3]===128)&&h.baseline.some((v,i)=>i%4===3&&v>0&&v<127),"actual half alpha and anti-aliased witness"))return;
      const button=h.get("soulPane6LowerButton_2");if(!h.check(button&&button.visible&&h.click(button)&&a.selectedLayer(a.selectedBoard).protectAlpha===true,"actual Protect Alpha button adjacent Clip"))return;
      if(!h.check(!a.beginStroke(35,35,"#000000",7,100,"eraser")&&!a.commitRegion(h.rect(20,20,30,30),{kind:"erase",opacity:100}),"protected eraser and bucket removal refused"))return;
      v.centerSelected();v.zoomCenter(2.6);v.centerSelected();
      if(!h.check(h.click(h.get("soulPaneOneSection_2_button_1"))&&d.colorDraft.selectHex("#00ff00")&&d.setStroke("1:0","thickness",8)&&d.setStroke("1:0","opacity",100),"actual Pen green"))return;h.step++;return;}
   if(h.step===5){const b=a.selectedBoard,p=v.screenAt(b.x+5,b.y+35),q=v.screenAt(b.x+95,b.y+35);h.busy=true;pointer.mousePress(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(v,(p.x+q.x)/2,(p.y+q.y)/2,60,Qt.LeftButton,Qt.NoModifier);pointer.mouseMove(v,q.x,q.y,60,Qt.LeftButton,Qt.NoModifier);h.busy=false;h.strokeEnd=q;if(!h.check(a.pendingStroke?.mark.protectAlpha===true,"native held protected mark"))return;h.step++;return;}
   if(h.step===6){if(h.heldGrab("protected-held",7))return;}
   if(h.step===7){h.busy=true;pointer.mouseRelease(v,h.strokeEnd.x,h.strokeEnd.y,Qt.LeftButton,Qt.NoModifier,0);h.busy=false;h.step++;return;}
   if(h.step===8){if(!h.inactive(a,v))return;if(h.heldGrab("protected-settled",9))return;}
   if(h.step===9){if(h.request(a))h.step++;return;}
   if(h.step===10){if(!h.sampleData)return;const p=h.pixel(35,35),q=h.pixel(65,35),r=h.pixel(5,35);if(!h.check(h.unchangedAlpha(h.sampleData)&&p[1]>250&&q[1]>250&&r[3]===0,"actual recolor only existing antialiased/partial and opaque coverage "+p+" "+q+" "+r))return;
      if(!h.check(a.commitRegion(h.rect(0,0,100,100),{kind:"solid",color:"#ff00ff",opacity:100}),"actual protected bucket whole region"))return;h.step++;return;}
   if(h.step===11){if(!h.inactive(a,v))return;if(h.request(a))h.step++;return;}
   if(h.step===12){if(!h.sampleData)return;const p=h.pixel(35,35);if(!h.check(h.unchangedAlpha(h.sampleData)&&p[0]>250&&p[2]>250,"protected fill exact alpha"))return;
      if(!h.check(a.beginGradient(10,30,{hex:"#ffffff",alpha:255},{hex:"#000000",alpha:255},100)&&a.appendGradient(90,30)&&a.finishGradient(),"protected gradient"))return;h.step++;return;}
   if(h.step===13){if(!h.inactive(a,v))return;if(h.request(a))h.step++;return;}
   if(h.step===14){if(!h.sampleData)return;if(!h.check(h.unchangedAlpha(h.sampleData)&&h.pixel(35,35)[0]>h.pixel(65,35)[0],"protected gradient recolor"))return;
      const button=h.get("soulPane6LowerButton_2");if(!h.check(h.click(button)&&!a.selectedLayer(a.selectedBoard).protectAlpha&&a.undoEdit()&&a.selectedLayer(a.selectedBoard).protectAlpha&&a.redoEdit()&&!a.selectedLayer(a.selectedBoard).protectAlpha,"actual toggle with Undo/Redo"))return;
      if(!h.check(a.toggleProtectAlpha()&&a.selectLayer("layer-1")&&a.commitRegion(h.rect(20,20,20,30),{kind:"solid",color:"#ffffff",opacity:100})&&a.selectLayer(h.layerId)&&a.createFolderForSelectedLayer(),"actual lower artwork and group"))return;
      const folder=a.selectedLayer(a.selectedBoard).folderId;if(!h.check(a.moveLayerToFolder("layer-1",folder)&&a.setFolderOpacity(folder,50)&&a.toggleLayerClip()&&a.toggleLayerMask()&&a.maskEditing,"actual group clipping and independent mask"))return;
      if(!h.check(a.beginStroke(30,35,"#000000",5,100,"pen")&&a.commitStroke()&&a.leaveLayerMask(),"mask painting independently allowed while alpha protected"))return;
      if(!h.check(a.commitRegion(h.rect(0,0,100,100),{kind:"solid",color:"#ffff00",opacity:100}),"protected bucket on clipped masked layer"))return;h.step++;return;}
   if(h.step===15){if(!h.inactive(a,v))return;if(h.request(a))h.step++;return;}
   if(h.step===16){if(!h.sampleData)return;if(!h.check(h.unchangedAlpha(h.sampleData)&&h.pixel(65,35)[0]>250&&h.pixel(65,35)[1]>250,"raw alpha protected beneath mask and group"))return;h.sampleData=null;if(proof.start(h.step,a.selectedBoard,a.layerList(a.selectedBoard),100,100,true))h.step++;return;}
   if(h.step===17){if(!h.sampleData)return;const p=h.pixel(65,35),q=h.pixel(25,35);if(!h.check(p[3]===0&&q[3]===127||p[3]===0&&q[3]===128,"clipped masked group actual composed alpha "+p+" "+q))return;if(!h.check(a.addVectorLayer()&&!a.canProtectAlpha()&&!a.toggleProtectAlpha()&&a.addCoverageLayer(8)&&!a.canProtectAlpha(),"Vector and 8-bit refused"))return;h.busy=true;console.warn("SOUL_PROTECT_ALPHA_PASS");Qt.quit();}
 }}
}
