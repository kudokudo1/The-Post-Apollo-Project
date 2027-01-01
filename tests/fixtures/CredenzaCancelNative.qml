import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components" as C
ShellRoot{
 id:h
 property int phase:0
 property int ticks:0
 property int count:0
 QtObject {
   id:provider
   property string currentDir:"/fixture"
   property string browseRowsDirectory:currentDir
   property string homeDir:"/fixture"
   property bool scanLoading:false
   property string scanError:""
   property var entries:[]
   function parentPath(p){return "/"}
   function humanBytes(n){return n+" B"}
   function modifiedText(row){return ""}
   function refreshBrowse(){}
 }
 PanelWindow {
   screen:Quickshell.screens[0];anchors{top:true;left:true}
   implicitWidth:1100;implicitHeight:820
   CredenzaExplorerLayout {
     id:explorer;width:h.phase===0?520:1000;height:h.phase===0?460:720
     filesView:true;gridMode:false;fileProvider:provider
     soulImagePicker:true
     onSoulImageCanceled:h.count++
   }
 }
 TestEvent{id:pointer}
 function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r}return null}
 Timer{interval:160;repeat:true;running:true;onTriggered:{
   if(++h.ticks>120){console.error("CREDENZA_CANCEL_FAIL timeout");Qt.exit(1);return}
   const key=h.find(explorer,"shelfSoulImageCancel"),art=h.find(key,"cancelStopArtwork"),hash=h.find(key,"cancelStopArtworkHash"),face=h.find(key,"shelfSoulImageCancelPlasticFace")
   if(!key||!art||!hash||!face||!key.available)return
   if(!(hash.safeSource===art&&hash.x===art.x&&hash.y===art.y&&Qt.colorEqual(face.plasticEdge,C.Colors.red)&&!h.find(key,"cancelRenderedCaption"))){console.error("CREDENZA_CANCEL_FAIL geometry");Qt.exit(1);return}
   pointer.mousePress(key,key.width/2,key.height/2,Qt.LeftButton,Qt.NoModifier,0)
   if(h.count!==h.phase||!face.pressed){console.error("CREDENZA_CANCEL_FAIL held");Qt.exit(1);return}
   pointer.mouseRelease(key,key.width/2,key.height/2,Qt.LeftButton,Qt.NoModifier,0)
   if(h.count!==h.phase+1){console.error("CREDENZA_CANCEL_FAIL receipt");Qt.exit(1);return}
   if(h.phase===0){h.phase++;return}
   console.info("CREDENZA_CANCEL_NATIVE_PASS compact and wide actual physical file picker cancel");Qt.quit()
 }}
}
