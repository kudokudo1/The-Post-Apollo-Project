import QtQuick
import QtQuick.Window
import Quickshell
import "./components" as Shared

// Real shared feed, entirely synthetic conversation owner. No transport,
// credentials, saved content or real outgoing messages.
ShellRoot {
    id: shell
    property int stage:0
    property int ticks:0
    property int sends:0
    function child(name) {
        return feed.children.find(item=>item.objectName===name)??null;
    }
    function check(ok,why) {
        if(!ok){console.error("CONVERSATION_LOADING_FAIL "+why);Qt.callLater(()=>Qt.exit(1))}
        return ok;
    }
    Window {
        id:scene;width:480;height:360;visible:true
        Shared.ConversationFeed {
            id:feed;anchors.fill:parent
            conversation:({id:"fixture",displayNameInProfile:"Synthetic"})
            messages:[]
            loading:true
            onSendRequested: shell.sends++
        }
    }
    Timer {
        interval:100;running:true;repeat:true
        onTriggered:{
            if(++shell.ticks>60){shell.check(false,"timeout stage "+shell.stage);stop();return}
            const art=shell.child("conversationLoadingArtwork");
            const caption=shell.child("conversationLoadingText");
            const err=shell.child("conversationErrorText");
            if(!art||!caption||!err)return;
            switch(shell.stage){
            case 0:
                if(art.rotationAngle===0)return;
                if(!shell.check(art.visible&&caption.visible&&caption.text==="LOADING..."&&art.animationActive
                     &&art.filledTailCount===0&&art.phase==="running"&&!err.visible,"unknown real feed placeholder"))return;
                feed.messages=[{direction:"incoming",body:"Synthetic already-loaded row"}];
                shell.stage++;break;
            case 1:
                if(!shell.check(!art.visible&&!caption.visible&&!art.animationActive&&art.rotationAngle===0,
                     "existing rows prevent duplicate placeholder even while older history is loading"))return;
                feed.loading=false;feed.messages=[];
                shell.stage++;break;
            case 2:
                if(!shell.check(!art.visible&&!art.animationActive&&art.filledTailCount===0,"settlement hides without guessing success"))return;
                feed.loading=true;
                shell.stage++;break;
            case 3:
                if(art.rotationAngle===0)return;
                feed.error="Synthetic history failure";
                shell.stage++;break;
            case 4:
                if(!shell.check(!art.visible&&!caption.visible&&!art.animationActive&&art.rotationAngle===0&&err.visible,
                     "existing error wins even if upstream remains loading"))return;
                feed.error="";
                feed.visible=false;
                shell.stage++;break;
            case 5:
                if(!shell.check(!art.animationActive&&art.rotationAngle===0,"hidden feed stops motion"))return;
                feed.visible=true;
                feed.conversation=null;
                shell.stage++;break;
            case 6:
                if(!shell.check(!art.visible&&!art.animationActive&&shell.sends===0,"no selected conversation and no invented action"))return;
                console.info("CONVERSATION_LOADING_PASS");Qt.callLater(()=>Qt.exit(0));stop();break;
            }
        }
    }
}
