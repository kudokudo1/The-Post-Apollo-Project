import QtQuick
import Quickshell
import Quickshell.Io
import "../components"

// Only this display's content changes. No player, queue, route or web view.
Item {
    id: pane
    objectName: "mediaDeckDiscoveryPane"
    required property bool active
    signal dismiss()
    visible: active
    clip: true

    readonly property var providers: [
        {key:"jamendo", title:"Jamendo", site:"https://www.jamendo.com/", inDeck:true},
        {key:"soundcloud", title:"SoundCloud", site:"https://soundcloud.com/", searchUrl:"https://soundcloud.com/search/sounds?q="},
        {key:"bandcamp", title:"Bandcamp", site:"https://bandcamp.com/"},
        {key:"live-music-archive", title:"Internet Archive · Live Music Archive", site:"https://archive.org/details/etree"},
        {key:"free-music-archive", title:"Free Music Archive", site:"https://freemusicarchive.org/"},
        {key:"musopen", title:"Musopen", site:"https://musopen.org/music/"},
        {key:"8bitpeoples", title:"8bitpeoples", site:"https://www.8bitpeoples.com/"},
        {key:"citizen-dj", title:"Library of Congress · Citizen DJ", site:"https://citizen-dj.labs.loc.gov/"}
    ]
    property int providerIndex: -1
    property int selectedIndex: 0
    property string query: ""
    property string filter: ""
    property var items: []
    property string searchStatus: ""
    property string downloadStatus: ""
    property var downloads: []
    property string activeDownload: ""
    property int searchGeneration: 0
    readonly property var provider: providers[providerIndex] ?? null
    readonly property bool directory: !provider
    readonly property string sourceName: provider?.title ?? "Catalog"
    readonly property string sourceLabel: directory ? "CAT" : (provider.key === "soundcloud" ? "SC" : sourceName.charAt(0).toUpperCase())
    readonly property bool canEdit: directory || !!provider?.inDeck || !!provider?.searchUrl
    readonly property bool canSearch: active && canEdit && (directory || query.trim().length > 0)
        && !searchWorker.running
    readonly property var rows: directory ? providers.filter(x => x.title.toLowerCase().includes(filter))
        : provider.inDeck ? items : []
    readonly property var selectedTrack: provider?.inDeck ? items[selectedIndex] ?? null : null
    readonly property bool canSave: selectedTrack?.download === true
        && selectedTrack.id !== activeDownload && !downloads.includes(selectedTrack.id) && downloads.length < 6
    readonly property string helper: Quickshell.shellPath("scripts/media/hifi_jamendo_discovery.py")

    function chooseProvider(index) {
        if (!Number.isInteger(index) || index < -1 || index >= providers.length) return false;
        if (providerIndex === index) return true;
        searchGeneration++;
        providerIndex = index;
        filter = "";
        items = [];
        selectedIndex = index === -1 ? 0 : -1;
        searchStatus = "";
        return true;
    }
    function cycle() { return chooseProvider(providerIndex + 1 < providers.length ? providerIndex + 1 : -1); }
    function back() {
        if (!directory) return chooseProvider(-1);
        dismiss();
        return true;
    }
    function highlight(index) {
        if (index < 0 || index >= rows.length) return false;
        selectedIndex = index;
        return true;
    }
    function activate() {
        if (!directory) return openOfficial();
        const source = rows[selectedIndex];
        return source ? chooseProvider(providers.findIndex(p => p.key === source.key)) : false;
    }
    function search() {
        if (!canSearch) return false;
        const term = query.trim().slice(0,120);
        if (directory) {
            filter = term.toLowerCase();
            selectedIndex = rows.length ? 0 : -1;
        } else if (provider.searchUrl) {
            Qt.openUrlExternally(provider.searchUrl + encodeURIComponent(term));
        } else if (provider.inDeck) {
            searchStatus = "SEARCHING JAMENDO…";
            items = [];
            selectedIndex = -1;
            searchWorker.generation = searchGeneration;
            searchWorker.exec(["/usr/bin/python3", "-B", helper, "search", term]);
        } else return false;
        return true;
    }
    function openOfficial() {
        if (!active || !provider) return false;
        const track = selectedTrack;
        const url = track && /^[1-9][0-9]{0,11}$/.test(track.id)
            ? "https://www.jamendo.com/track/" + track.id : provider.site;
        Qt.openUrlExternally(url);
        return true;
    }
    function enqueue() {
        const track = selectedTrack;
        if (!active || !canSave || !/^[1-9][0-9]{0,11}$/.test(track.id)) return false;
        downloads = [...downloads, track.id];
        startNext();
        return true;
    }
    function startNext() {
        if (downloadWorker.running || activeDownload || !downloads.length) return;
        activeDownload = downloads[0];
        downloads = downloads.slice(1);
        downloadStatus = "SAVING TO DOWNLOADS" + (downloads.length ? " · " + downloads.length + " WAITING" : "");
        downloadWorker.exec(["/usr/bin/python3", "-B", helper, "save", activeDownload]);
    }
    function receipt(raw) {
        try { return JSON.parse(raw); } catch (_) { return {ok:false}; }
    }
    Process {
        id: searchWorker
        property int generation
        stdout: StdioCollector { id: searchOutput }
        onExited: code => {
            if (generation !== pane.searchGeneration || !pane.provider?.inDeck) return;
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
        onExited: code => {
            const r = pane.receipt(downloadOutput.text);
            pane.downloadStatus = code || !r?.ok ? r?.error || "DOWNLOAD UNAVAILABLE"
                : "SAVED TO DOWNLOADS: " + r.file;
            pane.activeDownload = "";
            Qt.callLater(pane.startNext);
        }
    }

    GohuText {
        objectName: "mediaDeckDiscoveryHeader"
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: 20
        elide: Text.ElideRight
        text: "DISCOVERY / " + pane.sourceName.toUpperCase()
        color: Colors.cyan
        font.pixelSize: 14
    }
    ListView {
        id: results
        objectName: "mediaDeckDiscoveryResults"
        anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 23; bottom: info.top }
        clip: true
        currentIndex: pane.selectedIndex
        onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
        model: pane.rows
        delegate: Rectangle {
            id: result
            required property int index
            required property var modelData
            objectName: "mediaDeckDiscoveryRow_" + index
            width: results.width
            height: pane.directory ? 22 : 29
            radius: 2
            color: pane.selectedIndex === index ? "#34233D" : "transparent"
            Accessible.role: Accessible.ListItem
            Accessible.name: pane.directory ? modelData.title : modelData.title + " by " + modelData.artist + " on Jamendo"
            GohuText {
                anchors { left: parent.left; right: parent.right; margins: 4 }
                y: 2
                text: (pane.selectedIndex === result.index ? "▶ " : "  ") + result.modelData.title
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: pane.selectedIndex === result.index ? Colors.orange : Colors.white
                font.pixelSize: 11
            }
            GohuText {
                anchors { left: parent.left; right: parent.right; margins: 4 }
                y: 15
                visible: !pane.directory
                text: visible ? result.modelData.artist + " · Jamendo · " + (result.modelData.download ? "Download available" : "Track page") : ""
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Colors.cyan
                font.pixelSize: 8
            }
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    pane.highlight(result.index);
                    if (pane.directory) pane.activate();
                }
            }
        }
    }
    GohuText {
        anchors.fill: results
        visible: !pane.directory && !pane.provider?.inDeck || pane.directory && !pane.rows.length
        color: Colors.white
        text: pane.directory ? "No matching sources. Clear the search and run it again."
            : pane.provider?.key === "soundcloud"
                ? "Search opens SoundCloud in your browser. Use the uploader’s Download file option if offered."
                : "This source opens in your browser. In-deck results are not available."
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        verticalAlignment: Text.AlignVCenter
        font.pixelSize: 10
    }
    GohuText {
        id: info
        objectName: "mediaDeckDiscoveryStatus"
        anchors { left: parent.left; right: parent.right; bottom: actions.top; bottomMargin: 2 }
        height: 14
        text: pane.directory ? "CHOOSE A SOURCE · MODE CYCLES SOURCES"
            : pane.provider.inDeck ? pane.downloadStatus || pane.searchStatus || "SEARCH JAMENDO · PERSONAL / NONCOMMERCIAL"
            : "OFFICIAL SITE · OPENS IN BROWSER"
        textFormat: Text.PlainText
        color: Colors.cyan
        elide: Text.ElideRight
        font.pixelSize: 8
    }
    Row {
        id: actions
        objectName: "mediaDeckDiscoveryActions"
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 22
        spacing: 4
        ActionButton {
            objectName: "mediaDeckDiscoveryBack"
            width: (actions.width - 2*actions.spacing)/3
            height: parent.height
            label: pane.directory ? "BACK" : "CATALOG"
            labelPixelSize: 8
            onTriggered: pane.back()
        }
        ActionButton {
            objectName: "mediaDeckDiscoveryOfficial"
            width: (actions.width - 2*actions.spacing)/3
            height: parent.height
            label: pane.directory ? "CHOOSE" : pane.selectedTrack ? "TRACK PAGE" : "OPEN SITE"
            labelPixelSize: 8
            interactive: pane.active && (!pane.directory || !!pane.rows[pane.selectedIndex])
            onTriggered: pane.activate()
        }
        ActionButton {
            objectName: "mediaDeckDiscoveryDownload"
            width: (actions.width - 2*actions.spacing)/3
            height: parent.height
            label: "DOWNLOAD"
            labelPixelSize: 8
            interactive: pane.active && pane.canSave
            onTriggered: pane.enqueue()
        }
    }
}
