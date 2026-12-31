import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
import "widgets/SoulShortcutPolicy.js" as Shortcuts
ShellRoot{
 id:h;property int step:0;property int ticks:0;property int index:0;property bool busy:false
 TestEvent{id:pointer}
 SoulW{id:w;screen:Quickshell.screens[0];menuOpen:true;WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive}
 Item{id:probe;parent:w.contentItem;visible:false;readonly property int renderer:GraphicsInfo.api}
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const q=find(c,name);if(q)return q;}return null}
 function get(name){return find(w.contentItem,name)}
 function check(ok,why){if(!ok){console.error("SOUL_PERSPECTIVE3D_FAIL glow",step,index,why);busy=true;Qt.exit(1)}return ok}
 function click(b){return !!b&&b.visible&&pointer.mouseClick(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0)}
 function reveal(i){const s=get("soulPerspectiveScroll");if(!i||!s)return false;const y=i.mapToItem(s.contentItem,0,0).y;s.contentY=Math.max(0,Math.min(s.contentHeight-s.height,y-4));const q=i.mapToItem(s,0,0);return q.y>=-1&&q.y+i.height<=s.height+1;}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"actual image capture"))return;busy=false;step=next;})}
 function aligned(row,face){const glow=face.inkMask;return !face.visible?face.text==="":face.glowReady&&glow&&glow.glyph===face.face&&glow.x===0&&glow.y===0&&glow.width===face.width&&glow.height===face.height&&glow.maskItem.baselineOffset===face.face.baselineOffset&&!row.primaryGlowEnabled&&!row.labelGlowEnabled}
 Timer{interval:220;repeat:true;running:true;onTriggered:{
    if(busy)return;if(++ticks>140){check(false,"timeout");return}
    const d=w.layoutDraft,a=w.artboardDraft,v=get("soulWorkspaceViewport"),catalog=Shortcuts.snapModes();if(!v||!w.layoutPreferences.loaded)return;
    if(Quickshell.env("SOUL_SNAP_PHASE")==="read"){console.info("SOUL_PERSPECTIVE3D_PASS glow read");Qt.quit();return}
    if(step===0){if(!check(click(get("soulRailTool_perspective")),"actual P menu"))return;step++;return}
    if(step===1){const p=get("soulPerspectivePanel");if(!p)return;const row=get("soulPerspectiveMode_2");if(!row)return;
      // Keep pointer outside the row so the face is identical between captures.
      pointer.mouseMove(v,v.width-5,v.height-5,10,Qt.NoButton,Qt.NoModifier);
      if(!check(aligned(row,get("soulPerspectiveModeLabel_2"))&&aligned(row,get("soulPerspectiveModeHint_2")),"sampled face and both glow origins exactly aligned in one local parent"))return;
      capture(p,"perspective-single",2);return}
    if(step===2){const row=get("soulPerspectiveMode_2");capture(row,"perspective-row-hash-on",3);return}
    if(step===3){const row=get("soulPerspectiveMode_2");row.labelFaceItem.glowEnabled=false;row.hintFaceItem.glowEnabled=false;step++;return}
    if(step===4){capture(get("soulPerspectiveMode_2"),"perspective-row-hash-off",5);return}
    if(step===5){const row=get("soulPerspectiveMode_2");row.labelFaceItem.glowEnabled=true;row.hintFaceItem.glowEnabled=true;step++;return}
    if(step===6){const m=catalog[index],row=get("soulPerspectiveMode_"+m.mode),label=get("soulPerspectiveModeLabel_"+m.mode),hint=get("soulPerspectiveModeHint_"+m.mode);
      if(!check(row&&label&&hint&&reveal(row)&&aligned(row,label)&&aligned(row,hint)&&label.text===m.label&&hint.text===(m.key?"Shift+"+String.fromCharCode(m.key):""),"all exact labels and aligned HASH source "+m.label))return;
      if(!check(click(row)&&d.snapGrid.mode===m.mode&&row.selected,"actual mode pointer "+m.label))return;
      index++;if(index===catalog.length)step++;return}
    if(step===7){const add=get("soulPerspectiveLayerAdd");if(!check(reveal(add)&&click(add),"actual Add Perspective"))return;step++;return}
    if(step===8){if(!check(a.layerList(a.selectedBoard).filter(l=>a.isPerspectiveLayer(l)).length===2&&d.snapGrid.mode===11,"real two-layer result"))return;const camera=get("soulPaneOneSection_4_button_9");if(!camera)return;camera.forceActiveFocus();step++;return}
    if(step===9){const camera=get("soulPaneOneSection_4_button_9");if(!check(click(camera)&&d.paneOneActiveButton==="3:8","actual Camera pointer"))return;step++;return}
    if(step===10){if(!get("soulPerspectiveCameraControls"))return;if(!check(v.cameraToolActive&&v.cameraTarget?.editable,"actual camera control retains exact scene"))return;
      console.info("SOUL_PERSPECTIVE_GLOW_RENDERER",probe.renderer);console.info("SOUL_PERSPECTIVE3D_PASS glow write");Qt.quit()}
 }}
}
