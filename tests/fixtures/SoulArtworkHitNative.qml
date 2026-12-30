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
 function check(ok,label){if(!ok){console.error("SOUL_HIT_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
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
        
        const meta={dpi:300,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ffffff"};
        if(!h.check(a.spawnCanvas(1240,1754,2480,3508,meta,"A4 native select"),"actual A4 page"))return;
        d.setExtent("left-outer",100);d.setExtent("left-inner",180);d.setPaneExtent(2,320);view.centerSelected();
        const runs=Array.from({length:40},(_,i)=>({x:1000,y:1730+i,w:600}));
        if(!h.check(a.commitRegion(runs,{kind:"solid",color:"#ff0000",opacity:100})&&a.setLayerOpacity("layer-1",50),"actual red vector fill with layer opacity"))return;
        if(!h.check(a.addLayer()&&a.commitRegion(runs,{kind:"solid",color:"#0000ff",opacity:100})&&a.beginLasso(1200,1720)&&a.appendLasso(1300,1720)&&a.appendLasso(1300,1780)&&a.appendLasso(1200,1780)&&a.finishLasso()&&a.deleteOutsideSelection()&&a.clearRegion()&&a.selectLayer("layer-1"),"actual sparse active selection"))return;h.step++;return;}
    if(h.step===2){if(!h.check(h.click(h.get("soulPaneOneSection_4_button_1"))&&view.selectActive,"actual Select tool"))return;h.point(view,a.selectedBoard,1250,1750);h.step++;return;}
    if(h.step===3){if(view.hitJob||view.sampleBinding)return;if(!h.check(a.selectedLayer(a.selectedBoard).id==="layer-2","actual topmost visible blue retained by mask"))return;h.point(view,a.selectedBoard,1400,1750);h.step++;return;}
    if(h.step===4){if(view.hitJob||view.sampleBinding)return;if(!h.check(a.selectedLayer(a.selectedBoard).id==="layer-1","actual lower red hit through top alpha-zero mask"))return;if(!h.check(a.setLayerVisible("layer-2",false),"hide top layer"))return;h.point(view,a.selectedBoard,1250,1750);h.step++;return;}
    if(h.step===5){if(view.hitJob||view.sampleBinding)return;if(!h.check(a.selectedLayer(a.selectedBoard).id==="layer-1","hidden top layer not selected"))return;if(!h.check(a.setLayerVisible("layer-2",true)&&a.setLayerOpacity("layer-2",0),"zero-opacity top layer"))return;h.point(view,a.selectedBoard,1250,1750);h.step++;return;}
    if(h.step===6){if(view.hitJob||view.sampleBinding)return;if(!h.check(a.selectedLayer(a.selectedBoard).id==="layer-1","zero opacity ignored"))return;if(!h.check(a.setLayerOpacity("layer-2",100),"restore top layer"))return;h.point(view,a.selectedBoard,1250,1750);
        if(!h.check(view.hitJob&&h.click(h.get("soulPaneOneSection_4_button_8"))&&view.eyedropperActive,"actual in-flight selector cancelled by tool switch"))return;h.step++;return;}
    if(h.step===7){if(!h.check(!view.hitJob&&!view.sampleBinding&&a.selectedLayer(a.selectedBoard).id==="layer-1","cancelled selector cannot select stale layer"))return;h.capture(work,"soul-selection-hit",8);return;}
    if(h.step===8){console.warn("SOUL_HIT_WRITE_PASS");Qt.quit();}
 }}
}
