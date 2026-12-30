import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int tries:0
 property bool busy:false
 property var first:[]
 SoulArtboardDraft{id:d;documentWidth:2000;documentHeight:2000}
 TestCase{id:mouse;when:false}
 TestEvent{id:pointer}
 PanelWindow{
  screen:Quickshell.screens[0];anchors{top:true;left:true}
  implicitWidth:480;implicitHeight:420;color:"#14101f"
  SoulArtboardViewport{id:v;width:320;height:240;doc:d}
  SoulSkyGuideSettings{id:settings;y:245;width:480;doc:d}
 }
 function find(item,name){if(item.objectName===name)return item;for(const c of item.children||[]){const p=find(c,name);if(p)return p;}return null;}
 function check(ok,reason){if(!ok){console.error("SOUL_ASTRO_FAIL",reason);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function click(name){const item=find(settings,name);if(!item)return false;return pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(n){h.busy=true;v.grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+n+".png");h.step++;h.busy=false;});}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
   if(h.busy)return;if(++h.tries>90){h.check(false,"timeout "+h.step);return;}
   const reader=h.find(v,"soulAstroGuideReader");
   if(h.step===0){d.boards=({"square-1":{id:"square-1",x:500,y:500,width:300,height:220,metadata:{paperColor:null},skySeed:123456,guideOpacity:37}});v.setPan(490,490);h.step++;return;}
   if(h.step===1){h.capture("astro-random");return;}
   if(h.step===2){if(h.click("soulSkyGuideMode_fixed"))h.step=20;return;}
   if(h.step===20){if(h.click("soulSkyGuideApply"))h.step=3;return;}
   if(h.step===3){if(reader.pending||!reader.stars.length)return;if(!h.check(d.selectedBoard.skyGuide.mode==="fixed"&&reader.receiptKey===reader.key&&reader.stars.length>100&&reader.sampledUtc===d.selectedBoard.skyGuide.utc,"actual local snapshot receipt"))return;h.first=reader.stars;h.capture("astro-fixed");return;}
   if(h.step===4){if(h.click("soulSkyGuideMode_live"))h.step=40;return;}
   if(h.step===40){if(h.click("soulSkyGuideApply"))h.step=5;return;}
   if(h.step===5){if(reader.pending||reader.receiptKey!==reader.key||!reader.stars.length)return;if(!h.check(d.selectedBoard.skyGuide.mode==="live"&&reader.sampledUtc.length===19&&d.exportSnapshot(d.selectedId).skyGuide.mode==="live","actual live mode initial read and saved intent"))return;h.capture("astro-live");return;}
   if(h.step===6){v.visible=false;h.step=60;return;}
   if(h.step===60){if(!h.check(!reader.sampling&&!reader.liveTimerRunning,"hidden canvas stops live minute timer"))return;v.visible=true;h.step=61;return;}
   if(h.step===61){if(!h.check(reader.sampling&&reader.liveTimerRunning,"visible canvas starts live minute timer"))return;if(h.click("soulSkyGuideMode_random"))h.step=7;return;}
   if(h.step===7){if(!h.check(!reader.guide&&!d.selectedBoard.skyGuide&&!reader.sampling,"random mode releases local source"))return;h.capture("astro-return");return;}
   if(h.step===8){console.warn("SOUL_ASTRO_PASS");Qt.quit();}
 }}
}
