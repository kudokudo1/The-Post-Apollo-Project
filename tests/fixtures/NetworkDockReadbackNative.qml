import QtQuick
import QtTest
import Quickshell
import "modules"
ShellRoot {
    id: proof
    TestEvent { id:pointer }
    PanelWindow {
        id: surface
        screen: Quickshell.screens[0]
        anchors.top:true; anchors.left:true
        implicitWidth:700; implicitHeight:70
        Network { id:dock; anchors.left:parent.left; anchors.verticalCenter:parent.verticalCenter }
    }
    property int phase:0
    property int ticks:0
    property real heldPhase:0
    function named(item,name) {
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const child of item.children??[]){const hit=named(child,name);if(hit)return hit;}
        return null;
    }
    function need(ok,why){if(!ok)throw Error(why)}
    function click(){pointer.mouseClick(dock,dock.width/2,dock.height/2,Qt.RightButton,Qt.NoModifier,0)}
    Timer {
        interval:250; running:true; repeat:true
        onTriggered:try {
            if(++proof.ticks>40)throw Error("timeout");
            const read=proof.named(dock,"networkLinkReadout"), name=proof.named(dock,"networkSelectedLinkName"),
                signal=proof.named(dock,"networkSelectedLinkSignal"), speed=proof.named(dock,"networkSelectedLinkSpeed"),
                wave=proof.named(dock,"networkEthernetWave");
            if(!read||!name||!signal||!speed||!wave||dock.width<20)return;
            switch(proof.phase++){
            case 0:
                proof.need(!read.ethernetMode && signal.text==="--" && speed.text==="-- Mb/s","unknown wireless reading");
                proof.need(!wave.linkAnimating,"hidden ECG not ticking");
                // Simulated result fields from the existing read-only owner;
                // never enable a host link or invoke a network command.
                read.ethernetName="fixture0";read.ethernetConnected=true;read.ethernetCarrier=true;read.ethernetSpeed="2500";
                proof.click();break;
            case 1:
                proof.need(read.ethernetMode&&name.text==="fixture0"&&signal.text==="LINK"&&speed.text==="2500 Mb/s","wired selected identity, link and speed");
                proof.need(wave.linkAnimating,"visible connected ECG animates");
                proof.heldPhase=wave.phase;break;
            case 2:
                proof.need(wave.phase!==proof.heldPhase,"phase advances in active wired view");
                read.ethernetConnected=false;read.ethernetCarrier=false;break;
            case 3:
                proof.need(name.text==="Disconnected"&&signal.text==="DOWN"&&speed.text==="-- Mb/s"&&!wave.linkAnimating,"disconnected wired clears speed and pulse");
                proof.heldPhase=wave.phase;break;
            case 4:
                proof.need(wave.phase===proof.heldPhase,"disconnected waveform quiescent");
                read.ethernetConnected=true;read.ethernetSpeed="1000";proof.click();break;
            case 5:
                proof.need(!read.ethernetMode&&signal.text==="--"&&speed.text==="-- Mb/s"&&!wave.linkAnimating,"return to Wi-Fi, no wired leakage");
                proof.heldPhase=wave.phase;break;
            case 6:
                proof.need(wave.phase===proof.heldPhase,"hidden waveform quiescent");
                console.info("NETWORK_DOCK_READBACK_NATIVE_PASS");Qt.quit();break;
            }
        } catch(e){console.error("NETWORK_DOCK_READBACK_NATIVE_FAIL",e,e.stack);Qt.exit(1)}
    }
}
