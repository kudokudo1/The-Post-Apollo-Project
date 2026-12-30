import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
ShellRoot{
 id:h
 property int ticks:0
 TestEvent{id:pointer}
 PanelWindow{
  screen:Quickshell.screens[0];anchors{top:true;left:true}
  implicitWidth:160;implicitHeight:80
  SoulDependencySetupButton{id:setup;width:150;height:25}
 }
 Timer{interval:250;running:true;repeat:true;onTriggered:{
  if(++h.ticks>60){console.error("SOUL_DEPENDENCY_SETUP_FAIL timeout");Qt.exit(1);return;}
  if(h.ticks===2){if(setup.status!==""||!pointer.mouseClick(setup,70,12,Qt.LeftButton,Qt.NoModifier,0)){console.error("SOUL_DEPENDENCY_SETUP_FAIL pointer");Qt.exit(1);}return;}
  if(!setup.status)return;
  if(setup.status==="SETUP UNAVAILABLE"){console.error("SOUL_DEPENDENCY_SETUP_FAIL invalid helper receipt");Qt.exit(1);return;}
  // A private review terminal may open, but the fixture never types INSTALL.
  console.info("SOUL_DEPENDENCY_SETUP_PASS",setup.status);Qt.quit();
 }}
}
