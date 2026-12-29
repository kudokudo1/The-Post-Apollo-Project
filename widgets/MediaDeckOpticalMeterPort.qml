import QtQuick
import Quickshell
import Quickshell.Io

// Exact disc playback admission is supplied by the existing PX9 owner.
// Only the dedicated optical stereo monitor can emit numeric samples.
Item {
    id: meter
    objectName: "mediaDeckOpticalMeterPort"
    required property bool observing
    required property string playingTicket
    required property string outputEpoch
    required property var observation
    property bool fresh: false
    property string activeKey: ""
    property string refusedKey: ""
    property bool stopping: false
    property real sampleLeft: 0
    property real sampleRight: 0
    property bool sampleFresh: false
    readonly property string desiredKey: observing && fresh && playingTicket
        && /^[a-f0-9]{32}$/.test(outputEpoch) ? JSON.stringify([outputEpoch,playingTicket]) : ""
    readonly property bool exact: !!desiredKey && activeKey === desiredKey && !stopping
    readonly property bool measured: exact && sampleFresh
    readonly property real leftPeak: measured ? sampleLeft : 0
    readonly property real rightPeak: measured ? sampleRight : 0

    onObservationChanged: {
        fresh = !!observation;
        if (fresh) observationExpiry.restart(); else observationExpiry.stop();
    }
    Timer {
        id: observationExpiry
        // Both exact playback owners are observed by their existing local
        // 800ms status poll during metering. Never keep a stale value alive.
        interval: 1800
        onTriggered: meter.fresh = false
    }
    Timer {
        id: sampleExpiry
        interval: 500
        onTriggered: meter.clearSample()
    }
    function clearSample() {
        sampleFresh = false;
        sampleLeft = 0;
        sampleRight = 0;
        sampleExpiry.stop();
    }
    onDesiredKeyChanged: {
        clearSample();
        if (desiredKey !== refusedKey) refusedKey = "";
        sync();
    }
    function sync() {
        if (activeKey) {
            // Compare the newly changed key itself; the derived exact
            // binding may not have reevaluated during its change handler.
            if (activeKey !== desiredKey && !stopping) {
                stopping = true;
                collector.running = false;
            }
            return;
        }
        if (!desiredKey || refusedKey === desiredKey) return;
        activeKey = desiredKey;
        collector.command = ["/usr/bin/python3", "-B",
            Quickshell.shellPath("scripts/audio/px9_optical_peak.py"), outputEpoch];
        collector.running = true;
    }
    Process {
        id: collector
        stdout: SplitParser {
            onRead: line => {
                if (!meter.exact || !/^(?:1000|[0-9]{1,3}) (?:1000|[0-9]{1,3})$/.test(line)) return;
                const values = line.split(" ").map(Number);
                meter.sampleLeft = values[0]/1000;
                meter.sampleRight = values[1]/1000;
                meter.sampleFresh = true;
                sampleExpiry.restart();
            }
        }
        onExited: {
            // Do not loop a failed collector while an unchanged owner plays.
            if (!meter.stopping) meter.refusedKey=meter.activeKey;
            meter.activeKey="";
            meter.stopping=false;
            meter.clearSample();
            if (meter.desiredKey !== meter.refusedKey) Qt.callLater(meter.sync);
        }
    }
}
