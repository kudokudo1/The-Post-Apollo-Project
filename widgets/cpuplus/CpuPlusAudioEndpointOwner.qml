import QtQuick
import Quickshell.Services.Pipewire

Item {
    visible: false
    readonly property alias endpointState: endpoints

    CpuPlusAudioEndpointState {
        id: endpoints
        backend: Pipewire
        sinkType: PwNodeType.AudioSink
        sourceType: PwNodeType.AudioSource
    }

    PwObjectTracker {
        // Only the explicitly selected endpoint needs native details/audio.
        objects: endpoints.selected ? [endpoints.selected] : []
    }
}
