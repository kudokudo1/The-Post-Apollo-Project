import QtQuick
import QtMultimedia

// The optional Qt backend is not loaded until an admitted request. Only
// package-owned short PCM files enter it; no route/mute/default device writes.
Item {
    id: backend
    property string token: ""
    property var activeEffect: null
    property bool attempted: false
    property bool observedPlaying: false
    signal started(string id)
    signal ended(string id)
    signal failed(string id, string reason)

    SoundEffect {
        id: hoverTone
        source: Qt.resolvedUrl("../../assets/sounds/interface-hover.wav")
        loops: 1
    }
    SoundEffect {
        id: pressTone
        source: Qt.resolvedUrl("../../assets/sounds/interface-press.wav")
        loops: 1
    }
    Connections {
        target: backend.activeEffect
        function onStatusChanged() { backend.tryStart(); }
        function onPlayingChanged() {
            const effect=backend.activeEffect, id=backend.token;
            if (!id || !effect || !backend.attempted) return;
            if (effect.playing && !backend.observedPlaying) {
                backend.observedPlaying=true;
                backend.started(id);
            } else if (!effect.playing && backend.observedPlaying) {
                backend.ended(id);
            }
        }
    }
    function begin(id, asset, gain) {
        if (token || !id || !Number.isFinite(gain) || gain<=0 || gain>.35) return false;
        const effect=asset==="interface-hover" ? hoverTone : asset==="interface-press" ? pressTone : null;
        if (!effect || effect.playing) return false;
        token=id;
        activeEffect=effect;
        attempted=false;
        observedPlaying=false;
        effect.volume=gain;
        tryStart();
        return true;
    }
    function tryStart() {
        const effect=activeEffect, id=token;
        if (!id || !effect) return;
        if (effect.status===SoundEffect.Error) { failed(id,"BACKEND_UNAVAILABLE"); return; }
        if (effect.status!==SoundEffect.Ready || attempted) return;
        attempted=true;
        effect.play();
    }
    function cancel(id) {
        if (!token || token!==id) return false;
        const effect=activeEffect;
        token="";
        activeEffect=null;
        attempted=false;
        observedPlaying=false;
        effect?.stop();
        return true;
    }
}
