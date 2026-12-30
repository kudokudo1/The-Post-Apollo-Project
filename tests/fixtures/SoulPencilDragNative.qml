import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
ShellRoot {
 id:h
 property int step:0
 property int ticks:0
 property int waitUntil:0
 property point prior:Qt.point(0,0)
 TestEvent{id:pointer}
 PanelWindow{screen:Quickshell.screens[0];anchors{bottom:true;right:true} implicitWidth:70;implicitHeight:70;color:"transparent"
   SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}}
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const a=find(c,n);if(a)return a;}return null;}
 function get(n){return find(window.contentItem,n);}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function check(ok,msg){if(!ok){console.error("SOUL_DRAW_FAIL",msg);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function drag(v,delta){const x=v.width/2,y=v.height/2;if(Quickshell.env("PA_POINTER_EXTERNAL")==="1"){const q=v.mapToGlobal(x,y);h.waitUntil=h.ticks+15;console.info("SOUL_PHYSICAL_READY",JSON.stringify({step:h.step,x:q.x+window.outputWidth-window.panelWidth-window.rightOffset,y:q.y+window.outputHeight-window.panelHeight-window.bottomOffset,delta:delta}));return;}pointer.mousePress(v,x,y,Qt.LeftButton,Qt.NoModifier,20);
    pointer.mouseMove(v,x+delta,y+delta*.2,30,Qt.LeftButton,Qt.NoModifier);pointer.mouseMove(v,x+delta*1.5,y+delta*.3,30,Qt.LeftButton,Qt.NoModifier);
    pointer.mouseRelease(v,x+delta*1.5,y+delta*.3,Qt.LeftButton,Qt.NoModifier,20);}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
   if(++h.ticks>180){h.check(false,"timeout "+h.step);return;}
   if(h.step===0){if(dock.buttonItem.alternateArtworkReady&&h.click(dock.buttonItem))h.step++;return;}
   const v=h.get("soulWorkspaceViewport"),d=window.artboardDraft,l=window.layoutDraft;
   if(!v)return;
   if(h.step===1){d.setDocumentExtent("width",8000);d.setDocumentExtent("height",8000);d.resizeSelected(1600);d.move(d.selectedId,3000,3000);v.zoomCenter(1);v.centerSelected();l.colorDraft.editHsv(0,1,1);h.step++;return;}
   if(h.step===2){if(!h.check(v.drawingTool==="pencil"&&h.click(h.get("soulPaneOneSection_2_button_1"))&&v.drawingTool==="pen"&&h.click(h.get("soulPaneOneSection_2_button_2"))&&v.drawingTool==="pencil","Pencil default and actual pointer selection"))return;h.prior=Qt.point(d.cameraX,d.cameraY);h.drag(v,65);h.step++;return;}
   if(h.step===3){if(Quickshell.env("PA_POINTER_EXTERNAL")==="1"&&h.ticks<h.waitUntil)return;const m=d.selectedLayer(d.selectedBoard).content;console.info("SOUL_DRAW_NORMAL",JSON.stringify(m),d.cameraX,d.cameraY,h.prior);
   if(!h.check(m.length===1&&m[0].points.length>=2&&Math.hypot(d.cameraX-h.prior.x,d.cameraY-h.prior.y)<1,"normal drawing not pan"))return;v.rotateView();h.step++;return;}
   if(h.step===4){h.prior=Qt.point(d.cameraX,d.cameraY);h.drag(v,-65);h.step++;return;}
   if(h.step===5){if(Quickshell.env("PA_POINTER_EXTERNAL")==="1"&&h.ticks<h.waitUntil)return;const m=d.selectedLayer(d.selectedBoard).content;console.info("SOUL_DRAW_ROTATED",JSON.stringify(m),d.cameraX,d.cameraY,h.prior);
   if(!h.check(m.length===2&&m[1].points.length>=2&&Math.hypot(d.cameraX-h.prior.x,d.cameraY-h.prior.y)<1,"rotated drawing not pan"))return;if(!h.check(h.click(h.get("soulPaneOneSection_4_button_7"))&&v.handActive,"actual Hand selection"))return;h.step++;return;}
   if(h.step===6){h.prior=Qt.point(d.cameraX,d.cameraY);h.drag(v,65);h.step++;return;}
   if(h.step===7){if(h.ticks<h.waitUntil)return;const m=d.selectedLayer(d.selectedBoard).content;if(!h.check(m.length===2&&Math.hypot(d.cameraX-h.prior.x,d.cameraY-h.prior.y)>10,"rotated actual Hand still pans"))return;d.cameraRotation=0;v.centerSelected();h.step++;return;}
   if(h.step===8){h.prior=Qt.point(d.cameraX,d.cameraY);h.drag(v,-65);h.step++;return;}
   if(h.step===9){if(h.ticks<h.waitUntil)return;const m=d.selectedLayer(d.selectedBoard).content;if(!h.check(m.length===2&&Math.hypot(d.cameraX-h.prior.x,d.cameraY-h.prior.y)>10,"unrotated actual Hand still pans"))return;v.centerSelected();const a={hex:"#0000FF",alpha:255},b={hex:"#00FF00",alpha:255};if(!h.check(d.beginGradient(0,0,a,b,100)&&d.appendGradient(1600,1600)&&d.finishGradient(),"actual full-canvas Gradient committed"))return;if(!h.check(h.click(h.get("soulPaneOneSection_2_button_2"))&&v.drawingTool==="pencil","Pencil after Gradient"))return;l.colorDraft.editHsv(1/6,1,1);h.step++;return;}
   if(h.step===10){h.prior=Qt.point(d.cameraX,d.cameraY);h.drag(v,65);h.step++;return;}
   if(h.step===11){if(h.ticks<h.waitUntil)return;const m=d.selectedLayer(d.selectedBoard).content;if(!h.check(m.length===4&&m[2].paint?.kind==="gradient"&&m[3].tool==="pencil"&&m[3].color==="#ffff00"&&m[3].points.length>=2&&Math.hypot(d.cameraX-h.prior.x,d.cameraY-h.prior.y)<1,"actual Pencil drag above fill stays ink, not pan"))return;h.step++;v.grabToImage(img=>{if(!h.check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/pencil-over-gradient.png"),"gradient ink image"))return;console.info("SOUL_DRAW_NATIVE_PASS pointer_ink=3 hand_pan=2 gradient=1");Qt.quit();});return;}
 }}
}
