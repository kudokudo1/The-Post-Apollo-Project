import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
 id: t
 property int phase:0
 property int ticks:0
 TestEvent{id:pointer}
 MediaDeckW{id:deck; menuOpen:true; selectedOutput:Quickshell.screens[0]; anchors.top:true; anchors.left:true
     panelLeftMargin:460; panelWidth:400; splitHifiPlayers:false}
 MediaDeckApolloSongAnalog{id:cable; cordId:"typed-native-witness"; sourceScreen:deck.screen; registry:deck.patchRegistry
     initialA:Qt.point(300,100); initialB:Qt.point(400,100)}
 readonly property var cap: find(deck.contentItem, "mediaDeckTakeCapture")
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const f=find(c,n);if(f)return f;}return null;}
 function rec(){const k=find(deck.contentItem,"mediaDeckRecorderTransport_record");return k?.visible&&k?.available&&pointer.mouseClick(k,k.width/2,k.height/2,Qt.LeftButton,Qt.NoModifier,0);}
 function fail(w){console.error("PATCH_RECORD_FAIL "+w);Qt.exit(1);}
 Timer {interval:130;running:true;repeat:true
  onTriggered:{
   if(++ticks>135){fail("timeout "+phase+" "+cap?.errorText+" "+cap?.phase+" "+cap?.patchTicket+" "+deck.px6ChannelSurface?.audioOutputEpoch("px6:main-mix-out"));return;}
   const output="px6:main-mix-out", input="px7:patch-1";
   switch(phase){
    case 0:
      deck.rightSidePanelOpen=true; deck.sideMixerOpen=true; deck.recorderInputPosition=2;phase++;return;
    case 1:
      if(!cap||!deck.px6ChannelSurface?.audioOutputEpoch(output)||!deck.patchRegistry.current(input)?.visible||!deck.patchRegistry.current(output)?.visible)return;
      if(cap.canRecord||cap.busy){fail("was armed without seated cord");return;}
      if(!deck.patchRegistry.attach(cable.firstId,output,"cable")){fail("output claim");return;}
      cable.endpointA.socketKey=output;
      if(cap.canRecord){fail("one end armed");return;}
      if(!deck.patchRegistry.attach(cable.secondId,input,"cable")){fail("input claim");return;}
      cable.endpointB.socketKey=input;
      phase++;return;
    case 2:
      if(!cap.canRecord)return;
      if(cap.busy){fail("autostart");return;}
      if(rec())phase++;return;
    case 3:
      if(!cap.recording||cap.captureLeft<.01||cap.captureRight<.01)return;
      deck.patchRegistry.detach(cable.secondId);
      cable.endpointB.socketKey="";
      phase++;return;
    case 4:
      if(cap.busy||!cap.lastTake)return;
      if(cap.canRecord){fail("open cable armed");return;}
      console.info("PATCH_RECORD_PASS "+cap.lastTake);Qt.exit(0);return;
   }
  }
 }
}
