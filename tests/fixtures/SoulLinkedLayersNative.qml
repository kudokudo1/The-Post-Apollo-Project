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
 property string linkToken:""
 property var vectorBefore:null
 property var rasterBefore:null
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
 function check(ok,label){if(!ok){console.error("SOUL_LINK_LAYERS_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function key(view,k,mods=Qt.ControlModifier){view.forceActiveFocus();return pointer.keyClick(k,mods,0);}
 function point(view,b,x,y){const p=view.screenAt(b.x+x,b.y+y);return pointer.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}

 function rect(x,y,w,hh){return Array.from({length:hh},(_,i)=>({x:x,y:y+i,w:w}));}
 function rgba(x,y,bytes=pixels){const i=(y*100+x)*4;return bytes?.slice(i,i+4)??[];}
 function decode(s){const chars="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";let out=[];for(let i=0;i<s.length;i+=4){const n=(chars.indexOf(s[i])<<18)|(chars.indexOf(s[i+1])<<12)|((s[i+2]==="="?0:chars.indexOf(s[i+2]))<<6)|(s[i+3]==="="?0:chars.indexOf(s[i+3]));out.push((n>>16)&255);if(s[i+2]!=="=")out.push((n>>8)&255);if(s[i+3]!=="=")out.push(n&255);}return out;}
 function layer(a,id){return a.layerList(a.selectedBoard).find(l=>l.id===id);}


 function sample(a,preview=false){sampleData=null;return proof.start(step,a.selectedBoard,preview?a.transformLayers(a.selectedBoard):a.layerList(a.selectedBoard),100,100,true);}
 function pixel(x,y){let i=(y*sampleW+x)*4;return Array.from(sampleData.slice(i,i+4));}
 function inactive(a,v){return !a.pendingRaster&&!v.rasterJob&&!v.sampleBinding;}
 function drag(v,a,x,y,xx,yy){const b=a.selectedBoard,p=v.screenAt(b.x+x,b.y+y),q=v.screenAt(b.x+xx,b.y+yy);busy=true;pointer.mousePress(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(v,(p.x+q.x)/2,(p.y+q.y)/2,80,Qt.LeftButton,Qt.NoModifier);pointer.mouseMove(v,q.x,q.y,80,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(v,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);busy=false;}
 Timer{interval:200;repeat:true;running:true;onTriggered:{
  if(h.busy)return;if(++h.ticks>300){h.check(false,"timeout "+h.step+" "+document.notice);return;}
  const a=document,d=layout,v=h.get("soulWorkspaceViewport");if(!v)return;
  if(h.step===0){window.requestActivate();v.forceActiveFocus();if(!window.active)return;h.step++;return;}
  if(h.step===1){const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};if(!h.check(a.spawnCanvas(480,360,100,100,meta,"Linked Layers")&&a.addVectorLayer(),"actual Vector layer"))return;
     d.setExtent("right-inner",260);d.setPaneExtent(6,600);h.artworkId=a.selectedLayer(a.selectedBoard).id;
     if(!h.check(a.beginStroke(20,20,"#0000ff",5,100,"pen")&&a.appendStroke(30,20)&&a.commitStroke()&&a.addRasterLayer(),"editable vector stroke and Raster layer"))return;
     h.rasterId=a.selectedLayer(a.selectedBoard).id;if(!h.check(a.commitRegion(h.rect(55,55,10,10),{kind:"solid",color:"#ff0000",opacity:100}),"actual Raster red rectangle"))return;h.step++;return;}
  if(h.step===2){if(!h.inactive(a,v))return;const row=h.get("soulLayerName_"+h.artworkId),button=h.get("soulPane6LowerButton_3");if(!row||!button?.visible)return;
    if(!h.check(pointer.mouseClick(row,row.width/2,row.height/2,Qt.LeftButton,Qt.ShiftModifier,0)&&a.mergeSelectionIds.includes(h.artworkId)&&a.mergeSelectionIds.includes(h.rasterId),"actual Shift multiple selection"))return;
    if(!h.check(h.click(button)&&a.linkedLayerCount===2&&a.selectedLayer(a.selectedBoard).linkGroupId,"actual top Link action"))return;h.linkToken=a.selectedLayer(a.selectedBoard).linkGroupId;
    h.vectorBefore=JSON.stringify(h.layer(a,h.artworkId).content);
    if(!h.check(a.commitRegion(h.rect(70,20,5,5),{kind:"solid",color:"#00ff00",opacity:100}),"independent active Raster paint"))return;h.step++;return;}
  if(h.step===3){if(!h.inactive(a,v))return;if(!h.check(JSON.stringify(h.layer(a,h.artworkId).content)===h.vectorBefore&&h.layer(a,h.artworkId).linkGroupId===h.linkToken,"link never broadcasts paint"))return;
    h.rasterBefore=JSON.stringify(h.layer(a,h.rasterId).content);v.centerSelected();v.zoomCenter(2);v.centerSelected();
    if(!h.check(h.key(v,Qt.Key_K,Qt.NoModifier)&&a.transformDraft?.linked,"actual Move shortcut opens linked group"))return;h.step++;return;}
  if(h.step===4){h.drag(v,a,25,25,35,40);if(!h.check(a.transformDraft?.dx===10&&a.transformDraft.dy===15&&a.transformDraft.marks.length===2&&JSON.stringify(h.layer(a,h.artworkId).content)===h.vectorBefore,"actual pointer linked preview, no mutation"))return;if(h.sample(a,true))h.step++;return;}
  if(h.step===5){if(!h.sampleData)return;const blue=h.pixel(35,35),red=h.pixel(70,75),old=h.pixel(25,20),green=h.pixel(82,37);if(!h.check(blue[2]===255&&red[0]===255&&green[1]===255&&old[3]===0,"actual preview both layer pixels "+blue+" "+red+" "+green+" "+old))return;
    if(!h.check(h.key(v,Qt.Key_Return,Qt.NoModifier)&&!a.transformDraft&&h.layer(a,h.artworkId).storageType==="vector"&&h.layer(a,h.rasterId).storageType==="raster"&&h.layer(a,h.artworkId).content[0].kind==="stroke","actual Enter atomic commit retains Vector/Raster"))return;if(h.sample(a))h.step++;return;}
  if(h.step===6){if(!h.sampleData)return;if(!h.check(h.pixel(35,35)[2]===255&&h.pixel(70,75)[0]===255&&h.pixel(25,20)[3]===0&&a.undoEdit()&&JSON.stringify(h.layer(a,h.artworkId).content)===h.vectorBefore&&JSON.stringify(h.layer(a,h.rasterId).content)===h.rasterBefore&&a.redoEdit(),"actual commit and atomic Undo/Redo"))return;
    if(!h.check(!v.scaleRotateSelection()&&!a.transformDraft&&a.setLayerLocked(h.artworkId,true)&&!v.moveSelection()&&a.setLayerLocked(h.artworkId,false),"unsupported scale and locked member refuse"))return;
    if(!h.check(a.setLayerVisible(h.artworkId,false)&&!v.moveSelection()&&a.setLayerVisible(h.artworkId,true),"hidden member refuses move"))return;
    if(!h.check(a.deleteLayer(h.artworkId,true)&&a.linkedLayerCount===1&&!a.layerLinked(a.selectedBoard,a.selectedLayer(a.selectedBoard))&&a.undoEdit()&&a.linkedLayerCount===2,"deletion no active orphan; Undo restores exact group"))return;
    if(!h.check(h.click(h.get("soulPane6LowerButton_3"))&&!a.layerLinked(a.selectedBoard,a.selectedLayer(a.selectedBoard))&&a.undoEdit()&&a.linkedLayerCount===2,"actual unlink and Undo"))return;
    const snap=a.exportSnapshot(a.selectedId);if(!h.check(snap.nextLinkGroupId===2&&snap.layers.filter(l=>l.linkGroupId===h.linkToken).length===2,"exact durable link snapshot"))return;const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};if(!h.check(a.spawnCanvas(480,360,100,100,meta,"Linked Group")&&a.addRasterLayer(),"actual second linked group board"))return;h.artworkId=a.selectedLayer(a.selectedBoard).id;if(!h.check(a.commitRegion(h.rect(20,20,30,30),{kind:"solid",color:"#ff0000",opacity:100}),"actual clipping base"))return;h.step=10;return;}
  if(h.step===10){if(!h.inactive(a,v))return;if(!h.check(a.addRasterLayer()&&a.commitRegion(h.rect(30,25,30,30),{kind:"solid",color:"#00ff00",opacity:100}),"actual upper clipped layer"))return;h.rasterId=a.selectedLayer(a.selectedBoard).id;h.step++;return;}
  if(h.step===11){if(!h.inactive(a,v))return;
    if(!h.check(a.createFolderForSelectedLayer(),"actual isolated group"))return;const folder=a.selectedLayer(a.selectedBoard).folderId;
    if(!h.check(a.moveLayerToFolder(h.artworkId,folder)&&a.setFolderOpacity(folder,50)&&a.toggleLayerClip()&&a.toggleLayerMask()&&a.beginStroke(35,35,"#000000",6,100,"pen")&&a.commitStroke()&&a.leaveLayerMask(),"actual clip plus layer mask"))return;
    if(!h.check(a.addLayerToSelection(h.artworkId)&&h.click(h.get("soulPane6LowerButton_3"))&&a.linkedLayerCount===2,"link clipped group members"))return;if(h.sample(a))h.step++;return;}
  if(h.step===12){if(!h.sampleData)return;const red=h.pixel(35,35),green=h.pixel(45,35),blank=h.pixel(55,35);if(!h.check(red[0]===255&&red[3]>=127&&red[3]<=128&&green[1]===255&&blank[3]===0,"actual source masked clipped group "+red+" "+green+" "+blank))return;
    v.centerSelected();v.zoomCenter(2);v.centerSelected();if(!h.check(h.key(v,Qt.Key_K,Qt.NoModifier)&&a.transformDraft?.linked,"actual linked group Move"))return;h.step++;return;}
  if(h.step===13){h.drag(v,a,25,25,35,35);if(!h.check(a.transformDraft.dx===10&&a.transformDraft.dy===10,"actual group pointer move"))return;if(h.sample(a,true))h.step++;return;}
  if(h.step===14){if(!h.sampleData)return;const red=h.pixel(45,45),green=h.pixel(55,45),blank=h.pixel(65,45);if(!h.check(red[0]===255&&red[3]>=127&&red[3]<=128&&green[1]===255&&blank[3]===0&&h.pixel(20,20)[3]===0,"actual moved mask/clip group pixels "+red+" "+green+" "+blank))return;
    if(!h.check(h.key(v,Qt.Key_Return,Qt.NoModifier)&&h.layer(a,h.rasterId).clipBaseId===h.artworkId&&h.layer(a,h.rasterId).mask.content[0].points[0][0]===45&&a.folders(a.selectedBoard)[0].opacity===50,"group/clip/mask identity and opacity intact"))return;
    if(!h.check(a.addLayer()&&a.toggleLayerClip()&&a.selectLayer(h.rasterId)&&!v.moveSelection(),"external clipped dependent must join group before move"))return;
    h.busy=true;console.warn("SOUL_LINK_LAYERS_PASS");Qt.quit();}
 }}
}
