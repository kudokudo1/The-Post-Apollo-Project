import QtQuick
import "../components"

// This dial indexes the current Internet directory page. It does not
// claim an RF sweep or a broadcast frequency the provider didn't supply.
Item {
    id: dial
    objectName: "mediaDeckWeatherTuner"
    property var rows: []
    property var observation: null
    property string selectedKey: ""
    property string highlightKey: ""
    readonly property int activeIndex: {
        const previous = rows.findIndex(row => row.key === highlightKey);
        if (previous >= 0) return previous;
        const selected = rows.findIndex(row => row.key === selectedKey);
        return selected >= 0 ? selected : rows.length > 0 ? 0 : -1;
    }
    readonly property bool confirmed: activeIndex >= 0 && rows[activeIndex].key === selectedKey
    clip: true
    function highlight(index) {
        if (!visible || !rows.length || !Number.isInteger(index)) return false;
        highlightKey = rows[Math.max(0, Math.min(rows.length - 1, index))].key;
        return true;
    }

    GohuText {
        objectName: "mediaDeckWeatherRadioStatus"
        width: parent.width
        height: 13
        color: dial.observation?.state === "play" ? Colors.green : Colors.cyan
        font.pixelSize: 10
        elide: Text.ElideRight
        text: !dial.observation?.attached ? "START SEPARATE IN WEATHER"
            : "INTERNET STATIONS / " + (dial.observation.state === "play" ? "PLAYING"
                : dial.observation.state === "pause" ? "PAUSED" : "READY")
                + (Number.isInteger(dial.observation.level) ? " / VOL " + dial.observation.level + "%" : "")
    }
    GohuText {
        objectName: "mediaDeckWeatherTunedTitle"
        y: 15
        width: parent.width
        height: 15
        color: dial.confirmed ? Colors.cyan : Colors.white
        font.pixelSize: 11
        elide: Text.ElideRight
        text: dial.activeIndex < 0 ? "SEARCH IN WEATHER RADIO FIRST"
            : (dial.confirmed ? "SELECTED / " : "") + dial.rows[dial.activeIndex].title
    }
    Item {
        id: rail
        objectName: "mediaDeckWeatherNeedleScale"
        x: 1; y: 33
        width: Math.max(0, parent.width - 2)
        height: Math.min(30, Math.max(0, parent.height - y - 1))
        visible: dial.activeIndex >= 0 && height >= 16
        readonly property real inset: 12
        readonly property real span: Math.max(0, width - 2 * inset)
        function position(index) {
            return inset + (dial.rows.length <= 1 ? span / 2 : span * index / (dial.rows.length - 1));
        }
        Rectangle {
            anchors.fill: parent
            radius: 3; border.color: "#594768"; color: "#200d2b"
            Rectangle {
                x: rail.inset; y: 7; width: rail.span; height: 1
                color: Qt.alpha(Colors.cyan, 0.62)
            }
        }
        Repeater {
            model: dial.rows.length
            delegate: Rectangle {
                required property int index
                x: Math.round(rail.position(index))
                y: 8; width: 1
                height: index % 5 === 0 || index === dial.rows.length - 1 ? 7 : 3
                color: index === dial.activeIndex ? Colors.orange : Qt.alpha(Colors.cyan, 0.62)
            }
        }
        Rectangle {
            objectName: "mediaDeckWeatherTuningNeedle"
            x: Math.round(rail.position(Math.max(0,dial.activeIndex))) - 1
            y: 2; width: 2; height: Math.max(0, rail.height - 5)
            color: dial.confirmed ? Colors.cyan : Colors.orange
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: mouse => {
                const fraction = rail.span > 0 ? (mouse.x - rail.inset) / rail.span : 0;
                dial.highlight(Math.round(fraction * Math.max(0, dial.rows.length - 1)));
            }
        }
    }
    GohuText {
        y: 33
        width: parent.width
        visible: dial.activeIndex < 0 && parent.height >= 45
        color: Colors.orange
        font.pixelSize: 9
        elide: Text.ElideRight
        text: "NO FREQUENCY TUNER / BROWSE WEATHER DIRECTORY"
    }
    GohuText {
        y: rail.y + rail.height + 3
        width: parent.width
        visible: rail.visible && parent.height >= y + 11
        color: Colors.cyan
        font.pixelSize: 9
        text: "STATION " + (dial.activeIndex + 1) + " / " + dial.rows.length
    }
}
