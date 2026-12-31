import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
ShellRoot{
 id:h;property int step:0;property int ticks:0;property point destination;property var before:null;property string activeBefore:""
 TestEvent{id:pointer}
 SoulW{id:w;screen:Quickshell.screens[0];menuOpen:true;WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive}
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const q=find(c,name);if(q)return q;}return null;}
 function get(name){return find(w.contentItem,name)}
 function check(ok,msg){if(!ok){console.error("SOUL_PERSPECTIVE3D_FAIL reorder",step,msg);Qt.exit(1);}return ok}
 function click(b){return pointer.mouseClick(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0)}
 Timer{interval:200;repeat:true;running:true;onTriggered:{
    if(++ticks>100){check(false,"timeout");return}
    const d=w.layoutDraft,pane=get("soulPaneOneContents");if(!pane||!w.layoutPreferences.loaded)return;
    const pen=get("soulPaneOneSection_2_button_1"),shape=get("soulPaneOneSection_3_button_5");
    if(!pen||!shape)return
    if(Quickshell.env("SOUL_SNAP_PHASE")==="read"){
       if(step===0){
          if(!check(d.toolRows[1].indexOf("1:0")===2&&!d.toolRows[0].includes("1:0"),"cold exact cross-group restoration"))return;
          d.setExtent("left-outer",140);d.setPaneExtent(1,500);step++;return;
       }
       const lasso=get("soulPaneOneSection_3_button_1");
       if(!lasso)return;
       if(step===1){
          if(!check(click(shape)&&d.paneOneActiveButton==="2:4","actual wide Shape click"))return;
          destination=shape.mapToItem(lasso,shape.width-1,shape.height/2);
          pointer.mousePress(lasso,lasso.width/2,lasso.height/2,Qt.LeftButton,Qt.NoModifier,0);
          pointer.mouseMove(lasso,lasso.width/2+8,lasso.height/2,10,Qt.LeftButton,Qt.NoModifier);
          pointer.mouseMove(lasso,destination.x,destination.y,10,Qt.LeftButton,Qt.NoModifier);step++;return;
       }
       if(step===2){
          if(!check(pane.draggingTool==="2:0"&&pane.dropGroup===1&&pane.dropHeight>2&&get("soulToolDropIndicator").visible,"actual wide horizontal drop cue"))return;
          // Move to left side of Shape instead, actually reorder before it.
          destination=shape.mapToItem(lasso,1,shape.height/2);
          pointer.mouseMove(lasso,destination.x,destination.y,10,Qt.LeftButton,Qt.NoModifier);step++;return;
       }
       if(step===3){
          pointer.mouseRelease(lasso,destination.x,destination.y,Qt.LeftButton,Qt.NoModifier,0);step++;return;
       }
       if(step===4){
          if(!check(d.toolRows[1].indexOf("2:0")===d.toolRows[1].indexOf("2:4")-1&&d.paneOneActiveButton==="2:4","wide within-group move retained primary tool"))return;
          d.reset();if(!check(d.toolRows[0][0]==="1:0"&&d.toolRows[1][0]==="3:0","actual reset returns default layout"))return;
          console.info("SOUL_PERSPECTIVE3D_PASS reorder read");Qt.quit();return;
       }
       return;
    }
    if(step===0){d.setExtent("left-outer",39);d.setPaneExtent(1,600);before=JSON.stringify(d.toolRows);step++;return}
    if(step===1){
       if(!check(click(shape)&&d.paneOneActiveButton==="2:4","ordinary click selects existing Shape"))return;
       activeBefore=d.paneOneActiveButton;
       destination=shape.mapToItem(pen,shape.width/2,2);
       pointer.mousePress(pen,pen.width/2,pen.height/2,Qt.LeftButton,Qt.NoModifier,0);
       pointer.mouseMove(pen,pen.width/2,pen.height/2+8,10,Qt.LeftButton,Qt.NoModifier);
       pointer.mouseMove(pen,destination.x,destination.y,10,Qt.LeftButton,Qt.NoModifier);step++;return;
    }
    if(step===2){
       if(!check(pane.draggingTool==="1:0"&&pane.dropGroup===1&&get("soulToolDropIndicator").visible&&JSON.stringify(d.toolRows)===before&&d.paneOneActiveButton===activeBefore,"actual preview only with insertion, no selection or mutation"))return;
       pointer.mouseRelease(pen,destination.x,destination.y,Qt.LeftButton,Qt.NoModifier,0);step++;return;
    }
    if(step===3){
       if(!check(pane.draggingTool===""&&d.toolRows[1].indexOf("1:0")==d.toolRows[1].indexOf("2:4")-1&&!d.toolRows[0].includes("1:0")&&d.paneOneActiveButton===activeBefore,"exact committed before Shape and no drag activation "+JSON.stringify(d.toolRows)))return;
       if(!check(click(pen)&&d.paneOneActiveButton==="1:0","moved tool still selects exact Pen ID"))return;
       before=JSON.stringify(d.toolRows);destination=Qt.point(-30,-30);
       pointer.mousePress(pen,pen.width/2,pen.height/2,Qt.LeftButton,Qt.NoModifier,0);
       pointer.mouseMove(pen,pen.width/2+8,pen.height/2,10,Qt.LeftButton,Qt.NoModifier);
       pointer.mouseMove(pen,destination.x,destination.y,10,Qt.LeftButton,Qt.NoModifier);step++;return;
    }
    if(step===4){pointer.mouseRelease(pen,destination.x,destination.y,Qt.LeftButton,Qt.NoModifier,0);step++;return;}
    if(step===5){if(!check(JSON.stringify(d.toolRows)===before&&pane.draggingTool===""&&d.paneOneActiveButton==="1:0","outside release cancels without selection"))return;
       if(!check(w.layoutPreferences.flush()&&w.layoutPreferences.confirmedText===d.layoutSnapshotText,"explicit actual atomic save readback "+w.layoutPreferences.statusText))return;
       console.info("SOUL_PERSPECTIVE3D_PASS reorder write");Qt.quit();}
 }}
}
