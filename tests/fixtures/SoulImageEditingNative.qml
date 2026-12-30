import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool busy:false
 TestEvent{id:pointer}
 SoulArtboardDraft{id:document}
 SoulLayoutDraft{id:layout}
 SoulCanvasArchiveReader{id:archiveOwner;doc:document}
 Window{
    id:window;visible:true;width:1400;height:900;color:"#14101f"
    SoulWorkspace{id:work;objectName:"soulWidgetFrame";anchors.fill:parent;draft:layout;artboardDraft:document;canvasArchive:archiveOwner;editorOpen:false;artboardOpen:false;helpOpen:false}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(work,n);}
 function check(ok,label){if(!ok){console.error("SOUL_IMAGE_EDIT_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function key(view,k,mods=Qt.ControlModifier){view.forceActiveFocus();return pointer.keyClick(k,mods,0);}
 function point(view,b,x,y){const p=view.screenAt(b.x+x,b.y+y);return pointer.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.busy)return;if(++h.ticks>200){h.check(false,"timeout "+h.step+" "+document.notice);return;}
    const a=document,d=layout,archive=archiveOwner,view=h.get("soulWorkspaceViewport"),sampler=h.get("soulArtworkSampler");
    if(!view||!sampler)return;
    if(h.step===0){window.requestActivate();view.forceActiveFocus();if(!window.active)return;h.step++;return;}
    if(h.step===1){
        if(Quickshell.env("SOUL_IMAGE_EDIT_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
        const receipt=JSON.parse(Quickshell.env("SOUL_IMPORTED_IMAGE"));
        if(!h.check(receipt.ok&&a.importImage(receipt.image,receipt.source,480,360,"Photo"),"actual owner-normalized imported PNG"))return;
        d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.setPaneExtent(2,320);view.centerSelected();
        if(!h.check(h.click(h.get("soulPaneOneSection_4_button_8"))&&view.eyedropperActive,"actual image Eyedropper"))return;h.step++;return;}
    if(h.step===2){h.point(view,a.selectedBoard,50,50);h.step++;return;}
    if(h.step===3){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#ff0000","actual original image red pixel"))return;
        if(!h.check(h.click(h.get("soulPaneOneSection_2_button_4"))&&view.drawingTool==="eraser","actual image Eraser"))return;d.setStroke("1:3","thickness",24);d.setStroke("1:3","opacity",100);h.point(view,a.selectedBoard,50,50);h.step++;return;}
    if(h.step===4){if(!h.check(a.selectedLayer(a.selectedBoard).content.length===2&&a.selectedLayer(a.selectedBoard).content[1].tool==="eraser"&&h.click(h.get("soulPaneOneSection_4_button_8"))&&view.eyedropperActive,"actual erase mark on same image layer"))return;h.point(view,a.selectedBoard,50,50);h.step++;return;}
    if(h.step===5){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedAlpha===0,"actual image erased alpha, not guide paint"))return;h.point(view,a.selectedBoard,70,50);h.step++;return;}
    if(h.step===6){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#ff0000","nearby image red retained"))return;
        if(!h.check(a.beginLasso(80,80)&&a.appendLasso(100,80)&&a.appendLasso(100,100)&&a.appendLasso(80,100)&&a.finishLasso()&&h.key(view,Qt.Key_X),"actual image Cut selection"))return;h.step++;return;}
    if(h.step===7){if(view.sampleBinding)return;if(!h.check(a.selectionClipboard?.rgba[0]===255&&a.selectedLayer(a.selectedBoard).content.length===3&&a.selectedLayer(a.selectedBoard).content[2].kind==="raster-cut","exact actual image clipboard and cut"))return;h.point(view,a.selectedBoard,90,90);h.step++;return;}
    if(h.step===8){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedAlpha===0&&h.key(view,Qt.Key_Z)&&a.selectedLayer(a.selectedBoard).content.length===2&&h.key(view,Qt.Key_K,Qt.NoModifier),"actual image Cut hole, Undo then Move"))return;h.step++;return;}
    if(h.step===9){if(view.sampleBinding)return;if(!h.check(a.transformActive&&a.transformDraft.mode==="move","actual image transform source"))return;
        const b=a.selectedBoard,p=view.screenAt(b.x+90,b.y+90),q=view.screenAt(b.x+190,b.y+90);pointer.mousePress(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(view,q.x,q.y,75,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(view,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;}
    if(h.step===10){if(!h.check(a.transformDraft.dx===100&&h.click(h.get("soulTransformApply"))&&a.selectedLayer(a.selectedBoard).content.length===4,"actual image move applied same layer"))return;h.point(view,a.selectedBoard,190,90);h.step++;return;}
    if(h.step===11){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#ff0000","actual moved red image over original blue"))return;h.point(view,a.selectedBoard,90,90);h.step++;return;}
    if(h.step===12){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedAlpha===0,"actual original image alpha hole"))return;
        if(!h.check(a.clearRegion()&&h.click(h.get("soulPaneOneSection_2_button_7"))&&view.blendActive,"actual image Blend"))return;d.setStroke("1:6","thickness",24);d.setStroke("1:6","opacity",100);
        const b=a.selectedBoard,p=view.screenAt(b.x+25,b.y+50),q=view.screenAt(b.x+55,b.y+50);pointer.mousePress(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(view,q.x,q.y,75,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(view,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;}
    if(h.step===13){if(view.sampleBinding)return;if(!h.check(a.selectedLayer(a.selectedBoard).content.length===6&&h.click(h.get("soulPaneOneSection_4_button_8"))&&view.eyedropperActive,"actual image smudge cut+patch"))return;h.point(view,a.selectedBoard,50,50);h.step++;return;}
    if(h.step===14){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#ff0000"&&d.colorDraft.selectedAlpha>0,"actual image smudge fills formerly transparent area"))return;console.warn("SOUL_IMAGE_EDIT_RECORDS",JSON.stringify(a.layerList(a.selectedBoard)));if(!h.check(archive.saveSelected(false),"save image content edits"))return;h.step++;return;}
    if(h.step===15){if(archive.busy)return;if(!h.check(a.selectedBoard.archiveRef,"saved image edits"))return;h.capture(work,"soul-image-edits",16);return;}
    if(h.step===16){console.warn("SOUL_IMAGE_EDIT_WRITE_PASS");Qt.quit();}
    if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold open image"))return;h.step++;return;}
    if(h.step===21){if(archive.busy)return;const ls=a.layerList(a.selectedBoard);if(!h.check(ls.length===1&&ls[0].content.length===6&&ls[0].content[0].kind==="image"&&a.selectedBoard.assetSources[ls[0].content[0].sha256],"exact cold image and edited layer records"))return;console.warn("SOUL_IMAGE_EDIT_RECORDS",JSON.stringify(ls));view.centerSelected();d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.togglePaneButton(3,7);h.step++;return;}
    if(h.step===22){if(!h.check(view.eyedropperActive,"cold Eyedropper"))return;h.point(view,a.selectedBoard,190,90);h.step++;return;}
    if(h.step===23){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#ff0000","cold moved image red"))return;h.point(view,a.selectedBoard,90,90);h.step++;return;}
    if(h.step===24){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedAlpha===0,"cold original image transparent"))return;console.warn("SOUL_IMAGE_EDIT_READ_PASS");Qt.quit();}
 }}
}
