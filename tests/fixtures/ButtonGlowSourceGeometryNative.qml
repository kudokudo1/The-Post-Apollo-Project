import QtQuick
import Quickshell
import Quickshell.Wayland
import "components"
ShellRoot {
  id:root
  property int phase:0
  property int frames:0
  PanelWindow {
    id:panel
    screen:Quickshell.screens[0]
    anchors {top:true;left:true;right:true}
    implicitHeight:120;color:"#16051f"
    Row {spacing:10
      Repeater {
        id: actions; model:3
        ActionButton {
          id:btn
          required property int index
          width:100;height:45;label:"";trackCustomGlowLocally:true;contentGlowSource:mark
          property alias markItem:mark
          property alias wrapperItem:wrapper
          Item{id:wrapper;x:12;y:5;width:50;height:36;rotation:btn.index===1?13:0
            Translate{id:t;x:4}
            transform:btn.index===2?[t]:[]
            Rectangle{id:mark;x:5;y:5;width:30;height:15;color:"#55cfca"}
          }
        }
      }
      Repeater {
        id:docks; model:3
        DockButton {
          id:btn
          required property int index
          width:100;height:45;trackNestedArtworkGlowLocally:true;contentGlowSource:mark
          property alias markItem:mark
          property alias wrapperItem:wrapper
          Item{id:wrapper;x:12;y:5;width:50;height:36;rotation:btn.index===1?13:0
            Translate{id:t;x:4}
            transform:btn.index===2?[t]:[]
            Rectangle{id:mark;x:5;y:5;width:30;height:15;color:"#55cfca"}
          }
        }
      }
    }
    Connections {target:panel.contentItem.Window.window;function onFrameSwapped(){root.frames++}}
  }
  function check(b,i) {
    const mark=b.markItem, layer=mark.parent.parent.parent;
    const glow=layer.children.find(child=>child.objectName==="buttonSampledArtworkGlow");
    if(!glow||!glow.sourceAttached)return false;
    const origin=mark.mapToItem(layer,0,0), got=glow.sourceOrigin;
    return Math.abs(origin.x-got.x)<.001&&Math.abs(origin.y-got.y)<.001
        && (i===0 ? glow.trackedCustomOrigin!==null : glow.trackedCustomOrigin===null)
        && glow.width===mark.width&&glow.height===mark.height;
  }
  Timer {interval:100;repeat:true;running:true;onTriggered:{
      if(root.frames<1)return;
      for(let set of [actions,docks])for(let i=0;i<3;i++)if(!root.check(set.itemAt(i),i)){console.error("GLOW_SOURCE_NATIVE_FAIL",root.phase,i);Qt.exit(1);return}
      if(root.phase===0){
        for(let set of [actions,docks]){
          set.itemAt(0).wrapperItem.x+=13;
          set.itemAt(0).markItem.y+=4;
          set.itemAt(0).markItem.width+=9;
        }
        root.phase++;return;
      }
      console.info("GLOW_SOURCE_NATIVE_PASS aligned normal translated, rotation and actual transform fallback, after nested movement");
      Qt.quit();
  }}
  Timer{interval:10000;running:true;onTriggered:{console.error("GLOW_SOURCE_NATIVE_FAIL deadline");Qt.exit(1)}}
}
