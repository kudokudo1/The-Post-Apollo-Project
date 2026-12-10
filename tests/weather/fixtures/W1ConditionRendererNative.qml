import QtQuick
import QtQuick.Window
import Quickshell
import "components" as Components

ShellRoot {
    id: root
    property int ticks: 0
    property int page: 0
    property bool capturing: false
    property bool finished: false
    readonly property var sizes: [20,42,86,144]
    readonly property var cases: [
        {label:"CLOUDS / FOG", reading:{weatherCode:119,cloudCover:50}, solar:"day", phase:"unknown", mode:"weather", expected:"cloud-2"},
        {label:"RAIN", reading:{weatherCode:176,condition:"Patchy rain nearby"}, solar:"night", phase:"full", mode:"night-weather", expected:"rain-light", lunar:"moon-full"},
        {label:"SUNNY / CLEAR", reading:{}, solar:"night", phase:"waxing-crescent", mode:"night-weather", expected:"moon-waxing-crescent"},
        {label:"CLOUDS / FOG", reading:{condition:"Dense fog"}, solar:"night", phase:"new", mode:"night-weather", expected:"fog-dense", lunar:"moon-new"},
        {label:"PARTLY SUNNY", reading:{uvIndex:4,cloudCover:80}, solar:"day", phase:"unknown", mode:"sun-cloud", expected:"partly-sunny-3-uv-moderate-preview"},
        {label:"RAIN", reading:{weatherCode:308}, solar:"night", phase:"unknown", mode:"night-weather", expected:"rain-heavy"},
        {label:"", reading:{}, solar:"unknown", phase:"last-quarter", mode:"moon", expected:"moon-last-quarter"},
        {label:"WEATHER UNAVAILABLE", reading:{}, solar:"unknown", phase:"unknown", mode:"weather", expected:""},
        {label:"VERY HIGH UV 9", reading:{uvIndex:9}, solar:"day", phase:"unknown", mode:"weather", expected:""},
        {label:"SNOW / SLEET", reading:{weatherCode:335}, solar:"night", phase:"waning-gibbous", mode:"night-weather", expected:"snow-heavy", lunar:"moon-waning-gibbous"}
    ]
    function fail(reason) {
        if (finished) return;
        finished = true;
        console.error("W1_RENDERER_FAIL // " + reason);
        Qt.quit();
    }
    Window {
        id: gallery
        visible: true
        width: 800
        height: 360
        color: root.page % 2 ? "#F2BE4E" : "#1B0623"
        Grid {
            anchors.fill: parent
            columns: 5
            Repeater {
                id: cards
                model: root.cases
                delegate: Item {
                    required property var modelData
                    width: 160
                    height: 180
                    property alias artwork: icon
                    Components.WeatherCandidateArtwork {
                        id: icon
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 4
                        width: root.sizes[root.page]
                        height: width
                        conditionState: ({label: parent.modelData.label})
                        reading: parent.modelData.reading
                        cycle: ({solar:parent.modelData.solar,moonPhase:parent.modelData.phase})
                        legacyMode: parent.modelData.mode
                        dockArtwork: true
                        dockOpen: root.page % 2 === 1
                    }
                    Text {
                        anchors.centerIn: icon
                        visible: !icon.available
                        text: "?"
                        color: "white"
                    }
                    Text {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 28
                        color: "white"
                        font.pixelSize: 10
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WrapAnywhere
                        text: parent.modelData.expected || "EXPECTED FALLBACK"
                    }
                }
            }
        }
    }
    Timer {
        interval: 200
        repeat: true
        running: !root.finished
        onTriggered: {
            if (++root.ticks > 140) return root.fail("TIMEOUT");
            if (root.capturing) return;
            for (let i=0; i<cards.count; ++i) {
                const card = cards.itemAt(i);
                if (!card) return;
                const a = card.artwork, c = card.modelData;
                if (a.candidate !== c.expected || a.lunarCandidate !== (c.lunar || ""))
                    return root.fail("SELECTION " + i + " " + a.candidate + " " + a.lunarCandidate);
                if (c.expected && (!a.available || !a.layersReady)) return;
                if ([0,1,4,5].indexOf(i) >= 0) {
                    if (!a.dockCloud || a.dockMagenta !== (root.page % 2 === 1))
                        return root.fail("DOCK_STATE " + i);
                    if (!a.foregroundAsset.startsWith(a.dockOpen ? "dock/open/" : "dock/"))
                        return root.fail("DOCK_ASSET " + i);
                }
                if (!c.expected && a.available) return root.fail("UNEXPECTED_ART " + i);
            }
            root.capturing = true;
            const size = root.sizes[root.page];
            if (!gallery.contentItem.grabToImage(function(result) {
                if (!result || !result.saveToFile("/tmp/weather-w1-renderer-"+size+".png"))
                    return root.fail("CAPTURE "+size);
                if (++root.page === root.sizes.length) {
                    root.finished = true;
                    console.log("W1_RENDERER_PASS // 40_CASES_4_CAPTURES");
                    Qt.quit();
                } else root.capturing = false;
            }, Qt.size(gallery.width,gallery.height))) root.fail("GRAB");
        }
    }
}
