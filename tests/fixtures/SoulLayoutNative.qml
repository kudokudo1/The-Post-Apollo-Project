import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int index:0
 property int ticks:0
 property bool waiting:false
 property var ids:["upper-1","upper-2","left-outer","left-inner","right-inner","right-outer"]
 TestEvent{id:pointer}
 PanelWindow{
  screen:Quickshell.screens[0];anchors{bottom:true;right:true}
  implicitWidth:70;implicitHeight:70;color:"transparent"
  SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}
 }
 SoulW{id:window;screen:Quickshell.screens[0];frameColor:dock.frameColor}
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
 function require(ok,label){if(!ok){console.error("SOUL_LAYOUT_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(item){if(!item)return false;const view=find(window.contentItem,"soulLayoutEditorViewport");if(view&&item.objectName.startsWith("soulLayout")&&item.objectName!=="soulRailTool_settings"){
      view.reveal(item);
   }return pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function snapshot(item,name){h.waiting=true;item.grabToImage(img=>{if(!h.require(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;h.waiting=false;h.step++;});}
 function geometry(work){
    const a=find(work,"soulRail_upper-1"),b=find(work,"soulRail_upper-2"),lo=find(work,"soulRail_left-outer"),li=find(work,"soulRail_left-inner"),ri=find(work,"soulRail_right-inner"),ro=find(work,"soulRail_right-outer"),c=find(work,"soulCentralWorkspace");
    return a&&b&&lo&&li&&ri&&ro&&c&&a.width===work.width&&b.width===work.width&&a.y===0&&b.y>=a.height&&lo.y>=b.y+b.height&&lo.y===li.y&&li.y===ri.y&&ri.y===ro.y&&c.y===li.y
      &&lo.width<li.width&&ro.width<ri.width&&c.x>=li.x+li.width&&c.x+c.width<=ri.x&&c.width>0;
 }
 Timer{
  interval:180;repeat:true;running:true
  onTriggered:{
   if(++h.ticks>250){h.require(false,"timeout "+h.step+" index "+h.index);return;}
   if(h.waiting||!dock.buttonItem.alternateArtworkReady)return;
   const work=h.find(window.contentItem,"soulWorkspace"),d=window.layoutDraft;
   const get=n=>h.find(window.contentItem,n);
   const rail=id=>h.find(work,"soulRail_"+id);
   const sel=id=>h.click(get("soulLayoutSelectRail_"+id));
   if(h.step===0){if(h.click(dock.buttonItem))h.step++;return;}
   if(!work){if(h.step===150){if(h.require(!window.menuOpen,"standard X closes independent owner")&&h.click(dock.buttonItem))h.step=17;}return;}
   if(h.step===1){if(!h.require(h.geometry(work)&&d.rails.length===6&&d.placements["upper-1"].includes("settings")&&!d.location("back")&&!get("soulRailTool_back")&&!get("soulRailTool_show-all")&&!d.location("show-all")&&d.visibleRail("upper-2")&&rail("upper-2").visible&&rail("upper-2").height===22&&get("soulSnapRail")&&work.verticalStart===rail("upper-1").height+rail("upper-2").height+2*work.gap,"six actual rails ordered; top full / side outer thin"))return;h.snapshot(work,"soul-layout");return;}
   if(h.step===2){d.setRailVisible("upper-2",true);if(h.click(get("soulRailTool_settings")))h.step++;return;}
   if(h.step===3){if(!h.require(window.settingsOpen&&get("soulLayoutEditor"),"header opens real layout editor"))return;if(sel(h.ids[h.index]))h.step++;return;}
   if(h.step===4){if(h.require(h.click(get("soulLayoutVisibility")),"hide "+h.ids[h.index]))h.step++;return;}
   if(h.step===5){const id=h.ids[h.index],r=rail(id);
      if(!h.require(!d.visibleRail(id)&&!r.visible&&(d.rail(id).horizontal?r.height===0:r.width===0)
            &&d.rails.filter(x=>x.id!==id).every(x=>d.visibleRail(x.id)),"independent hide + reflow "+id))return;
      if(h.click(get("soulLayoutVisibility")))h.step++;return;}
   if(h.step===6){if(!h.require(d.visibleRail(h.ids[h.index])&&h.geometry(work),"show + full-width restore "+h.ids[h.index]))return;
      h.index++;h.step=h.index===6?7:3;return;}
   if(h.step===7){if(sel("left-inner")&&h.click(get("soulLayoutExtentPlus")))h.step++;return;}
   if(h.step===8){if(!h.require(d.extent("left-inner")===49&&d.extent("right-inner")===48&&rail("left-inner").width===49,"width independent native control"))return;
      if(sel("upper-2")&&h.click(get("soulLayoutExtentMinus")))h.step++;return;}
   if(h.step===9){if(!h.require(d.extent("upper-2")===21&&d.extent("upper-1")===26&&rail("upper-2").height===21&&h.geometry(work),"height independent full width"))return;
      if(sel("right-inner")&&h.click(get("soulLayoutSelectTool_pen")))h.step=90;return;}
   if(h.step===90){if(h.click(get("soulLayoutPlaceTool")))h.step=91;return;}
   if(h.step===91){if(h.click(get("soulLayoutSelectTool_help")))h.step=10;return;}
   if(h.step===10){if(h.click(get("soulLayoutPlaceTool")))h.step++;return;}
   if(h.step===11){if(!h.require(d.location("help")==="right-inner"&&d.toolsFor("upper-2").length===0&&d.toolsFor("right-inner").join(",")==="pen,help","move actual Help unique"))return;if(h.click(get("soulLayoutToolEarlier")))h.step++;return;}
   if(h.step===12){if(!h.require(d.toolsFor("right-inner").join(",")==="help,pen","actual reorder"))return;if(h.click(get("soulLayoutDone")))h.step++;return;}
   if(h.step===13){if(!h.require(!window.settingsOpen&&h.find(rail("right-inner"),"soulRailTool_help"),"placed real Help appears on rail"))return;h.snapshot(work,"soul-layout-moved");return;}
   if(h.step===14){if(h.click(h.find(rail("right-inner"),"soulRailTool_help")))h.step++;return;}
   if(h.step===15){if(h.require(window.menuOpen&&window.helpOpen&&h.click(get("soulHelpBack")),"moved Help opens and contextual Back closes Help only"))h.step=16;return;}
   if(h.step===16){if(h.require(window.menuOpen&&!window.helpOpen&&h.click(get("managedHeaderClose")),"standard header X still closes Soul"))h.step=150;return;}
   if(h.step===150){if(h.require(!window.menuOpen,"standard X closes independent owner")&&h.click(dock.buttonItem))h.step=17;return;}
   if(h.step===17){if(!h.require(window.menuOpen&&d.location("help")==="right-inner"&&d.extent("left-inner")===49,"session survives close/reopen"))return;if(h.click(get("soulRailTool_settings")))h.step++;return;}
   if(h.step===18){if(sel("left-outer")&&h.click(get("soulLayoutSelectTool_settings"))&&h.click(get("soulLayoutPlaceTool")))h.step++;return;}
   if(h.step===19){if(!h.require(d.location("settings")==="left-outer"&&h.find(rail("left-outer"),"soulRailTool_settings"),"outer rail accepts actual tool"))return;if(h.click(get("soulLayoutRemoveTool")))h.step++;return;}
   if(h.step===20){if(!h.require(d.location("settings")===""&&!h.find(rail("left-outer"),"soulRailTool_settings"),"remove actual placement"))return;if(sel("upper-1")&&h.click(get("soulLayoutVisibility")))h.step++;return;}
   if(h.step===21){
      for(const r of d.rails)d.setRailVisible(r.id,false);
      if(!h.require(d.rails.every(r=>!d.visibleRail(r.id))&&!get("soulRailTool_show-all")&&get("soulSettingsRecoveryButton")?.visible,"all hidden still has actual recovery gear"))return;
      if(h.click(get("soulSettingsRecoveryButton")))h.step=210;return;}
   if(h.step===210){if(!h.require(!window.settingsOpen&&get("soulSettingsRecoveryButton")?.visible,"actual recovery closes editor without stranding"))return;if(h.click(get("soulSettingsRecoveryButton")))h.step=211;return;}
   if(h.step===211){if(!h.require(window.settingsOpen&&h.click(get("soulLayoutShowAll")),"Settings actual ALL RAILS button restores from hidden"))return;h.step=22;return;}
   if(h.step===22){if(!h.require(d.rails.every(r=>d.visibleRail(r.id))&&h.click(get("soulLayoutReset")),"actual Reset"))return;h.step++;return;}
   if(h.step===23){if(!h.require(JSON.stringify(d.placements)===JSON.stringify(d.defaultPlacements())&&JSON.stringify(d.extents)===JSON.stringify(d.defaultExtents())&&JSON.stringify(d.visibility)===JSON.stringify(d.defaultVisibility())&&h.geometry(work),"reset exact default"))return;h.snapshot(work,"soul-layout-editor");return;}
   if(h.step===24){window.implicitWidth=340;window.implicitHeight=280;h.step++;return;}
   if(h.step===25){if(!h.require(h.geometry(work)&&h.find(work,"soulCentralWorkspace").width>0,"compact no overlap, full width"))return;console.info("SOUL_LAYOUT_NATIVE_PASS rail_count=6 hide_show=6 size=2 move=2 reorder=1 remove=1 retired_back_absent=1 help_back=1 standard_close=1 show_all=1 reset=1 reflow=1 lifetime=1");Qt.quit();}
  }
 }
}
