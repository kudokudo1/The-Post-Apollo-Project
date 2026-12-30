import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property bool busy:false
 TestEvent{id:pointer}
 TestCase{id:mouse;when:false}
 PanelWindow{screen:Quickshell.screens[0];anchors{bottom:true;right:true}
    implicitWidth:70;implicitHeight:70;color:"transparent"
    SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}}
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(window.contentItem,n);}
 function check(ok,label){if(!ok){console.error("SOUL_SPARSE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function point(view,b,x,y){return view.screenAt(b.x+x,b.y+y);}
 function pick(view,b,x,y){const p=point(view,b,x,y);if(!check(p.x>=0&&p.y>=0&&p.x<view.width&&p.y<view.height,"actual point on viewport "+JSON.stringify(p)))return false;return pointer.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);}
 function loop(view,b,x,y,w,h,mods=Qt.NoModifier){
    const points=[[x,y],[x+w,y],[x+w,y+h],[x,y+h],[x,y]].map(v=>point(view,b,v[0],v[1]));
    const p=points[0];pointer.mousePress(view,p.x,p.y,Qt.LeftButton,mods,0);for(let i=1;i<points.length;i++)pointer.mouseMove(view,points[i].x,points[i].y,35,Qt.LeftButton,mods);pointer.mouseRelease(view,p.x,p.y,Qt.LeftButton,mods,0);
 }
 function redRect(a,x,y,w,h){return a.commitRegion(Array.from({length:h},(_,i)=>({x:x,y:y+i,w:w})),{kind:"solid",color:"#ff0000",opacity:100});}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(++h.ticks>620){h.check(false,"timeout "+h.step+" "+window.artboardDraft.notice);return;}
    if(h.step===0){if(dock.buttonItem.alternateArtworkReady&&h.click(dock.buttonItem))h.step++;return;}
    const a=window.artboardDraft,d=window.layoutDraft,view=h.get("soulWorkspaceViewport"),sampler=h.get("soulArtworkSampler"),b=a.selectedBoard;
    if(!view||!sampler)return;
    if(h.step===1){
        window.requestWindowSize("fullscreen");d.setExtent("left-outer",100);d.setExtent("left-inner",180);
        const meta={dpi:300,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ffffff"};
        if(!h.check(a.spawnCanvas(1240,1754,2480,3508,meta,"A4 sparse")&&a.boardWidth(a.selectedBoard)===2480,"actual page"))return;view.centerSelected();
        if(!h.check(h.redRect(a,1000,1600,40,40)&&h.redRect(a,1120,1600,10,10),"actual separated red regions across tile seam"))return;h.step++;return;}
    if(h.step===2){if(!h.check(h.click(h.get("soulPaneOneSection_3_button_1"))&&view.lassoActive,"actual Lasso"))return;h.loop(view,b,1200,1700,60,60);h.step++;return;}
    if(h.step===3){const region=a.activeRegion;if(!h.check(region&&region.width===2480&&region.height===3508&&region.pixels>3300&&region.pixels<3900&&region.bounds.x>1100,"actual absolute page Lasso "+JSON.stringify(region?.bounds)))return;h.loop(view,b,1300,1700,30,30,Qt.ShiftModifier);h.step++;return;}
    if(h.step===4){if(!h.check(a.activeRegion?.pixels>4100&&a.activeRegion.pixels<5000,"Shift-add sparse page selection "+JSON.stringify([a.activeRegion?.pixels,a.activeRegion?.bounds,a.notice])))return;view.deselectRegion();if(!h.check(!a.activeRegion&&h.click(h.get("soulPaneOneSection_3_button_2"))&&view.wandActive,"actual Wand"))return;a.wandTolerance=0;h.step++;return;}
    if(h.step===5){if(!h.check(h.pick(view,b,1010,1610)&&view.regionJob&&sampler.request?.width<=512&&!a.activeRegion,"actual native tiled flood job, no partial selection"))return;h.step++;return;}
    if(h.step===6){if(view.regionJob)return;const region=a.activeRegion;if(!h.check(region?.pixels===1600&&region.bounds.x===1000&&region.bounds.y===1600&&region.bounds.w===40&&region.bounds.h===40,"contiguous crosses tile seam only "+JSON.stringify([a.notice,region?.bounds,region?.pixels])))return;a.wandTolerance=10;h.step++;return;}
    if(h.step===7){if(view.regionJob)return;if(!h.check(a.activeRegion?.pixels===1600,"actual tolerance resample, retained exact shape"))return;a.regionContiguous=false;h.step++;return;}
    if(h.step===8){if(view.regionJob)return;if(!h.check(a.activeRegion?.pixels===1700&&a.activeRegion.bounds.x===1000&&a.activeRegion.bounds.w===130,"global mode includes disconnected same-color island across actual page "+JSON.stringify([a.notice,a.activeRegion?.pixels])))return;view.deselectRegion();if(!h.check(h.click(h.get("soulPaneOneSection_3_button_3"))&&view.bucketActive,"actual Bucket"))return;d.colorDraft.editHsv(1/3,1,1);a.wandTolerance=0;h.step++;return;}
    if(h.step===9){if(!h.check(h.pick(view,b,1010,1610)&&view.regionJob,"actual large flood fill job"))return;h.step++;return;}
    if(h.step===10){if(view.regionJob)return;const marks=a.selectedLayer(a.selectedBoard).content,last=marks[marks.length-1];if(!h.check(marks.length===3&&last.kind==="region-fill"&&last.width===2480&&last.height===3508&&last.runs.length===40&&last.paint.color==="#00ff00","actual bounded page Bucket writes complete sparse mask"))return;if(!h.check(h.click(h.get("soulPaneOneSection_4_button_8"))&&view.eyedropperActive,"actual verify point"))return;h.step++;return;}
    if(h.step===11){h.pick(view,b,1010,1610);h.step++;return;}
    if(h.step===12){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#00ff00","actual filled page pixel"))return;if(!h.check(h.click(h.get("soulPaneOneSection_3_button_2"))&&view.wandActive,"return Wand"))return;h.step++;return;}
    if(h.step===13){if(!h.check(h.pick(view,b,1010,1610)&&view.regionJob,"new global job"))return;view.deselectRegion();if(!h.check(!view.regionJob&&!sampler.busy&&!a.activeRegion,"actual cancellation, no partial or resurrected selection"))return;console.warn("SOUL_SPARSE_NATIVE_PASS");Qt.quit();}
 }}
}
