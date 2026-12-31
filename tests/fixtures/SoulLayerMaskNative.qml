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
 function check(ok,label){if(!ok){console.error("SOUL_MASK_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function key(view,k,mods=Qt.ControlModifier){view.forceActiveFocus();return pointer.keyClick(k,mods,0);}
 function point(view,b,x,y){const p=view.screenAt(b.x+x,b.y+y);return pointer.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}

 function rect(x,y,w,hh){return Array.from({length:hh},(_,i)=>({x:x,y:y+i,w:w}));}
 function sample(a,raw=false){pixels=null;return proof.start(step,a.selectedBoard,raw?[a.selectedLayer(a.selectedBoard)]:a.layerList(a.selectedBoard),100,100,!raw);}
 function rgba(x,y,bytes=pixels){const i=(y*100+x)*4;return bytes?.slice(i,i+4)??[];}
 function decode(s){const chars="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";let out=[];for(let i=0;i<s.length;i+=4){const n=(chars.indexOf(s[i])<<18)|(chars.indexOf(s[i+1])<<12)|((s[i+2]==="="?0:chars.indexOf(s[i+2]))<<6)|(s[i+3]==="="?0:chars.indexOf(s[i+3]));out.push((n>>16)&255);if(s[i+2]!=="=")out.push((n>>8)&255);if(s[i+3]!=="=")out.push(n&255);}return out;}
 function layer(a,id){return a.layerList(a.selectedBoard).find(l=>l.id===id);}

 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.busy)return;if(++h.ticks>260){h.check(false,"timeout "+h.step+" "+document.notice);return;}
    const a=document,d=layout,archive=archiveOwner,view=h.get("soulWorkspaceViewport");if(!view)return;
    if(h.step===0){window.requestActivate();view.forceActiveFocus();if(!window.active)return;h.step++;return;}
    if(h.step===1){
        if(Quickshell.env("SOUL_LAYER_MASK_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=30;return;}
        const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ffffff"};if(!h.check(a.spawnCanvas(480,360,100,100,meta,"Mask artwork",null,40,true),"actual canvas"))return;
        d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.setExtent("right-inner",240);d.setPaneExtent(2,300);d.setPaneExtent(6,600);d.setPaneMode(6,1);view.centerSelected();
        if(!h.check(a.commitRegion(h.rect(20,20,60,60),{kind:"solid",color:"#ff0000",opacity:100}),"actual base artwork"))return;h.step++;return;}
    if(h.step===2){const button=h.get("soulPane6SecondRight_6");if(!h.check(button&&button.visible&&button.enabled&&h.click(button)&&button.selected&&a.maskEditing&&a.selectedLayer(a.selectedBoard).mask.content.length===0&&h.get("soulMaskEditIndicator").visible,"actual P6 slot6 creates mask and edit target"))return;
        if(!h.check(h.click(h.get("soulPaneOneSection_2_button_1"))&&view.drawingTool==="pen","actual mask Pen"))return;d.setStroke("1:0","thickness",20);d.setStroke("1:0","opacity",100);d.colorDraft.selectSlot("transparent");h.point(view,a.selectedBoard,40.5,40.5);h.step++;return;}
    if(h.step===3){const l=a.selectedLayer(a.selectedBoard);if(!h.check(l.content.length===1&&l.mask.content.length===1&&l.mask.content[0].color==="#000000"&&!l.mask.content[0].erase,"actual mask-only black stroke, artwork untouched"))return;if(!h.sample(a))return;h.step++;return;}
    if(h.step===4){if(!h.pixels)return;const c=h.rgba(40,40),n=h.rgba(65,65);if(!h.check(c[3]===0&&n[0]===255&&n[3]===255,"actual alpha mask hides pigment, no paper leak "+JSON.stringify([c,n])))return;
        d.colorDraft.selectSlot("primary");d.colorDraft.editHsv(0,0,128/255);h.point(view,a.selectedBoard,60.5,40.5);d.colorDraft.editHsv(0,0,1);d.setStroke("1:0","thickness",8);h.point(view,a.selectedBoard,40.5,40.5);h.step++;return;}
    if(h.step===5){if(!h.sample(a))return;h.step++;return;}
    if(h.step===6){if(!h.pixels)return;const gray=h.rgba(60,40),white=h.rgba(40,40),black=h.rgba(46,40);if(!h.check(gray[0]===255&&gray[3]>=126&&gray[3]<=129&&white[3]===255&&black[3]===0,"gray partial alpha and white restores original red without rewriting it "+JSON.stringify([gray,white,black])))return;
        if(!h.check(a.beginLasso(30,55)&&a.appendLasso(35,55)&&a.appendLasso(35,65)&&a.appendLasso(30,65)&&a.finishLasso(),"actual selected mask region"))return;d.colorDraft.selectSlot("transparent");d.setStroke("1:0","thickness",20);h.point(view,a.selectedBoard,35.5,60.5);h.step++;return;}
    if(h.step===7){if(!h.sample(a))return;h.step++;return;}
    if(h.step===8){if(!h.pixels)return;if(!h.check(h.rgba(32,60)[3]===0&&h.rgba(38,60)[3]===255&&a.clearRegion(),"mask brush respects actual selection"))return;
        if(!h.check(h.click(h.get("soulPaneOneSection_2_button_3"))&&view.drawingTool==="brush","actual mask Brush"))return;d.setBrushHardness(4);d.setBrushDensity(25);d.setStroke("1:2","thickness",20);d.setStroke("1:2","opacity",100);h.point(view,a.selectedBoard,60.5,60.5);h.step++;return;}
    if(h.step===9){if(!h.sample(a))return;h.step++;return;}
    if(h.step===10){if(!h.pixels)return;if(!h.check(h.rgba(60,60)[3]>=188&&h.rgba(60,60)[3]<=194&&a.undoStroke()&&a.redoStroke(),"same custom Brush density mask and Undo/Redo"))return;
        if(!h.check(!a.commitRegion(h.rect(65,65,4,4),{kind:"solid",color:"#00ff00",opacity:100})&&a.selectedLayer(a.selectedBoard).content.length===1,"unsupported region fill while mask target refuses artwork mutation"))return;
        if(!h.sample(a,true))return;h.step++;return;}
    if(h.step===11){if(!h.pixels)return;if(!h.check(h.rgba(46,40)[0]===255&&h.rgba(46,40)[3]===255,"raw artwork sample untouched and editable"))return;
        if(!h.check(a.setLayerMaskEnabled("layer-1",false)&&!a.maskEditing,"actual mask disabled independent from artwork"))return;if(!h.sample(a))return;h.step++;return;}
    if(h.step===12){if(!h.pixels)return;if(!h.check(h.rgba(46,40)[3]===255&&a.setLayerMaskEnabled("layer-1",true),"disable restores all artwork, enable retains mask"))return;
        if(!h.check(a.setLayerLocked("layer-1",true)&&!a.toggleLayerMask()&&a.setLayerLocked("layer-1",false),"locked mask refuses edit"))return;
        if(!h.check(a.addLayer()&&a.commitRegion(h.rect(20,20,60,60),{kind:"solid",color:"#0000ff",opacity:100})&&h.click(h.get("soulPane6LowerButton_1")),"actual upper clipped artwork"))return;if(!h.sample(a))return;h.step++;return;}
    if(h.step===13){if(!h.pixels)return;const c=h.rgba(46,40),g=h.rgba(60,40),w=h.rgba(40,40);if(!h.check(c[3]===0&&g[2]===255&&g[3]>=126&&g[3]<=129&&w[2]===255&&w[3]===255,"mask applied before root clipping silhouette "+JSON.stringify([c,g,w])))return;
        if(!h.check(a.addRasterLayer()&&h.click(h.get("soulPaneOneSection_2_button_1")),"actual independent Raster layer"))return;d.colorDraft.selectSlot("primary");d.colorDraft.editHsv(1/3,1,1);d.setStroke("1:0","thickness",12);h.point(view,a.selectedBoard,10.5,10.5);h.step++;return;}
    if(h.step===14){if(view.rasterJob||view.sampleBinding)return;if(!h.check(a.selectedLayer(a.selectedBoard).content.every(m=>m.kind==="raster-patch")&&h.click(h.get("soulPane6SecondRight_6"))&&a.maskEditing&&h.click(h.get("soulPixelBrushButton")),"actual Raster layer gets separate editable mask"))return;
        d.colorDraft.selectSlot("transparent");d.setStroke("pixel","thickness",1);h.point(view,a.selectedBoard,10.5,10.5);h.step++;return;}
    if(h.step===15){const l=a.selectedLayer(a.selectedBoard);if(!h.check(l.mask.content.length===1&&l.mask.content[0].tool==="pixel"&&l.content.every(m=>m.kind==="raster-patch")&&h.click(h.get("soulPane6SecondRight_6"))&&!a.maskEditing,"actual one-pixel mask separate from Raster raw content"))return;if(!h.sample(a))return;h.step++;return;}
    if(h.step===16){if(!h.pixels)return;const px=h.layer(a,"layer-3").mask.content[0].points[0];if(!h.check(h.rgba(px[0],px[1])[3]===0&&h.rgba(px[0]+1,px[1])[1]===255&&h.rgba(px[0]+1,px[1])[3]===255,"actual Raster pixel mask exact one-cell alpha "+JSON.stringify([px,h.rgba(px[0],px[1]),h.rgba(px[0]+1,px[1])])))return;
        h.step=160;return;}
    if(h.step===160){if(a.timelapsePending())return;h.step=161;if(!h.check(a.requestTimelapseFrame(a.timelapseFrameCount()-1,frame=>{if(!h.check(frame?.layers.some(l=>l.id==="layer-1"&&l.mask.content.length>=5)&&frame.layers.some(l=>l.id==="layer-3"&&l.mask.content[0].tool==="pixel"),"timelapse replay retains true masks"))return;
        h.exportDone=false;h.exportPixels=null;if(!h.check(exporter.start(a.selectedBoard,a.layerList(a.selectedBoard),100,100,null),"actual alpha export with masks and clipping"))return;h.step=17;}),"read mask disk checkpoint"))return;return;}
    if(h.step===17){if(!h.exportDone)return;const px=h.layer(a,"layer-3").mask.content[0].points[0];if(!h.check(h.rgba(px[0],px[1],h.exportPixels)[3]===0&&h.rgba(px[0]+1,px[1],h.exportPixels)[3]===255&&h.rgba(46,40,h.exportPixels)[3]===0&&h.rgba(60,40,h.exportPixels)[3]>=126,"actual alpha export uses masks"))return;
        a.setTimelapseEnabled(false);console.warn("SOUL_LAYER_MASK_RECORDS",JSON.stringify({layers:a.layerList(a.selectedBoard),timelapse:a.selectedBoard.timelapse}));if(!h.check(archive.saveSelected(false),"save actual masks"))return;h.step++;return;}
    if(h.step===18){if(archive.busy)return;if(!h.check(a.selectedBoard.archiveRef,"archive ref"))return;h.capture(work,"soul-layer-mask",19);return;}
    if(h.step===19){console.warn("SOUL_LAYER_MASK_WRITE_PASS");Qt.quit();}
    if(h.step===30){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold mask open"))return;h.step++;return;}
    if(h.step===31){if(archive.busy)return;if(!h.check(h.layer(a,"layer-1").mask.content.length>=5&&h.layer(a,"layer-3").mask.content[0].tool==="pixel"&&!a.maskEditing,"exact cold masks without resuming edit target"))return;console.warn("SOUL_LAYER_MASK_RECORDS",JSON.stringify({layers:a.layerList(a.selectedBoard),timelapse:a.selectedBoard.timelapse}));if(!h.sample(a))return;h.step++;return;}
    if(h.step===32){if(!h.pixels)return;const px=h.layer(a,"layer-3").mask.content[0].points[0];if(!h.check(h.rgba(px[0],px[1])[3]===0&&h.rgba(px[0]+1,px[1])[3]===255&&h.rgba(46,40)[3]===0,"actual cold masks pixel exact"))return;console.warn("SOUL_LAYER_MASK_READ_PASS");Qt.quit();}
 }}
}
