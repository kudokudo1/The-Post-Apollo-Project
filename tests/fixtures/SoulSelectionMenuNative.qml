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
 SoulArtboardDraft{id:doc}
 SoulLayoutDraft{id:layout}
 SoulCanvasArchiveReader{id:archive;doc:doc}
 Window{id:window;visible:true;width:1400;height:900;color:"#14101f"
    SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:archive;editorOpen:false;artboardOpen:false;helpOpen:false}
 }
 function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
 function get(n){return find(work,n);}
 function check(ok,label){if(!ok){console.error("SOUL_SELECTION_MENU_FAIL",step,label,doc.notice);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function key(i,k,mods=Qt.ControlModifier){i.forceActiveFocus();return pointer.keyClick(k,mods,0);}
 function action(id){const i=get("soulSelection_"+id),scroll=get("soulSelectionScroll");if(!i||!scroll)return false;const at=i.mapToItem(scroll.contentItem,0,0);scroll.contentY=Math.max(0,Math.min(scroll.contentHeight-scroll.height,at.y-2));return click(i);}
 function capture(i,name,next){busy=true;i.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(h.busy)return;if(++h.ticks>160){h.check(false,"timeout");return;}
    const v=h.get("soulWorkspaceViewport"),menu=h.get("soulSelectionPanel");if(!v)return;
    if(h.step===0){window.requestActivate();v.forceActiveFocus();if(!window.active)return;
       const prior=layout.snapshotLayout();prior.placements["upper-1"]=prior.placements["upper-1"].filter(id=>id!=="selection");
       if(!h.check(layout.applyLayout(prior)&&layout.toolsFor("upper-1")[1]==="selection","legacy layout migration and adjacent S"))return;
       if(!h.check(doc.spawn(300,300,64,"Selection proof"),"actual small artwork page"))return;v.centerSelected();if(!h.check(h.click(h.get("soulRailTool_selection")),"actual S opens"))return;h.step++;return;}
    if(h.step===1){if(!menu)return;const canvas=h.get("soulRailTool_artboard"),s=h.get("soulRailTool_selection"),p=s.mapToItem(canvas.parent,0,0);
       if(!h.check(work.selectionOpen&&s.labelText==="S"&&p.x>=canvas.x&&h.get("soulMenuFrame")&&h.get("soulSelectionBack").idleBorderWidth===1&&!h.get("soulSelectionBack").destructive,"shared inset frame and adjacent S"))return;
       if(!h.check(h.action("all")&&doc.activeRegion.pixels===4096,"actual All pointer"))return;
       if(!h.check(h.key(h.get("soulSelection_all"),Qt.Key_I,Qt.ControlModifier|Qt.ShiftModifier)&&doc.activeRegion.pixels===0,"Ctrl+Shift+I selection inverse"))return;
       if(!h.check(h.action("deselect")&&!doc.activeRegion,"actual Deselect pointer"))return;
       h.step++;return;}
    if(h.step===2){
       if(!h.check(doc.beginLasso(16,16)&&doc.appendLasso(24,16)&&doc.appendLasso(24,24)&&doc.appendLasso(16,24)&&doc.finishLasso()&&doc.activeRegion.pixels===64,"existing real Lasso owner"))return;
       if(!h.check(h.action("expand")&&doc.activeRegion.pixels===96,"actual Expand 1 px")||!h.check(h.action("contract")&&doc.activeRegion.pixels===64,"actual Contract 1 px"))return;
       h.capture(menu,"selection-wide",3);return;}
    if(h.step===3){
       if(!h.check(h.action("highlight")&&v.highlightSelectionOutside&&h.get("soulSelection_highlight").selected,"actual Highlight Outside toggle"))return;
       if(!h.check(h.click(h.get("soulSelectionBack"))&&!work.selectionOpen,"actual Back"))return;
       h.step++;return;}
    if(h.step===4){const overlay=h.get("soulRegionSelectionOverlay");if(!overlay)return;
       if(!h.check(overlay.highlightOutside&&overlay.selection.pixels===64,"real overlay reads same mask"))return;
       h.capture(overlay,"selection-highlight",5);return;}
    if(h.step===5){
       if(!h.check(h.key(v,Qt.Key_B)&&doc.selectedLayer(doc.selectedBoard).content.length===1,"Ctrl+B draws actual border"))return;
       const mark=doc.selectedLayer(doc.selectedBoard).content[0];if(!h.check(mark.kind==="region-fill"&&mark.runs.reduce((n,r)=>n+r.w,0)===28,"exact one logical pixel internal border"))return;
       if(!h.check(h.key(v,Qt.Key_Z)&&doc.selectedLayer(doc.selectedBoard).content.length===0&&h.key(v,Qt.Key_Z,Qt.ControlModifier|Qt.ShiftModifier)&&doc.selectedLayer(doc.selectedBoard).content.length===1,"actual artwork Undo Redo"))return;
       if(!h.check(h.click(h.get("soulRailTool_selection")),"reopen S"))return;h.step++;return;}
    if(h.step===6){if(!menu)return;if(!h.check(h.action("transform")&&!work.selectionOpen&&v.sampleBinding?.receipt?.mode==="scale","regular Transform distinct and closes menu"))return;h.step++;return;}
    if(h.step===7){if(v.sampleBinding)return;if(!h.check(doc.transformDraft?.mode==="scale"&&doc.cancelTransform()&&h.click(h.get("soulRailTool_selection")),"regular transform actual and cancel"))return;h.step++;return;}
    if(h.step===8){if(!menu)return;if(!h.check(h.action("mesh")&&!work.selectionOpen&&v.sampleBinding?.receipt?.mode==="mesh","distinct Mesh Transform route"))return;h.step++;return;}
    if(h.step===9){if(v.sampleBinding)return;if(!h.check(doc.transformDraft?.mode==="mesh"&&doc.cancelTransform(),"actual mesh draft and cancel"))return;
       window.width=620;window.height=420;h.step++;return;}
    if(h.step===10){if(!h.check(h.click(h.get("soulRailTool_selection")),"compact opens S"))return;h.step++;return;}
    if(h.step===11){if(!menu)return;const back=h.get("soulSelectionBack"),scroll=h.get("soulSelectionScroll");
       if(!h.check(menu.width<430&&scroll.contentHeight>scroll.height&&h.action("deselect")&&!doc.activeRegion&&h.action("all")&&doc.activeRegion.pixels===4096&&back.visible,"compact real scroll and pinned Back"))return;
       h.capture(menu,"selection-compact",12);return;}
    if(h.step===12){if(!h.check(h.click(h.get("soulSelectionBack"))&&h.key(v,Qt.Key_D)&&!doc.activeRegion&&h.key(v,Qt.Key_A)&&doc.activeRegion.pixels===4096,"actual scoped Ctrl+D/Ctrl+A after menu"))return;
       console.info("SOUL_SELECTION_MENU_NATIVE_PASS");Qt.quit();}
 }}
}
