import QtQuick
import QtTest
import Quickshell
import "components"
ShellRoot{
    id:h
    property int phase:0
    property int ticks:0
    property int commits:0
    property string dispatchedKey:""
    property string dispatchedToken:""
    property bool changeDuringArm:false
    property real midEmberX:0
    property string outDir:Quickshell.env("PA_MANIFEST_OUT")
    TestEvent{id:pointer}
    Window{id:win;visible:true;width:220;height:180;color:"#171717"
        Item{id:stage;anchors.centerIn:parent;width:130;height:150
            BurnButton{id:burn;anchors.centerIn:parent;width:44;height:44;burnTargetKey:"owner:target:v1";activeFocusOnTab:true
                onBurnArmed:key=>{if(h.changeDuringArm)burn.burnTargetKey="owner:changed-during-arm"}
                onBurnCommitRequested:(key,token)=>{h.commits++;h.dispatchedKey=key;h.dispatchedToken=token}
            }
        }
    }
    function find(i,n){if(i.objectName===n)return i;for(const c of i.children){const a=find(c,n);if(a)return a}return null}
    function check(ok,msg){if(!ok){console.error("BURN_TWO_FAIL",phase,msg);Qt.callLater(()=>Qt.exit(1))}return ok}
    function click(button=Qt.LeftButton){return pointer.mouseClick(burn,burn.width/2,burn.height/2,button,Qt.NoModifier,0)}
    function capture(name,next){h.phase=99;check(stage.grabToImage(img=>{if(check(img.saveToFile(outDir+"/"+name+".png"),"capture "+name))h.phase=next}),"grab")}
    Timer{interval:320;repeat:true;running:true;onTriggered:{
        if(++h.ticks>110){h.check(false,"timeout");return}
        const ash=h.find(burn,"burnAshFeedback"),art=h.find(burn,"burnErodedArtwork"),halo=h.find(burn,"burnArtworkHashGlow")
        if(!ash||!art||!halo)return
        if(h.phase===0){win.requestActivate();if(!win.active)return;
            if(!h.check(burn.burnState==="idle"&&!ash.visible&&!art.visible&&!burn.legacyOwnerConfirmation,"default two click idle"))return;
            console.info("BURN_TWO_RENDERER",stage.GraphicsInfo.api);h.capture("burn-two-idle",1);return}
        if(h.phase===1){
            if(!h.check(h.click()&&burn.burnState==="armed"&&h.commits===0&&burn.armLight<.2&&halo.stateOpacity<1&&burn.selected,"first deliberate click lights original multicolor flame"))return;
            if(!h.check(h.click()&&burn.burnState==="armed"&&h.commits===0,"rapid second click cannot commit"))return;
            h.capture("burn-two-armed-start",101);return}
        if(h.phase===101){if(!h.check(burn.armLight>0.05&&burn.armLight<.99,"arm glow visibly ramping"))return;h.capture("burn-two-armed-mid",102);return}
        if(h.phase===102){if(burn.armLight<.99)return;if(!h.check(halo.stateOpacity>.98,"arm reaches full icon/rim glow"))return;h.capture("burn-two-armed",2);return}
        if(h.phase===2){burn.burnTargetKey="owner:target:v2";if(!h.check(burn.burnState==="idle"&&h.commits===0,"target version change disarms"))return;
            if(!h.check(h.click()&&burn.burnState==="armed","new exact first click"))return;
            burn.forceActiveFocus();if(!h.check(pointer.keyClick(Qt.Key_Escape,Qt.NoModifier,0)&&burn.burnState==="idle"&&h.commits===0,"actual Escape no commit"))return;
            if(!h.check(h.click()&&burn.burnState==="armed","re-arm"))return;h.phase=20;return}
        if(h.phase===20){h.phase=3;return}
        if(h.phase===3){if(!h.check(h.click()&&burn.burnWorking&&h.commits===1&&h.dispatchedKey==="owner:target:v2"&&ash.visible&&ash.burnedFraction===0,"second separately deliberate click emits exact owner request and pending Ash "+[burn.burnState,h.commits,h.dispatchedKey,ash.visible,ash.burnedFraction]))return;h.phase++;return}
        if(h.phase===4){
            if(!h.check(ash.elapsed>0&&ash.embers.length>0&&ash.embers.every(e=>e.x<0)&&!burn.finishBurn("wrong",h.dispatchedToken,true,"")&&burn.burnWorking&&h.click()&&h.commits===1,"upward canonical negative-x ember projection, stale receipt and duplicate click refused"))return;
            h.capture("burn-two-working",5);return}
        if(h.phase===5){if(!h.check(burn.finishBurn(h.dispatchedKey,h.dispatchedToken,false,"SYNTHETIC REFUSAL")&&burn.burnState==="failure"&&burn.burnNotice==="SYNTHETIC REFUSAL","exact failure remains actionable, no success"))return;h.phase++;return}
        if(h.phase===6){if(!h.check(h.click()&&burn.burnState==="armed"&&h.commits===1,"fresh deliberate retry arm"))return;h.phase++;return}
        if(h.phase===7){
            if(!h.check(h.click()&&burn.burnWorking&&h.commits===2,"second actual owner request"))return;
            if(!h.check(burn.finishBurn(h.dispatchedKey,h.dispatchedToken,true,"")&&burn.burnState==="success","exact verified success"))return;
            h.capture("burn-two-success",80);return}
        if(h.phase===80){if(!h.check(ash.burnedFraction<1&&ash.frontY<burn.height,"verified upward erosion paced, not instant"))return;h.phase=81;return}
        if(h.phase===81){if(ash.elapsed<1.6)return;if(!h.check(burn.burnState==="success"&&ash.active&&burn.successPresentationMs>=3500,"actual verified success presentation retained and cooling"))return;h.midEmberX=ash.embers.reduce((sum,e)=>sum+e.x,0)/ash.embers.length;h.capture("burn-two-success-mid",82);return}
        if(h.phase===82){if(ash.elapsed<1.95)return;if(!h.check(burn.burnState==="success"&&ash.active&&ash.embers.reduce((sum,e)=>sum+e.x,0)/ash.embers.length<h.midEmberX,"after >2 seconds real embers continue travelling upward"))return;h.capture("burn-two-success-late",8);return}
        if(h.phase===8){if(burn.burnState!=="idle")return;
            burn.reducedMotion=true;if(!h.check(h.click()&&burn.burnState==="armed","reduced-motion still arms"))return;h.phase++;return}
        if(h.phase===9){if(!h.check(h.click()&&burn.burnWorking&&h.commits===3&&ash.reducedMotion&&!ash.active&&ash.burnedFraction===0,"reduced motion refuses animation, still actual owner request"))return;
            if(!h.check(burn.finishBurn(h.dispatchedKey,h.dispatchedToken,false,"CANCELED")&&burn.burnState==="failure","exact owner refusal"))return;
            h.phase++;return}
        if(h.phase===10){
            burn.reducedMotion=false;burn.burnTargetKey="";h.click(Qt.RightButton);if(!h.check(h.commits===3,"unknown target right refused"))return;
            burn.burnTargetKey="owner:target:v3";burn.available=false;h.click(Qt.RightButton);if(!h.check(h.commits===3,"disabled right refused"))return;
            burn.available=true;burn.immediateBurnAllowed=false;h.click(Qt.RightButton);if(!h.check(h.commits===3&&burn.burnState==="idle","protected immediate refused"))return;
            burn.immediateBurnAllowed=true;h.changeDuringArm=true;h.click(Qt.RightButton);if(!h.check(h.commits===3&&burn.burnState==="idle","owner changed target during right preflight"))return;
            h.changeDuringArm=false;burn.burnTargetKey="owner:target:v4";h.phase++;return}
        if(h.phase===11){
            if(!h.check(h.click(Qt.RightButton)&&burn.burnWorking&&h.commits===4&&h.dispatchedKey==="owner:target:v4"&&ash.visible&&ash.burnedFraction===0,"one right pointer reaches exact owner and real pending Ash"))return;
            h.click(Qt.RightButton);if(!h.check(h.commits===4,"right duplicate while pending refused"))return;
            if(!h.check(burn.finishBurn(h.dispatchedKey,h.dispatchedToken,true,""),"right exact success receipt"))return;
            h.click(Qt.RightButton);if(!h.check(h.commits===4,"same completed exact receipt cannot dispatch again"))return;
            burn.burnTargetKey="owner:target:v5";
            if(!h.check(h.click(Qt.RightButton)&&h.commits===5&&burn.burnWorking&&h.dispatchedKey==="owner:target:v5","distinct next target right-click immediately after verified success"))return;
            console.info("BURN_TWO_NATIVE_PASS");Qt.quit()}
    }}
}
