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
 property bool inTick:false
 property string pageId:""
 TestEvent{id:pointer}
 TestCase{id:keys;when:false}
 PanelWindow{screen:Quickshell.screens[0];anchors{bottom:true;right:true}
    implicitWidth:70;implicitHeight:70;color:"transparent"
    SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}}
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(window.contentItem,n);}
 function check(ok,label){if(!ok){console.error("SOUL_POINT_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function pick(view,b,x,y){const p=view.screenAt(b.x+x,b.y+y);if(!check(p.x>=0&&p.y>=0&&p.x<view.width&&p.y<view.height,"point on actual viewport "+JSON.stringify(p)))return false;return pointer.mouseClick(view,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);}
 function mark(a,x,y,xx,yy,color){return a.beginStroke(x,y,color,60,100,"pen")&&a.appendStroke(xx,yy)&&a.commitStroke();}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.inTick)return;h.inTick=true;try{
    if(++h.ticks>140){h.check(false,"timeout "+h.step);return;}
    if(h.step===0){if(dock.buttonItem.alternateArtworkReady&&h.click(dock.buttonItem))h.step++;return;}
    const a=window.artboardDraft,d=window.layoutDraft,view=h.get("soulWorkspaceViewport"),sampler=h.get("soulArtworkSampler");
    if(!view||!sampler)return;
    if(h.step===1){
        window.requestWindowSize("fullscreen");d.setExtent("left-outer",100);d.setExtent("left-inner",180);
        const meta={dpi:300,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ffffff"};
        if(!h.check(a.spawnCanvas(1240,1754,2480,3508,meta,"A4 sampler")&&a.boardWidth(a.selectedBoard)===2480&&a.boardHeight(a.selectedBoard)===3508,"actual A4 page"))return;
        h.pageId=a.selectedId;view.centerSelected();
        if(!h.check(h.mark(a,1180,1754,1300,1754,"#804060")&&a.addLayer()&&h.mark(a,1240,1690,1240,1810,"#4090c0")&&a.setLayerBlend(a.selectedLayer(a.selectedBoard).id,"multiply")&&a.addLayer()&&h.mark(a,1950,2900,2050,2900,"#00ff00")&&h.mark(a,2460,3490,2479,3507,"#00ff00"),"actual page artwork / Multiply and remote green"))return;h.step++;return;}
    if(h.step===2){if(!h.check(h.click(h.get("soulPaneOneSection_4_button_8"))&&view.eyedropperActive,"actual Eyedropper tool"))return;h.step++;return;}
    if(h.step===3){if(!h.check(h.pick(view,a.selectedBoard,1240,1754)&&view.sampleBinding?.tile.width===64&&view.sampleBinding?.tile.height===64&&sampler.request?.width===64&&sampler.request?.offsetX>1000,"actual bounded native tile on A4 "+JSON.stringify(view.sampleBinding?.tile)))return;h.step++;return;}
    if(h.step===4){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#202448","actual blended pixel in page center "+d.colorDraft.selectedHex))return;view.zoomCenter(.8);view.rotateView();const b=a.selectedBoard;view.setPan(b.x+2000-view.width/(2*view.zoom),b.y+2900-view.height/(2*view.zoom));h.step++;return;}
    if(h.step===5){if(!h.check(view.viewRotation===30&&h.pick(view,a.selectedBoard,2000,2900)&&sampler.request?.width<=64&&sampler.request?.offsetY>2800,"actual remote rotated/zoomed point and bounded tile"))return;h.step++;return;}
    if(h.step===6){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#00ff00","actual remote green "+d.colorDraft.selectedHex))return;
        if(!h.check(h.pick(view,a.selectedBoard,1950,2800),"actual white-paper blank point"))return;h.step++;return;}
    if(h.step===7){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedAlpha===0,"paper/guide excluded; actual blank artwork transparent"))return;
        for(let i=0;i<11;i++)view.rotateView();const b=a.selectedBoard;view.setPan(b.x+2478-view.width/(2*view.zoom),b.y+3506-view.height/(2*view.zoom));h.step=71;return;}
    if(h.step===71){if(!h.check(view.viewRotation===0&&h.pick(view,a.selectedBoard,2478,3506)&&sampler.request?.offsetX===2416&&sampler.request?.offsetY===3444,"actual board-edge point tile clamps to page"))return;h.step=72;return;}
    if(h.step===72){if(view.sampleBinding)return;if(!h.check(d.colorDraft.selectedHex.toLowerCase()==="#00ff00","actual board-edge green"))return;if(!h.check(d.togglePaneButton(1,1)&&d.setStroke("1:1","thickness",37),"prior pencil and settings"))return;view.forceActiveFocus();h.step=73;return;}
    if(h.step===73){view.forceActiveFocus();if(!h.check(pointer.keyClick(Qt.Key_I,Qt.NoModifier,0),"actual I key delivery"))return;h.step=730;return;}
    if(h.step===730){if(!h.check(view.eyedropperActive&&d.temporaryEyedropper,"I temporary selection"))return;if(h.pick(view,a.selectedBoard,2478,3506))h.step=74;return;}
    if(h.step===74){if(view.sampleBinding)return;if(!h.check(d.paneOneActiveButton==="1:1"&&d.activeStroke.thickness===37&&d.colorDraft.selectedHex.toLowerCase()==="#00ff00","actual sample restores prior pencil"))return;view.forceActiveFocus();h.step++;return;}
    if(h.step===75){view.forceActiveFocus();if(!h.check(pointer.keyClick(Qt.Key_I,Qt.NoModifier,0),"actual second I key delivery"))return;h.step=750;return;}
    if(h.step===750){if(!h.check(d.temporaryEyedropper&&h.click(h.get("soulPaneOneSection_4_button_8")),"actual persistent Eyedropper pointer on temporary mode"))return;h.step=751;return;}
    if(h.step===751){if(!h.check(view.eyedropperActive&&!d.temporaryEyedropper,"click converts temporary to persistent"))return;h.step=76;return;}
    if(h.step===76){if(!h.check(h.pick(view,a.selectedBoard,2478,3506),"persistent native sample"))return;h.step++;return;}
    if(h.step===77){if(view.sampleBinding)return;if(!h.check(view.eyedropperActive&&!d.temporaryEyedropper,"persistent pick stays selected"))return;console.warn("SOUL_POINT_PASS");Qt.quit();}
 }finally{h.inTick=false;}
 }}
}
