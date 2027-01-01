import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool busy:false
 property bool inTick:false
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
 function check(ok,label){if(!ok){console.error("SOUL_STAMP_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function key(view,k,mods=Qt.ControlModifier){view.forceActiveFocus();return pointer.keyClick(k,mods,0);}
 function point(view,b,x,y){const p=view.screenAt(b.x+x,b.y+y);return pointer.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.busy||h.inTick)return;h.inTick=true;try{if(++h.ticks>200){h.check(false,"timeout "+h.step+" "+document.notice);return;}
    const a=document,d=layout,archive=archiveOwner,view=h.get("soulWorkspaceViewport"),sampler=h.get("soulArtworkSampler");
    if(!view||!sampler)return;
    if(h.step===0){window.requestActivate();view.forceActiveFocus();if(!window.active)return;h.step++;return;}
    if(h.step===1){
        if(Quickshell.env("SOUL_STAMP_PHASE")==="read"){if(!archive.busy&&archive.refresh())h.step=20;return;}
        const meta={dpi:300,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ffffff"};
        if(!h.check(a.spawnCanvas(1240,1754,2480,3508,meta,"A4 stamp effects"),"actual A4 page"))return;
        d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.setPaneExtent(2,320);view.centerSelected();
        if(!h.check(h.click(h.get("soulPaneOneSection_2_button_6"))&&view.drawingTool==="stamp"&&h.get("soulStampShape")?.visible&&!h.get("soulStamp_stampSpacing")?.visible,"actual Effects tool and P2 contextual controls"))return;
        d.colorDraft.editHsv(0,1,1);d.setStroke("1:5","thickness",20);d.setStroke("1:5","opacity",80);d.stampSpacing=200;d.stampDensity=1;d.stampScatter=0;d.stampShape="star";if(!h.check(h.click(h.get("soulPane2Mode_2")),"actual Sliders mode for stamp"))return;h.step++;return;}
    if(h.step===2){if(d.paneMode(2)===2&&(!h.get("soulStamp_stampSpacing")||!h.get("soulStamp_stampSpacing").visible))return;if(!h.check(d.paneMode(2)===2&&h.get("soulStamp_stampSpacing")?.visible&&!h.get("soulStampShape")?.visible,"actual stamp spacing visible only in Sliders"))return;if(!h.check(h.click(h.get("soulPane2Mode_1")),"restore Tool Group"))return;h.step=21;return;}
    if(h.step===21){if(!h.check(d.paneMode(2)===1&&h.get("soulStampShape")?.visible&&!h.get("soulStamp_stampSpacing")?.visible,"actual remounted Tool Group"))return;const b=a.selectedBoard,p=view.screenAt(b.x+1200,b.y+1750),q=view.screenAt(b.x+1320,b.y+1750);pointer.mousePress(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(view,(p.x+q.x)/2,p.y,50,Qt.LeftButton,Qt.NoModifier);pointer.mouseMove(view,q.x,q.y,50,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(view,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);h.step=3;return;}
    if(h.step===3){const m=a.selectedLayer(a.selectedBoard).content[0];if(!h.check(m?.tool==="stamp"&&m.stamp.shape==="star"&&m.stamp.spacing===200&&m.stamp.seed>0&&a.undoStroke()&&a.redoStroke(),"actual typed repeat-stamp and reversible gesture"))return;
        d.stampShape="ring";d.stampRotation=45;d.stampJitter=0;d.stampFollowPath=true;h.point(view,a.selectedBoard,1200,1790);h.step++;return;}
    if(h.step===4){if(!h.check(a.selectedLayer(a.selectedBoard).content.length===2&&a.selectedLayer(a.selectedBoard).content[1].stamp.shape==="ring"&&h.click(h.get("soulPaneOneSection_4_button_8"))&&view.eyedropperActive,"actual second stamp recipe independent"))return;h.point(view,a.selectedBoard,1200,1750);h.step++;return;}
    if(h.step===5){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#ff0000"&&d.colorDraft.selectedAlpha>0,"actual star center pixel"))return;h.point(view,a.selectedBoard,1220,1750);h.step++;return;}
    if(h.step===6){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedAlpha===0,"actual deliberate spacing transparent gap"))return;h.point(view,a.selectedBoard,1200,1790);h.step++;return;}
    if(h.step===7){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedAlpha===0,"actual ring transparent interior"))return;h.point(view,a.selectedBoard,1208,1790);h.step++;return;}
    if(h.step===8){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#ff0000"&&d.colorDraft.selectedAlpha>0,"actual ring outer ink"))return;console.warn("SOUL_STAMP_RECORDS",JSON.stringify(a.layerList(a.selectedBoard)));if(!h.check(archive.saveSelected(false),"save stamp recipe"))return;h.step++;return;}
    if(h.step===9){if(archive.busy)return;if(!h.check(a.selectedBoard.archiveRef,"saved stamp"))return;h.capture(work,"soul-stamp-effects",10);return;}
    if(h.step===10){console.warn("SOUL_STAMP_WRITE_PASS");Qt.quit();}
    if(h.step===20){if(archive.busy)return;if(!h.check(archive.entries.length===1&&archive.open(archive.entries[0].ref),"cold open"))return;h.step++;return;}
    if(h.step===21){if(archive.busy)return;const ls=a.layerList(a.selectedBoard);if(!h.check(ls.length===1&&ls[0].content.length===2&&ls[0].content[1].stamp.shape==="ring","exact cold typed stamp recipe"))return;console.warn("SOUL_STAMP_RECORDS",JSON.stringify(ls));view.centerSelected();d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.togglePaneButton(3,7);h.step++;return;}
    if(h.step===22){if(!h.check(view.eyedropperActive,"cold Eyedropper"))return;h.point(view,a.selectedBoard,1220,1750);h.step++;return;}
    if(h.step===23){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedAlpha===0,"cold exact gap"))return;h.point(view,a.selectedBoard,1208,1790);h.step++;return;}
    if(h.step===24){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#ff0000"&&d.colorDraft.selectedAlpha>0,"cold exact ring"))return;console.warn("SOUL_STAMP_READ_PASS");Qt.quit();}
 }finally{h.inTick=false;}
 }}
}
