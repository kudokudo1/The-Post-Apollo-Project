import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Networking
import "widgets"
import "modules" as Modules
ShellRoot {
    id:root
    property int phase:0
    property int ticks:0
    property bool sawCarrier:false
    property bool sawNoCarrier:false
    property bool sawBluetooth:false
    property bool sawConnected:false
    property bool sawRadioOff:false
    property bool sawNoBtDevice:false
    property bool sawNoAdapter:false
    property bool sawNoWire:false
    property bool sawWireReturn:false
    property bool sawWifiOff:false
    property bool sawWifiReturn:false
    property bool sawWifiDevice:false
    property bool sawWifiDeviceGone:false
    property bool sawWifiDeviceReturn:false
    PanelWindow {
        screen:Quickshell.screens[0];anchors{top:true;left:true}
        implicitWidth:220;implicitHeight:70
        Modules.Network{id:dock;networkWindow:panel}
    }
    NetworkW{id:panel;screen:Quickshell.screens[0];networkSource:dock;menuOpen:true;selectedMode:"bluetooth"}
    function fail(why){console.error("NETWORK_AUTODETECT_FAIL",why);Qt.exit(1)}
    Timer{interval:150;repeat:true;running:true;onTriggered:{
        root.ticks++;
        if(root.ticks===1)console.info("NETWORK_NATIVE_ENUM",DeviceType.Wired, Networking.backend);
        if(dock.wiredObservedDevices.length&&dock.ethernetObservedName==="fixture0"&&dock.ethernetCarrierKnown&&!dock.ethernetObservedCarrier)root.sawNoCarrier=true;
        if(dock.ethernetObservedCarrier&&dock.ethernetObservedMbps===1000)root.sawCarrier=true;
        if(panel.bluetoothRows.some(d=>d.name==="Fixture headphones"))root.sawBluetooth=true;
        if(panel.bluetoothRows.some(d=>d.connected))root.sawConnected=true;
        if(root.sawBluetooth&&panel.bluetoothAdapters.some(a=>!a.enabled))root.sawRadioOff=true;
        if(root.sawBluetooth&&!panel.bluetoothRows.length)root.sawNoBtDevice=true;
        if(root.sawRadioOff&&!panel.bluetoothAdapters.length)root.sawNoAdapter=true;
        if(root.sawCarrier&&!dock.wiredObservedDevices.length)root.sawNoWire=true;
        if(root.sawNoWire&&dock.wiredObservedDevices.length)root.sawWireReturn=true;
        if(dock.wifiObservedDevice)root.sawWifiDevice=true;
        if(root.sawWifiDevice&&!dock.wifiObservedDevice)root.sawWifiDeviceGone=true;
        if(root.sawWifiDeviceGone&&dock.wifiObservedDevice)root.sawWifiDeviceReturn=true;
        if(!dock.wifiObservedEnabled)root.sawWifiOff=true;
        if(root.sawWifiOff&&dock.wifiObservedEnabled)root.sawWifiReturn=true;
        if(root.sawNoCarrier&&root.sawCarrier&&root.sawBluetooth&&root.sawConnected&&root.sawRadioOff&&root.sawNoBtDevice&&root.sawNoAdapter&&root.sawNoWire&&root.sawWireReturn&&root.sawWifiOff&&root.sawWifiReturn&&root.sawWifiDeviceReturn&&panel.bluetoothRows.length){
            panel.menuOpen=false;panel.menuOpen=true;
            if(panel.selectedMode!=="bluetooth"||!panel.bluetoothRows.length){root.fail("reopen did not preserve observer selection");return;}
            console.info("NETWORK_AUTODETECT_PASS");Qt.quit();return;
        }
        if(root.ticks>160)root.fail(JSON.stringify([root.sawNoCarrier,root.sawCarrier,root.sawBluetooth,root.sawConnected,root.sawRadioOff,root.sawNoBtDevice,root.sawNoAdapter,root.sawNoWire,root.sawWireReturn,root.sawWifiOff,root.sawWifiReturn,root.sawWifiDevice,root.sawWifiDeviceGone,root.sawWifiDeviceReturn,dock.wiredObservedDevices.length,panel.bluetoothRows.length]));
    }}
}