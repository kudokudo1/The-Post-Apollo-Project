import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
ShellRoot{
 id:h
 property int step:0
 property int attempts:0
 property bool busy:false
 property real baseW:0
 property real baseH:0
 property color baseColor:"transparent"
 SoulArtboardDraft{id:d}
 TestCase{id:tester;when:false}
 PanelWindow{
  screen:Quickshell.screens[0];anchors{top:true;left:true}
  implicitWidth:360;implicitHeight:70;color:"#14101f"
  SoulArtboardTabs{id:tabs;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;height:34;doc:d}
 }
 function find(item,name){if(item.objectName===name)return item;for(const c of item.children||[]){const n=find(c,name);if(n)return n;}return null;}
 function check(ok,reason){if(!ok){console.error("SOUL_TAB_RENAME_FAIL",reason);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function grab(item,name){h.busy=true;item.grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png");h.busy=false;h.step++;});}
 Timer{interval:220;repeat:true;running:true;onTriggered:{
  if(h.busy)return;if(++h.attempts>80){h.check(false,"timeout");return;}
  const tab=h.find(tabs,"soulArtboardTab_square-1"),input=h.find(tabs,"soulArtboardTabRename_square-1"),close=h.find(tabs,"soulArtboardTabClose_square-1");
  if(!tab||!input||!close)return;
  if(h.step===0){h.baseW=tab.width;h.baseH=tab.height;h.baseColor=tab.color;h.grab(tabs,"tab-before");return;}
  if(h.step===1){tester.mouseDoubleClickSequence(tab,tab.width/2,tab.height/2,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;}
  if(h.step===2){if(!h.check(tab.visible&&input.visible&&input.activeFocus&&tab.width===h.baseW&&tab.height===h.baseH&&String(tab.color)===String(h.baseColor)&&input.width===tab.width-12&&input.children.length===0,"same tab chassis and inline transparent input"))return;h.grab(tabs,"tab-edit");return;}
  if(h.step===3){input.remove(0,input.length);input.insert(0,"A considerably longer artboard name 123456789");h.step++;return;}
  if(h.step===4){if(!h.check(tab.width>h.baseW&&tab.width<=200&&input.contentWidth>input.width&&close.x===tab.width&&input.clip&&input.activeFocus,"bounded long edit and separate X"))return;h.grab(tabs,"tab-long-edit");return;}
  if(h.step===5){if(!h.check(input.commit(),"commit native inline text"))return;h.step++;return;}
  if(h.step===6){if(!h.check(d.selectedId==="square-1"&&d.label("square-1")==="A considerably longer artboard name 123456789"&&tab.documentLabelItem.width<=tab.width-12&&!input.visible&&tab.height===h.baseH,"stable full name and clipped label"))return;h.grab(tabs,"tab-after");return;}
  if(h.step===7){tester.mouseDoubleClickSequence(tab,tab.width/2,tab.height/2,Qt.LeftButton,Qt.NoModifier,0);h.step++;return;}
  if(h.step===8){input.remove(0,input.length);input.insert(0,"Cancel");input.cancel();h.step++;return;}
  if(h.step===9){if(!h.check(d.label("square-1")==="A considerably longer artboard name 123456789"&&!input.visible,"cancel preserves stored name"))return;console.warn("SOUL_TAB_RENAME_PASS");Qt.quit();}
 }}
}
