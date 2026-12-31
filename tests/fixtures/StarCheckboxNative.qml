import QtQuick
import QtTest
import Quickshell
import "components"
ShellRoot {
    id: root
    property int step: 0
    property int ticks: 0
    property bool owner: false
    property int calls: 0
    property bool waiting: false
    TestEvent { id: pointer }
    Window {
        id: win; visible: true; width: 330; height: 190; color:"#17131f"
        ApolloCheckBox { id: basic; x:12;y:12;width:150;height:28;text:"Native option";accentColor:"#ff8000" }
        ApolloCheckBox { id: disabled; x:12;y:45;width:150;height:28;text:"Disabled";enabled:false }
        StarCheckModeButton { id: custom;x:12;y:80;width:190;height:28;labelText:"Profile owner";selected:root.owner;onTriggered:{root.calls++;root.owner=!root.owner} }
        ApolloCheckBox { id: bound;x:12;y:115;width:250;height:28;text:"Authoritative";checked:root.owner;nextCheckState:()=>root.owner?Qt.Checked:Qt.Unchecked;onClicked:root.calls++ }
    }
    function check(ok,msg){if(!ok){console.error("STAR_CHECKBOX_FAIL star checkbox",step,msg);waiting=true;Qt.exit(1);}return ok}
    function capture(item,name,next){waiting=true;item.grabToImage(img=>{if(!check(img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture"))return;waiting=false;step=next})}
    Timer { interval:170;repeat:true;running:true;onTriggered:{
        if(waiting)return;if(++ticks>100){check(false,"timeout");return}
        if(Quickshell.env("SOUL_SNAP_PHASE")==="read"){console.info("STAR_CHECKBOX_PASS checkbox read");Qt.quit();return}
        if(step===0){win.requestActivate();if(!win.active)return;capture(basic.indicator,"hollow",1);return}
        if(step===1){pointer.mouseClick(basic,9,14,Qt.LeftButton,Qt.NoModifier,0);if(!check(basic.checked&&basic.indicator.checked,"native pointer check"))return;capture(basic.indicator,"solid",2);return}
        if(step===2){basic.forceActiveFocus();pointer.keyClick(Qt.Key_Space,Qt.NoModifier,0);if(!check(!basic.checked,"native Space uncheck"))return;pointer.mouseClick(disabled,9,14,Qt.LeftButton,Qt.NoModifier,0);if(!check(!disabled.checked,"disabled pointer refusal"))return;step++;return}
        if(step===3){pointer.mouseClick(custom,70,14,Qt.LeftButton,Qt.NoModifier,0);if(!check(root.owner&&root.calls===1&&custom.selected&&bound.checked,"model-owned pointer exactly once"))return;custom.forceActiveFocus();pointer.keyClick(Qt.Key_Space,Qt.NoModifier,0);if(!check(!root.owner&&root.calls===2&&!bound.checked,"model-owned keyboard exactly once"))return;pointer.mouseClick(bound,50,14,Qt.LeftButton,Qt.NoModifier,0);if(!check(!bound.checked&&root.calls===3,"read-only model request preserved"))return;capture(win.contentItem,"comparison",4);return}
        if(step===4){console.info("STAR_CHECKBOX_PASS checkbox native");Qt.quit()}
    }}
}
