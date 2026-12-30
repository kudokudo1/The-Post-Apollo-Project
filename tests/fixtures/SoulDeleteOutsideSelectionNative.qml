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
 function check(ok,label){if(!ok){console.error("SOUL_KEEP_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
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
        if(Quickshell.env("SOUL_KEEP_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
        const meta={dpi:300,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ffffff"};
        if(!h.check(a.spawnCanvas(1240,1754,2480,3508,meta,"A4 keep selection"),"actual A4 page"))return;
        d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.setPaneExtent(2,320);view.centerSelected();
        const runs=Array.from({length:40},(_,i)=>({x:1000,y:1730+i,w:600}));
        if(!h.check(a.commitRegion(runs,{kind:"solid",color:"#ff0000",opacity:100})&&a.setLayerOpacity("layer-1",50),"actual red vector fill with layer opacity"))return;
        if(!h.check(a.beginLasso(900,1450)&&a.appendLasso(1500,1450)&&a.appendLasso(1500,2050)&&a.appendLasso(900,2050)&&a.finishLasso()&&a.activeRegion.pixels===360000,"actual sparse active selection"))return;h.step++;return;}
    if(h.step===2){if(!h.check(h.key(view,Qt.Key_Delete,Qt.ShiftModifier)&&a.selectedLayer(a.selectedBoard).content.length===2&&a.selectedLayer(a.selectedBoard).content[1].kind==="raster-keep"&&a.activeRegion.bounds.w===600,"actual Shift+Delete large sparse inverse mask"))return;h.step++;return;}
    if(h.step===3){if(!h.check(h.key(view,Qt.Key_Z)&&a.selectedLayer(a.selectedBoard).content.length===1&&h.key(view,Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier)&&a.selectedLayer(a.selectedBoard).content.length===2,"actual Undo/Redo inverse mask"))return;if(!h.check(h.click(h.get("soulPaneOneSection_4_button_8"))&&view.eyedropperActive,"actual Eyedropper"))return;h.step++;return;}
    if(h.step===4){h.point(view,a.selectedBoard,1200,1750);h.step++;return;}
    if(h.step===5){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#ff0000","actual selected artwork retained"))return;h.point(view,a.selectedBoard,1550,1750);h.step++;return;}
    if(h.step===6){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedAlpha===0,"actual outside alpha removed independent of white paper"))return;console.warn("SOUL_KEEP_RECORDS",JSON.stringify(a.layerList(a.selectedBoard)));if(!h.check(archive.saveSelected(false),"save inverse mask"))return;h.step++;return;}
    if(h.step===7){if(archive.busy)return;if(!h.check(a.selectedBoard.archiveRef,"saved inverse mask"))return;h.capture(work,"soul-keep-selection",8);return;}
    if(h.step===8){console.warn("SOUL_KEEP_WRITE_PASS");Qt.quit();}
    if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold open"))return;h.step++;return;}
    if(h.step===21){if(archive.busy)return;const ls=a.layerList(a.selectedBoard);if(!h.check(ls.length===1&&ls[0].content.length===2&&ls[0].content[1].kind==="raster-keep","exact cold keep records"))return;console.warn("SOUL_KEEP_RECORDS",JSON.stringify(ls));view.centerSelected();d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.togglePaneButton(3,7);h.step++;return;}
    if(h.step===22){if(!h.check(view.eyedropperActive,"cold Eyedropper"))return;h.point(view,a.selectedBoard,1200,1750);h.step++;return;}
    if(h.step===23){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#ff0000","cold selected artwork retained"))return;h.point(view,a.selectedBoard,1550,1750);h.step++;return;}
    if(h.step===24){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedAlpha===0,"cold actual outside transparent"))return;console.warn("SOUL_KEEP_READ_PASS");Qt.quit();}
 }}
}
