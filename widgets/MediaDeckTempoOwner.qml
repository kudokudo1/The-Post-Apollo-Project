import QtQuick
import Quickshell
import "MediaDeckTempoPolicy.js" as Tempo

// One instrument clock per MediaDeck owner, not per sidecar/readout.
// No audio generation, external clock input, MIDI output or idle timer.
Item {
    id:owner
    visible:false
    width:0;height:0
    property var clockState: Tempo.initial()
    readonly property int bpm:clockState.bpm
    readonly property bool running:clockState.running
    readonly property string clockSource:"INT"
    readonly property bool midiOutAvailable:false
    readonly property bool midiOutActive:false
    ElapsedTimer {
        id:elapsed
        Component.onCompleted: restartMs()
    }
    function nowMs() { return elapsed.elapsedMs(); }
    function setBpm(value) { clockState=Tempo.setBpm(clockState,value,nowMs()); }
    function toggle() { clockState=Tempo.toggle(clockState,nowMs()); }
    function restartBeat() { clockState=Tempo.restart(clockState,nowMs()); }
    function tapTempo() { clockState=Tempo.tap(clockState,nowMs()); }
    function snapshot() { return Tempo.snapshot(clockState,nowMs()); }
}
