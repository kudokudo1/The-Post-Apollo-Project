import QtQuick
import Quickshell
import "widgets"
import "components/MediaCassettePhysical.js" as Physical

ShellRoot {
    id: witness
    readonly property bool discCase: Quickshell.env("PA_PX7_POINTER_CASE")==="disc"
    property var discReceipt:null
    property bool initialized:false
    property var inserted: null
    property var sibling: null
    property int ticks:0
    property bool idleSent: false
    property point cordTarget: Qt.point(1300,100)
    MediaDeckW {
        id: deck
        menuOpen:true; selectedOutput:Quickshell.screens[0]
        panelWidth:Number(Quickshell.env("PA_PX7_POINTER_WIDTH"))
        panelLeftMargin:550; panelTopMargin:200
        splitHifiPlayers:false; rightSidePanelOpen:true
        recorderMixerMuted:true; cordsVisible:true
        anchors.top:true; anchors.left:true
    }
    // Real unattached analog cord behind the instrument, without a socket
    // or audio claim. Its physical head sits beneath the raised latch.
    MediaDeckApolloSongAnalog {
        id: cord
        sourceScreen:deck.screen
        cordId:"fixture-behind-latch"
        initialA:witness.cordTarget
        initialB:Qt.point(witness.cordTarget.x+90,witness.cordTarget.y+32)
        workspaceManaged:true; workspaceWorking:false; cordsVisible:true
    }
    function find(p,n,seen=[]) {
        if (!p || seen.includes(p)) return null;if(p.objectName===n)return p;seen.push(p);
        if(p.contentItem){const v=find(p.contentItem,n,seen);if(v)return v;}
        for(const list of [p.children,p.data,p.resources]){
            try{for(let i=0;i<(list?.length??0);++i){const v=find(list[i],n,seen);if(v)return v;}}catch(_){}
        }
        return null;
    }
    property var mediaOwner:null
    property var slotOwner:null
    property var mouthOwner:null
    property var captureOwner:null
    property var lowerOwner:null
    function point(i,x,y) {return i?deck.outputSocketPoint(i,x,y):null;}
    function rect(r) {return {x:r.x,y:r.y,width:r.width,height:r.height};}
    Connections {
        target: deck.px7TopMenu?.topLidCap ?? null
        ignoreUnknownSignals:true
        function onPressed(mouse) {
            console.info("PX7_CAP_PRESS",mouse.button,mouse.x,mouse.y,
                deck.px7TopMenu?.lidRaised,deck.px7TopMenu?.glassSettled)
        }
        function onClicked(mouse) {
            console.info("PX7_CAP_CLICK",mouse.button,mouse.x,mouse.y,
                deck.px7TopMenu?.lidRaised,deck.px7TopMenu?.glassSettled)
        }
    }
    Timer {
        interval:180; running:true; repeat:true
        onTriggered: {
            if(!slotOwner)slotOwner=find(deck.contentItem,"mediaDeckPx7CassetteSlot");
            if(!mouthOwner)mouthOwner=find(deck.contentItem,"mediaDeckPx7CassetteMouth");
            if(!captureOwner)captureOwner=find(deck.contentItem,"mediaDeckTakeCapture");
            if(!mediaOwner)mediaOwner=find(deck,"mediaDeckDesktopMediaOwner");
            if(!lowerOwner)lowerOwner=find(deck.contentItem,"mediaDeckPx7MiniDisc");
            const slot=slotOwner,mouth=mouthOwner,capture=captureOwner,media=mediaOwner;
            if (!slot || !mouth || !capture || !media || !lowerOwner || !deck.recorderControlsReady || slot.bayFitScale<=0) return;
            if (!initialized && !discCase) {
                inserted=Physical.issue(Quickshell.env("HOME")+"/fixture-folder",slot.bayFitScale*.8);
                sibling=Physical.issue(Quickshell.env("HOME")+"/fixture-other",slot.bayFitScale*.8);
                if (!inserted || !sibling) {console.error("PX7_POINTER_FAIL receipt");Qt.exit(1);return;}
                slot.physicalTape=inserted;slot.transferred=slot.awaitingFeed=false;
                slot.place(slot.seatDepth,2);
                deck.px7Magazine=[sibling];deck.px7MagazineSelectedId=sibling.id;
                capture.phase="recording";
                deck.recorderTakeBrowserOpen=true;
                initialized=true;
            } else if(!initialized){
                deck.recorderTakeBrowserOpen=true;
                initialized=true;
                idleSent=true;
            }
            if (!discCase && ++ticks===25) {capture.phase="idle";idleSent=true;}
            const loose=media.looseSources.find(item=>item.objectName==="mediaDeckLooseCassette");
            if (!loose) return;
            const menu=deck.px7TopMenu,cap=menu?.topLidCap;
            if (discCase && menu && !discReceipt && menu.fullDiameter>48) {
                discReceipt=Object.freeze({kind:"mini-cdr",identity:"stock:mini-cdr",ref:"",number:0,
                    diameter:menu.fullDiameter*2/3,artwork:Qt.resolvedUrl("assets/media/mini-cdr-blank.svg")});
                deck.px7SeatedDiscs=Object.freeze([discReceipt]);
            }
            const parkedDisc=discReceipt?media.looseSources.find(s=>s.disc===discReceipt):null;
            const center=point(cap,cap?.width/2,cap?.height/2);
            const rim=point(cap,cap?.width*.80,cap?.height*.12);
            if (menu?.lidRaised && menu.glassSettled && center)
                cordTarget=Qt.point(center.x,center.y);
            const g=loose.mountedGrip;
            const m=deck.px7TapeScreenPoint(Qt.point(0,0));
            const target=Qt.point(m.x+(slot.sourceBounds.width*slot.bayFitScale-(inserted?.width??0))/2,m.y+2);
            const mouthPoint=point(mouth,mouth.width/2,mouth.height/2);
            const disc=deck.px7TopPoint();
            console.info("PX7_PHYSICAL_STATE",JSON.stringify({
                busy:!idleSent,slotStage:slot.stage,transferred:slot.transferred,
                seated:!!inserted&&deck.px7CassetteAtMouth===inserted,sibling:!!sibling&&deck.px7Magazine.includes(sibling),
                staged:!!inserted&&deck.px7MagazineStage?.object===inserted,verified:!!deck.px7MagazineStage?.directory,
                token:!!inserted&&loose.token===inserted,pose:rect(loose.pose),grip:rect(g),target,mouth:mouthPoint,
                lid:menu?.lidRaised,settled:menu?.glassSettled,capEnabled:cap?.enabled,
                capCenter:center,capRim:rim,disc,hasDisc:!!discReceipt&&deck.px7TopSeat===discReceipt,
                parkedDisc:parkedDisc?rect(parkedDisc.parkedRect):null,
                discFalling:!!parkedDisc?.recorderFallActive,
                lower:rect(lowerOwner.portOnOutput), lowerReady:deck.px7LowerDiscIntakeReady,
                exactLower:!!discReceipt&&deck.px7LowerEjectReceipt===discReceipt,
                cordBehind:cord.visible && cord.looseLayerState.layer==="bottom",
                cordHead:cord.endpointA.restSeat, browserOpen:deck.recorderTakeBrowserOpen,
                width:deck.panelWidth
            }));
        }
    }
}
