import QtQuick
import Quickshell
import Quickshell.Io

// Local view state, not a player or a second filesystem index.
Item {
    id: browser
    visible: false
    property bool opened: false
    property string rootFolder: ""
    property string folder: ""
    property int page: 0
    property int index: 0
    property string returnTo: ""
    property bool busy: false
    property var dirs: []
    property bool more: false
    property bool limited: false
    property bool failed: false
    property string pickerError: ""
    property int request: 0
    property int launched: -1
    signal browseTracks(string path)
    signal chooseRoot()

    readonly property var rows: {
        const result = [];
        if (!folder) return [{kind: "choose", title: "Choose a Music Folder…"}];
        if (folder !== rootFolder)
            result.push({kind: "up", title: "‹  Parent folder"});
        if (!busy && !failed)
            result.push({kind: "tracks", title: "♪  Show tracks in this folder"});
        if (page > 0 && !busy)
            result.push({kind: "previous", title: "‹  Previous folders"});
        for (const name of dirs)
            result.push({kind: "dir", title: name, path: folder + "/" + name});
        if (more) result.push({kind: "more", title: "More folders  ›"});
        if (folder === rootFolder)
            result.push({kind: "choose", title: "Change Library Folder…"});
        return result;
    }
    readonly property string status: pickerError || (!folder ? "A / CHOOSE LIBRARY FOLDER"
        : busy ? "READING FOLDERS…"
        : failed ? "FOLDER UNAVAILABLE / B BACK"
        : limited ? "FOLDER LIST LIMITED / A OPEN · B BACK"
        : "A OPEN · B BACK / " + (folder.slice(rootFolder.length + 1) || rootFolder.split("/").pop()))

    function open(initialFolder) {
        pickerError = "";
        rootFolder = initialFolder;
        opened = true;
        navigate(initialFolder, 0, "");
    }
    function navigate(path, pageNumber, restore) {
        folder = path;
        page = pageNumber;
        returnTo = restore;
        busy = !!path;
        failed = false;
        limited = false;
        more = false;
        dirs = [];
        index = 0;
        ++request;
        Qt.callLater(run);
    }
    function run() {
        if (!opened || !folder || loader.running || launched === request) return;
        launched = request;
        loader.exec(["/usr/bin/python3", "-B",
            Quickshell.shellPath("scripts/media/hifi_list_library_folders.py"),
            rootFolder, folder, String(page)]);
    }
    function accept(output) {
        if (!opened || launched !== request) return;
        busy = false;
        try {
            const response = JSON.parse(output);
            if (!Array.isArray(response.rows)) throw new Error();
            dirs = response.rows;
            limited = response.limited === true;
            more = response.more === true;
            const restoreIndex = returnTo ? rows.findIndex(row => row.path === returnTo) : -1;
            index = restoreIndex >= 0 ? restoreIndex : 0;
        } catch (_) {
            failed = true;
        }
    }
    function highlight(i) {
        if (i < 0 || i >= rows.length) return false;
        index = i;
        return true;
    }
    function back() {
        if (!opened) return false;
        if (!folder || folder === rootFolder) {
            opened = false;
        } else {
            navigate(folder.slice(0, folder.lastIndexOf("/")), 0, folder);
        }
        return true;
    }
    function activate() {
        if (!opened || !rows[index]) return false;
        const row = rows[index];
        switch (row.kind) {
        case "choose": pickerError = ""; chooseRoot(); break;
        case "dir": navigate(row.path, 0, ""); break;
        case "tracks": browseTracks(folder); break;
        case "up": return back();
        case "more": navigate(folder, page + 1, ""); break;
        case "previous": navigate(folder, page - 1, ""); break;
        default: return false;
        }
        return true;
    }
    Process {
        id: loader
        stdout: StdioCollector {
            onStreamFinished: browser.accept(text)
        }
        onExited: (code, status) => {
            if (code !== 0 || status !== 0) browser.accept("");
            Qt.callLater(browser.run);
        }
        onRunningChanged: if (!running && browser.request !== browser.launched)
            Qt.callLater(browser.run)
    }
}
