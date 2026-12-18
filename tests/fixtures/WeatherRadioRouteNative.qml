import QtQuick
import QtTest
import Quickshell
import "widgets/weather"
import "widgets"
import "services/media" as MediaServices

ShellRoot {
    id: test
    property int step: 0
    property int ticks: 0
    property bool volumeOnDeck: Quickshell.env("PA_WEATHER_ROUTE_TEST_DECK") === "1"
    property int deckStage: 0
    property int openRequests: 0
    property var stableGain: null
    property var stableController: null
    property string stableRoute: ""
    function rect(item) {
        return [item.x, item.y, item.width, item.height].join(",");
    }
    Loader {
        active: test.volumeOnDeck
        sourceComponent: Component {
            MediaDeckW {
                menuOpen: test.step === 0 || test.step === 8
                panelLeftMargin: 915
                panelWidth: Quickshell.env("PA_WEATHER_TEST_DECK_WIDTH") === "360" ? 360 : 520
                catalogSource: "direct-stream"
                weatherRadioStatus: owner.deckObservation
                onWeatherRadioOpenRequested: test.openRequests++
                resizePreferencesEnabled: false
            }
        }
        id: mountedDeck
    }
    MediaServices.WeatherRadioOwner { id: owner }
    TestCase { id: pointer; when: false }
    FloatingWindow {
        width: 900; height: 600
        visible: true
        StationRadio {
            id: directory
            anchors.fill: parent
            weatherRadioOwner: owner
            subjectRoute: "media/radio/full"
            visible: test.step < 7 || test.step === 10
        }
        StationRadio {
            id: transport
            anchors.fill: parent
            weatherRadioOwner: owner
            subjectRoute: "media/radio/transport"
            visible: !directory.visible
        }
    }
    function find(item, name) {
        if (item.objectName === name) return item;
        for (const child of (item.children || [])) {
            const hit = find(child, name);
            if (hit) return hit;
        }
        return null;
    }
    function click(name) {
        const button = find(directory, name);
        if (!button?.visible || !button.available) return false;
        pointer.mouseClick(button, button.width / 2, button.height / 2);
        return true;
    }
    function fail(reason) {
        console.error("WEATHER_RADIO_ROUTE_FAIL", reason, step, owner.phase, owner.errorText, owner.playbackState, owner.gain?.percent, test.deckStage);
        Qt.exit(1);
    }
    Timer {
        interval: 250; repeat: true; running: true
        onTriggered: {
            if (++test.ticks > 65) return test.fail("timed out");
            if (owner.busy) return;
            switch (test.step) {
            case 0:
                if (owner.separate || owner.peer) return test.fail("auto activation");
                if (test.volumeOnDeck) {
                    const deck = mountedDeck.item;
                    if (!deck?.contentItem) return;
                    const gain = test.find(deck.contentItem, "mediaDeckOwnedGain");
                    const source = test.find(deck.contentItem, "mediaDeckCatalogSourceKey");
                    if (!gain?.visible || !source?.visible || !gain.width) return;
                    if (test.deckStage === 0) {
                        test.stableGain = test.rect(gain);
                        test.stableController = deck.playbackController;
                        test.stableRoute = deck.playbackController.routeKey;
                        pointer.mouseClick(source, source.width / 2, source.height / 2);
                        test.deckStage = 1;
                        return;
                    }
                    if (test.deckStage === 1) {
                        if (deck.catalogSource !== "weather-radio" || test.openRequests !== 0)
                            return test.fail("source button started or opened Weather");
                        const action = test.find(deck.contentItem, "mediaDeckOpenWeatherRadio");
                        const display = test.find(deck.contentItem, "mediaDeckWeatherRadioStatus");
                        if (!action?.visible || !display?.visible || !display.text.includes("START SEPARATE"))
                            return test.fail("missing passive Weather mode");
                        if (test.rect(gain) !== test.stableGain || deck.playbackController !== test.stableController
                                || deck.playbackController.routeKey !== test.stableRoute)
                            return test.fail("passive switch changed bottom controls");
                        pointer.mouseClick(action, action.width / 2, action.height / 2);
                        test.deckStage = 2;
                        return;
                    }
                    if (test.deckStage === 2) {
                        if (test.openRequests !== 1 || owner.ready)
                            return test.fail("explicit open didn't remain view-only");
                        pointer.mouseClick(source, source.width / 2, source.height / 2);
                        test.deckStage = 3;
                        return;
                    }
                    if (test.deckStage === 3) {
                        if (deck.catalogSource !== "local-mpd" || !deck.passiveLibraryReturn)
                            return test.fail("return to Library was not passive");
                        if (test.rect(gain) !== test.stableGain)
                            return test.fail("Library return resized bottom controls");
                        deck.catalogSource = "weather-radio";
                        test.deckStage = 4;
                        return;
                    }
                }
                if (test.click("weather-radio-output-mode")) ++test.step;
                break;
            case 1:
                if (owner.separate || owner.peer) return test.fail("picker activated");
                if (test.click("weather-radio-pick-output")) ++test.step;
                break;
            case 2:
                if (test.click("weather-radio-start-separate")) ++test.step;
                break;
            case 3:
                if (!owner.ready || typeof owner.gain?.percent !== "number") return;
                if (directory.controller !== owner || owner.loaded || owner.ownsPlayback)
                    return test.fail("wrong owner or autoplay");
                if (directory.search("Synthetic", null)) ++test.step;
                break;
            case 4:
                if (!directory.highlightedItem) return;
                directory.enterHighlighted();
                ++test.step;
                break;
            case 5:
                if (!owner.loaded?.stageId || owner.ownsPlayback) return test.fail("not staged");
                if (owner.setGain(34)) ++test.step;
                break;
            case 6:
                if (owner.gain?.percent === 34) ++test.step;
                break;
            case 7:
                if (transport.controller !== owner || !transport.canPlaySelected)
                    return test.fail("second radio view lost owner");
                transport.playbackAction("play");
                ++test.step;
                break;
            case 8:
                if (owner.playbackState !== "play" || !owner.ownsPlayback) return;
                if (test.volumeOnDeck) {
                    const deck = mountedDeck.item;
                    if (!deck?.contentItem) return;
                    const display = test.find(deck.contentItem, "mediaDeckWeatherRadioStatus");
                    if (!display?.visible) return;
                    if (!display.text.includes("PLAYING") || !display.text.includes("34%")
                            || test.openRequests !== 1 || owner.gain?.percent !== 34
                            || Object.keys(owner.deckObservation).sort().join(",") !== "attached,level,playing,state")
                        return test.fail("Weather status wrong, leaking, or changed playback");
                    console.info("WEATHER_RADIO_DECK_MODE_PASS", "passive source, immutable status, explicit open, unchanged bottom controls");
                }
                transport.playbackAction("stop");
                ++test.step;
                break;
            case 9:
                if (owner.playbackState === "stop") ++test.step;
                break;
            case 10:
                console.info("WEATHER_RADIO_ROUTE_PASS selectable explicit output, no autoplay, shared route owner and isolated gain");
                Qt.exit(0);
            }
        }
    }
}
