import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id: test
    readonly property string mode: Quickshell.env("PA_DECK_PENDING_MODE")
    property int phase: 0
    property int ticks: 0
    TestCase { id: input; when: false }
    QtObject {
        id: setup
        readonly property bool dedicatedRequested: true
        readonly property bool guardedRadioRequested: true
        readonly property bool guardedRadioReady: true
        readonly property bool preferenceReady: true
        readonly property bool ready: true
        readonly property bool running: true
        readonly property string peer: "1234:999"
        readonly property var preference: ({enabled:false, shared:false})
        readonly property var outputOptions: []
    }
    MediaDeckW {
        id: deck
        menuOpen: true
        catalogSource: "radio-browser"
        splitHifiPlayers: false // This fixture supplies the guarded single owner, not the split service.
        panelWidth: Number(Quickshell.env("PA_DECK_PENDING_WIDTH"))
        dedicatedSetupOwner: setup
        selectedOutput: Quickshell.screens[0] || null
    }
    function named(item, name) {
        if (item.objectName === name) return item;
        for (const child of item.children || []) {
            const found=named(child,name);
            if (found) return found;
        }
        return null;
    }
    function check(ok, what) {
        if (!ok) throw Error("DECK_DEFERRED_FAIL " + mode + " // " + what
                            + " // " + deck.playbackController.deferredMessage);
    }
    Timer {
        interval: 12
        repeat: true
        running: true
        onTriggered: {
            try {
                test.check(++test.ticks < 500,"timeout " + test.phase);
                const radio = deck.playbackController;
                const footer = test.named(deck.contentItem, "mediaDeckDeferredBrowserStatus");
                const a = test.named(deck.contentItem, "mediaDeckBrowserSelectKey");
                const x = test.named(deck.contentItem, "mediaDeckBrowserLoadKey");
                const play = test.named(deck.contentItem, "mediaDeckTransportKey_play");
                if (!radio || !radio.snapshot || !a || !x || !footer || !play) return;
                if (test.phase === 0) {
                    if (radio.activeRequest) return;
                    test.check(radio === deck.headless && radio.ownedHifiPeer === "1234:999", "exact owned Radio route");
                    test.check(radio.intentContext && a.available && x.available, "visible deck opted in");
                    radio.refresh();
                    if (test.mode === "complete") {
                        x.clicked(null);
                        test.check(radio.deferredAction === "select" && footer.text.includes("SELECT PENDING"),
                                   "X queued visibly during polling");
                        test.phase=1;
                    } else {
                        a.clicked(null);
                        test.check(radio.deferredAction === "load" && deck.pendingLoadController === radio,
                                   "A owns precisely one pending load");
                        if (test.mode === "close") deck.menuOpen=false;
                        else if (test.mode === "source") {
                            deck.catalogSource="direct-stream"; deck.catalogSource="radio-browser";
                        } else if (test.mode === "selection") {
                            deck.browseIndex=1; deck.browseIndex=0;
                        }
                        test.check(!radio.deferredAction && !deck.pendingLoadController,
                                   "cancellation clears actual Deck pending load");
                        if (test.mode==="close") test.check(!radio.intentContext,"closed context unavailable");
                        test.phase=8;
                    }
                    return;
                }
                if (radio.activeRequest || radio.queuedIntent) return;
                if (test.phase === 1) {
                    test.check(radio.selection?.id === "station-A" && !radio.loaded && a.available,
                               "X selects without loading");
                    deck.highlightRow(1);
                    radio.refresh();
                    a.clicked(null);
                    test.check(radio.deferredAction === "load" && deck.pendingLoadController === radio
                        && deck.pendingLoadRef?.id === "station-B"
                        && footer.text.includes("LOAD PENDING"), "A queues highlighted B, not previously selected A");
                    test.phase=2; return;
                }
                if (test.phase === 2) {
                    test.check(radio.loaded?.stageId === "cccccccccccccccccccccccccccccccc"
                        && radio.loaded.ref.id === "station-B" && radio.loaded.queueId === null && !deck.pendingLoadController
                        && deck.loadedMpdRoute === "owned" && play.available, "A stages highlighted B, does not start playback");
                    radio.refresh();
                    input.mouseClick(play, play.width / 2, play.height / 2);
                    test.check(radio.deferredAction === "play" && footer.text.includes("PLAY PENDING"),
                               "physical PLAY dispatch queued visibly");
                    test.phase=3; return;
                }
                if (test.phase === 3)
                    test.check(radio.message === "PLAY / COMMAND ACCEPTED" && !radio.deferredAction,
                               "one explicit PLAY receipt");
                console.warn("DECK_DEFERRED_NATIVE_PASS", test.mode, deck.panelWidth);
                Qt.quit();
            } catch(error) {
                console.error(String(error));
                Qt.exit(1);
            }
        }
    }
}
