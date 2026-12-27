import QtQuick
import Quickshell
import Quickshell.Networking
import "widgets"
ShellRoot {
    id: proof
    QtObject { id: observed; property bool connected:true; property real signalStrength:.95 }
    QtObject { id: networkRows; property var values:[observed] }
    QtObject { id: wifiAdapter; property int type:DeviceType.Wifi; property var networks:networkRows }
    QtObject { id: deviceRows; property var values:[wifiAdapter] }
    QtObject {
        id: fakeRadio
        property int backend:NetworkBackendType.NetworkManager
        property bool wifiEnabled:true
        property bool wifiHardwareEnabled:true
        property var devices:deviceRows
    }
    MediaDeckW {
        id:deck;menuOpen:true;contextTrayManualOpen:true
        selectedOutput:Quickshell.screens[0];panelWidth:360;panelLeftMargin:200
        splitHifiPlayers:false;anchors.top:true;anchors.left:true
    }
    function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const child of item.children??[]){const found=find(child,name);if(found)return found;}return null;}
    function require(ok,msg){if(!ok)throw Error(msg);}
    property int phase:0;property int ticks:0
    Timer {
        running:true;repeat:true;interval:200
        onTriggered:try {
            if(++proof.ticks>60)throw Error("timeout");
            const antenna=proof.find(deck.contentItem,"mediaDeckTrayWifiAntenna"),icon=proof.find(deck.contentItem,"mediaDeckPx3WirelessSatelliteStatus");
            if(!antenna?.controlsReady||!icon?.visible)return;
            const screen=proof.find(deck.contentItem,"mediaDeckContextTrayScreen");
            const hud=proof.find(deck.contentItem,"mediaDeckPx3NetworkStatusHud");
            const hash=proof.find(hud,"mediaDeckPx3WirelessStatusHash");
            proof.require(screen && hud && hud.parent===screen.contentItem,"HUD must live inside the screen pocket, not on the chassis");
            const bounds=hud.mapToItem(screen,0,0);
            proof.require(bounds.x>=screen.inset && bounds.y>=screen.inset && bounds.x+hud.width<=screen.width-screen.inset && bounds.y+hud.height<=screen.height-screen.bottomInset,"HUD fits active glass area");
            proof.require(hash && hash.safeSource===icon && hash.requestedVisible,"HUD samples the original satellite glyphs for screen hash glow");
            switch(proof.phase){
            case 0:
                antenna.radio=fakeRadio;antenna.enforcementReady=true;antenna.attachedToHiFi=true;
                antenna.ownedAccessReady=false;antenna.shaftRaised=false;break;
            case 1:
                proof.require(antenna.connected&&icon.stateName==="offline"&&icon.marks.length===1&&!icon.waiting,"host connection must not claim scoped access");
                antenna.shaftRaised=true;break;
            case 2:
                proof.require(icon.stateName==="pending"&&icon.waiting&&icon.marks.length===1,"pending grant must pulse but not show waves");
                antenna.ownedAccessReady=true;break;
            case 3:
                proof.require(icon.stateName==="strong"&&icon.marks.length===7&&!icon.waiting,"observed strong link not reflected");observed.signalStrength=.12;break;
            case 4:
                proof.require(icon.stateName==="weak"&&icon.marks.length===1,"observed weak update not propagated");observed.signalStrength=.38;break;
            case 5:
                proof.require(icon.stateName==="low"&&icon.marks.length===3,"observed low update not propagated");observed.signalStrength=.62;break;
            case 6:
                proof.require(icon.stateName==="medium"&&icon.marks.length===5,"observed medium update not propagated");observed.signalStrength=.87;break;
            case 7:
                proof.require(icon.stateName==="strong"&&icon.marks.length===7,"observed recovered signal not propagated");observed.connected=false;break;
            case 8:
                proof.require(!antenna.connected&&icon.stateName==="pending"&&icon.waiting&&icon.marks.length===1,"link loss must remove waves immediately");observed.signalStrength=.55;break;
            case 9:
                proof.require(icon.stateName==="pending"&&icon.marks.length===1,"disconnected strength must not fake waves");observed.connected=true;break;
            case 10:
                proof.require(icon.stateName==="medium"&&icon.marks.length===5&&!icon.waiting,"reconnect must render new observed signal");fakeRadio.wifiEnabled=false;break;
            case 11:
                proof.require(icon.stateName==="pending"&&icon.waiting&&icon.marks.length===1,"host Wi-Fi loss must remove waves");antenna.shaftRaised=false;break;
            case 12:
                proof.require(icon.stateName==="offline"&&!icon.waiting&&icon.marks.length===1,"scoped stop must go dim offline");
                console.info("PX3_WIFI_SATELLITE_READBACK_NATIVE_PASS");stop();Qt.quit();return;
            }
            proof.phase++;
        }catch(e){console.error("PX3_WIFI_SATELLITE_READBACK_NATIVE_FAIL",proof.phase,String(e));stop();Qt.exit(1);}
    }
}
