import QtQuick
import Quickshell
import Quickshell.Io

// Read-only report on the exact explicitly selected saved take. This
// does not own a player, capture path, device, or generated media file.
Item {
    id: receiver
    visible: false
    required property bool presented
    required property string takeFolder
    required property var selectedTake
    property var pending: null
    property var result: null
    property string notice: ""
    readonly property bool ready: presented && !!selectedTake && !worker.running
    function scoped(request) {
        return request && presented
            && selectedTake?.ref === request.ref && selectedTake?.identity === request.identity;
    }
    function invalidate() {
        if (pending && !scoped(pending)) {
            pending = null;
            if (worker.running) worker.running = false;
            notice = "VISUALIZER / TAKE CHANGED";
        }
        if (result && !scoped(result)) result = null;
    }
    onPresentedChanged: invalidate()
    onSelectedTakeChanged: invalidate()
    function analyze() {
        if (!ready) return false;
        const take = selectedTake;
        if (!/^file:\/\/\//.test(take.ref || "") || !/^[0-9]+(?::[0-9]+){4}$/.test(take.identity || "")) return false;
        pending = Object.freeze({ref:take.ref,identity:take.identity,caption:take.caption});
        result = null;
        notice = "ANALYZING SAVED WAV";
        worker.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/px7_visualizer_report.py"),
            takeFolder,take.ref,take.identity]);
        return true;
    }
    Process {
        id: worker
        stdout: StdioCollector { id: report }
        onExited: status => {
            const request = receiver.pending;
            receiver.pending = null;
            if (!receiver.scoped(request)) return;
            let reply;
            try { reply = JSON.parse(report.text); } catch (_) {}
            if (status !== 0 || reply?.state !== "waveform") {
                receiver.notice = reply?.state === "refused" ? reply.reason : "WAV ANALYSIS UNAVAILABLE";
                return;
            }
            if (reply.ref !== request.ref || reply.identity !== request.identity
                    || ![1,2].includes(reply.channels) || !Number.isInteger(reply.sampleRate)
                    || reply.sampleRate < 8000 || reply.sampleRate > 96000
                    || !Number.isInteger(reply.frames) || reply.frames < 1 || reply.frames > reply.sampleRate * 120
                    || !Array.isArray(reply.bands) || reply.bands.length > 10
                    || reply.bands.some(band => !Number.isFinite(band?.lowHz) || band.lowHz < 31.25
                        || !Number.isFinite(band.highHz) || band.highHz <= band.lowHz || band.highHz > reply.sampleRate / 2
                        || !Number.isFinite(band.dbfs) || band.dbfs < -72 || band.dbfs > 0)
                    || !Array.isArray(reply.peaks) || reply.peaks.length !== Math.min(96,reply.frames)
                    || reply.peaks.some(pair => !Array.isArray(pair) || pair.length !== 2
                        || !Number.isInteger(pair[0]) || pair[0] < -32768 || pair[0] > 0
                        || !Number.isInteger(pair[1]) || pair[1] < 0 || pair[1] > 32767)) {
                receiver.notice = "INVALID WAV REPORT";
                return;
            }
            receiver.result = Object.freeze(Object.assign({},request,
                {channels:reply.channels,sampleRate:reply.sampleRate,frames:reply.frames,peaks:reply.peaks,bands:reply.bands}));
            receiver.notice = "";
        }
    }
}
