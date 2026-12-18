import QtQuick
import QtQuick.Window
import "../../../widgets"

Window {
    id: root
    width: 550
    height: 400
    visible: true
    property var first: QtObject { property string identity: "Browser"; property string dbusName: "org.mpris.MediaPlayer2.browser"; property int uniqueId: 1; property var metadata: ({}) }
    property var second: QtObject { property string identity: "Music"; property string dbusName: "org.mpris.MediaPlayer2.music"; property int uniqueId: 2; property var metadata: ({}) }
    property int choices: 0
    function find(item, name) {
        if (!item) return null;
        if (item.objectName === name) return item;
        const children = item.data || item.children || [];
        for (const child of children) {
            const result = find(child, name);
            if (result) return result;
        }
        return null;
    }
    function check(value, message) { if (!value) throw new Error(message); }
    MediaDeckMprisStreamGain {
        id: gain
        y: 300
        height: 32
        width: 480
        playerPickerEnabled: true
        players: [root.first, root.second]
        player: root.first
        onPlayerRequested: target => { root.choices++; gain.player = target; }
    }
    Timer {
        interval: 100
        running: true
        onTriggered: {
            try {
                const button = root.find(gain, "mpris-choose-player");
                const stream = root.find(gain, "mpris-explicit-volume-choose");
                const slider = root.find(gain, "mpris-explicit-volume-slider");
                const popup = root.find(gain, "mpris-player-popup");
                for (const width of [480, 320]) {
                    gain.width = width;
                    root.check(button.available && button.x > slider.x, "Player accessible beside slider");
                    root.check(Math.abs(stream.x - button.x - button.width - 4) < 0.01, "Adjacent molded keys");
                }
                button.leftClicked(null);
                root.check(popup.visible && root.choices === 0, "Opening does not retarget");
                root.check(!gain.pickPlayer({identity:"Stale"}), "Reject a stale candidate");
                root.check(gain.pickPlayer(root.second) && root.choices === 1 && gain.player === root.second,
                           "Only choosing a listed member retargets");
                root.check(!gain.pickPlayer(root.first), "Reject selection after dismissal");
                console.info("HIFI_CHOOSE_PLAYER_PASS");
                Qt.exit(0);
            } catch (error) {
                console.error("HIFI_CHOOSE_PLAYER_FAIL", error);
                Qt.exit(1);
            }
        }
    }
}
