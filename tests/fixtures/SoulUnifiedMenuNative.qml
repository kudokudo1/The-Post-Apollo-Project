import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components"
ShellRoot {
 id:h
 property int step:0;property int ticks:0;property bool waiting:false;property bool compact:false
 property real baselineW:0;property real baselineH:0
 TestEvent{id:pointer}
 SoulArtboardDraft{id:doc}
 SoulLayoutDraft{id:layout}
 SoulCanvasArchiveReader{id:archive;doc:doc}
 Window{id:w;visible:true;width:1400;height:900;color:"#14101f"
    SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:archive;editorOpen:false;artboardOpen:false;helpOpen:false
       onHelpRequested:on=>work.helpOpen=on
    }
 }
 Item{id:probe;parent:w.contentItem;visible:false;readonly property int renderer:GraphicsInfo.api}
 function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null}
 function get(n){return find(work,n)}
 function check(ok,msg){if(!ok){console.error("SOUL_PERSPECTIVE3D_FAIL menus",step,compact,msg);waiting=true;Qt.exit(1)}return ok}
 function click(i){return !!i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
 function paneOpen(id){return click(get("soulRailTool_"+id))}
 function capture(i,name,next){waiting=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+(compact?"-compact":"-wide")+".png"),"actual capture"))return;waiting=false;step=next;})}
 function common(panel,row,expectHint=true){
    const label=row.labelFaceItem,hint=row.hintFaceItem,g=label.inkMask;
    return panel.width===baselineW&&panel.height===baselineH&&row.height>=25&&row.contentInset===8&&label.x===8&&label.width>=0&&
           (!expectHint||(hint.visible&&hint.x+hint.width<=row.width-8+.1&&hint.x>=label.x+label.width))&&
           !row.primaryGlowEnabled&&!row.labelGlowEnabled&&label.face.x===0&&label.face.y===0&&(!label.glowReady||(g&&g.glyph===label.face&&g.x===0&&g.y===0&&g.width===label.width&&g.height===label.height))
 }
 function reveal(s,i){const p=i.mapToItem(s.contentItem,0,0);s.contentY=Math.max(0,Math.min(s.contentHeight-s.height,p.y-2));}
 Timer{interval:260;repeat:true;running:true;onTriggered:{
    if(waiting)return;if(++ticks>150){check(false,"timeout");return}
    const v=get("soulWorkspaceViewport");if(!v)return;
    if(Quickshell.env("SOUL_SNAP_PHASE")==="read"){console.info("SOUL_PERSPECTIVE3D_PASS menus read");Qt.quit();return}
    if(step===0){w.requestActivate();if(!w.active)return;if(!check(doc.spawn(300,300,64,"Menus native proof"),"real small canvas"))return;v.centerSelected();step++;return}
    if(step===1){if(!check(paneOpen("perspective"),"open P"))return;step++;return}
    if(step===2){const p=get("soulPerspectivePanel"),row=get("soulPerspectiveMode_2");if(!p||!row)return;baselineW=p.width;baselineH=p.height;
       if(!check(common(p,row)&&(!compact||p.width<430)&&click(row)&&layout.snapGrid.mode===2,"P exact standard row and actual click"))return;
       pointer.mouseMove(v,v.width-3,v.height-3,10,Qt.NoButton,Qt.NoModifier);capture(p,"menu-perspective",3);return}
    if(step===3){if(!check(click(get("soulPerspectiveBack"))&&!work.perspectiveOpen&&paneOpen("selection"),"X closes P then S opens"))return;step++;return}
    if(step===4){const p=get("soulSelectionPanel"),row=get("soulSelection_all");if(!p||!row)return;
       if(!check(common(p,row)&&click(row)&&doc.activeRegion?.pixels===4096,"S same row, real All"))return;
       pointer.mouseMove(v,v.width-3,v.height-3,10,Qt.NoButton,Qt.NoModifier);capture(p,"menu-selection",5);return}
    if(step===5){if(!check(click(get("soulSelection_deselect"))&&!doc.activeRegion&&click(get("soulSelectionBack"))&&!work.selectionOpen&&paneOpen("view"),"S Deselect/X then V opens"))return;step++;return}
    if(step===6){const p=get("soulViewPanel"),row=get("soulView_rotate");if(!p||!row)return;const old=v.viewRotation;
       if(!check(common(p,row)&&click(row)&&v.viewRotation!==old,"V same row actual Rotate"))return;
       pointer.mouseMove(v,v.width-3,v.height-3,10,Qt.NoButton,Qt.NoModifier);capture(p,"menu-view",7);return}
    if(step===7){const row=get("soulView_zoomIn");const old=v.zoom;if(!check(click(row)&&v.zoom>old&&click(get("soulViewBack"))&&!work.viewOpen&&paneOpen("help"),"V actual Zoom/X then Help"))return;step++;return}
    if(step===8){const tab=get("soulHelpHotkeysTab");if(!tab)return;if(!check(click(tab),"Hotkeys actual tab"))return;step++;return}
    if(step===9){const p=get("soulHelpPanel"),row=get("soulHotkeyChassis_pencil"),entry=get("soulHotkeyRow_pencil"),list=get("soulHotkeysScroll"),captureButton=get("soulHotkeyCapture_pencil"),reset=get("soulHotkeyReset_pencil");if(!p||!row||!entry||!list||!captureButton||!reset)return;list.reveal(entry);
       if(!check(common(p,row,false)&&row.selectableLabel&&(!compact||entry.narrow)&&captureButton.idlePrimaryColor===Colors.orange&&captureButton.mapToItem(entry,0,0).x>=8&&reset.mapToItem(entry,0,0).x+reset.width<=entry.width-8+.1,"Hotkeys shared frame/reserved trailing chord/reset"))return;
       capture(p,"menu-hotkeys",10);return}
    if(step===10){const b=get("soulHotkeyCapture_pencil");if(!check(click(b),"actual chord capture pointer"))return;step++;return}
    if(step===11){if(!get("soulHotkeyCaptureFocus")?.activeFocus)return;pointer.keyClick(Qt.Key_Q,Qt.NoModifier,0);
       if(!check(layout.shortcutDraft.rows.find(row=>row.id==="pencil").chord==="Q","actual local key rebind"))return;step++;return}
    if(step===12){if(!check(click(get("soulHotkeyReset_pencil"))&&layout.shortcutDraft.rows.find(row=>row.id==="pencil").chord==="P","actual per-row reset"))return;
       if(!check(click(get("soulHelpBack"))&&!work.helpOpen,"X closes Help only"))return;
       if(!compact){compact=true;w.width=455;w.height=420;step=1;return}
       waiting=true;console.info("SOUL_PERSPECTIVE_GLOW_RENDERER",probe.renderer);console.info("SOUL_PERSPECTIVE3D_PASS menus write");Qt.quit()}
 }}
}
