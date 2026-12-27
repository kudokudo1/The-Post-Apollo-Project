import QtQuick
import Quickshell
import "widgets"
ShellRoot {
    id:proof
    MediaDeckPx6FxOneOwner {id:fx;epoch:Quickshell.env("PA_FX1_EPOCH");observing:true}
    property int phase:0
    property int ticks:0
    function near(a,b){return Math.abs(a-b)<.0001}
    function need(ok,why){if(!ok)throw Error(why)}
    Timer {interval:100;running:true;repeat:true
        onTriggered:try{
            proof.need(++proof.ticks<150,"owner timeout "+proof.phase+" "+JSON.stringify(fx.snapshot));
            if(!fx.available)return;
            switch(proof.phase){
            case 0:
                proof.need(!fx.enabled&&!fx.active&&fx.sendLevel("library")===0&&fx.returnLevel===.5,"neutral actual owner");
                proof.need(fx.request("send",.7,"library")&&fx.request("enabled",true),"explicit send+enable");
                proof.phase++;return;
            case 1:
                if(!fx.active||!proof.near(fx.sendLevel("library"),.7))return;
                proof.need(fx.request("return",.3)&&fx.request("send",.1,"library")&&fx.request("send",.2,"library")&&fx.request("send",.4,"library"),"bounded coalesced controls");
                proof.phase++;return;
            case 2:
                if(!proof.near(fx.returnLevel,.3)||!proof.near(fx.sendLevel("library"),.4))return;
                proof.need(fx.active&&fx.request("preset","LARGE"),"real preset replacement");proof.phase++;return;
            case 3:
                if(fx.preset!=="LARGE"||!fx.active)return;
                proof.need(fx.request("enabled",false),"explicit bypass");proof.phase++;return;
            case 4:
                if(fx.enabled||fx.active)return;
                proof.need(proof.near(fx.sendLevel("library"),.4)&&proof.near(fx.returnLevel,.3),"bypass preserves exact stored settings");
                console.info("PX6_FX1_QML_OWNER_PASS");Qt.quit();return;
            }
        }catch(e){console.error("PX6_FX1_QML_OWNER_FAIL",String(e));Qt.exit(1)}
    }
}
