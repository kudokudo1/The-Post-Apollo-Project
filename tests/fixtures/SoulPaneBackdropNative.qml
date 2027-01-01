import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"

ShellRoot{
    id:h
    property int step:0
    property int ticks:0
    property bool waiting:false
    property string out:Quickshell.env("PA_MANIFEST_OUT")
    TestEvent{id:pointer}
    SoulW{id:w;screen:Quickshell.screens[0];menuOpen:true;WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive}
    function find(i,name){if(!i)return null;if(i.objectName===name)return i;for(const c of i.children||[]){const r=find(c,name);if(r)return r;}return null;}
    function get(name){return find(w.contentItem,name);}
    function check(ok,why){if(!ok){console.error("SOUL_BACKDROP_FAIL",why);waiting=true;Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function capture(i,name){waiting=true; if(!i.grabToImage(r=>{r.saveToFile(out+"/"+name+".png");waiting=false;step++;}))check(false,"native capture "+name);}
    function selectPane(id){const i=get("soulLayoutPane_"+id),viewport=get("soulLayoutEditorViewport");if(!i||!viewport)return false;viewport.reveal(i);return click(i);}
    function position(item,x,y,frame){const p=item.mapToItem(frame,x,y);return [Math.round(p.x),Math.round(p.y)];}
    Timer{interval:350;running:true;repeat:true;onTriggered:{
      if(h.waiting)return;if(++h.ticks>100){h.check(false,"timeout "+h.step);return;}
      const d=w.layoutDraft,frame=h.get("soulWidgetFrame");
      if(!frame||!w.layoutPreferences.loaded)return;
      if(h.step===0){
        d.setExtent("left-inner",180);d.setExtent("right-inner",210);d.setPaneExtent(3,210);d.setPaneExtent(8,82);
        d.setPaneVisible(7,false);d.setPaneVisible(8,false);
        w.settingsOpen=true;h.step++;return;
      }
      if(h.step===1){const settings=h.get("soulLayoutEditor"),v=h.get("soulLayoutEditorViewport");if(!settings||!v)return;
        if(!h.check(h.selectPane(7),"actual P7 setting select"))return;
        const button=h.get("soulLayoutPaneVisibility");v.reveal(button);
        if(!h.check(button.labelText==="SHOW PANE"&&h.click(button)&&d.paneVisible(7),"actual P7 SHOW PANE without reset"))return;h.step++;return;}
      if(h.step===2){if(!h.check(h.selectPane(8),"actual P8 setting select"))return;
        const button=h.get("soulLayoutPaneVisibility"),v=h.get("soulLayoutEditorViewport");v.reveal(button);
        if(!h.check(button.labelText==="SHOW PANE"&&h.click(button)&&d.paneVisible(8)&&d.fixedPaneExtent(3)===210,"actual P8 SHOW PANE preserves custom P3"))return;
        d.colorDraft.selectHex("#ff0000");w.settingsOpen=false;h.step++;return;}
      if(h.step===3||h.step===6){
        const wheel=h.get("soulPane3HsvWheel"),list=h.get("soulPane6ListBackground"),well=h.get("soulPane3WheelWell");
        if(!wheel||!list||!well)return;
        if(!h.check(frame.fillCutouts.length===0&&w.workspaceBody.backdropCutouts.length===4&&w.workspaceBody.backdropCutouts.every(v=>!v.ellipse)&&well.width===wheel.parent.width&&well.height===wheel.height&&h.get("soulPane7BrushSizes")&&h.get("soulPane8BrushPreview"),"actual active wells and both recovered panes "+JSON.stringify(frame.fillCutouts)))return;
        const dab=h.get("soulBrushPreviewDabBox"),stroke=h.get("soulBrushPreviewStrokeBox");
        if(!h.check(dab&&stroke&&Math.abs(dab.color.a-.30)<.004&&Math.abs(stroke.color.a-.30)<.004&&h.get("soulBrushPreviewDabInk").opacity===1&&h.get("soulBrushPreviewStrokeInk").opacity===1,"both actual P8 recesses and full brush ink"))return;
        const gap=h.position(well,2,2,frame),far=h.position(well,well.width-3,2,frame),empty=h.position(list,list.width/2,list.height-8,frame),normal=h.position(h.get("soulNumberedPane_3"),2,2,frame),workspace=h.position(h.get("soulCentralWorkspaceBacking"),60,100,frame);
        console.info("SOUL_BACKDROP_SAMPLES",JSON.stringify({wheel:gap,wheelFar:far,list:empty,normal:normal,workspace:workspace,brushDab:h.position(dab,2,2,frame),brushStroke:h.position(stroke,2,2,frame)}));
        h.capture(frame,h.step===3?"soul-pane-backdrop":"soul-pane-backdrop-compact");return;
      }
      if(h.step===4||h.step===7){
        h.capture(frame.fillSource,h.step===4?"soul-pane-base-fill":"soul-pane-base-fill-compact");return;
      }
      if(h.step===5){d.setExtent("left-inner",120);d.setExtent("right-inner",155);d.setPaneExtent(3,175);h.step++;return;}
      if(h.step===8){d.setPaneMode(3,2);d.setPaneMode(6,2);h.step++;return;}
      if(h.step===9){if(!h.check(w.workspaceBody.backdropCutouts.length===2,"switching active modes removes P3/P6 holes and retains P8"))return;d.setPaneVisible(8,false);h.step++;return;}
      if(h.step===10){if(!h.check(w.workspaceBody.backdropCutouts.length===0,"hiding P8 removes only its two cutouts"))return;
        console.info("SOUL_BACKDROP_PASS");Qt.quit();}
    }}
}
