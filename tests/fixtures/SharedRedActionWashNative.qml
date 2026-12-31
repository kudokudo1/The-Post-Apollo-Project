import QtQuick
import QtTest
import Quickshell
import "components"
ShellRoot {
    id:h
    property int phase:0
    property int ticks:0
    property int burnClicks:0
    property int reviewClicks:0
    property int ordinaryClicks:0
    property int idx:0
    property var targets:[]
    property string outDir:Quickshell.env("PA_MANIFEST_OUT")
    TestEvent{id:pointer}
    Window{id:win;visible:true;width:440;height:170;color:"#16141e"
        Item{id:stage;anchors.centerIn:parent;width:400;height:120
            Loader{id:mount;x:18;y:40;active:true;sourceComponent:BurnButton{legacyOwnerConfirmation:true;width:44;height:44;onLeftClicked:h.burnClicks++}}
            ActionButton{id:ordinary;objectName:"fixtureTrashBurnAll";x:78;y:40;width:94;height:44;label:"BURN ALL";accentColor:Colors.red;destructive:true;onLeftClicked:h.ordinaryClicks++}
            TrashLifecycleActionDeck{id:deck;x:190;y:40;actionWidth:84;actionHeight:44;showBurn:true;burnCapable:true;ownerApproved:true;policyReviewed:true;protectedResource:false;retentionHold:false;ownerId:"synthetic";resourceId:"receipt";resourceRevision:"1";resourceRevisionKind:"store-counter";onBurnReviewRequested:(owner,id,rev)=>{if(owner==="synthetic"&&id==="receipt"&&rev==="1")h.reviewClicks++}}
            ActionButton{id:special;x:295;y:40;width:88;height:44;label:"SPECIAL";accentColor:Colors.red;wideGlowEnabled:true;washSafePerimeter:false;idleFillColor:Qt.tint(Colors.black,Qt.alpha(Colors.red,.4))}
        }
    }
    function find(i,n){if(i.objectName===n)return i;for(const c of i.children){const a=find(c,n);if(a)return a}return null}
    function check(v,msg){if(!v){console.error("RED_WASH_FAIL",phase,idx,msg);Qt.callLater(()=>Qt.exit(1))}return v}
    function burnDeck(){return deck.children.find(c=>c.label==="BURN")}
    function ready(){
        h.targets=[mount.item,ordinary,burnDeck()];
        return h.targets.every(b=>b&&b.visible&&b.available)
    }
    function idle(){
        return ready()&&h.targets.every(b=>{
            const face=find(b,"actionButtonWashSafeFace"),soft=find(b,"actionButtonBroadSoftGlow"),wide=find(b,"actionButtonBroadWideGlow");
            return b.washSafePerimeter&&!b.wideGlowEnabled&&b.fillColor===Colors.black&&face.visible&&face.color===b.color&&!soft.visible&&!wide.visible
        })&&special.wideGlowEnabled&&!special.washSafePerimeter&&find(special,"actionButtonBroadWideGlow").visible&&!find(special,"actionButtonWashSafeFace").visible
    }
    function capture(name,next){
        h.phase=99;check(stage.grabToImage(img=>{if(check(img.saveToFile(outDir+"/"+name+".png"),"capture "+name))h.phase=next}),"grab")
    }
    Timer{interval:180;repeat:true;running:true;onTriggered:{
        if(++h.ticks>120){h.check(false,"timeout");return}
        if(h.phase===0){win.requestActivate();if(!win.active||!h.ready())return;
            if(!h.check(h.idle(),"ordinary initial black face, protected rim; actual special opt-in retained"))return;
            console.info("RED_WASH_RENDERER",stage.GraphicsInfo.api);h.capture("red-idle",1);return
        }
        if(h.phase===1){const b=h.targets[h.idx],p=b.mapToItem(win.contentItem,b.width/2,b.height/2);
            pointer.mouseMove(win.contentItem,p.x,p.y,0,Qt.NoButton,Qt.NoModifier);h.phase=2;return}
        if(h.phase===2){const b=h.targets[h.idx];if(!h.check(b.hovered&&b.fillColor===Colors.yellow&&b.contentGlowColor===Colors.red&&b.foregroundColor===Colors.white,"genuine red hover yellow/white and red glow"))return;
            h.capture("red-hover-"+h.idx,3);return}
        if(h.phase===3){const b=h.targets[h.idx];if(!h.check(pointer.mousePress(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual press"))return;h.phase=4;return}
        if(h.phase===4){const b=h.targets[h.idx];if(!h.check(b.pressed&&b.fillColor===b.destructiveColor&&b.destructive,"real destructive pressed face"))return;
            h.capture("red-press-"+h.idx,5);return}
        if(h.phase===5){const b=h.targets[h.idx];if(!h.check(pointer.mouseRelease(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual release"))return;
            if(++h.idx<3){h.phase=1;return;}
            pointer.mouseMove(win.contentItem,10,10,0,Qt.NoButton,Qt.NoModifier);h.phase=6;return}
        if(h.phase===6){if(!h.check(h.burnClicks===1&&h.ordinaryClicks===1&&h.reviewClicks===1&&h.idle(),"real exact review/click only; return to black"))return;
            stage.visible=false;mount.active=false;h.phase=7;return}
        if(h.phase===7){mount.active=true;stage.visible=true;h.phase=8;return}
        if(h.phase===8){if(!h.check(h.idle(),"all ordinary faces restored on actual hide/show and Burn remount"))return;h.capture("red-reopen",9);return}
        if(h.phase===9){console.info("RED_WASH_NATIVE_PASS");Qt.quit()}
    }}
}
