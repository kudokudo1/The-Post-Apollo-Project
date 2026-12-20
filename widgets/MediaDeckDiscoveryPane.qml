import QtQuick
import Quickshell
import Quickshell.Io
import "../components"

// Third browsing face. This owns no player, share, playback queue or lease.
Rectangle {
    id: pane
    objectName: "mediaDeckDiscoveryPane"
    color: Colors.dark
    border.color: Qt.alpha(Colors.cyan,.5)
    radius: 4
    property var items: []
    property int selectedIndex: -1
    readonly property var selectedTrack: items[selectedIndex] ?? null
    property string searchStatus: "SEARCH JAMENDO · PERSONAL / NONCOMMERCIAL"
    property string downloadStatus: ""
    property var downloads: []
    property string activeDownload: ""
    readonly property bool busy: searchWorker.running
    property string query: ""
    property string provider: "jamendo"
    readonly property bool soundCloudSite: provider === "soundcloud"

    function soundCloudUrl(input) {
        const query = input.trim().slice(0,120);
        return query ? "https://soundcloud.com/search/sounds?q=" + encodeURIComponent(query)
            : "https://soundcloud.com/";
    }
    // Operational test entry supplies the same JSON-stdio contract as the
    // production helper. The actual deck always uses the fixed script.
    readonly property string helper: Quickshell.shellPath("scripts/media/hifi_jamendo_discovery.py")

    function search(text) {
        if (!text.trim() || text.length > 120) return;
        if (soundCloudSite) {
            Qt.openUrlExternally(soundCloudUrl(text));
            return;
        }
        if (busy) return;
        searchStatus = "SEARCHING JAMENDO…";
        items = [];
        selectedIndex = -1;
        searchWorker.exec(["/usr/bin/python3", "-B", helper, "search", text]);
    }
    function enqueue(track) {
        if (!track || track.download !== true || !/^[1-9][0-9]{0,11}$/.test(track.id)
                || track.id === activeDownload || downloads.includes(track.id) || downloads.length >= 6) return;
        downloads = [...downloads, track.id];
        startNext();
    }
    function startNext() {
        if (downloadWorker.running || activeDownload || !downloads.length) return;
        activeDownload = downloads[0];
        downloads = downloads.slice(1);
        downloadStatus = "SAVING TO DOWNLOADS" + (downloads.length ? " · " + downloads.length + " WAITING" : "");
        downloadWorker.exec(["/usr/bin/python3", "-B", helper, "save", activeDownload]);
    }
    function openOfficial() {
        if (soundCloudSite) {
            Qt.openUrlExternally(soundCloudUrl(queryField.text));
            return;
        }
        const track = selectedTrack;
        if (track && /^[1-9][0-9]{0,11}$/.test(track.id))
            Qt.openUrlExternally("https://www.jamendo.com/track/" + track.id);
        else
            Qt.openUrlExternally("https://www.jamendo.com/");
    }
    function receipt(raw) {
        try { return JSON.parse(raw); } catch (error) { return {ok:false}; }
    }

    Process {
        id: searchWorker
        stdout: StdioCollector { id: searchOutput }
        onExited: (code, status) => {
            const r = pane.receipt(searchOutput.text);
            pane.items = code === 0 && r?.ok && Array.isArray(r.items) ? r.items.slice(0,20) : [];
            pane.selectedIndex = pane.items.length ? 0 : -1;
            pane.searchStatus = code || !r?.ok ? r?.error || "JAMENDO SEARCH UNAVAILABLE"
                : pane.items.length ? pane.items.length + " RESULTS · JAMENDO" : "NO RESULTS";
        }
    }
    Process {
        id: downloadWorker
        stdout: StdioCollector { id: downloadOutput }
        onExited: (code, status) => {
            const r = pane.receipt(downloadOutput.text);
            pane.downloadStatus = code || !r?.ok ? r?.error || "DOWNLOAD UNAVAILABLE"
                : "SAVED TO DOWNLOADS: " + r.file;
            pane.activeDownload = "";
            Qt.callLater(pane.startNext);
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 6
        spacing: 4
        Row {
            width: parent.width
            height: 20
            spacing: 4
            ActionButton {
                width: (parent.width-4)/2; height: parent.height
                label: "JAMENDO"
                labelPixelSize: 8
                selected: !pane.soundCloudSite
                onTriggered: pane.provider = "jamendo"
            }
            ActionButton {
                objectName: "mediaDeckDiscoverySoundCloud"
                width: (parent.width-4)/2; height: parent.height
                label: "SOUNDCLOUD"
                labelPixelSize: 8
                selected: pane.soundCloudSite
                onTriggered: pane.provider = "soundcloud"
            }
        }
        Row {
            width: parent.width
            height: 24
            spacing: 4
            Rectangle {
                height: parent.height
                width: Math.max(60,parent.width-65)
                radius: 3
                color: "black"
                border.color: Qt.alpha(Colors.cyan,.42)
                TextInput {
                    id: queryField
                    objectName: "mediaDeckDiscoveryQuery"
                    anchors.fill: parent
                    anchors.margins: 5
                    text: pane.query
                    onTextEdited: pane.query = text
                    color: Colors.white
                    font.pixelSize: 11
                    selectByMouse: true
                    clip: true
                    maximumLength: 120
                    onAccepted: pane.search(text)
                    Accessible.name: (pane.soundCloudSite ? "SoundCloud" : "Jamendo") + " artist, track or genre"
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 5
                    visible: !queryField.text && !queryField.activeFocus
                    color: Colors.cyan
                    text: "Artist, track or genre"
                    font.pixelSize: 10
                }
            }
            ActionButton {
                objectName: "mediaDeckDiscoverySearch"
                width: 61
                height: parent.height
                label: pane.soundCloudSite ? "OPEN SEARCH" : "SEARCH"
                labelPixelSize: 9
                interactive: pane.visible && !pane.busy && !!queryField.text.trim()
                onTriggered: pane.search(queryField.text)
            }
        }
        ListView {
            id: results
            objectName: "mediaDeckDiscoveryResults"
            width: parent.width
            height: Math.max(27, parent.height - 118)
            visible: !pane.soundCloudSite
            clip: true
            currentIndex: pane.selectedIndex
            model: pane.items
            delegate: Rectangle {
                id: result
                required property int index
                required property var modelData
                width: results.width
                height: 28
                color: pane.selectedIndex === index ? Qt.alpha(Colors.cyan,.15) : "transparent"
                Accessible.role: Accessible.ListItem
                Accessible.name: (modelData.title + " by " + modelData.artist + " on Jamendo")
                Text {
                    x: 4; y: 1; width: parent.width-8
                    text: result.modelData.title
                    textFormat: Text.PlainText
                    color: Colors.white
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }
                Text {
                    x: 4; y: 14; width: parent.width-8
                    text: result.modelData.artist + " · Jamendo · " + (result.modelData.download ? "Download available" : "Track page")
                    textFormat: Text.PlainText
                    color: Colors.cyan
                    font.pixelSize: 9
                    elide: Text.ElideRight
                }
                MouseArea { anchors.fill: parent; onClicked: pane.selectedIndex = result.index }
            }
        }
        Text {
            width: parent.width
            height: Math.max(27, parent.height - 118)
            visible: pane.soundCloudSite
            color: Colors.white
            text: "Search opens SoundCloud in your browser. Sign in there and use Download file only if the uploader offers it."
            textFormat: Text.PlainText
            font.pixelSize: 10
            wrapMode: Text.WordWrap
            verticalAlignment: Text.AlignVCenter
        }
        Text {
            width: parent.width
            height: 19
            text: (pane.soundCloudSite ? "SOUNDCLOUD · BROWSER" : pane.searchStatus)
                + (pane.downloadStatus ? "\n" + pane.downloadStatus : "")
            textFormat: Text.PlainText
            color: Colors.cyan
            elide: Text.ElideRight
            maximumLineCount: 2
            font.pixelSize: 8
        }
        Row {
            width: parent.width
            height: 23
            spacing: 4
            ActionButton {
                objectName: "mediaDeckDiscoveryOfficial"
                width: pane.soundCloudSite ? parent.width : (parent.width-4)/2
                height: parent.height
                label: pane.soundCloudSite ? "OPEN SOUNDCLOUD" : pane.selectedTrack ? "TRACK PAGE" : "OPEN JAMENDO"
                labelPixelSize: 8
                interactive: pane.visible
                onTriggered: pane.openOfficial()
            }
            ActionButton {
                objectName: "mediaDeckDiscoveryDownload"
                visible: !pane.soundCloudSite
                width: (parent.width-4)/2
                height: parent.height
                label: "DOWNLOAD"
                labelPixelSize: 8
                interactive: pane.visible && pane.selectedTrack?.download === true
                    && pane.selectedTrack.id !== pane.activeDownload && !pane.downloads.includes(pane.selectedTrack.id)
                    && pane.downloads.length < 6
                onTriggered: pane.enqueue(pane.selectedTrack)
            }
        }
    }
}
