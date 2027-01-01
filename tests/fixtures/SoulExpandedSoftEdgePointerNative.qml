import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
ShellRoot{
 id:h
 property bool busy:false
 property int step:0
 property int ticks:0
 property int toolIndex:0
 property var tools:["1:0","1:1","1:3","pixel"]
 TestEvent{id:pointer}
 PanelWindow{
  screen:Quickshell.screens[0]
  anchors{bottom:true;right:true}
  implicitWidth:70;implicitHeight:70;color:"transparent"
  SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}
 }
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(window.contentItem,n)}
 function check(ok,why){if(!ok){console.error("SOUL_SOFT_POINTER_FAIL",step,toolIndex,why,window.artboardDraft.notice);busy=true;Qt.callLater(()=>Qt.exit(1));}return ok}
 function click(i){if(!i)return false;busy=true;const yes=pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);busy=false;return yes}
 function choose(d,key){if(d.paneOneActiveButton===key)return true;if(key==="pixel")return d.togglePixelBrush();const p=key.split(":").map(Number);return d.togglePaneButton(p[0],p[1]);}
 function draw(v,a,y){const b=a.selectedBoard,p=v.screenAt(b.x+30,b.y+y),q=v.screenAt(b.x+90,b.y+y);busy=true;pointer.mousePress(v,p.x,p.y,Qt.LeftButton,Qt.NoModifier,0);pointer.mouseMove(v,q.x,q.y,75,Qt.LeftButton,Qt.NoModifier);pointer.mouseRelease(v,q.x,q.y,Qt.LeftButton,Qt.NoModifier,0);busy=false;}
 Timer{interval:180;repeat:true;running:true;onTriggered:{
  if(h.busy)return;if(++h.ticks>500){h.check(false,"timeout");return;}
  if(h.step===0){if(dock.buttonItem.alternateArtworkReady&&h.click(dock.buttonItem))h.step++;return;}
  const d=window.layoutDraft,a=window.artboardDraft,v=h.get("soulWorkspaceViewport"),soft=h.get("soulSnapSoftEdge"),strip=h.get("soulSnapRailScroll");
  if(!v||!soft||!strip)return;
  if(h.step===1){const meta={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};
    if(!h.check(a.spawnCanvas(480,360,128,128,meta,"Soft Edge real controls")&&d.selectSnapMode(1),"actual new canvas"))return;
    v.centerSelected();v.zoomCenter(2.5);v.rotateView();v.centerSelected();strip.contentX=Math.max(0,strip.contentWidth-strip.width);h.step++;return;}
  if(h.step===2){const key=h.tools[h.toolIndex];if(!h.check(h.choose(d,key)&&soft.supported&&!soft.checked,"each newly supported tool default hard"))return;
    if(!h.check(h.click(soft)&&soft.checked&&d.softEdgeFor(key),"actual pointer toggles per-tool Soft Edge"))return;
    d.setStroke(key,"thickness",key==="pixel"?1:15);h.step++;return;}
  if(h.step===3){const key=h.tools[h.toolIndex];h.draw(v,a,key==="pixel"?100:40);const l=a.selectedLayer(a.selectedBoard),m=l.content[l.content.length-1];
    if(!h.check(m?.softEdge===true&&m.tool===({"1:0":"pen","1:1":"pencil","1:3":"eraser",pixel:"pixel"})[key],"actual rotated pointer authored new soft recipe"))return;
    h.toolIndex++;h.step=h.toolIndex<h.tools.length?2:4;return;}
  if(h.step===4){if(!h.check(h.click(soft)&&!soft.checked,"actual Pixel Soft Edge off"))return;h.draw(v,a,110);const l=a.selectedLayer(a.selectedBoard),m=l.content[l.content.length-1];
    if(!h.check(m.tool==="pixel"&&m.softEdge===undefined&&m.points.every(p=>p.every(Number.isInteger)),"off restores exact legacy pixel recipe"))return;
    if(!h.check(h.choose(d,"1:0")&&soft.checked&&d.softEdgeFor("1:1")&&d.softEdgeFor("1:3"),"independent retained tool values"))return;
    if(!h.check(a.addCoverageLayer(1)&&!soft.supported,"1-bit control unavailable"))return;
    console.info("SOUL_SOFT_POINTER_PASS");h.busy=true;Qt.quit();}
 }}
}
