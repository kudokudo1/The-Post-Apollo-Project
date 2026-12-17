// Stage at checkout root with "../../widgets" replaced by "widgets".
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "../../widgets"

ShellRoot {
    QtObject { id: intake
        property var values: [sink, idleSink, mic, loop, stream]
    }
    QtObject { id: sink
        property int type: PwNodeType.AudioSink
        property bool isStream: false
        property bool ready: true
        property var properties: ({"node.description":"Fixture speakers", "node.name":"alsa_output.fixture"})
    }
    QtObject { id: idleSink
        property int type: PwNodeType.AudioSink
        property bool isStream: false
        property bool ready: true
        property var properties: ({"node.description":"Idle headset", "node.name":"bluez_output.fixture"})
    }
    QtObject { id: mic
        property int type: PwNodeType.AudioSource
        property bool isStream: false
        property bool ready: false
        property var properties: ({"node.description":"Idle mic", "node.name":"alsa_input.fixture"})
    }
    QtObject { id: loop
        property int type: PwNodeType.AudioSource
        property bool isStream: false
        property bool ready: true
        property var properties: ({"node.description":"Synthetic loopback", "device.class":"monitor"})
    }
    QtObject { id: stream
        property int type: PwNodeType.AudioOutStream
        property bool isStream: true
        property bool ready: true
        property var properties: ({"application.process.binary":"brave"})
    }
    QtObject { id: mockBackend
        property bool ready: true
        property var nodes: intake
        property var defaultAudioSink: sink
        property var defaultAudioSource: null
        property var preferredDefaultAudioSink: null
    }
    FloatingWindow {
        implicitWidth: 258; implicitHeight: 370; visible: true
        ApolloMixerVolumePane {
            id: mixer
            anchors.fill: parent
            backend: mockBackend
            mediaPlayers: [{dbusName: "org.mpris.MediaPlayer2.fixture", identity: "Paused player"}]
            desktopApps: [{id:"brave-browser",name:"Brave",command:["/usr/bin/brave-browser-stable"]}]
            sourceState: [{key:"idle-fixture",label:"Pinned idle app",mode:"pin"}]
        }
    }
    function find(item,n) {
        if (item.objectName === n) return item;
        for (const child of item.children || []) { const hit=find(child,n); if (hit) return hit; }
        return null;
    }
    function require(ok,message) { if (!ok) throw Error(message); }
    Timer {
        interval: 400; running: true
        onTriggered: {
            const picker=find(mixer,"mixer-source-picker");
            const launcher=find(picker,"mixer-source-launcher");
            require(!picker.opened && picker.inventoryRows.length === 0,"No hidden inventory");
            launcher.leftClicked(null);
            require(picker.opened,"Picker opened");
            require(picker.inventoryRows.length === 5,"Separate 2 outputs, mic, loopback, player");
            require(picker.inventoryRows.some(x=>x.kind==="INPUT"&&x.label==="Idle mic"),"Idle mic");
            require(picker.inventoryRows.some(x=>x.kind==="PLAYER"&&x.label==="Paused player"),"Registered player");
            require(picker.inventoryRows.some(x=>x.kind==="LOOPBACK"),"Not a microphone");
            require(mixer.rows.length === 1 && mixer.sourceRows.some(x=>x.mode==="pin"&&x.liveCount===0),"Only exact fader plus known idle pin");
            intake.values = [idleSink, mic];
            require(!picker.inventoryRows.some(x=>x.detail==="Default"),"Removed default not kept");
            require(mixer.rows.length === 0 && picker.inventoryRows.length === 3,"Topology updates, player stays");
            launcher.leftClicked(null);
            require(!picker.opened && picker.inventoryRows.length === 0,"Picker closes and inventory clears");
            require(mockBackend.preferredDefaultAudioSink === null && mockBackend.defaultAudioSource === null,"No writes or capture");
            console.info("MIXER_SOURCE_INVENTORY_NATIVE_PASS");
            Qt.quit();
        }
    }
}
