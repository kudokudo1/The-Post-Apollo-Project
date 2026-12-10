import QtQuick
import Quickshell
import Quickshell.Io
import "../components"
import "../services/hub/ApolloHubNotesPolicy.js" as NotesPolicy
import "../services/knowledge/DocumentOutline.js" as Outline

// Read-only local documents. No automatic snapshot creation or network access.
Item {
    id: library
    signal backRequested()
    property bool rules: false
    property bool discarded: false
    // Shared pinned projection, independent of the current shell configuration ID.
    readonly property string xdgDataHome: String(Quickshell.env("XDG_DATA_HOME") || "")
    readonly property string homeDirectory: String(Quickshell.env("HOME") || "")
    readonly property string dataHome: xdgDataHome.startsWith("/") ? xdgDataHome
        : homeDirectory.startsWith("/") ? homeDirectory + "/.local/share" : ""
    readonly property string snapshotPath: dataHome ? dataHome + "/quickshell/knowledge-snapshot" : ""
    property var catalog: []
    property string selectedId: ""
    property string revision: ""
    property string body: ""
    property bool rawSource: false
    property bool outlineOpen: false
    readonly property var documentOutline: visible && outlineOpen && selectedId !== "" && integrity === "VERIFIED BY SNAPSHOT READER"
        ? Outline.outline(body) : ({rows: [], truncated: false})
    function toggleOutline() {
        if (busy || !selectedId || integrity !== "VERIFIED BY SNAPSHOT READER") return;
        outlineOpen = !outlineOpen;
        navigation.flickable.cancelFlick();
        navigation.flickable.contentY = 0;
    }
    // Exact source offsets are independent of Qt rich-text normalization.
    // Heading navigation deliberately opens raw source, not a guessed match.
    function jumpToHeading(row) {
        if (!visible || busy || !outlineOpen || integrity !== "VERIFIED BY SNAPSHOT READER" || !documentOutline.rows.some(r => r.line === row.line && r.offset === row.offset)) return;
        rememberPosition();
        rawSource = true;
        const key = positionKey(true), epoch = ++readingEpoch;
        reading.flickable.cancelFlick();
        Qt.callLater(function() {
            if (!library.visible || library.busy || library.readingEpoch !== epoch || library.positionKey(library.rawSource) !== key || !library.rawSource || library.integrity !== "VERIFIED BY SNAPSHOT READER") return;
            // QTextDocument normalizes CRLF and CR to a single paragraph separator.
            const offset = library.body.slice(0, row.offset).replace(/\r\n/g, "\n").length;
            const rect = prose.positionToRectangle(Math.min(offset, prose.length));
            reading.flickable.contentY = Math.min(Math.max(0, rect.y), Math.max(0, reading.contentExtent - reading.height));
        });
    }
    // Session-only reading positions: identity + pinned revision + view mode.
    // No document contents or persistent writes in the position bank.
    property var readingPositions: ({})
    property var readingOrder: []
    property int readingEpoch: 0
    function positionKey(raw) { return JSON.stringify([selectedId, revision, raw ? "raw" : "formatted"]); }
    function rememberPosition() {
        if (!selectedId || !revision || integrity !== "VERIFIED BY SNAPSHOT READER" || busy) return;
        const key = positionKey(rawSource);
        const next = Object.assign({}, readingPositions);
        next[key] = Math.max(0, reading.flickable.contentY);
        const order = readingOrder.filter(k => k !== key).concat([key]);
        while (order.length > 128) delete next[order.shift()];
        readingPositions = next;
        readingOrder = order;
    }
    function restorePosition() {
        const key = positionKey(rawSource);
        const epoch = ++readingEpoch;
        reading.flickable.cancelFlick();
        reading.flickable.contentY = 0;
        Qt.callLater(function() {
            if (!library.visible || library.busy || library.readingEpoch !== epoch || library.positionKey(library.rawSource) !== key || library.integrity !== "VERIFIED BY SNAPSHOT READER") return;
            reading.flickable.contentY = Math.min(Math.max(0, library.readingPositions[key] || 0), Math.max(0, reading.contentExtent - reading.height));
        });
    }
    // Format only the selected verified document, never the entire catalog.
    readonly property var formattedBody: visible && !rawSource && integrity === "VERIFIED BY SNAPSHOT READER"
        ? NotesPolicy.knowledgeMarkdownPreview(body) : null
    readonly property bool formattedView: !rawSource && formattedBody !== null
    function toggleSource() {
        if (busy || integrity !== "VERIFIED BY SNAPSHOT READER") return;
        rememberPosition();
        rawSource = !rawSource;
        restorePosition();
    }
    property string status: "OPEN DOCUMENT LIBRARY"
    property string operation: ""
    property bool streamDone: false
    property bool exitDone: false
    property int exitCode: -1
    property string output: ""
    property string errorOutput: ""
    property string lastOperation: "NONE"
    property string integrity: "NOT CHECKED"
    property int receivedBytes: 0
    property bool errorDone: false
    property string resolvedPath: snapshotPath
    property string lastResult: "NOT REQUESTED"
    readonly property bool diagnosticsOpen: diagnosticSoul.informationOpen
    function byteCount(value) {
        let count = 0;
        for (let i = 0; i < value.length; ++i) {
            const c = value.charCodeAt(i);
            if (c < 128) count++;
            else if (c < 2048) count += 2;
            else if (c >= 0xd800 && c <= 0xdbff && i + 1 < value.length && value.charCodeAt(i+1) >= 0xdc00 && value.charCodeAt(i+1) <= 0xdfff) { count += 4; ++i; }
            else count += 3;
        }
        return count;
    }
    function diagnosticText() {
        return "DOCUMENT RETRIEVAL // READ ONLY\n\nLOCAL SNAPSHOT\n" + resolvedPath
            + "\n\nDOCUMENT\n" + (selectedId || "NONE") + "\n\nSOURCE REVISION\n" + (revision || "NONE")
            + "\n\nOPERATION // " + lastOperation + "\nRESULT // " + lastResult
            + "\nEXIT CODE // " + (exitDone ? exitCode : "NOT RECEIVED")
            + "\nSTDOUT COMPLETE // " + (streamDone ? "YES" : "NO")
            + "\nSTDERR COMPLETE // " + (errorDone ? "YES" : "NO")
            + "\nRECEIVED UTF-8 BYTES // " + receivedBytes + "\nINTEGRITY // " + integrity
            + "\n\nERROR DETAILS\n" + (errorOutput || "NONE REPORTED");
    }
    readonly property bool busy: operation !== ""
    readonly property var documents: catalog.filter(function(doc) {
        return rules ? doc.classification === "shared-rules-source"
                     : doc.classification !== "shared-rules-source";
    })
    function start(op, args) {
        if (!visible || busy || worker.running) return;
        if (op === "read" && !snapshotPath) {
            lastOperation = "READ"; lastResult = "FAILED";
            integrity = "NOT CHECKED"; receivedBytes = 0;
            exitDone = false; streamDone = false; errorDone = false;
            errorOutput = "No absolute XDG_DATA_HOME or HOME is available.";
            status = "LOCAL STORAGE PATH UNAVAILABLE";
            return;
        }
        discarded = false;
        operation = op;
        streamDone = false;
        exitDone = false;
        exitCode = -1;
        output = "";
        errorOutput = "";
        errorDone = false;
        receivedBytes = 0;
        lastOperation = op.toUpperCase();
        lastResult = "RUNNING";
        resolvedPath = snapshotPath;
        integrity = "NOT CHECKED";
        status = "READING LOCAL " + (op === "list" ? "INDEX" : "DOCUMENT");
        deadline.restart();
        worker.exec({command: ["/usr/bin/python3", "-I", "-B",
            Quickshell.shellPath("services/knowledge/snapshot.py"), op].concat(args)});
    }
    function openDocument(doc) {
        if (busy || worker.running || !doc || !documents.some(function(d) { return d.id === doc.id && d.revision === doc.revision; })) return;
        rememberPosition();
        ++readingEpoch;
        outlineOpen = false;
        selectedId = doc.id;
        revision = doc.revision;
        body = "";
        rawSource = false;
        reading.flickable.contentY = 0;
        start("read", ["--snapshot", snapshotPath, doc.id]);
    }
    function settle() {
        if (!busy || !streamDone || !exitDone || !errorDone) return;
        deadline.stop();
        const op = operation;
        operation = "";
        receivedBytes = byteCount(output);
        if (!visible || discarded) { output = ""; lastResult = "DISCARDED"; return; }
        if (exitCode !== 0) {
            lastResult = "FAILED";
            status = op === "list" ? "INDEX UNAVAILABLE // RETRY"
                : "DOCUMENT UNAVAILABLE // PREPARE OR VERIFY LOCAL SNAPSHOT";
            output = "";
            return;
        }
        if (op === "list") {
            try {
                const parsed = JSON.parse(output);
                if (!Array.isArray(parsed) || parsed.length > 1000) throw Error("catalog");
                catalog = parsed.filter(function(d) {
                    return d && typeof d.id === "string" && typeof d.path === "string"
                        && typeof d.revision === "string" && d.kind === "document";
                });
                status = "SELECT A DOCUMENT";
                lastResult = "INDEX READY";
            } catch (e) { catalog = []; status = "INVALID LOCAL INDEX"; lastResult = "INVALID INDEX"; }
        } else {
            body = output;
            integrity = "VERIFIED BY SNAPSHOT READER";
            lastResult = "DOCUMENT READY";
            status = "PINNED SOURCE // READ ONLY";
            restorePosition();
        }
        output = "";
    }
    onVisibleChanged: {
        if (!visible) {
            rememberPosition();
            ++readingEpoch;
            body = "";
            rawSource = false;
            outlineOpen = false;
            selectedId = "";
            revision = "";
            status = "SELECT A DOCUMENT";
            if (busy) { discarded = true; worker.running = false; }
        }
    }
    Timer {
        id: deadline
        interval: 10000
        repeat: false
        onTriggered: if (library.busy) {
            library.discarded = true;
            library.status = "LOCAL READ TIMED OUT // RETRY";
            worker.running = false;
        }
    }
    Process {
        id: worker
        stdout: StdioCollector {
            onStreamFinished: {
                library.output = String(text || "");
                library.streamDone = true;
                library.settle();
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                library.errorOutput = String(text || "").slice(0, 4096);
                library.errorDone = true;
                library.settle();
            }
        }
        onExited: function(code, exitStatus) {
            library.exitCode = Number(code);
            library.exitDone = true;
            library.settle();
        }
    }
    Column {
        id: header
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 6
        Row {
            width: parent.width
            height: 32
            spacing: 6
            GohuText {
                width: Math.max(0, parent.width - refresh.width - diagnosticSoul.width - (back.visible ? back.width + parent.spacing : 0) - 2 * parent.spacing)
                height: parent.height
                text: library.rules ? "SYNTAGMA // DOCUMENTS" : "SOUL // DOCUMENTS"
                color: Colors.cyan
                font.pixelSize: 13
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }
            ActionButton {
                id: back
                visible: !library.rules
                width: 48
                height: 32
                label: "BACK"
                acceptedButtons: Qt.LeftButton
                onLeftClicked: library.backRequested()
            }
            SoulButton {
                id: diagnosticSoul
                objectName: "prismKnowledgeSoulDiagnostics"
                width: 28
                height: 28
                anchors.verticalCenter: parent.verticalCenter
                contextId: library.selectedId
                Accessible.name: "Soul // Document retrieval diagnostics"
            }
            ActionButton {
                id: refresh
                width: 82
                height: 32
                label: "INDEX"
                enabled: !library.busy
                acceptedButtons: Qt.LeftButton
                onLeftClicked: {
                    if (library.busy || worker.running) return;
                    library.rememberPosition();
                    ++library.readingEpoch;
                    library.body = "";
                    library.selectedId = "";
                    library.revision = "";
                    library.rawSource = false;
                    library.outlineOpen = false;
                    library.start("list", []);
                }
            }
        }
        GohuText {
            width: parent.width
            text: library.status
            color: Colors.orange
            font.pixelSize: 10
            wrapMode: Text.Wrap
        }
        Rectangle { width: parent.width; height: 1; color: Colors.cyan }
    }
    NeonScrollPaneV2 {
        id: navigation
        anchors.top: header.bottom
        anchors.topMargin: 6
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        width: Math.min(150, Math.floor(parent.width * 0.38))
        contentExtent: choices.implicitHeight
        contentGutter: 16
        Column {
            id: choices
            width: Math.max(0, navigation.width - navigation.contentGutter)
            spacing: 6
            ActionButton {
                width: choices.width
                height: 32
                visible: library.selectedId !== "" && library.integrity === "VERIFIED BY SNAPSHOT READER"
                label: library.outlineOpen ? "DOCUMENTS" : "TREE OF FILE"
                labelPixelSize: 10
                labelFontSizeMode: Text.HorizontalFit
                labelMinimumPixelSize: 8
                accentColor: Colors.magenta
                acceptedButtons: Qt.LeftButton
                onLeftClicked: library.toggleOutline()
            }
            GohuText {
                width: choices.width
                visible: library.outlineOpen
                text: library.documentOutline.truncated ? "FIRST 512 HEADINGS // RAW JUMP" : library.documentOutline.rows.length ? "SELECT HEADING // RAW JUMP" : "NO SUPPORTED HEADINGS"
                color: Colors.orange
                font.pixelSize: 10
                wrapMode: Text.Wrap
            }
            Repeater {
                model: library.outlineOpen ? library.documentOutline.rows : []
                delegate: ActionButton {
                    required property var modelData
                    x: Math.min(30, modelData.depth * 6)
                    width: Math.max(0, choices.width - x)
                    height: 38
                    label: "H" + modelData.level + " // " + modelData.title.replace(/</g, "‹").replace(/>/g, "›")
                    labelPixelSize: 10
                    labelFontSizeMode: Text.HorizontalFit
                    labelMinimumPixelSize: 8
                    accentColor: Colors.cyan
                    acceptedButtons: Qt.LeftButton
                    Accessible.name: "Line " + modelData.line + ": " + modelData.title
                    onLeftClicked: library.jumpToHeading(modelData)
                }
            }
            Repeater {
                model: library.outlineOpen ? [] : library.documents
                delegate: ActionButton {
                    required property var modelData
                    width: choices.width
                    height: 40
                    label: modelData.path.replace(/\.md$/, "").split("/").pop()
                    labelPixelSize: 10
                    labelFontSizeMode: Text.HorizontalFit
                    labelMinimumPixelSize: 8
                    selected: library.selectedId === modelData.id
                    enabled: !library.busy
                    acceptedButtons: Qt.LeftButton
                    Accessible.name: modelData.id
                    onLeftClicked: library.openDocument(modelData)
                }
            }
        }
    }
    SectionFrame {
        anchors.top: navigation.top
        anchors.bottom: parent.bottom
        anchors.left: navigation.right
        anchors.leftMargin: 6
        anchors.right: parent.right
        fillColor: Colors.dark
        borderColor: Colors.cyan
        radius: 0
        inset: 8
        clipContent: true
        Column {
            id: source
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 4
            GohuText {
                width: parent.width
                text: library.selectedId || "LOCAL KNOWLEDGE"
                color: Colors.cyan
                font.pixelSize: 11
                wrapMode: Text.WrapAnywhere
            }
            GohuText {
                width: parent.width
                text: library.revision ? "REVISION // " + library.revision.slice(0, 12) : "Select INDEX to load the document catalog."
                color: Colors.white
                font.pixelSize: 10
                wrapMode: Text.Wrap
            }
            Row {
                width: parent.width
                height: 26
                spacing: 4
                visible: library.integrity === "VERIFIED BY SNAPSHOT READER" && library.selectedId !== ""
                ActionButton {
                    width: Math.min(100, parent.width)
                    height: parent.height
                    label: library.rawSource ? "FORMATTED" : "RAW SOURCE"
                    accentColor: Colors.cyan
                    enabled: !library.busy
                    acceptedButtons: Qt.LeftButton
                    onLeftClicked: library.toggleSource()
                }
                GohuText {
                    width: Math.max(0, parent.width - Math.min(100, parent.width) - 4)
                    height: parent.height
                    text: library.formattedView ? "FORMATTED" : library.rawSource ? "RAW SOURCE" : "RAW FALLBACK"
                    color: Colors.white
                    font.pixelSize: 10
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
            }
            Rectangle { width: parent.width; height: 1; color: Colors.cyan }
        }
        NeonScrollPaneV2 {
            id: reading
            anchors.top: source.bottom
            anchors.topMargin: 6
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            contentExtent: prose.contentHeight
            contentGutter: 20
            TextEdit {
                id: prose
                objectName: "prismKnowledgeDocumentText"
                width: Math.max(0, reading.width - reading.contentGutter)
                height: contentHeight
                readOnly: true
                selectByMouse: true
                textFormat: library.formattedView ? TextEdit.RichText : TextEdit.PlainText
                text: library.formattedView ? library.formattedBody : library.body
                color: Colors.white
                font.family: "GohuFont 11 Nerd Font Mono"
                font.pixelSize: 13
                wrapMode: TextEdit.Wrap
            }
        }
    }
    // Standard Soul chassis, sibling of the reader; never replace its text or scroll state.
    SoulPopup {
        id: diagnostics
        objectName: "prismKnowledgeSoulPopup"
        anchors.left: parent.left
        anchors.right: parent.right
        open: library.diagnosticsOpen
        contextActive: library.visible
        title: "SOUL // DOCUMENT RETRIEVAL"
        prismContextLabel: "LOCAL KNOWLEDGE"
        prismContextExplanation: "The index lists pinned sources. An explicit document read verifies the selected Git blob and returns its UTF-8 text. No network or source editing occurs."
        compactTop: header.height + 6
        expandedTop: compactTop
        fullTop: compactTop
        maximumHeight: Math.max(0, library.height - fullTop)
        naturalHeight: minimumReadableHeight + 2 * inset + diagnosticProse.implicitHeight
        onCloseRequested: diagnosticSoul.dismissInformation()
        NeonScrollPaneV2 {
            width: parent.width
            height: Math.max(0, diagnostics.height - diagnostics.minimumReadableHeight)
            contentExtent: diagnosticProse.implicitHeight
            contentGutter: 20
            SoulPopupText {
                id: diagnosticProse
                width: Math.max(0, parent.width - 20)
                text: library.diagnosticsOpen ? library.diagnosticText() : ""
                color: Colors.white
                wrapMode: Text.WrapAnywhere
            }
        }
    }

}
