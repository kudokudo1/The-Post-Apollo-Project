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
 function check(ok,label){if(!ok){console.error("SOUL_SMUDGE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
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
        if(Quickshell.env("SOUL_SMUDGE_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
        const meta={dpi:300,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ffffff"};
        if(!h.check(a.spawnCanvas(1240,1754,2480,3508,meta,"A4 blend pigment"),"actual A4 page"))return;
        d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.setPaneExtent(2,320);view.centerSelected();
        const red=Array.from({length:40},(_,i)=>({x:1180,y:1730+i,w:40})),green=red.map(q=>({x:1280,y:q.y,w:20}));
        if(!h.check(a.commitRegion(red,{kind:"solid",color:"#ff0000",opacity:50})&&a.commitRegion(green,{kind:"solid",color:"#00ff00",opacity:100}),"actual source pigment with intrinsic half alpha and unrelated green"))return;
        if(!h.check(h.click(h.get("soulPaneOneSection_2_button_7"))&&view.blendActive&&h.get("soulToolGroupThickness"),"actual Blend tool and P2 settings"))return;
        d.setStroke("1:6","thickness",24);d.setStroke("1:6","opacity",100);h.step++;return;}
    if(h.step===2){const b=a.selectedBoard,p=view.screenAt(b.x+1200,b.y+1750),q=view.screenAt(b.x+1240,b.y+1750);pointer.mousePress(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(view,(p.x+q.x)/2,p.y,50,Qt.LeftButton,Qt.NoModifier);if(!h.check(a.pendingBlend?.points.length>=2,"actual held stroke path; artwork unchanged before release"))return;pointer.mouseMove(view,q.x,q.y,50,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(view,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;}
    if(h.step===3){if(view.sampleBinding)return;const l=a.selectedLayer(a.selectedBoard);if(!h.check(l.content.length===4&&l.content[2].kind==="raster-cut"&&l.content[3].kind==="raster-patch"&&l.content[3].runs.some(r=>r[6]>0&&r[6]<255),"actual smudge replaces same layer pigment and alpha atomically"))return;
        if(!h.check(a.undoStroke()&&a.selectedLayer(a.selectedBoard).content.length===2&&a.redoStroke()&&a.selectedLayer(a.selectedBoard).content.length===4,"one actual reversible smudge gesture"))return;
        if(!h.check(h.click(h.get("soulPaneOneSection_4_button_8"))&&view.eyedropperActive,"actual Eyedropper"))return;h.point(view,a.selectedBoard,1223,1750);h.step++;return;}
    if(h.step===4){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#ff0000"&&d.colorDraft.selectedAlpha>0,"actual transported red pigment on formerly transparent pixel"))return;h.point(view,a.selectedBoard,1290,1750);h.step++;return;}
    if(h.step===5){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#00ff00","unrelated green retained exactly"))return;h.point(view,a.selectedBoard,1260,1750);h.step++;return;}
    if(h.step===6){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedAlpha===0,"outside stroke unchanged transparent"))return;console.warn("SOUL_SMUDGE_RECORDS",JSON.stringify(a.layerList(a.selectedBoard)));if(!h.check(archive.saveSelected(false),"save smudge"))return;h.step++;return;}
    if(h.step===7){if(archive.busy)return;if(!h.check(a.selectedBoard.archiveRef,"saved smudge"))return;h.capture(work,"soul-blend-brush",8);return;}
    if(h.step===8){console.warn("SOUL_SMUDGE_WRITE_PASS");Qt.quit();}
    if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold open"))return;h.step++;return;}
    if(h.step===21){if(archive.busy)return;const ls=a.layerList(a.selectedBoard);if(!h.check(ls.length===1&&ls[0].content.length===4&&ls[0].content[3].kind==="raster-patch","exact cold smudge records"))return;console.warn("SOUL_SMUDGE_RECORDS",JSON.stringify(ls));view.centerSelected();d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.togglePaneButton(3,7);h.step++;return;}
    if(h.step===22){if(!h.check(view.eyedropperActive,"cold Eyedropper"))return;h.point(view,a.selectedBoard,1223,1750);h.step++;return;}
    if(h.step===23){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#ff0000"&&d.colorDraft.selectedAlpha>0,"cold transported red"))return;h.point(view,a.selectedBoard,1290,1750);h.step++;return;}
    if(h.step===24){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#00ff00","cold unrelated green"))return;console.warn("SOUL_SMUDGE_READ_PASS");Qt.quit();}
 }}
}
