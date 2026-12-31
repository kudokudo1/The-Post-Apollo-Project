import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components"
ShellRoot {
 id:h
 property int step:0
 property int ticks:0
 property bool busy:false
 property string first:""
 property string second:""
 property string folder:""
 TestEvent{id:pointer}
 SoulArtboardDraft{id:doc}
 SoulLayoutDraft{id:layout}
 Window{
  id:win;width:1120;height:790;visible:true;color:"#14101f"
  SoulWorkspace{id:work;anchors.fill:parent;draft:layout;artboardDraft:doc;canvasArchive:null;editorOpen:false;artboardOpen:false;helpOpen:false}
 }
 function get(n,i=work){if(i.objectName===n)return i;for(const child of i.children||[]){const q=get(n,child);if(q)return q;}return null;}
 function check(ok,label){if(!ok){console.error("SOUL_GEAR_FAIL",label);Qt.callLater(()=>Qt.exit(1));}return ok;}
 function same(a,b){return String(a)===String(b);}
 function gear(id,kind="Layer"){return get("soul"+kind+"Gear_"+id);}
 function expect(g,color,chosen){return check(g&&g.visible&&same(g.border.color,color)&&g.border.width===1&&g.selected===chosen&&same(g.idlePrimaryColor,Colors.yellow),"gear "+g?.objectName+" "+g?.border.color+" wanted "+color+" selected "+g?.selected);}
 function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function capture(name,next){busy=true;get("soulPane6List").grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture "+name))return;busy=false;step=next;});}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
  if(h.busy)return;if(++h.ticks>80){h.check(false,"timeout "+h.step);return;}
  const chosen=doc.selectedLayer(doc.selectedBoard);
  if(h.step===0){win.requestActivate();if(!win.active)return;if(!h.check(layout.setExtent("right-inner",220),"wide extent"))return;layout.setPaneExtent(6,420);h.first=chosen.id;if(!h.check(doc.addLayer(),"second layer"))return;h.second=doc.selectedLayer(doc.selectedBoard).id;h.step++;return;}
  if(h.step===1){if(!h.gear(h.first)||!h.gear(h.second))return;
   if(!h.check(get("soulPane6List").width>=100,"wide list")||!h.expect(h.gear(h.first),Colors.rose,false)||!h.expect(h.gear(h.second),Colors.magenta,true))return;
   h.capture("gear-normal",2);return;}
  if(h.step===2){const g=h.gear(h.first);pointer.mouseMove(g,g.width/2,g.height/2,0,Qt.NoButton,Qt.NoModifier);h.step++;return;}
  if(h.step===3){const g=h.gear(h.first);if(!h.check(g.hovered,"actual hover")||!h.expect(g,Colors.rose,false))return;h.capture("gear-hover",4);return;}
  if(h.step===4){if(!h.check(h.click(h.gear(h.first)),"gear pointer"))return;h.step++;return;}
  if(h.step===5){if(!h.check(h.gear(h.first).settingsMenu.visible&&h.gear(h.first).settingsMenu.targetLayer===h.first&&doc.selectedLayer(doc.selectedBoard).id===h.second,"inactive gear exact target without selecting"))return;h.gear(h.first).settingsMenu.close();h.step=51;return;}
  if(h.step===51){if(!h.check(doc.addLayerToSelection(h.first),"include inactive layer"))return;h.step=52;return;}
  if(h.step===52){if(!h.expect(h.gear(h.first),Colors.cyan,true))return;h.capture("gear-multi",6);return;}
  if(h.step===6){if(!h.check(doc.createFolder(),"create folder"))return;h.folder=doc.selectedFolder(doc.selectedBoard).id;h.step++;return;}
  if(h.step===7){if(!h.gear(h.folder,"Folder"))return;if(!h.expect(h.gear(h.folder,"Folder"),Colors.magenta,true))return;h.capture("gear-folder",8);return;}
  if(h.step===8){if(!h.check(doc.selectLayer(h.second),"reselect layer"))return;if(!h.check(layout.setExtent("right-inner",86),"compact extent"))return;h.step=81;return;}
  if(h.step===81){const list=get("soulPane6List");list.positionViewAtIndex(list.currentIndex,ListView.Contain);h.step=9;return;}
  if(h.step===9){if(!h.expect(h.gear(h.folder,"Folder"),Colors.rose,false)||!h.expect(h.gear(h.second),Colors.magenta,true))return;const g=h.gear(h.second);const list=get("soulPane6List"),point=g.mapToItem(list,0,0);if(!h.check(g.width>=10&&g.height<=22&&point.y>=0&&point.y+g.height<=list.height,"compact actual visible gear dimensions "+g.width+"x"+g.height+" at "+point.y))return;h.capture("gear-compact",10);return;}
  if(h.step===10){console.warn("SOUL_GEAR_NATIVE_PASS");Qt.quit();}
 }}
}
