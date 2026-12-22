import QtQuick
import QtQuick.Window
import Quickshell
import "../../services/speech" as Speech

ShellRoot {
    id: fixture
    property int deliveries: 0
    property string delivered: ""
    // Offscreen CI still needs a live window until the test receipt.
    Window {
        width: 64
        height: 64
        visible: true
    }
    QtObject {
        id: broker
        property bool ready: true
        property var answer: true
        property int cancelCount: 0
        property int acquireCount: 0
        signal partial(int id, string text)
        signal finished(int id)
        signal retired(int id)
        signal failed(int id)
        function acquire(id) { acquireCount++; return answer; }
        function stop(id) { return true; }
        function cancel(id) { cancelCount++; }
    }
    Speech.HyperVoiceInputService {
        id: input
        onTranscriptReady: text => { fixture.deliveries++; fixture.delivered = text; }
    }
    function check(value, message) {
        if (!value) throw new Error(message);
    }
    Timer {
        interval: 50
        running: true
        repeat: false
        onTriggered: {
            console.log("HYPERVOICE_INPUT_STARTED");
            try {
                fixture.check(!input.listen(), "unbound admission");
                input.microphoneHost = broker;
                broker.answer = false;
                fixture.check(!input.listen() && !input.busy, "explicit refusal");
                broker.answer = true;
                fixture.check(input.listen() && input.busy, "acquire");
                const first = input.epoch;
                broker.partial(first - 1, "stale");
                broker.partial(first, "one");
                fixture.check(input.finish(), "finish");
                broker.partial(first, "two");
                broker.finished(first);
                fixture.check(fixture.deliveries === 0 && input.busy, "no early delivery");
                broker.retired(first);
                fixture.check(fixture.deliveries === 1 && fixture.delivered === "one two" && !input.busy, "retired delivery");
                fixture.check(input.listen(), "second capture");
                broker.partial(input.epoch, "discard");
                input.cancel();
                broker.finished(input.epoch);
                broker.retired(input.epoch);
                fixture.check(fixture.deliveries === 1 && !input.busy, "cancel suppresses delivery");
                fixture.check(input.listen(), "third capture");
                broker.partial(input.epoch, "x".repeat(4097));
                fixture.check(input.state === "STOPPING" && input.busy, "bound");
                broker.retired(input.epoch);
                broker.answer = undefined;
                fixture.check(!input.listen() && input.busy && input.state === "STOPPING", "uncertain acquisition");
                broker.retired(input.epoch);
                fixture.check(!input.busy && fixture.deliveries === 1, "retired uncertainty");
                broker.answer = true;
                const previous = broker.acquireCount;
                input.capturePathSeated = false;
                fixture.check(!input.listen() && broker.acquireCount === previous, "unplugged refuses capture");
                input.capturePathSeated = true;
                fixture.check(!input.busy && broker.acquireCount === previous, "reseat is not a listening gesture");
                fixture.check(input.listen(), "explicit seated listen");
                const held = input.epoch;
                broker.partial(held, "discard after unplug");
                const cancelBefore = broker.cancelCount;
                input.capturePathSeated = false;
                fixture.check(input.state === "STOPPING" && input.busy && broker.cancelCount === cancelBefore + 1,
                    "unplug requests exactly one cancellation");
                input.capturePathSeated = true;
                fixture.check(!input.available && input.busy && broker.acquireCount === previous + 1,
                    "reseat never reopens unsettled capture");
                broker.finished(held);
                broker.retired(held - 1);
                fixture.check(input.busy, "stale retirement cannot reopen capture");
                broker.retired(held);
                fixture.check(input.available && fixture.deliveries === 1
                    && broker.acquireCount === previous + 1, "retired unplug discards and does not restart");
                console.log("HYPERVOICE_INPUT_PASS");
                Qt.quit();
            } catch (error) {
                console.error("HYPERVOICE_INPUT_FAIL " + error.message);
                Qt.exit(1);
            }
        }
    }
}
