import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components"
ShellRoot {
    id: h
    TestCase { id: pointer; when:false }
    property int phase: 0; property int ticks: 0
    MediaDeckTypedCordRegistry {
        id: bank
        rows: [
            {key:"optical:hdmi",kind:"hdmi",role:"out",visible:true,seat:Qt.point(350,450),angle:180},
            {key:"tray:hdmi",kind:"hdmi",role:"in",visible:true,seat:Qt.point(650,450),angle:180},
            {key:"tray:hdmi-top",kind:"hdmi",role:"",visible:true,seat:Qt.point(650,300),angle:180}
        ]
    }
    MediaDeckHdmiLead {
        id: cable
        cordId:"private-hdmi-switch"; sourceScreen:Quickshell.screens[0]; hardwareScale:.8; registry:bank
        initialA:Qt.point(350,300); initialB:Qt.point(650,300)
        firstLooseAngle:0; secondLooseAngle:180
        retainedLeadLength:340
    }
    MediaDeckTypedCordRegistry {
        id: rcaBank
        rows:[{key:"r-a",kind:"rca:video",role:"in",visible:true,seat:Qt.point(180,680),angle:180},
            {key:"r-b",kind:"rca:video",role:"in",visible:true,seat:Qt.point(390,680),angle:180},
            {key:"r-out",kind:"rca:video",role:"out",visible:true,seat:Qt.point(110,730),angle:180},
            {key:"other-family",kind:"rca:left",role:"out",visible:true,seat:Qt.point(80,690),angle:180},
            {key:"stock-receiver",kind:"rca:left",role:"in",visible:true,seat:Qt.point(460,500),angle:180}]
    }
    MediaDeckRcaLead {
        id: rca; cordId:"private-rejection-rca"; channel:"video"
        sourceScreen:Quickshell.screens[0]; hardwareScale:.8; registry:rcaBank
        initialA:Qt.point(180,570);initialB:Qt.point(390,570);retainedLeadLength:440
    }
    MediaDeckRcaLead {
        id: stockRca; cordId:"private-rca-stock";channel:"left"
        sourceScreen:Quickshell.screens[0];hardwareScale:.8;registry:rcaBank
        initialSocket:"stock-receiver";initialB:Qt.point(570,570);retainedLeadLength:300
    }
    MediaDeckVisualPatchRegistry {
        id: analogBank
        rows:[{id:"a-1",role:"in",visible:true,point:Qt.point(640,690),angle:180,audioSignal:"stereo"},
            {id:"a-2",role:"in",visible:true,point:Qt.point(890,690),angle:180,audioSignal:"stereo"}]
    }
    MediaDeckApolloSongAnalog {
        id: analog; cordId:"private-rejection-analog";registry:analogBank
        sourceScreen:Quickshell.screens[0];hardwareScale:.8
        initialA:Qt.point(640,590);initialB:Qt.point(890,590);retainedLeadLength:400
    }
    function dragNeck(end,fit) {
        const x=end.width/2,y=end.height/2,angle=fit.angle*Math.PI/180;
        const dx=fit.seat.x-Math.sin(angle)*end.reliefJoin-end.tail.x;
        const dy=fit.seat.y+Math.cos(angle)*end.reliefJoin-end.tail.y;
        pointer.mousePress(end,x,y,Qt.LeftButton,Qt.NoModifier,0);
        pointer.mouseMove(end,x+dx,y+dy,30,Qt.LeftButton,Qt.NoModifier);
        pointer.mouseRelease(end,x+dx,y+dy,Qt.LeftButton,Qt.NoModifier,0);
    }
    function switchGrip(cord) { return find(find(cord.contentItem,cord.switchName),"mediaDeckInlineModeGrip"); }
    function clickSwitch(cord,button,fraction=.5) {
        const target=switchGrip(cord);
        pointer.mouseClick(target,target.width*fraction,target.height/2,button,Qt.NoModifier,0);
    }
    function find(item,name) {
        if (!item) return null;
        if (item.objectName===name) return item;
        for (const child of item.children??[]) {const hit=find(child,name); if(hit)return hit}
        return null;
    }
    function fail(msg) {timer.stop(); console.error("HDMI_SWITCH_FAIL",phase,msg);Qt.exit(1)}
    function check(ok,msg) {if(!ok)fail(msg);return ok}
    Timer {
        id: timer; running:true;repeat:true;interval:200
        onTriggered: {
            if(++h.ticks>80)return h.fail("timeout");
            const control=h.find(cable.contentItem,cable.switchName);
            const hit=h.find(control,"mediaDeckInlineModeGrip");
            if(!control?.visible || !hit)return;
            switch(h.phase) {
            case 0:
                if(!h.check(control.canPick&&cable.inlineMode==="in","initial loose switch unavailable"))return;
                const right=hit.mapToItem(cable.contentItem,hit.width*.75,hit.height/2);
                console.info("HDMI_SWITCH_AT",Math.round(right.x),Math.round(right.y));

                h.phase++; return;
            case 1:
                if(cable.inlineMode!=="out")return;
                if(!h.check(cable.explicitDirection==="out" && !cable.directionAdmits(bank.rows[0],cable.firstId)
                  && cable.directionAdmits(bank.rows[1],cable.firstId) && cable.directionAdmits(bank.rows[0],cable.secondId),"explicit route guard"))return;
                pointer.mouseClick(hit,hit.width*.75,hit.height/2);
                if(!h.check(cable.explicitDirection==="out","clicking already-selected OUT reverses selector"))return;
                pointer.mouseClick(hit,hit.width*.25,hit.height/2);
                if(!h.check(cable.explicitDirection==="in","native Qt click did not toggle back"))return;
                bank.commit("optical:hdmi","hdmi",cable.firstId); cable.endpointA.socketKey="optical:hdmi";
                bank.commit("tray:hdmi","hdmi",cable.secondId); cable.endpointB.socketKey="tray:hdmi";
                h.phase++;return;
            case 2:
                if(!bank.opticalHdmiLinked)return;
                if(!h.check(!control.canPick&&control.canReject&&hit.enabled&&cable.inlineMode==="in","typed pair not protected"))return;
                // Actual pointer attempts the locked opposite mode. Paint-only
                // rejection must not alter either exact claim or route.
                pointer.mouseClick(hit,hit.width*.75,hit.height/2);
                if(!h.check(control.directionRejected && cable.endpointA.rejectedSignal
                    && cable.endpointB.rejectedSignal && bank.opticalHdmiLinked,
                    "denied switch must illuminate both seated ends, preserve route"))return;
                cable.inlineSwitchAction("out");
                if(!h.check(cable.explicitDirection==="in" && bank.opticalHdmiLinked,"blocked action changed existing route"))return;
                pointer.mouseClick(hit,hit.width*.25,hit.height/2);
                if(!h.check(!control.directionRejected && bank.opticalHdmiLinked,"reversion clears only visual denial"))return;
                const saved=bank.rows;
                bank.rows=saved.map(r=>r.key==="optical:hdmi"?Object.assign({},r,{role:"in"}):r);
                if(!h.check(cable.directionFault && !bank.opticalHdmiLinked
                    && cable.endpointA.rejectedSignal && cable.endpointB.rejectedSignal,"occupied role change revokes signal"))return;
                bank.rows=saved;
                if(!h.check(!cable.directionFault && bank.opticalHdmiLinked,"restored role revalidates exact existing claims"))return;
                bank.release(cable.firstId); cable.endpointA.socketKey="";
                if(!h.check(!control.canPick && cable.inlineMode==="in","single typed end must still lock direction"))return;
                bank.release(cable.secondId); cable.endpointB.socketKey="";
                h.phase++;return;
            case 3:
                if(!control.canPick)return;
                if(!h.check(!control.directionRejected && !cable.endpointA.rejectedSignal && !cable.endpointB.rejectedSignal,"unplug clears red feedback"))return;
                pointer.mouseClick(hit,hit.width*.75,hit.height/2);
                if(!h.check(cable.explicitDirection==="out" && !bank.opticalHdmiLinked
                    && Object.keys(bank.claims).length===0,"disconnect must re-enable direction without granting a route"))return;
                // Now try an actual free-end insertion against the fixed OUT
                // while the near end is also explicitly OUT. No claim.
                const end=cable.endpointA, target=bank.rows[0];
                const x=end.width/2,y=end.height/2;
                const angle=target.angle*Math.PI/180;
                const dx=target.seat.x-Math.sin(angle)*end.reliefJoin-end.tail.x;
                const dy=target.seat.y+Math.cos(angle)*end.reliefJoin-end.tail.y;
                pointer.mousePress(end,x,y,Qt.LeftButton,Qt.NoModifier,0);
                pointer.mouseMove(end,x+dx,y+dy,30,Qt.LeftButton,Qt.NoModifier);
                if(!h.check(end.rejectedFit?.key==="optical:hdmi" && end.rejectedSignal
                    && !bank.opticalHdmiLinked,"actual incompatible OUT approach must light red"))return;
                pointer.mouseRelease(end,x+dx,y+dy,Qt.LeftButton,Qt.NoModifier,0);
                h.phase++;return;
            case 4:
                if(!h.check(cable.endpointA.rejectedFit?.key==="optical:hdmi"
                    && cable.endpointA.rejectedSignal && !cable.endpointA.hasClaim
                    && !bank.claims["optical:hdmi"],"refused drop must stay free and red"))return;
                const red=h.find(cable.contentItem,cable.firstName+"DirectionRejectedSocket");
                if(!h.check(red?.visible && red.item?.lamp.a>0,"socket seam renderer actually mounted"))return;
                pointer.mouseClick(hit,hit.width*.25,hit.height/2);
                h.phase++;return;
            case 5:
                if(!h.check(cable.explicitDirection==="in" && !cable.endpointA.rejectedFit
                    && !cable.endpointA.rejectedSignal && !bank.opticalHdmiLinked,
                    "correct mode clears stale refusal without docking automatically"))return;
                if(!h.check(rcaBank.commit("other-family","rca:video",rca.firstId)==="","wrong RCA family refused"))return;
                if(!h.check(rca.inlineAdapterReceipt?.kind==="rca-direction" && !stockRca.inlineAdapterReceipt
                    && stockRca.endpointA.hasClaim,"spawned lead has removable clip, stock remains bare"))return;
                h.clickSwitch(rca,Qt.LeftButton,.75);
                if(!h.check(rca.explicitDirection==="out" && !rca.directionAdmits(rcaBank.rows[2],rca.firstId),
                    "RCA actual clip mode must constrain fixed OUT"))return;
                h.clickSwitch(rca,Qt.MiddleButton);
                if(!h.check(ApolloSongInlineAdapterCustody.held?.part.kind==="rca-direction"
                    && !ApolloSongInlineAdapterCustody.canSeat(cable)
                    && !rca.inlineAdapterReceipt,"RCA clip exact loose receipt cannot enter HDMI"))return;
                h.dragNeck(stockRca.endpointA,{seat:Qt.point(460,580),angle:180});
                h.phase=51;return;
            case 51:
                if(stockRca.endpointA.hasClaim)return h.fail("stock RCA did not unplug");
                if(!h.check(ApolloSongInlineAdapterCustody.canSeat(stockRca),"bare compatible RCA berth unavailable"))return;
                h.clickSwitch(stockRca,Qt.LeftButton);
                if(!h.check(stockRca.inlineAdapterReceipt?.id==="private-rejection-rca:inline-adapter"
                    && stockRca.inlineMode==="out" && stockRca.fittingKind==="rca:left",
                    "actual transfer must preserve exact clip and immutable RCA channel"))return;
                h.clickSwitch(stockRca,Qt.MiddleButton);
                if(!h.check(ApolloSongInlineAdapterCustody.held && !stockRca.inlineAdapterReceipt,"exact re-lift refused"))return;
                h.clickSwitch(rca,Qt.LeftButton);
                if(!h.check(rca.inlineAdapterReceipt?.id==="private-rejection-rca:inline-adapter"
                    && rca.inlineMode==="out" && !ApolloSongInlineAdapterCustody.held,"exact return refused"))return;
                h.clickSwitch(rca,Qt.LeftButton,.25);
                if(!h.check(rca.explicitDirection==="in" && rca.directionAdmits(rcaBank.rows[2],rca.firstId),
                    "RCA actual mode flip to matching OUT"))return;
                rcaBank.commit("r-b","rca:video",rca.secondId);rca.endpointB.socketKey="r-b";
                h.phase=6;return;
            case 6:
                if(!rca.endpointB.hasClaim)return;
                h.dragNeck(rca.endpointA,rca.contact(rcaBank.rows[0]));
                h.phase++;return;
            case 7:
                if(!h.check(rca.endpointA.rejectedFit?.key==="r-a" && rca.endpointA.rejectedSignal
                    && rca.endpointB.rejectedSignal && !rca.endpointA.hasClaim
                    && !rcaBank.claims["r-a"] && Object.keys(rcaBank.compositeCables).length===0,
                    "RCA IN/IN drop must refuse and illuminate both ends"))return;
                h.dragNeck(rca.endpointA,rca.contact(rcaBank.rows[2]));
                h.phase++;return;
            case 8:
                if(!h.check(rca.endpointA.hasClaim && rca.endpointA.socketKey==="r-out"
                    && !rca.endpointA.rejectedSignal && !rca.endpointB.rejectedSignal
                    && rcaBank.exactCompositeLinked("r-out","r-b"),"RCA compatible retry must seat and clear error"))return;
                h.clickSwitch(rca,Qt.LeftButton,.75);
                if(!h.check(rca.inlineMode==="in" && rca.clipDirectionFault && rcaBank.exactCompositeLinked("r-out","r-b")
                    && !ApolloSongInlineAdapterCustody.canLift(rca),"occupied RCA role refusal must retain exact prior pair and clip"))return;
                h.clickSwitch(rca,Qt.LeftButton,.25);
                if(!h.check(!rca.clipDirectionFault && rcaBank.exactCompositeLinked("r-out","r-b"),"compatible RCA setting clears red"))return;
                analogBank.attach(analog.firstId,"a-1","cable");analog.endpointA.socketKey="a-1";
                analogBank.attach(analog.secondId,"a-2","cable");analog.endpointB.socketKey="a-2";
                h.phase++;return;
            case 9:
                if(!h.check(analog.directionFault && analog.endpointA.rejectedSignal && analog.endpointB.rejectedSignal
                    && analog.endpointA.hasClaim && analog.endpointB.hasClaim
                    && !analogBank.audioCableFor("a-1") && !analogBank.audioCableFor("a-2"),
                    "bare TRS same-role seats are mechanical only and both red"))return;
                const bareEnd=analog.endpointA;
                h.dragNeck(bareEnd,{seat:Qt.point(550,750),angle:180});
                h.phase++;return;
            case 10:
                if(!h.check(!analog.endpointA.hasClaim && !analog.directionFault
                    && !analog.endpointA.rejectedSignal && !analog.endpointB.rejectedSignal,
                    "bare TRS unplug clears mismatch"))return;
                timer.stop(); console.info("HDMI_SWITCH_PASS");Qt.exit(0);
            }
        }
    }
}
