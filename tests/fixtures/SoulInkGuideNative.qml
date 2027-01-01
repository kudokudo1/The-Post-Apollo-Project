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
 property bool busy:false
 property int modeIndex:0
 property int retries:0
 property var modes:["random","checker","fixed","live"]
 property string documentState:""
 property string originalInk:""
 TestEvent{id:pointer}
 PanelWindow{screen:Quickshell.screens[0];anchors{bottom:true;right:true}
  implicitWidth:70;implicitHeight:70;color:"transparent"
  SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}}
 SoulW{id:window;screen:Quickshell.screens[0]}
 function find(i,name){if(!i)return null;if(i.objectName===name)return i;for(const c of i.children||[]){const p=find(c,name);if(p)return p;}return null;}
 function get(name){return find(window.contentItem,name);}
 function check(ok,label){if(!ok){console.error("SOUL_INK_GUIDE_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(i,name,next){h.busy=true;i.grabToImage(img=>{if(!h.check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"actual capture "+name))return;h.busy=false;h.step=next;});}
 Timer{
  interval:250;repeat:true;running:true
  onTriggered:{
   if(h.busy)return;if(++h.ticks>200){const reader=h.get("soulAstroGuideReader");h.check(false,"timeout "+h.step+" "+reader?.notice);return;}
   if(h.step===0){if(dock.buttonItem.alternateArtworkReady&&h.click(dock.buttonItem))h.step++;return;}
   const a=window.artboardDraft,d=window.layoutDraft,view=h.get("soulWorkspaceViewport"),c=d.colorDraft
   if(!view)return;
   if(h.step===1){d.setExtent("left-outer",100);d.setExtent("left-inner",160);a.resizeSelected(320);a.setGuideOpacity(37);view.centerSelected();h.originalInk=JSON.stringify([c.slotHex("primary"),c.slotHex("secondary")]);h.step++;return;}
   if(h.step===2){
      const mode=h.modes[h.modeIndex],utc=mode==="live"?new Date().toISOString().slice(0,19):"2026-12-30T00:00:00";
      if(!h.check(a.setSkyGuide(mode,0,0,utc),"actual selected board guide mode"))return;
      h.documentState=JSON.stringify(a.boards);h.retries=0;h.step++;return;
   }
   if(h.step===3){
      const mode=h.modes[h.modeIndex],p=h.get("soulPaneOneTransparentGuide"),q=h.get("soulPaneThreeTransparentGuide");
      if(!p||!q||!p.visible||!q.visible)return;
      if(mode==="fixed"||mode==="live"){
          const reader=h.get("soulAstroGuideReader");
          if(reader.pending)return;
          if(reader.receiptKey!==reader.key||reader.stars.length<100){if(reader.notice&&reader.notice!=="SAMPLING LOCAL ASTROTERM"&&h.retries<2){h.retries++;reader.refresh();}return;}
          if(!h.check(JSON.stringify(p.stars)===JSON.stringify(reader.stars)&&JSON.stringify(q.stars)===JSON.stringify(reader.stars),"both use same existing actual sampled star array"))return;
      }
      if(!h.check(p.width>0&&q.width>0&&p.height>0&&q.height>0&&p.seed===a.selectedBoard.skySeed&&q.seed===p.seed&&(p.guideMode?.mode??"random")===mode&&(q.guideMode?.mode??"random")===mode&&JSON.stringify(a.boards)===h.documentState,"actual responsive guide bars, same seed and no document changes"))return;
      h.capture(p,mode+"-one",4);return;
   }
   if(h.step===4){h.capture(h.get("soulPaneThreeTransparentGuide"),h.modes[h.modeIndex]+"-three",5);return;}
   if(h.step===5){h.modeIndex++;h.step=h.modeIndex<h.modes.length?2:6;return;}
   if(h.step===6){
      const p=h.get("soulPaneOneTransparentInk"),q=h.get("soulPaneThreeTransparentInk"),s=h.get("soulPaneOneSquareButton_1"),t=h.get("soulPaneOneSquareButton_2"),
        u=h.get("soulPaneThreeSquareButton_1"),v=h.get("soulPaneThreeSquareButton_2");
      if(!h.check(t.x>s.x&&t.y>s.y&&v.x>u.x&&v.y>u.y&&t.x-s.x===t.y-s.y&&v.x-u.x===v.y-u.y&&s.z>t.z&&u.z>v.z&&Qt.colorEqual(s.selectedBorderColor,s.selectedSoftGlowColor)&&s.selectedBorderWidth===1&&s.softGlowEnabled,"both responsive pairs retain diagonal offsets and selected magenta perimeter"))return;
      if(!h.check(pointer.mouseClick(t,t.width-2,t.height-2,Qt.LeftButton,Qt.NoModifier,0)&&c.activeSlot==="secondary"&&t.z>s.z&&v.z>u.z&&t.selected&&v.selected,"actual secondary click raises both identical copies"))return;
      if(!h.check(p.width>s.width&&p.height<s.height&&p.height>=8&&h.click(p)&&c.selectedAlpha===0&&q.selected&&JSON.stringify(a.boards)===h.documentState&&JSON.stringify([c.slotHex("primary"),c.slotHex("secondary")])===h.originalInk,"both actual ink controls retain independent zero-alpha role and board unchanged"))return;
      h.capture(h.get("soulWidgetFrame"),"soul-ink-guides",7);return;
   }
   if(h.step===7){console.info("SOUL_INK_GUIDE_NATIVE_PASS modes=4 same_seed=1 actual_receipts=2 selected_alpha=0 untouched_document=1");Qt.quit();}
  }
 }
}
