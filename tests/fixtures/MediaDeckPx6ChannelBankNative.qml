import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "widgets"

ShellRoot {
    id: scene
    QtObject { id: systemGain; property real volume: .25; property bool muted: true }
    QtObject {
        id: systemSink
        readonly property bool ready: true
        readonly property var properties: ({"object.serial":"199","media.class":"Audio/Sink"})
        readonly property var audio: systemGain
    }
    QtObject { id: localGain; property real volume: .45; property bool muted: false }
    QtObject { id: radioGain; property real volume: .67; property bool muted: false }
    QtObject { id: empressGain; property real volume: .25; property bool muted: false }
    QtObject { id: weatherAudio; property real volume: .33; property bool muted: false }
    QtObject {
        id: weatherNode
        readonly property bool isStream:true
        readonly property int type: PwNodeType.AudioOutStream
        readonly property bool ready:true
        readonly property string name:"mpd.post-apollo-weather-radio-owned"
        readonly property var audio:weatherAudio
        readonly property var properties: ({"media.class":"Stream/Output/Audio","application.process.id":"893","object.serial":"117"})
    }
    QtObject {
        id: weatherPort
        property var gainTicket: ({weather:true})
        property int gainPercent: Math.round(weatherAudio.volume*100)
        property string playbackPeer: "893:1"
        function requestGain(value, ticket) {
            if(ticket !== gainTicket) return false;
            weatherAudio.volume=value/100;
            return true;
        }
    }
    QtObject {
        id: libraryNode
        readonly property bool isStream: true
        readonly property int type: PwNodeType.AudioOutStream
        readonly property bool ready: true
        readonly property string name: "mpd.post-apollo-hifi-owned"
        readonly property var properties: ({"media.class":"Stream/Output/Audio","application.process.id":"891","object.serial":"113"})
        readonly property var audio: localGain
    }
    QtObject {
        id: radioNode
        readonly property bool isStream: true
        readonly property int type: PwNodeType.AudioOutStream
        readonly property bool ready: true
        readonly property string name: "mpd.post-apollo-hifi-radio-owned"
        readonly property var properties: ({"media.class":"Stream/Output/Audio","application.process.id":"892","object.serial":"114"})
        readonly property var audio: radioGain
    }
    QtObject {
        id: selectedNode
        readonly property bool isStream: true
        readonly property int type: PwNodeType.AudioOutStream
        readonly property bool ready: true
        readonly property string name: "selected"
        readonly property var properties: ({"media.class":"Stream/Output/Audio","object.serial":"115"})
        readonly property var audio: empressGain
    }
    QtObject {
        id: unrelatedNode
        readonly property bool isStream: true
        readonly property int type: PwNodeType.AudioOutStream
        readonly property bool ready: true
        readonly property string name: "unrelated"
        readonly property var properties: ({"media.class":"Stream/Output/Audio","object.serial":"116"})
    }
    QtObject { id: microphoneAudio; property bool muted: false }
    QtObject {
        id: microphoneNode
        readonly property bool ready: true
        readonly property bool isStream: false
        readonly property var audio: microphoneAudio
        readonly property var properties: ({"node.name":"alsa_input.fixture","media.class":"Audio/Source"})
    }
    QtObject {
        id: fakeBackend
        property bool ready: true
        property var defaultAudioSink: systemSink
        property var defaultAudioSource: microphoneNode
        property var nodes: ({values:[libraryNode,radioNode,selectedNode,unrelatedNode,weatherNode]})
    }
    QtObject {
        id: explicitOwner
        property var chosen: selectedNode
        property var audio: chosen?.audio
        property var ticket: ({tag:"selected"})
        property bool canSetVolume: !!audio
        property bool canMute: !!audio
        function toggleMute() { if (!canMute) return false; audio.muted = !audio.muted; return true; }
        function setGain(next) { audio.volume = next / 100; }
    }
    MediaDeckRecorderTransport {
        id: recorderOwner
        panelOpen: true
        onMixerGainRequested: percent => mixerGainPercent = percent
        onMixerMuteRequested: muted => mixerMuted = muted
    }
    FloatingWindow {
        visible: true
        implicitWidth: 155
        implicitHeight: 240
        MediaDeckPx6Channels {
            id: pane
            anchors.fill: parent
            monitoring: true
            screenWidth: 38
            hasRecorderChannel: true
            recorderPort: recorderOwner
            recorderPlaybackPeak: recorderOwner.mixerMuted ? 0 : .65 * recorderOwner.mixerGainPercent / 100
            jackPitch: 17
            firstJackCenter: 51
            outputJackCenter: 136
            insetPlastic: ({base:"#24182f",edge:"#503b60",highlight:"#765c87",recess:"#100916",
                shallowSliderBevel:true,deeperInnerCornerFacets:true,solidUnpowered:true})
            libraryPeer: "891:1"
            radioPeer: "892:1"
            empressOwner: explicitOwner
            weatherPort: weatherPort
            backend: fakeBackend
            ownedGainFactory: Component {
                Item {
                    property bool monitoring: false
                    property bool dedicatedRouteSelected: false
                    property bool dedicatedRouteOnly: false
                    property bool requireDedicatedPeer: false
                    property bool dedicatedDeckRadioRoute: false
                    property string dedicatedOwnerPeer: ""
                    readonly property bool available: monitoring && dedicatedRouteSelected && dedicatedRouteOnly
                        && requireDedicatedPeer && dedicatedOwnerPeer === (dedicatedDeckRadioRoute ? "892:1" : "891:1")
                    readonly property string epoch: available ? dedicatedOwnerPeer : ""
                    readonly property int gain: Math.round((dedicatedDeckRadioRoute ? radioGain.volume : localGain.volume) * 100)
                    function refresh() {}
                    function setGain(value) { (dedicatedDeckRadioRoute ? radioGain : localGain).volume = value / 100; }
                }
            }
        }
    }
    function find(item,name) {
        if (item.objectName === name) return item;
        for (const child of item.children || []) {
            const f = find(child,name);
            if (f) return f;
        }
        return null;
    }
    function check(ok,msg) {
        if (!ok) {
            console.error("PX6_CHANNEL_FAIL " + msg);
            Qt.exit(1);
        }
        return ok;
    }
    Timer {
        running: true
        interval: 350
        onTriggered: {
            if (!scene.check(pane.channels.join(",") === "recorder,library,radio,weather,empress,system","inventory")) return;
            if (!scene.check(pane.ownedNode(pane.libraryNodes,pane.libraryPeer) === libraryNode
                    && pane.ownedNode(pane.libraryNodes,pane.radioPeer) === null
                    && pane.ownedNode([libraryNode,libraryNode],pane.libraryPeer) === null,"exact PID and ambiguity")) return;
            const lib = scene.find(pane,"mediaDeckPx6Fader_library");
            const rad = scene.find(pane,"mediaDeckPx6Fader_radio");
            const emp = scene.find(pane,"mediaDeckPx6Fader_empress");
            if (!scene.check(lib?.enabledSlider && rad?.enabledSlider && emp?.enabledSlider,"sliders")) return;
            for (const entry of [["library",lib],["radio",rad],["empress",emp]]) {
                const slider=entry[1];
                const bar=scene.find(pane,"mediaDeckPx6Peak_"+entry[0]);
                if (!scene.check(!slider.horizontalLayout && slider.height > slider.width && slider.shallowInset
                        && bar?.parent === slider.parent && bar.y + bar.height < slider.y
                        && bar.height > bar.width && slider.mapToItem(pane, 0, 0).x > pane.screenWidth, "recessed slider outside readout "+entry[0])) return;
            }
            lib.valueRequested(50);
            if (!scene.check(localGain.volume === .50 && radioGain.volume === .67 && empressGain.volume === .25,"library isolation")) return;
            rad.valueRequested(61);
            if (!scene.check(localGain.volume === .50 && radioGain.volume === .61 && empressGain.volume === .25,"radio isolation")) return;
            emp.valueRequested(39);
            if (!scene.check(localGain.volume === .50 && radioGain.volume === .61 && empressGain.volume === .39,"Empress isolation")) return;
            const wx = scene.find(pane,"mediaDeckPx6Fader_weather");
            if (!scene.check(wx?.enabledSlider && pane.ownedNode(pane.weatherNodes,pane.weatherPeer,"weather")===weatherNode
                    && pane.ownedNode(pane.weatherNodes,pane.radioPeer,"weather")===null,"weather exact identity")) return;
            wx.valueRequested(56);
            if (!scene.check(weatherAudio.volume===.56 && localGain.volume===.50 && radioGain.volume===.61
                    && empressGain.volume===.39,"weather isolation")) return;
            const sys = scene.find(pane,"mediaDeckPx6Fader_system");
            if (!scene.check(sys?.enabledSlider && sys.mapToItem(pane,sys.width/2,0).x===136
                    && lib.mapToItem(pane,lib.width/2,0).x===68
                    && rad.mapToItem(pane,rad.width/2,0).x===85
                    && emp.mapToItem(pane,emp.width/2,0).x===119
                    && wx.mapToItem(pane,wx.width/2,0).x===102,"fixed jack centers")) return;
            sys.valueRequested(44);
            if (!scene.check(systemGain.volume===.44 && systemGain.muted && localGain.volume===.50
                    && radioGain.volume===.61 && weatherAudio.volume===.56 && empressGain.volume===.39,
                    "default output only; preserve mute")) return;
            for (const entry of [["library",localGain],["radio",radioGain],["weather",weatherAudio],
                        ["empress",empressGain],["system",systemGain]]) {
                const [name, gain] = entry;
                const key = scene.find(pane,"mediaDeckPx6Mute_"+name);
                const meter = scene.find(pane,"mediaDeckPx6Peak_"+name);
                const fader = scene.find(pane,"mediaDeckPx6Fader_"+name);
                if (!scene.check(key?.interactive && meter?.visible && fader?.slimVerticalTrack
                        && Math.abs(key.x + key.width/2 - fader.x - fader.width/2) <= 0.5
                        && key.y > fader.y + fader.height && key.height >= 18 && key.height > key.width,
                        "strip meter, fader and portrait mute "+name)) return;
                const volumes = [localGain,radioGain,weatherAudio,empressGain,systemGain].map(g => g.volume).join(",");
                const before = gain.muted;
                const stale = key.target;
                key.toggleRequested(key.target, before);
                if (!scene.check(gain.muted !== before, "channel mute "+name)) return;
                key.toggleRequested(stale, before);
                if (!scene.check(gain.muted !== before, "stale press ignored "+name)) return;
                key.toggleRequested(key.target, !before);
                if (!scene.check(gain.muted === before
                        && [localGain,radioGain,weatherAudio,empressGain,systemGain].map(g => g.volume).join(",") === volumes
                        && !localGain.muted && !radioGain.muted && !weatherAudio.muted && !empressGain.muted && systemGain.muted,
                        "unmute preserves all gains and other mutes "+name)) return;
            }
            const rec = scene.find(pane,"mediaDeckPx6Fader_recorder");
            const recKey = scene.find(pane,"mediaDeckPx6Mute_recorder");
            const recMeter = scene.find(pane,"mediaDeckPx6Peak_recorder");
            const audioOutput = recorderOwner.data.find(o => o.objectName === "mediaDeckPx7TakeAudioOutput");
            if (!scene.check(rec?.enabledSlider && audioOutput && recKey?.interactive
                    && rec.mapToItem(pane,rec.width/2,0).x===51
                    && rec.mapToItem(pane,0,0).x > pane.screenWidth
                    && recMeter.currentPeak === .65, "recorder layout and take meter")) return;
            rec.valueRequested(30);
            if (!scene.check(recorderOwner.mixerGainPercent === 30 && Math.abs(audioOutput.volume - .30) < .0001
                    && Math.abs(recMeter.currentPeak - .195) < .0001
                    && localGain.volume===.50 && radioGain.volume===.61 && weatherAudio.volume===.56
                    && empressGain.volume===.39 && systemGain.volume===.44 && systemGain.muted,
                    "recorder gain is isolated at its native AudioOutput")) return;
            const ticket = recKey.target;
            recKey.toggleRequested(ticket, false);
            if (!scene.check(recorderOwner.mixerMuted && audioOutput.muted && recMeter.currentPeak === 0
                    && recorderOwner.mixerGainPercent === 30 && !empressGain.muted,
                    "recorder mute gates only its level, not its fader")) return;
            recKey.toggleRequested(ticket, true);
            if (!scene.check(!recorderOwner.mixerMuted, "unmute recorder only")) return;
            recorderOwner.panelOpen = false;
            if (!scene.check(!rec.enabledSlider && !recKey.interactive
                    && !recorderOwner.requestMixerGain(60, ticket)
                    && !recorderOwner.requestMixerMute(ticket, false) && recorderOwner.mixerGainPercent === 30,
                    "closed recorder rejects old control gestures")) return;
            const slots = pane.channels.join(",");
            const wxMute = scene.find(pane, "mediaDeckPx6Mute_weather");
            const sysMute = scene.find(pane, "mediaDeckPx6Mute_system");
            const mic = scene.find(pane.readout, "mediaDeckPx6MicrophoneStatus");
            if (!scene.check(mic?.visible && pane.microphoneStatus === "ready", "visible read-only microphone status")) return;
            microphoneAudio.muted = true;
            if (!scene.check(pane.microphoneStatus === "muted", "microphone muted status")) return;
            fakeBackend.defaultAudioSource = null;
            weatherPort.gainTicket = null;
            explicitOwner.chosen = null;
            fakeBackend.defaultAudioSink = null;
            pane.libraryPeer = "";
            pane.radioPeer = "";
            if (!scene.check(mic.visible && pane.microphoneStatus === "unavailable"
                    && pane.channels.join(",") === slots
                    && [lib,rad,rec,emp,wx,sys].every(f => f.visible && !f.enabledSlider)
                    && !wxMute.interactive && !sysMute.interactive, "offline positions persist without controls")) return;
            fakeBackend.defaultAudioSink = systemSink;
            if (!scene.check(sys === scene.find(pane, "mediaDeckPx6Fader_system") && sys.enabledSlider
                   && pane.channels.join(",") === slots, "same System strip reactivates")) return;
            pane.monitoring=false;
            if (!scene.check(pane.channels.length===0 && pane.audioNodes.length===0,"closed cleanup")) return;
            console.info("PX6_CHANNEL_VOLUME_AND_SCOPE_PASS");
            Qt.exit(0);
        }
    }
}
