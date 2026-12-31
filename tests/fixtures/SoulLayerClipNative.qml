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
 function check(ok,label){if(!ok){console.error("SOUL_CLIP_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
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
    if(h.busy)return;if(++h.ticks>240){h.check(false,"timeout "+h.step+" "+document.notice);return;}
    const a=document,d=layout,archive=archiveOwner,view=h.get("soulWorkspaceViewport");if(!view)return;
    if(h.step===0){window.requestActivate();view.forceActiveFocus();if(!window.active)return;h.step++;return;}
    if(h.step===1){
        if(Quickshell.env("SOUL_LAYER_CLIP_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=30;return;}
        const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ffffff"};
        if(!h.check(a.spawnCanvas(480,360,100,100,meta,"Clip layers",null,40,true),"actual transparent artwork over white paper"))return;
        d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.setExtent("right-inner",240);d.setPaneExtent(2,300);d.setPaneExtent(6,600);d.setPaneMode(6,1);view.centerSelected();
        if(!h.check(a.commitRegion(h.rect(65,20,20,30),{kind:"solid",color:"#ffff00",opacity:100})&&a.addLayer()&&a.commitRegion(h.rect(20,20,30,30),{kind:"solid",color:"#ff0000",opacity:100})&&a.setLayerOpacity("layer-2",50)&&a.createFolderForSelectedLayer()&&a.addLayer()&&a.commitRegion(h.rect(35,20,40,30),{kind:"solid",color:"#0000ff",opacity:100}),"actual unrelated lower artwork and isolated folder base/top"))return;h.step++;return;}
    if(h.step===2){const button=h.get("soulPane6LowerButton_1");if(!h.check(button&&button.visible&&button.enabled&&h.click(button)&&button.selected&&h.layer(a,"layer-3").clipBaseId==="layer-2","actual Pane6 first dropdown-row clipping button"))return;
        if(!h.sample(a))return;h.step++;return;}
    if(h.step===3){if(!h.pixels)return;const x=h.rgba(40,30),y=h.rgba(25,30),z=h.rgba(60,30),u=h.rgba(70,30);
        if(!h.check(x[2]>250&&x[3]>=126&&x[3]<=129&&y[0]>250&&y[3]>=126&&y[3]<=129&&z[3]===0&&u[0]>250&&u[1]>250&&u[2]===0&&u[3]===255,"actual clip preserves base alpha, no unrelated lower or paper leak "+JSON.stringify([x,y,z,u])))return;
        if(!h.check(a.addLayer()&&a.commitRegion(h.rect(45,20,35,30),{kind:"solid",color:"#00ff00",opacity:100})&&h.click(h.get("soulPane6LowerButton_1"))&&h.layer(a,"layer-4").clipBaseId==="layer-2","actual chained clipping to root base"))return;
        const content=JSON.stringify(h.layer(a,"layer-4").content);if(!h.check(a.undoStroke()&&!h.layer(a,"layer-4").clipBaseId&&a.redoStroke()&&h.layer(a,"layer-4").clipBaseId==="layer-2"&&JSON.stringify(h.layer(a,"layer-4").content)===content,"actual reversible clip flag, artwork unchanged"))return;
        if(!h.check(a.setFolderOpacity("folder-1",50),"actual group opacity"))return;if(!h.sample(a))return;h.step++;return;}
    if(h.step===4){if(!h.pixels)return;const c=h.rgba(47,30),z=h.rgba(60,30);
        if(!h.check(c[1]>250&&c[0]===0&&c[2]===0&&c[3]>=62&&c[3]<=65&&z[3]===0,"chain silhouette and group opacity applied once "+JSON.stringify([c,z])))return;
        if(!h.check(a.setLayerVisible("layer-2",false),"hide clipping base"))return;if(!h.sample(a))return;h.step++;return;}
    if(h.step===5){if(!h.pixels)return;if(!h.check(h.rgba(47,30)[3]===0&&h.rgba(70,30)[0]===255,"hidden base suppresses entire chain, unrelated stays visible"))return;
        if(!h.check(a.setLayerVisible("layer-2",true)&&a.selectLayer("layer-4"),"restore base and raw source"))return;if(!h.sample(a,true))return;h.step++;return;}
    if(h.step===6){if(!h.pixels)return;if(!h.check(h.rgba(60,30)[1]===255&&h.rgba(60,30)[3]===255,"isolated raw source remains editable, clipping nondestructive"))return;
        if(!h.check(h.click(h.get("soulPaneOneSection_4_button_1"))&&view.selectActive,"actual Select tool"))return;h.point(view,a.selectedBoard,70,30);h.step++;return;}
    if(h.step===7){if(view.sampleBinding||view.hitJob)return;if(!h.check(a.selectedLayer(a.selectedBoard).id==="layer-1","actual visible hit does not select clipped outside pigment"))return;h.point(view,a.selectedBoard,47,30);h.step++;return;}
    if(h.step===8){if(view.sampleBinding||view.hitJob)return;if(!h.check(a.selectedLayer(a.selectedBoard).id==="layer-4","actual visible hit inside clip selects top clipped artwork"))return;
        if(!h.check(a.moveLayerToFolder("layer-2","")&&!a.layerClipResolved(a.selectedBoard,h.layer(a,"layer-3"))&&!a.layerClipResolved(a.selectedBoard,h.layer(a,"layer-4")),"moved base crosses folder boundary, never retargets"))return;if(!h.sample(a))return;h.step++;return;}
    if(h.step===9){if(!h.pixels)return;if(!h.check(h.rgba(60,30)[3]===0&&h.rgba(47,30)[0]>250&&h.rgba(47,30)[3]>=126,"orphan clip suppressed, retained moved base visible"))return;
        if(!h.check(a.undoStroke()&&a.layerClipResolved(a.selectedBoard,h.layer(a,"layer-4"))==="layer-2"&&a.selectLayer("layer-4")&&a.setLayerLocked("layer-4",true)&&!a.toggleLayerClip()&&a.setLayerLocked("layer-4",false),"undo move recovers exact clip, locked clip toggle refuses"))return;
        h.step=90;return;}
    if(h.step===90){if(a.timelapsePending())return;h.step=91;if(!h.check(a.requestTimelapseFrame(a.timelapseFrameCount()-1,record=>{if(!h.check(record?.layers.some(l=>l.id==="layer-4"&&l.clipBaseId==="layer-2"),"timelapse shared actual clip metadata retained"))return;
        h.exportDone=false;h.exportPixels=null;if(!h.check(exporter.start(a.selectedBoard,a.layerList(a.selectedBoard),100,100,null),"actual alpha export capture"))return;h.step=10;}),"read clip disk checkpoint"))return;return;}
    if(h.step===10){if(!h.exportDone)return;const c=h.rgba(47,30,h.exportPixels),z=h.rgba(60,30,h.exportPixels);if(!h.check(c[1]>250&&c[3]>=62&&c[3]<=65&&z[3]===0,"actual alpha export capture exact clipping "+JSON.stringify([c,z])))return;
        a.setTimelapseEnabled(false);console.warn("SOUL_LAYER_CLIP_RECORDS",JSON.stringify({layers:a.layerList(a.selectedBoard),timelapse:a.selectedBoard.timelapse}));if(!h.check(archive.saveSelected(false),"save actual clip and timeline"))return;h.step++;return;}
    if(h.step===11){if(archive.busy)return;if(!h.check(a.selectedBoard.archiveRef,"archive ref"))return;h.capture(work,"soul-layer-clip",12);return;}
    if(h.step===12){console.warn("SOUL_LAYER_CLIP_WRITE_PASS");Qt.quit();}
    if(h.step===30){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold clip open"))return;h.step++;return;}
    if(h.step===31){if(archive.busy)return;if(!h.check(h.layer(a,"layer-3").clipBaseId==="layer-2"&&h.layer(a,"layer-4").clipBaseId==="layer-2"&&a.layerClipResolved(a.selectedBoard,h.layer(a,"layer-4"))==="layer-2","exact cold root clip records"))return;console.warn("SOUL_LAYER_CLIP_RECORDS",JSON.stringify({layers:a.layerList(a.selectedBoard),timelapse:a.selectedBoard.timelapse}));if(!h.sample(a))return;h.step++;return;}
    if(h.step===32){if(!h.pixels)return;if(!h.check(h.rgba(47,30)[1]>250&&h.rgba(47,30)[3]>=62&&h.rgba(47,30)[3]<=65&&h.rgba(60,30)[3]===0,"actual cold clip pixels"))return;console.warn("SOUL_LAYER_CLIP_READ_PASS");Qt.quit();}
 }}
}
