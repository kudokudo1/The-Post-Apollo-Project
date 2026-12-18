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
    property bool deckEdited: false
    readonly property QtObject gainPort: owner.gainPort
    Loader {
        active: test.volumeOnDeck
        sourceComponent: Component {
            MediaDeckW {
                menuOpen: test.step === 0 || test.step === 8
                panelLeftMargin: 915
                panelWidth: Quickshell.env("PA_WEATHER_TEST_DECK_WIDTH") === "360" ? 360 : 520
                catalogSource: "radio-browser"
                weatherRadioGain: test.gainPort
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
        console.error("WEATHER_RADIO_ROUTE_FAIL", reason, step, owner.phase, owner.errorText, owner.playbackState, owner.gain?.percent, test.deckEdited);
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
                    if (!mountedDeck.item?.contentItem) return;
                    const fader = test.find(mountedDeck.item.contentItem,"mediaDeckWeatherRadioFader");
                    if (!fader) return;
                    if (!fader.visible || fader.enabled || test.gainPort.adjust("stale",98))
                        return test.fail("unverified Deck Weather gain could act or did not render");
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
                    if (!mountedDeck.item?.contentItem) return;
                    const fader = test.find(mountedDeck.item.contentItem,"mediaDeckWeatherRadioFader");
                    if (!fader?.visible || !fader.enabled || fader.width <= 1)
                        return test.fail("fader absent, disabled or clipped: " + [fader?.visible,fader?.enabled,fader?.width].join(","));
                    if (test.gainPort.adjust("stale",98)) return test.fail("stale gain accepted");
                    if (!test.deckEdited) {
                        if (owner.gain?.percent !== 34) return test.fail("incorrect pre-gain");
                        test.deckEdited = true;
                        pointer.mouseClick(fader,fader.width * 0.7,fader.height / 2);
                        if (!owner.busy) return test.fail("pointer emitted no command");
                        return;
                    }
                    if (owner.gain?.percent === 34) return;
                    if (owner.gain?.percent < 60 || owner.gain?.percent > 85)
                        return test.fail("actual Deck pointer did not reach Weather owner");
                    console.info("WEATHER_RADIO_DECK_GAIN_PASS", "34 -> " + owner.gain.percent);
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
