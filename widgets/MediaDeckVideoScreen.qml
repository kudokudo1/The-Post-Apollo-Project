import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import "../components"

Item {
    id: preview
    required property bool deckOpen
    property bool selected: false
    property var media: null
    property int epoch: 0
    property string feedback: ""
    readonly property string ticket: selected ? JSON.stringify([epoch,media?.identity ?? ""]) : ""
    readonly property bool playing: player.playbackState === MediaPlayer.PlayingState
    readonly property bool paused: player.playbackState === MediaPlayer.PausedState
    readonly property bool starting: worker.running
    readonly property alias videoSurface: surface
    readonly property alias videoAperture: aperture
    property Item adjacentAperture: null
    // A GPU scene texture can be sampled by both apertures without adding
    // another player or clock. The software scene graph uses the normal view.
    readonly property rect adjacentRect: {
        if (!adjacentAperture || !visible || !selected || !media
                || GraphicsInfo.api === GraphicsInfo.Software)
            return Qt.rect(0,0,0,0);
        function trackPosition(item) {
            // mapToItem alone does not bind to ancestor geometry.
            for (let part=item; part; part=part.parent) {
                const observed = part.x + part.y + part.width + part.height;
                if (!Number.isFinite(observed)) return false;
            }
            return true;
        }
        if (!trackPosition(aperture) || !trackPosition(adjacentAperture))
            return Qt.rect(0,0,0,0);
        const relative = adjacentAperture.mapToItem(aperture,0,0);
        const x = Math.round(relative.x), y = Math.round(relative.y);
        const w = adjacentAperture.width, h = adjacentAperture.height;
        // Require a real gap and shared scanlines. A tucked or overlapping
        // fallback tray should not change the main video camera.
        return w > 0 && h > 0 && x+w < 0 && y < aperture.height && y+h > 0
            ? Qt.rect(x,y,w,h) : Qt.rect(0,0,0,0);
    }
    readonly property bool spanning: adjacentRect.width > 0
    readonly property real spanLeft: spanning ? adjacentRect.x : 0
    readonly property real spanTop: spanning ? Math.min(0,adjacentRect.y) : 0
    readonly property rect traySourceRect: Qt.rect(adjacentRect.x-spanLeft,adjacentRect.y-spanTop,
        adjacentRect.width,adjacentRect.height)
    readonly property Item spanSource: spanning ? surface : null

    function dismiss() {
        epoch++;
        selected = false;
        if (worker.running) worker.running = false;
        player.stop();
        player.source = "";
        media = null;
        feedback = "";
    }
    onDeckOpenChanged: if (!deckOpen) dismiss()

    function choose() {
        if (!deckOpen || worker.running) return;
        if (!selected) { selected = true; epoch++; }
        worker.operation = "choose";
        worker.requestEpoch = epoch;
        worker.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/hifi_choose_video.py"),"--choose"]);
    }
    function canRun(action) {
        return selected && (action === "stop" ? !!media || worker.running
            : action === "play" ? !!media && !playing && !worker.running
            : action === "pause" ? playing : false);
    }
    function run(action) {
        if (!canRun(action)) return false;
        if (action === "stop") {
            epoch++;
            player.stop();
        } else if (action === "pause") player.pause();
        else {
            worker.operation = "play";
            worker.requestEpoch = epoch;
            worker.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/hifi_choose_video.py"),
                "--verify",media.path,media.identity]);
        }
        return true;
    }
    function valid(row) {
        return row && typeof row.path === "string" && row.path.startsWith("/")
            && typeof row.uri === "string" && row.uri.startsWith("file:///")
            && typeof row.name === "string" && /\.mp4$/i.test(row.name)
            && /^[0-9]+(?::[0-9]+){4}$/.test(row.identity);
    }
    Process {
        id: worker
        property string operation: ""
        property int requestEpoch: -1
        stdout: StdioCollector { id: receipt }
        onExited: code => {
            if (!preview.selected || !preview.deckOpen || requestEpoch !== preview.epoch) return;
            if (code !== 0) {
                if (operation === "play") { player.stop(); player.source = ""; preview.media = null; }
                preview.feedback = code === 1 ? "" : code === 69 ? "PICKER UNAVAILABLE" : "MP4 UNAVAILABLE";
                return;
            }
            let row;
            try { row = JSON.parse(receipt.text); } catch (_) { return; }
            if (!preview.valid(row)) return;
            preview.feedback = "";
            if (operation === "choose") {
                player.stop(); player.source = "";
                preview.epoch++;
                preview.media = Object.freeze(row);
            } else if (preview.media?.identity === row.identity && preview.media?.path === row.path) {
                if (String(player.source) !== row.uri) player.source = row.uri;
                player.play();
            }
        }
    }
    MediaPlayer {
        id: player
        autoPlay: false
        videoOutput: surface
        // Deliberately unbound: preview never creates an audio output.
        onErrorOccurred: preview.feedback = "VIDEO COULD NOT PLAY"
    }
    Rectangle {
        anchors.fill: parent
        color: "#08060a"
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onWheel: wheel => { wheel.accepted = true; }
        }
    }
    Rectangle {
        id: aperture
        anchors.fill: parent
        anchors.topMargin: 22
        anchors.bottomMargin: 20
        visible: preview.selected
        color: "#08060a"
        clip: true
        VideoOutput {
            id: surface
            width: aperture.width-preview.spanLeft
            height: preview.spanning
                ? Math.max(aperture.height,preview.adjacentRect.y+preview.adjacentRect.height)-preview.spanTop
                : aperture.height
            fillMode: preview.spanning ? VideoOutput.PreserveAspectCrop : VideoOutput.PreserveAspectFit
        }
        Loader {
            anchors.fill: parent
            active: preview.spanning
            sourceComponent: ShaderEffectSource {
                sourceItem: preview.spanSource
                sourceRect: Qt.rect(-preview.spanLeft,-preview.spanTop,aperture.width,aperture.height)
                hideSource: true
            }
        }
    }
    Text {
        x: 2; width: parent.width - 4; height: 18; y: 2
        visible: preview.selected; text: preview.feedback || (preview.media?.name ?? "LOCAL MP4") + " / SILENT"
        elide: Text.ElideRight; font.pixelSize: 9; color: Colors.cyan
    }
    ActionButton {
        objectName: "mediaDeckVideoChoose"
        width: preview.selected ? Math.min(92,parent.width-closeVideo.width-1) : Math.min(60,parent.width)
        height: 19
        anchors.bottom: parent.bottom
        anchors.right: closeVideo.visible ? closeVideo.left : parent.right
        label: preview.selected ? (width < 37 ? "…" : width < 62 ? "MP4" : "CHOOSE MP4")
                                : width < 44 ? "VID" : "VIDEO"
        Accessible.name: "Choose local MP4 video (silent)"
        acceptedButtons: Qt.LeftButton
        labelPixelSize: 8
        contentPadding: 2
        accentColor: Colors.cyan
        interactive: preview.deckOpen && !worker.running
        onTriggered: preview.choose()
    }
    ActionButton {
        id: closeVideo
        objectName: "mediaDeckVideoClose"
        width: parent.width < 65 ? 13 : 38; height: 19
        anchors.right: parent.right; anchors.bottom: parent.bottom
        label: width < 20 ? "×" : "BACK"; labelPixelSize: 8; contentPadding: 2; visible: preview.selected
        acceptedButtons: Qt.LeftButton
        Accessible.name: "Close Video and return to cassette status"
        accentColor: Colors.orange
        onTriggered: preview.dismiss()
    }
}
