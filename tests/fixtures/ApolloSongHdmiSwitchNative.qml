import QtQuick
import QtTest
import Quickshell
import "widgets"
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
                if(!h.check(!control.canPick&&!hit.enabled&&cable.inlineMode==="in","typed pair not protected"))return;
                cable.inlineSwitchAction("out");
                if(!h.check(cable.explicitDirection==="in" && bank.opticalHdmiLinked,"blocked action changed existing route"))return;
                bank.release(cable.firstId); cable.endpointA.socketKey="";
                if(!h.check(!control.canPick && cable.inlineMode==="in","single typed end must still lock direction"))return;
                bank.release(cable.secondId); cable.endpointB.socketKey="";
                h.phase++;return;
            case 3:
                if(!control.canPick)return;
                pointer.mouseClick(hit,hit.width*.75,hit.height/2);
                if(!h.check(cable.explicitDirection==="out" && !bank.opticalHdmiLinked
                    && Object.keys(bank.claims).length===0,"disconnect must re-enable direction without granting a route"))return;
                timer.stop(); console.info("HDMI_SWITCH_PASS");Qt.exit(0);
            }
        }
    }
}
