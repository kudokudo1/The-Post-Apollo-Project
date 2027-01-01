import QtQuick
import QtTest
import Quickshell
import TabletWitness 1.0
import "widgets"
import "components"
ShellRoot{
 id:h
 property int step:0
 property int ticks:0
 property var held:[]
 property var bytes:null
 property var heldBytes:null
 property bool busy:false
 TabletInput{id:tablet}
 TestEvent{id:pointer}
 property string rasterId:""
 property var testBefore:null
 property int mixedBefore:0
 property point panBefore:Qt.point(0,0)
 SoulArtboardDraft{id:doc}
 SoulLayoutDraft{id:layout}
 Window{id:w;width:1120;height:790;visible:true;color:"#14101f"
    SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:null;editorOpen:false;artboardOpen:false;helpOpen:false}
    SoulArtworkSampler{id:sample;onCompleted:(token,rgba,sw,sh)=>{h.bytes=rgba;};onRefused:(token,reason)=>h.check(false,reason)}
 }
 function get(n,i=work){if(i.objectName===n)return i;for(const c of i.children||[]){const q=get(n,c);if(q)return q;}return null;}
 function check(ok,msg){if(!ok){console.error("SOUL_PRESSURE_FAIL",msg,JSON.stringify(doc.pendingStroke),doc.notice);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function point(v,x,y){const b=doc.selectedBoard;return v.screenAt(b.x+x,b.y+y);}
 function send(v,action,x,y,p){const q=point(v,x,y);return tablet.send(v,action,q.x,q.y,p);}
 function mixed(v,action,x,y,p){const q=point(v,x,y);return tablet.send(v,action,q.x,q.y,p)&&tablet.sendMouse(v,action,q.x,q.y,true);}
 function alpha(x,y){return bytes?.[(y*120+x)*4+3]??-1;}
 function read(l){bytes=null;return sample.start(step,doc.selectedBoard,[l],120,120,false);}
 function getLayer(){return doc.selectedLayer(doc.selectedBoard);}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(++h.ticks>120){h.check(false,"timeout "+h.step);return;}
    const v=h.get("soulWorkspaceViewport");if(!v)return;
    if(h.step===0){w.requestActivate();if(!w.active)return;doc.resizeSelected(120);v.centerSelected();layout.selectOpeningPencil();layout.setStroke("1:1","thickness",20);layout.setStroke("1:1","opacity",100);layout.setStabilizer("1:1",70);layout.setAntiAlias("1:1",false,doc.selectedLayer(doc.selectedBoard));layout.penProfile.pressureEnabled=true;layout.penProfile.pressureTarget="both";h.step++;return;}
    if(h.step===1){
      const p=layout.penProfile;
      if(!h.check(h.send(v,0,15,30,.2),"tablet press"))return;
      console.warn("AFTER_PRESS",JSON.stringify(doc.pendingStroke),p.observation);
      if(!h.check(doc.pendingStroke?.mark.pressure?.length===1&&doc.pendingStroke.mark.pressure[0][0]===200,"real native low pressure contact"))return;
      h.send(v,1,25,32,.2);h.send(v,1,32,28,.4);h.send(v,1,40,30,.6);h.send(v,1,65,30,1);h.send(v,1,90,30,1);
      const m=doc.pendingStroke?.mark;
      if(!h.check(m?.pressure?.length>=6&&m.points.length===m.pressure.length&&m.pressure[m.pressure.length-1][1]===1000&&m.stabilizer===70&&m.antialias===false,"continuous actual samples, AA and stabilizer"))return;
      h.held=JSON.parse(JSON.stringify(m));const layer=Object.assign({},h.getLayer(),{content:[h.held]});if(!h.check(h.read(layer),"held native render"))return;h.step++;return;}
    if(h.step===2){if(!h.bytes)return;h.heldBytes=h.bytes.slice();const low=h.alpha(18,30),high=h.alpha(85,30);if(!h.check(low>0&&low<100&&high>=245&&h.alpha(18,35)===0&&h.alpha(85,35)>200,"real width and flow pixels "+low+" "+high))return;
       h.send(v,2,90,30,0);if(!h.check(!doc.pendingStroke&&JSON.stringify(h.getLayer().content[0])===JSON.stringify(h.held),"release exact mark, no 0-pressure tail"))return;
       if(!h.check(h.read(h.getLayer()),"committed native render"))return;h.step++;return;}
    if(h.step===3){if(!h.bytes)return;if(!h.check(JSON.stringify(h.bytes)===JSON.stringify(h.heldBytes),"exact held/commit pixels"))return;
       for(let i=0;i<3;i++){h.send(v,0,15+i*20,85,.25);h.send(v,1,20+i*20,85,.8);h.send(v,2,20+i*20,85,0);}
       const content=h.getLayer().content;if(!h.check(content.length===4&&!doc.pendingStroke&&content.slice(1).every(m=>m.points.length===2&&m.pressure[0][0]===250&&m.pressure[1][0]===800),"rapid millisecond contact separation "+JSON.stringify(content)))return;
       if(!h.check(doc.undoStroke()&&h.getLayer().content.length===3&&doc.redoStroke()&&h.getLayer().content.length===4,"independent undo/redo"))return;
       h.step++;return;}
    if(h.step===4){
       // Store the actual non-raster pressure record for backend validation.
       const snap=doc.exportSnapshot(doc.selectedId);console.warn("PRESSURE_ARCHIVE",JSON.stringify(snap));
       if(!h.check(doc.addRasterLayer(),"actual Raster layer"))return;h.rasterId=h.getLayer().id;h.step++;return;}
    if(h.step===5){
       layout.setStabilizer("1:1",0);layout.setAntiAlias("1:1",true,h.getLayer());layout.setStroke("1:1","thickness",8);
       for(let i=0;i<3;i++){h.send(v,0,15+i*32,65,.25);h.send(v,1,25+i*32,65,.8);h.send(v,2,25+i*32,65,0);}
       if(!h.check(doc.pendingRaster&&doc.tabletStrokePreviews.length===2,"two queued rapid Raster contacts after first pending"))return;h.step++;return;}
    if(h.step===6){if(doc.pendingRaster||doc.pendingStroke||doc.tabletStrokePreviews.length)return;
       if(!h.check(h.getLayer().content.length>0&&h.read(h.getLayer()),"actual raster queue drained"))return;h.step++;return;}
    if(h.step===7){if(!h.bytes)return;if(!h.check(h.alpha(23,65)>100&&h.alpha(55,65)>100&&h.alpha(87,65)>100&&h.alpha(36,65)===0&&h.alpha(68,65)===0,"three unbridged Raster contacts "+[h.alpha(23,65),h.alpha(55,65),h.alpha(87,65),h.alpha(36,65),h.alpha(68,65)]))return;
       h.testBefore=JSON.stringify(doc.boards);work.penOpen=true;layout.penProfile.testMode=true;h.step++;return;}
    if(h.step===8){const overlay=h.get("soulPenTestOverlay"),p=layout.penProfile;if(!overlay?.visible)return;
       const both=h.get("soulPressureBoth"),width=h.get("soulPenWidthInfluence");if(!h.check(both&&width&&both.visible&&pointer.mouseClick(both,both.width/2,both.height/2,Qt.LeftButton,Qt.NoModifier,0)&&p.pressureTarget==="both","actual pressure panel Both mode"))return;
       const old=p.widthInfluence;pointer.mouseClick(width,width.width*.3,width.height/2,Qt.LeftButton,Qt.NoModifier,0);if(!h.check(p.widthInfluence!==old,"actual width influence slider pointer"))return;
       p.widthInfluence=50;p.opacityInfluence=75;const read=p.degree(.2);if(!h.check(read[0]===600&&read[1]===400,"independent influence degrees"))return;
       tablet.send(overlay,0,overlay.width*.7,overlay.height*.65,.2);tablet.send(overlay,1,overlay.width*.7+18,overlay.height*.65,1);tablet.send(overlay,2,overlay.width*.7+18,overlay.height*.65,0);
       if(!h.check(overlay.testMark?.pressure?.length>=2&&overlay.testMark.pressure[0][0]===600&&overlay.testMark.pressure[0][1]===400&&JSON.stringify(doc.boards)===h.testBefore,"native shared temporary pressure test no document mutation"))return;
       work.closePen();h.step++;return;}
    if(h.step===9){
       if(!h.check(doc.selectLayer("layer-1"),"reselect Artwork"))return;
       const p=layout.penProfile;p.widthInfluence=100;p.opacityInfluence=100;
       layout.paneOneActiveButton="1:0";layout.setStroke("1:0","thickness",12);layout.setStroke("1:0","opacity",100);
       h.send(v,0,15,10,.25);h.send(v,1,40,10,1);h.send(v,2,40,10,0);
       let m=h.getLayer().content[h.getLayer().content.length-1];if(!h.check(m?.tool==="pen"&&m.pressure?.[0][0]===250&&m.pressure[m.pressure.length-1][0]===1000,"Pen pressure"))return;
       layout.paneOneActiveButton="1:2";layout.setStroke("1:2","thickness",14);layout.setStroke("1:2","opacity",100);layout.setBrushHardness(1);layout.setBrushDensity(60);
       h.send(v,0,15,50,.3);h.send(v,1,45,50,1);h.send(v,2,45,50,0);
       m=h.getLayer().content[h.getLayer().content.length-1];if(!h.check(m?.tool==="brush"&&m.pressure?.[0][0]===300&&m.brush?.density===60&&m.brush.hardness===1,"Brush pressure keeps hardness/density"))return;
       layout.paneOneActiveButton="1:3";layout.setStroke("1:3","thickness",14);layout.setStroke("1:3","opacity",100);layout.setSoftEdge("1:3",false,h.getLayer());p.pressureTarget="opacity";
       h.send(v,0,70,30,.2);h.send(v,1,90,30,1);h.send(v,2,90,30,0);
       m=h.getLayer().content[h.getLayer().content.length-1];if(!h.check(m?.tool==="eraser"&&m.pressure?.[0][0]===1000&&m.pressure[0][1]===200&&h.read(h.getLayer()),"Eraser varying flow"))return;h.step++;return;}
    if(h.step===10){if(!h.bytes)return;if(!h.check(h.alpha(16,10)<100&&h.alpha(39,10)>200&&h.alpha(16,50)<120&&h.alpha(44,50)>150&&h.alpha(71,30)>100&&h.alpha(89,30)===0,"native Pen/Brush/Eraser pressure pixels "+[h.alpha(16,10),h.alpha(39,10),h.alpha(16,50),h.alpha(44,50),h.alpha(71,30),h.alpha(89,30)]))return;
       if(!h.check(doc.addCoverageLayer(1),"actual 1-bit layer"))return;layout.paneOneActiveButton="1:1";layout.setStroke("1:1","thickness",6);h.step++;return;}
    if(h.step===11){h.send(v,0,15,15,.1);if(!h.check(doc.pendingStroke&&!doc.pendingStroke.mark.pressure,"1-bit pressure excluded"))return;h.send(v,1,30,15,.9);h.send(v,2,30,15,0);h.step++;return;}
    if(h.step===12){if(doc.pendingRaster||doc.pendingStroke)return;const l=h.getLayer();if(!h.check(l.storageType==="coverage1"&&l.content.every(m=>m.kind!=="raster-patch"||m.runs.every(r=>r[6]===255)),"binary coverage remains binary"))return;h.step++;return;}
    if(h.step===13){
       if(!h.check(doc.selectLayer("layer-1"),"actual Artwork destination for mixed stylus test"))return;
       layout.paneOneActiveButton="1:1";layout.setStabilizer("1:1",0);layout.setStroke("1:1","thickness",6);
       // Native Flickable must have room to move; a 120px canvas at zoom 1
       // alone would hide an accidental drag. Preserve the real board owner.
       v.zoomCenter(2);v.centerSelected();h.mixedBefore=h.getLayer().content.length;h.step++;return;
    }
    if(h.step===14){
       const origin=Qt.point(v.contentX,v.contentY);h.panBefore=origin;
       if(!h.check(v.contentWidth>v.width||v.contentHeight>v.height,"real workspace has scroll range"))return;
       h.mixed(v,0,15,60,.2);
       if(!h.check(v.tabletInkContact&&doc.pendingStroke?.mark.points.length===1,"native mixed press owns one contact and one sample"))return;
       for(let i=1;i<=5;i++)h.mixed(v,1,15+i*14,60,.2+i*.15);
       const m=doc.pendingStroke?.mark;
       if(!h.check(m?.points.length===6&&m.pressure?.length===6&&v.contentX===origin.x&&v.contentY===origin.y,"mixed tablet and mouse drag keeps pressure samples and does not pan"))return;
       h.mixed(v,2,85,60,0);
       if(!h.check(!v.tabletInkContact&&!doc.pendingStroke&&h.getLayer().content.length===h.mixedBefore+1&&v.contentX===origin.x&&v.contentY===origin.y,"mixed release commits exactly once without pan"))return;
       layout.paneOneActiveButton="3:6";h.step++;return;
    }
    if(h.step===15){
       const q=h.point(v,60,60),x=v.contentX,y=v.contentY;
       tablet.sendMouse(v,0,q.x,q.y,false);
       for(let i=1;i<=6;i++)tablet.sendMouse(v,1,q.x+i*14,q.y+i*9,false);
       tablet.sendMouse(v,2,q.x+84,q.y+54,false);
       h.panBefore=Qt.point(x,y);h.step++;return;
    }
    if(h.step===16){
       if(!h.check((Math.abs(v.contentX-h.panBefore.x)>2||Math.abs(v.contentY-h.panBefore.y)>2)&&h.getLayer().content.length===h.mixedBefore+1,"deliberate real Hand panning still works without a mark"))return;
       v.cancelFlick();v.centerSelected();layout.paneOneActiveButton="1:1";h.step++;return;
    }
    if(h.step===17){
       const a=h.point(v,20,40),b=h.point(v,60,40),origin=Qt.point(v.contentX,v.contentY);
       tablet.sendMouse(v,0,a.x,a.y,false);tablet.sendMouse(v,1,b.x,b.y,false);tablet.sendMouse(v,2,b.x,b.y,false);
       if(!h.check(h.getLayer().content.length===h.mixedBefore+2&&!v.tabletInkContact&&!doc.pendingStroke&&v.contentX===origin.x&&v.contentY===origin.y,"ordinary native mouse stroke still commits without pan"))return;
       console.warn("SOUL_PRESSURE_NATIVE_PASS");Qt.quit();}

 }}
}
