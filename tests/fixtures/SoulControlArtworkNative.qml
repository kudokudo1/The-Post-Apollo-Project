import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "modules"
import "widgets"
ShellRoot{
 id:h
 property int phase:0
 property int ticks:0
 property bool waiting:false
 property bool baseline:Quickshell.env("PA_ICON_BASELINE")==="1"
 property string boardBefore:""
 PanelWindow{screen:Quickshell.screens[0];anchors{bottom:true;right:true} implicitWidth:70;implicitHeight:70;color:"transparent";SoulDock{id:dock;menuOpen:window.menuOpen;onToggleRequested:window.toggle()}}
 SoulW{id:window;screen:Quickshell.screens[0]}
 Item{parent:window.contentItem;visible:false;TestEvent{id:pointer}}
 function find(item,name){if(!item)return null;if(item.objectName===name&&item.visible)return item;for(const c of item.children||[]){const m=find(c,name);if(m)return m;}return null;}
 function get(name){return find(window.contentItem,name)}
 function check(ok,label){if(!ok){console.error("SOUL_CONTROL_ART_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function fittedArrow(a,glyph){
   if(!a||a.glyph!==glyph)return false;
   const b=a.glyphBounds,scale=Math.max(0,Math.min((a.width-2)/Math.max(1,b.width),(a.height-4)/Math.max(1,b.height)));
   // Aspect-safe full-cell fit means either width or height reaches its
   // optical inset; fallback glyph aspect ratios must not force distortion.
   return b.width>0&&b.height>0&&Math.abs(a.opticalWidth-b.width*scale)<.01&&Math.abs(a.opticalHeight-b.height*scale)<.01
       &&a.opticalWidth>=9&&a.opticalHeight>=7&&a.opticalWidth<=a.width-2+.01&&a.opticalHeight<=a.height-4+.01
       &&(Math.abs(a.opticalWidth-(a.width-2))<.01||Math.abs(a.opticalHeight-(a.height-4))<.01);
 }
 function reveal(item){const strip=h.get("soulSnapRailScroll"),pt=item.mapToItem(strip,0,0);if(pt.x<0||pt.x+item.width>strip.width)strip.contentX=Math.max(0,Math.min(strip.contentWidth-strip.width,strip.contentX+(pt.x<0?pt.x:pt.x+item.width-strip.width)));}
 function click(item){if(!item)return false;return pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0)}
 function capture(item,name){h.waiting=true;item.grabToImage(img=>{if(!h.check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;h.waiting=false;h.phase++;});}
 Timer{
  interval:150;repeat:true;running:true
  onTriggered:{
   if(++h.ticks>200){h.check(false,"timeout "+h.phase);return;}if(h.waiting||!dock.buttonItem.alternateArtworkReady)return;
   if(h.phase===0){if(h.click(dock.buttonItem))h.phase++;return;}
   if(h.phase===1){if(!window.menuOpen||!h.get("soulWorkspace"))return;window.requestSizeTick(100);h.boardBefore=JSON.stringify(window.artboardDraft.boards);h.phase++;return;}
   const d=window.layoutDraft,aa=h.get("soulSnapAntialias"),soft=h.get("soulSnapSoftEdge"),combo=h.get("soulSnapGestureDropdown");
   if(!aa||!soft||!combo)return;
   if(h.phase===2){h.reveal(aa);if(!h.check(aa.supported&&aa.checked,"actual AA Pencil default"))return;
    if(!h.baseline){const mark=h.get("aaCheck");if(!h.check(mark&&mark.checked&&mark.lineWeight>=1.3&&mark.width===aa.width-5&&aa.customArtwork&&aa.labelText==="","one matched-weight AA path"))return;}
    h.capture(aa,"aa-on");return;}
   if(h.phase===3){if(!h.check(h.click(aa)&&!aa.checked&&!d.antiAliasFor(d.activeStrokeKey),"actual AA off pointer"))return;h.capture(aa,"aa-off");return;}
   if(h.phase===4){if(!h.check(h.click(aa)&&aa.checked,"actual AA on pointer"))return;d.togglePaneButton(1,2);h.phase++;return;}
   if(h.phase===5){h.reveal(soft);if(!h.check(soft.supported&&soft.checked,"actual Brush Soft Edge default"))return;
    if(!h.baseline){const mark=h.get("softCheck");if(!h.check(mark&&mark.checked&&mark.lineWeight>=1.3&&mark.width===soft.width-5&&soft.customArtwork&&soft.labelText==="","one matched-weight Soft Edge path"))return;}
    h.capture(soft,"soft-on");return;}
   if(h.phase===6){if(!h.check(h.click(soft)&&!soft.checked&&!d.softEdgeFor(d.activeStrokeKey),"actual Soft Edge off pointer"))return;h.capture(soft,"soft-off");return;}
   if(h.phase===7){if(!h.check(h.click(soft)&&soft.checked,"actual Soft Edge on pointer"))return;h.reveal(combo);h.phase++;return;}
   if(h.phase===8){
     if(!h.baseline){const arrow=h.find(combo,"soulComboArrow");if(!h.check(h.fittedArrow(arrow,"⮟"),"canonical full-cell down arrow optical bounds"))return;}
     h.capture(combo,"dropdown-closed");return;}
   if(h.phase===9){if(!h.check(h.click(combo)&&combo.popup.visible,"actual existing dropdown opens"))return;h.phase++;return;}
   if(h.phase===10){
     if(!h.baseline){const arrow=h.find(combo,"soulComboArrow");if(!h.check(h.fittedArrow(arrow,"⮝"),"canonical up arrow on actual open"))return;}
     h.capture(combo,"dropdown-open");return;}
   if(h.phase===11){const opt=h.find(combo.popup.contentItem,"soulSnapGestureDropdownOption_0");if(!h.check(h.click(opt)&&!combo.popup.visible&&combo.currentText==="Freehand","native selection remains owner-bound"))return;h.phase++;return;}
   if(h.phase===12){h.reveal(h.get("soulSnapMode_2"));h.capture(h.get("soulSnapMode_2"),"snap-grid-reference");return;}
   if(h.phase===13){if(!h.check(JSON.stringify(window.artboardDraft.boards)===h.boardBefore,"no artwork mutation from toggles/dropdown"))return;console.info("SOUL_CONTROL_ART_NATIVE_PASS");Qt.quit();}
  }
 }
}
