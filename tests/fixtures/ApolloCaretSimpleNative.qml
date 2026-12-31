import QtQuick
import QtTest
import Quickshell
import "components"
import "widgets"
ShellRoot{id:h
 property int ticks:0;property int phase:0;onPhaseChanged:console.info("CARET_PHASE",phase)
 property int commandCount:0;property int receivedNumber:0;property bool captured:false;property bool advancing:false
 QtObject{id:fakeWifi;property bool needsPassword:true;property bool canEnterPassword:true;property bool canUseSavedCredentials:false;property var pendingTarget:({});function validPassword(v){return v.length>=8;}function securityLabel(v){return "FIXTURE";}function submitPassword(v){h.commandCount++;return true;}function cancelPassword(){return true;}}
 TestEvent{id:pointer}
 Window{id:w;visible:true;width:560;height:440;color:Colors.black
  Column{anchors.fill:parent;spacing:10;visible:h.phase<9||h.phase===20
   ApolloTextInput{id:narrow;width:24;height:25;text:"255";color:Colors.white;font.pixelSize:9;horizontalAlignment:TextInput.AlignRight;clip:true}
   ApolloTextInput{id:line;width:200;height:30;text:"hello";color:Colors.white;font.pixelSize:12;verticalAlignment:TextInput.AlignVCenter;selectByMouse:true}
   ApolloTextEdit{id:multi;width:200;height:90;text:"one\ntwo";color:Colors.white;font.pixelSize:12;selectByMouse:true}
   NetworkWifiPasswordPane{id:wifi;width:300;height:implicitHeight;actionOwner:fakeWifi}
   SoulNumberField{id:soul;width:240;fieldId:"fixture";label:"SOUL WIDTH";value:50;minimum:1;maximum:100;onValueRequested:v=>h.receivedNumber=v}
   PromptCompactInput{id:compact;width:300;height:28;objectName:"fixtureCompact";font.pixelSize:12;color:Colors.white;text:"compact"}
   PromptTextEditor{id:prompt;width:300;height:30;singleLine:true;text:"prompt"}

  }
  PrismKnowledgeReader{id:prism;visible:h.phase===9||h.phase===10;width:720;height:650;referenceOpen:true;catalog:[{id:"fixture",classification:"shared-rules-source",title:"Fixture"}]}
  CreationStationSurface{id:creation;visible:h.phase>=11&&h.phase<20;x:30;y:30;width:1120;height:720;menuOpen:visible}
 }
 function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function find(i,name="apolloWritingCaret"){if(i.objectName===name)return i;for(const c of i.children||[]){const r=find(c,name);if(r)return r;}return null;}
 function check(ok,msg){if(!ok){console.error("CARET_FAIL",msg);Qt.exit(1);}return ok;}
 Timer{interval:200;repeat:true;running:true;onTriggered:{
 if(h.advancing)return;h.advancing=true;try{
 if(++h.ticks>90){h.check(false,"timeout phase="+h.phase);return;}
 if(h.phase===0){w.requestActivate();line.forceActiveFocus();line.cursorPosition=2;h.phase++;return;}
 if(h.phase===1){const c=h.find(line);if(!c||!c.visible)return;const p=c.mapToItem(line,0,0);console.info("CARET_SINGLE",p.x,p.y,line.cursorRectangle.x,line.cursorRectangle.y,c.width,c.height);if(!h.check(Math.abs(p.x-(line.cursorRectangle.x-1))<1&&Math.abs(p.y-line.cursorRectangle.y)<1,"actual insertion geometry"))return;multi.forceActiveFocus();multi.cursorPosition=5;h.phase++;return;}
 if(h.phase===2){const c=h.find(multi);if(!c||!c.visible)return;const p=c.mapToItem(multi,0,0);console.info("CARET_MULTI",p.x,p.y,multi.cursorRectangle.x,multi.cursorRectangle.y,c.width,c.height);if(!h.check(Math.abs(p.x-(multi.cursorRectangle.x-1))<1&&Math.abs(p.y-multi.cursorRectangle.y)<1,"multiline insertion geometry"))return;narrow.forceActiveFocus();narrow.cursorPosition=narrow.text.length;h.phase=20;return;}
 if(h.phase===20){const c=h.find(narrow);if(!c||!c.visible)return;const p=c.mapToItem(narrow,0,0);if(!h.check(p.x>=-0.5&&p.x+c.width*c.scale<=narrow.width+0.5&&c.scale<=1,"tiny right-aligned input keeps decorative hand inside its clip"))return;h.phase=3;return;}
 if(h.phase===3){const f=h.find(wifi,"networkWifiPassword");if(!f)return;f.forceActiveFocus();f.text="fixture-not-secret";f.cursorPosition=5;h.phase++;return;}
 if(h.phase===4){const f=h.find(wifi,"networkWifiPassword"),c=h.find(f);if(!c||!c.visible)return;if(!h.check(f.echoMode===TextInput.Password&&f.displayText!==f.text&&f.selectByMouse===false&&h.commandCount===0,"masked native field, no command"))return;const p=c.mapToItem(f,0,0);if(!h.check(Math.abs(p.x-f.cursorRectangle.x+1)<1,"Wi-Fi caret"))return;const field=h.find(soul,"soulArtboardInput_fixture");field.forceActiveFocus();field.selectAll();pointer.keyClick(Qt.Key_8,Qt.NoModifier,0);pointer.keyClick(Qt.Key_0,Qt.NoModifier,0);h.phase++;return;}
 if(h.phase===5){const f=h.find(soul,"soulArtboardInput_fixture"),c=h.find(f);if(!c||!c.visible)return;if(!h.check(f.acceptableInput&&f.text==="80","Soul native validator and typing"))return;pointer.keyClick(Qt.Key_Return,Qt.NoModifier,0);if(!h.check(h.receivedNumber===80,"Soul existing commit"))return;compact.forceActiveFocus();compact.cursorPosition=3;h.phase++;return;}
 if(h.phase===6){const c=h.find(compact);if(!c||!c.visible)return;const p=c.mapToItem(compact,0,0);if(!h.check(Math.abs(p.x-compact.cursorRectangle.x+1)<1,"shared compact caret"))return;prompt.editor.forceActiveFocus();prompt.editor.cursorPosition=2;h.phase++;return;}
 if(h.phase===7){const c=h.find(prompt,"compactPromptCaret");if(!c||!c.visible)return;if(!h.check(!h.find(compact)?.visible,"focus transfer hides previous caret"))return;const p=c.mapToItem(prompt.editor,0,0);if(!h.check(Math.abs(p.x-prompt.editor.cursorRectangle.x+1)<1,"shared prompt compact caret"))return;w.contentItem.grabToImage(img=>{h.captured=img.saveToFile(Quickshell.env("PA_CARET_OUT")+"/caret-native.png")});h.phase++;return;}
 if(h.phase===8&&h.captured){h.phase++;return;}
 if(h.phase===9){prism.referenceOpen=true;const f=h.find(prism,"prismKnowledgeReferencePrompt");if(!f||!f.visible||!f.enabled)return;f.forceActiveFocus();f.text="fixture-local-reference";f.cursorPosition=7;h.phase++;return;}
 if(h.phase===10){const f=h.find(prism,"prismKnowledgeReferencePrompt"),c=h.find(f);if(!c||!c.visible)return;const p=c.mapToItem(f,0,0);if(!h.check(Math.abs(p.x-f.cursorRectangle.x+1)<1,"Projector/Prism actual reference caret"))return;h.phase++;return;}
 if(h.phase===11){if(h.click(h.find(creation,"creationStationMode_actions")))h.phase++;return;}
 if(h.phase===12){if(h.click(h.find(creation,"creationStationMachineMode_input")))h.phase++;return;}
 if(h.phase===13){const p=h.find(creation,"creationStationInputPane"),field=p?h.find(p,"creationStationInputFamily_search"):null;if(field&&h.click(field))h.phase++;return;}
 if(h.phase===14){const f=h.find(creation,"creationStationInputEditor");if(!f||!f.visible)return;f.forceActiveFocus();pointer.keyClick(Qt.Key_C,Qt.NoModifier,0);h.phase++;return;}
 if(h.phase===15){const f=h.find(creation,"creationStationInputEditor"),c=h.find(f);if(!c||!c.visible)return;const p=c.mapToItem(f,0,0);if(!h.check(Math.abs(p.x-f.cursorRectangle.x+1)<1&&f.text.toLowerCase().includes("c"),"Creation Station actual compact search writing caret and typing"))return;console.info("CARET_PASS native single/multiline, Wi-Fi masked, Soul validator, shared compact prompt, Prism reference and Creation Station compact focus");Qt.quit();}
 }finally{h.advancing=false;}
 }}
}
