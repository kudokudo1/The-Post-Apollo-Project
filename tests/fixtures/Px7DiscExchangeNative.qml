import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id:witness
    TestEvent {id:pointer}
    property int phase:0
    property int ticks:0
    property bool stepping:false
    property var firstDisc:null
    property var secondDisc:null
    readonly property string one:"file:///tmp/fixture-old.wav"
    readonly property string two:"file:///tmp/fixture-new.wav"
    readonly property string three:"file:///tmp/fixture-newest.wav"
    MediaDeckW {
        id:deck
        menuOpen:true; selectedOutput:Quickshell.screens[0]; panelLeftMargin:500
        panelWidth:Number(Quickshell.env("PA_PX7_EXCHANGE_WIDTH")); splitHifiPlayers:false
        rightSidePanelOpen:true; anchors.top:true; anchors.left:true
    }
    function find(p,n) {
        if(!p)return null;if(p.objectName===n)return p;
        for(const c of p.children??[]){const hit=find(c,n);if(hit)return hit;}
        return null;
    }
    function ck(ok,msg){if(!ok)throw Error(msg);}
    function click(item,button=Qt.LeftButton){pointer.mouseClick(item,item.width/2,item.height/2,button,Qt.NoModifier,0);}
    Timer {
        interval:150;repeat:true;running:true
        onTriggered:{
            if(witness.stepping)return;witness.stepping=true;
            try{
                if(++witness.ticks>115)throw Error("timeout phase "+witness.phase);
                const recorder=find(deck.contentItem,"mediaDeckSideRecorder");
                if(!recorder||!deck.recorderControlsReady)return;
                if(witness.phase===0){
                    recorder.recordPort.savedTakes=[one,two];
                    recorder.recordPort.savedTakeIdentities={[one]:"old", [two]:"new"};
                    recorder.selectedTake=one;
                    deck.recorderTakeBrowserOpen=true;
                    witness.phase++;return;
                }
                const menu=deck.px7TopMenu,plus=find(deck.contentItem,"mediaDeckRecorderTakeNext"),minus=find(deck.contentItem,"mediaDeckRecorderTakePrevious");
                if(!menu?.glassSettled||!plus||!minus)return;
                const globe=find(menu,"mediaDeckPx7MediaGlobe");
                if(!globe?.visible && witness.phase<5)return;
                switch(witness.phase){
                case 1:
                    ck(menu.frontEntry===two,"newest shown above previous selected take "+menu.frontEntry);
                    if(!minus.available)return;
                    click(minus);
                    ck(menu.frontEntry===one&&menu.exchangeFrom?.ref===two,"minus exchanges exact prior disc");
                    ck(menu.exchangeProgress<1&&globe.exchangeDisc?.ref===two,"animated outgoing globe receipt");
                    witness.phase++;return;
                case 2:
                    if(menu.exchangeProgress<1||!plus.available)return;
                    ck(globe.disc?.ref===one&& !globe.exchangeDisc,"settled old disc");
                    click(plus);
                    ck(menu.frontEntry===two&&menu.exchangeFrom?.ref===one,"plus exchanges exact opposite disc");
                    witness.phase++;return;
                case 3:
                    if(menu.exchangeProgress<1)return;
                    recorder.recordPort.savedTakeIdentities={[one]:"old",[two]:"new",[three]:"newest"};
                    recorder.recordPort.savedTakes=[one,two,three];
                    witness.phase++;return;
                case 4:
                    ck(menu.frontEntry===three,"new recording goes to top");
                    ck(!recorder.playing,"no autoplay");
                    if(!menu.topLidCap.enabled)return;
                    click(menu.topLidCap,Qt.LeftButton);witness.phase++;return;
                case 5:
                    if(!menu.lidRaised||!menu.glassSettled)return;
                    ck(deck.recorderTakeBrowserOpen,"left opens hatch only");
                    click(menu.topLidCap,Qt.MiddleButton);witness.phase++;return;
                case 6:
                    if(menu.lidRaised||!menu.glassSettled)return;
                    ck(deck.recorderTakeBrowserOpen,"middle closes hatch only");
                    click(menu.topLidCap,Qt.MiddleButton);witness.phase++;return;
                case 7:
                    if(!menu.lidRaised||!menu.glassSettled)return;
                    ck(deck.recorderTakeBrowserOpen,"middle opens hatch only");
                    click(menu.topLidCap,Qt.LeftButton);witness.phase++;return;
                case 8:
                    if(menu.lidRaised||!menu.glassSettled)return;
                    ck(deck.recorderTakeBrowserOpen,"left closes hatch only");
                    const first=Object.freeze({kind:"mini-cdr",identity:"stock:mini-cdr",ref:"",number:0,
                        artwork:Quickshell.shellPath("assets/media/mini-cdr-blank.svg"),diameter:menu.discDiameter});
                    const second=Object.freeze({kind:"data-cdr",identity:"stock:data-cdr",ref:"",number:0,
                        artwork:Quickshell.shellPath("assets/media/data-cdr-blank.svg"),diameter:menu.fullDiameter});
                    witness.firstDisc=first;witness.secondDisc=second;
                    deck.px7SeatedDiscs=Object.freeze([first,second]);
                    witness.phase++;return;
                case 9:
                    if(!plus.available)return;
                    click(plus);
                    ck(deck.px7TopSeat===witness.firstDisc&&menu.exchangeFrom===witness.secondDisc,"seated plus exact visual exchange");
                    witness.phase++;return;
                case 10:
                    if(menu.exchangeProgress<1||!minus.available)return;
                    click(minus);
                    ck(deck.px7TopSeat===witness.secondDisc&&menu.exchangeFrom===witness.firstDisc,"seated minus exact visual exchange");
                    witness.phase++;return;
                case 11:
                    if(menu.exchangeProgress<1)return;
                    ck(!recorder.playing,"no audio starts on exchange");
                    console.info("PX7_DISC_EXCHANGE_NATIVE_PASS",deck.panelWidth);
                    running=false;Qt.callLater(()=>Qt.exit(0));return;
                }
            }catch(e){console.error("PX7_DISC_EXCHANGE_NATIVE_FAIL",witness.phase,e);running=false;Qt.callLater(()=>Qt.exit(1));}
            finally{witness.stepping=false;}
        }
    }
}
