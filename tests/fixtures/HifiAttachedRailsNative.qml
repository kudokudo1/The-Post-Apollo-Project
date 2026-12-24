import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id: proof
    TestEvent { id:pointer }
    MediaDeckW {
        id:deck
        menuOpen:true;sideMixerOpen:true;rightSidePanelOpen:true
        selectedOutput:Quickshell.screens[0]
        panelWidth:480;panelLeftMargin:720;splitHifiPlayers:false
        anchors.top:true;anchors.left:true
    }
    function find(item,name) {
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const child of item.children??[]){const hit=find(child,name);if(hit)return hit;}
        return null;
    }
    function q(name){return find(deck.contentItem,name);}
    function require(ok,msg){if(!ok)throw Error(msg);}
    property int phase:0;property int ticks:0;property int waitTicks:0
    property bool stepping:false
    property real anchorX:0;property real anchorY:0
    property string diagnostic:""
    property var beforePort:null
    property real beforeY:0;property real beforeDockY:0;property real beforeSide:0
    function settle(ok,msg){if(ok){waitTicks=0;return true;}if(++waitTicks>=10)throw Error(msg);return false;}
    function drag(name,dx,dy){
        const arm=q(name), grip=q(name+"Grip");
        require(arm?.visible&&grip?.enabled&&arm.dragSegments.length>0,"actual painted metal grip unavailable: "+name);
        const point=grip.mapToItem(deck.contentItem,grip.width/2,grip.height/2);
        pointer.mousePress(grip,grip.width/2,grip.height/2,Qt.LeftButton,Qt.NoModifier,20);
        diagnostic=JSON.stringify({name,x:point.x,y:point.y,dock:arm.dockPoint,module:arm.modulePoint,width:grip.width,height:grip.height,pressed:grip.pressed,active:arm.dragOwner.railDragging,segments:arm.dragSegments});

        pointer.mouseMove(deck.contentItem,point.x+dx,point.y+dy,20,Qt.LeftButton,Qt.NoModifier);
        pointer.mouseRelease(deck.contentItem,point.x+dx,point.y+dy,Qt.LeftButton,Qt.NoModifier,20);
    }
    function deckFixed(){const frame=q("mediaDeckHousingFrame");return Math.abs(deck.margins.left+frame.x-anchorX)<1&&Math.abs(deck.dragScreenTop+frame.y-anchorY)<1;}
    Timer {
        interval:350;repeat:true;running:true
        onTriggered:{
            if(proof.stepping)return;proof.stepping=true;
            try {
            if(++proof.ticks>130)throw Error("timeout phase "+proof.phase);
            const p6=proof.q("mediaDeckPx6ConnectedRailGrip"), p7=proof.q("mediaDeckPx7ConnectedRailGrip"),p9=proof.q("mediaDeckPx9ConnectedRailGrip"),p3=proof.q("mediaDeckPx3ConnectedRailGrip");
            const p1=proof.q("mediaDeckPx1TelescopingGrip"),p2=proof.q("mediaDeckPx2TelescopingGrip");
            const frame=proof.q("mediaDeckHousingFrame");
            if(!frame||!p6||!p7||!p9||!p3||!p1||!p2)return;
            switch(proof.phase){
            case 0:
                if(!p6.enabled||!p7.enabled)return;
                proof.anchorX=deck.margins.left+frame.x;proof.anchorY=deck.dragScreenTop+frame.y;
                proof.require(p6.minimumTravel<0&&p7.minimumTravel<0,"signed up room missing: "+p6.minimumTravel+"/"+p7.minimumTravel);
                proof.beforeY=proof.q("mediaDeckSideMixerPanel").y;
                const aux=proof.q("mediaDeckPx6AuxOutSocket");
                proof.beforePort=deck.outputSocketPoint(aux,aux.contactCenter.x,aux.contactCenter.y);
                proof.beforeDockY=proof.q("mediaDeckPx6UpperSlideLink").dockPoint.y;
                proof.drag("mediaDeckPx6UpperSlideLink",22,-32);break;
            case 1:
                if(!proof.settle(p6.travel<0&&p6.side>0,"PX6 upward metal drag failed "+p6.travel+"/"+p6.side))return;
                proof.require(proof.q("mediaDeckSideMixerPanel").y<proof.beforeY&&proof.q("mediaDeckPx6UpperSlideLink").dockPoint.y===proof.beforeDockY,"PX6 body did not move while anchor held");
                proof.require(proof.deckFixed()&&!deck.px6Detached,"PX6 rail moved PX0 or detached");
                const auxMoved=proof.q("mediaDeckPx6AuxOutSocket");
                const port=deck.outputSocketPoint(auxMoved,auxMoved.contactCenter.x,auxMoved.contactCenter.y);
                proof.require(!!proof.beforePort&&!!port&&Math.abs(port.y-proof.beforePort.y-p6.travel)<1,"PX6 exact mounted socket failed to follow physical Y");
                proof.beforeY=proof.q("mediaDeckRightSidePanel").y; proof.beforeDockY=proof.q("mediaDeckPx7UpperSlideLink").dockPoint.y;
                proof.drag("mediaDeckPx7UpperSlideLink",-22,-28);break;
            case 2:
                if(!proof.settle(p7.travel<0&&p7.side>0,"PX7 upward metal drag failed "+p7.travel+"/"+p7.side))return;
                proof.require(proof.q("mediaDeckRightSidePanel").y<proof.beforeY&&proof.q("mediaDeckPx7UpperSlideLink").dockPoint.y===proof.beforeDockY,"PX7 body/anchor mismatch");
                proof.require(proof.deckFixed()&&!deck.px7Detached,"PX7 rail detached or moved main deck");
                deck.opticalOpen=true;deck.contextTrayManualOpen=true;break;
            case 3:
                if(!p9.enabled||!p3.enabled)return;
                const rightGap=proof.q("mediaDeckSideMixerPanel").y-(proof.q("mediaDeckOpticalSidecar").y+proof.q("mediaDeckOpticalSidecar").height);
                const leftGap=proof.q("mediaDeckRightSidePanel").y-(proof.q("mediaDeckContextTray").y+proof.q("mediaDeckContextTray").height);
                proof.require(rightGap>=deck.sidecarTopReach-1&&leftGap>=deck.sidecarTopReach-1,"opening adjacent instrument allowed collision "+rightGap+"/"+leftGap);
                deck.sideMixerOpen=false;deck.rightSidePanelOpen=false; break;
            case 4:
                if(!p9.enabled||!p3.enabled)return;
                proof.require(p9.travelLimit>0&&p3.travelLimit>0,"upper downward room missing: "+p9.travelLimit+"/"+p3.travelLimit);
                proof.beforeY=proof.q("mediaDeckOpticalSidecar").y;proof.beforeDockY=proof.q("mediaDeckOpticalUpperSlideLink").dockPoint.y;
                proof.drag("mediaDeckOpticalUpperSlideLink",20,28);break;
            case 5:
                if(!proof.settle(p9.travel>0&&p9.side>0,"PX9 physical rail drag failed "+p9.travel+"/"+p9.side))return;
                proof.require(proof.q("mediaDeckOpticalSidecar").y>proof.beforeY&&proof.q("mediaDeckOpticalUpperSlideLink").dockPoint.y===proof.beforeDockY,"PX9 body/anchor mismatch");
                proof.beforeY=proof.q("mediaDeckContextTray").y;proof.beforePort=proof.q("mediaDeckTrayWifiAntenna").workMouth;proof.beforeDockY=proof.q("mediaDeckContextUpperSlideLink").dockPoint.y;
                proof.drag("mediaDeckContextUpperSlideLink",-20,26);break;
            case 6:
                if(!proof.settle(p3.travel>0&&p3.side>0,"PX3 physical rail drag failed "+p3.travel+"/"+p3.side))return;
                proof.require(proof.q("mediaDeckContextTray").y>proof.beforeY&&proof.q("mediaDeckContextUpperSlideLink").dockPoint.y===proof.beforeDockY,"PX3 body/anchor mismatch");
                proof.require(proof.deckFixed()&&!deck.opticalDetached&&!deck.contextTrayDetached,"upper rail moved main deck/detached");
                const movedMouth=proof.q("mediaDeckTrayWifiAntenna").workMouth;
                proof.require(!!movedMouth&&!!proof.beforePort&&Math.abs(movedMouth.y-proof.beforePort.y-p3.travel)<1,"PX3 mounted antenna socket did not follow physical Y");
                deck.opticalOpen=false;deck.contextTrayManualOpen=false;deck.keyboardPreviewOpen=true;deck.px2Open=true;break;
            case 7:
                if(!p1.enabled||!p2.enabled)return;
                proof.require(p1.travelLimit>0&&p2.travelLimit>0,"lower rail down room missing");
                proof.beforeDockY=proof.q("mediaDeckPx1PrimaryHiFiDock").dockPoint.y;
                proof.drag("mediaDeckPx1PrimaryHiFiDock",-24,35);break;
            case 8:
                if(!proof.settle(p1.travel>0&&p1.side>0,"PX1 bar drag failed "+p1.travel+"/"+p1.side+" "+proof.diagnostic))return;
                proof.require(proof.q("mediaDeckPx1PrimaryHiFiDock").dockPoint.y===proof.beforeDockY,"PX1 root moved");
                proof.beforeY=p1.travel;proof.drag("mediaDeckPx1PrimaryHiFiDock",5,-14);break;
            case 9:
                if(!proof.settle(p1.travel<proof.beforeY,"PX1 retract upward drag failed"))return;
                proof.beforeDockY=proof.q("mediaDeckPx2PrimaryHiFiDock").dockPoint.y;
                proof.drag("mediaDeckPx2PrimaryHiFiDock",24,35);break;
            case 10:
                if(!proof.settle(p2.travel>0&&p2.side>0,"PX2 bar drag failed "+p2.travel+"/"+p2.side))return;
                proof.require(proof.q("mediaDeckPx2PrimaryHiFiDock").dockPoint.y===proof.beforeDockY,"PX2 root moved");
                proof.beforeY=p2.travel;proof.drag("mediaDeckPx2PrimaryHiFiDock",-5,-14);break;
            case 11:
                if(!proof.settle(p2.travel<proof.beforeY,"PX2 retract upward drag failed"))return;
                proof.require(proof.deckFixed()&&!deck.px1Detached&&!deck.px2Detached,"lower rails detached/moved main deck");
                console.info("HIFI_ATTACHED_RAILS_NATIVE_PASS");stop();Qt.quit();return;
            }
            proof.phase++;
        }catch(e){console.error("HIFI_ATTACHED_RAILS_NATIVE_FAIL",proof.phase,String(e));stop();Qt.exit(1);}
            finally {proof.stepping=false;}
        }
    }
}
