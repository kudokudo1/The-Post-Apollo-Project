import QtQuick
import Quickshell
import "../services/knowledge" as Knowledge
import "../components"
import "../services/hub/ApolloHubNotesPolicy.js" as NotesPolicy
import "../services/knowledge/DocumentOutline.js" as Outline
import "../services/knowledge/SourceReference.js" as Reference

// Read-only local documents. No automatic snapshot creation or network access.
Item {
    id: library
    signal backRequested()
    property bool rules: false
    readonly property string clientId: rules ? "rules-reader" : "soul-reader"
    readonly property string snapshotPath: Knowledge.KnowledgeExecution.snapshotPath
    property string requestId: ""
    // Index status belongs only to the exact local list request, not
    // unrelated document, SVG, search, or other reader activity.
    property var indexLifecycle: ({phase:"idle",progress:-1,request:""})
    function finishIndex(token,result) {
        if (indexLifecycle.phase==="running" && indexLifecycle.request===token)
            indexLifecycle={phase:result,progress:-1,request:token};
    }
    property var catalog: []
    property bool assetsOpen: false
    property var assets: []
    property var selectedAsset: null
    property var assetReceipt: null
    readonly property string assetScope: rules ? "rules" : "soul"
    readonly property string assetSource: visible && assetsOpen && assetReceipt && integrity === "VERIFIED SVG BY SNAPSHOT READER"
        ? "data:image/svg+xml;base64," + assetReceipt.base64 : ""
    function clearAsset() { selectedAsset = null; assetReceipt = null; }
    function toggleAssets() {
        if (!visible || busy) return;
        rememberPosition();
        ++readingEpoch;
        clearAsset();
        assetsOpen = !assetsOpen;
        assets = [];
        outlineOpen = false; referenceOpen = false; searchOpen = false;
        body = ""; selectedId = ""; revision = ""; rawSource = false; referenceLine = 0;
        integrity = "NOT CHECKED";
        navigation.flickable.cancelFlick(); navigation.flickable.contentY = 0;
        if (assetsOpen) start("assets", {});
        else status = "SELECT A DOCUMENT";
    }
    function openAsset(row) {
        if (!assetsOpen || busy || !assets.some(a => a.id === row.id && a.revision === row.revision && a.blob === row.blob)) return;
        clearAsset();
        selectedAsset = row; selectedId = row.id; revision = row.revision;
        start("asset", {id: row.id, revision: row.revision, blob: row.blob});
    }
    function validAssetReceipt(reply) {
        return selectedAsset && reply && reply.kind === "knowledge-svg-v1" && reply.id === selectedAsset.id && reply.revision === selectedAsset.revision && reply.blob === selectedAsset.blob
            && Number.isInteger(reply.bytes) && reply.bytes >= 1 && reply.bytes <= 65536
            && Number.isInteger(reply.width) && reply.width >= 1 && reply.width <= 2048
            && Number.isInteger(reply.height) && reply.height >= 1 && reply.height <= 2048
            && typeof reply.base64 === "string" && reply.base64.length === 4 * Math.ceil(reply.bytes / 3)
            && /^[A-Za-z0-9+/]+={0,2}$/.test(reply.base64)
            && (reply.base64.endsWith("==") ? 2 : reply.base64.endsWith("=") ? 1 : 0) === (3 - reply.bytes % 3) % 3;
    }
    property string selectedId: ""
    property string revision: ""
    property string body: ""
    property bool rawSource: false
    property bool outlineOpen: false
    property bool referenceOpen: false
    property string pendingRouteReference: ""
    function acceptReference(value) {
        const ref=Reference.decode(value);
        if(!visible || busy || !ref || ref.id.startsWith("Meta-Apollo-Logos-Syntagma/")!==rules) return false;
        rememberPosition(); ++readingEpoch;
        assetsOpen=false; assets=[]; clearAsset();
        outlineOpen=false; searchOpen=false; referenceOpen=true;
        body=""; selectedId=""; revision=""; referenceLine=0; rawSource=false;
        integrity="NOT CHECKED"; pendingSearchLine=0;
        referenceField.text=value;
        referenceStatus="VERIFYING INDEX";
        pendingRouteReference=value;
        start("list",{});
        if(!requestId) { pendingRouteReference=""; referenceStatus="INDEX REQUEST REFUSED // RETRY"; return false; }
        return true;
    }
    property int referenceLine: 0
    property string referenceStatus: "PASTE REFERENCE // OPEN"
    readonly property string currentReference: selectedId && integrity === "VERIFIED BY SNAPSHOT READER" && !busy
        ? referenceForSelection() : ""
    function referenceForSelection() {
        const doc = documents.find(d => d.id === selectedId && d.revision === revision);
        return doc ? Reference.encode(doc.id, doc.revision, doc.blob, referenceLine) : "";
    }
    function toggleReference() {
        if (busy) return;
        referenceOpen = !referenceOpen;
        outlineOpen = false; searchOpen = false;
        referenceStatus = "PASTE REFERENCE // OPEN";
        referenceField.text = currentReference;
        navigation.flickable.cancelFlick();
        navigation.flickable.contentY = 0;
    }
    function openReference() {
        if (!visible || !referenceOpen || busy) return;
        const target = Reference.resolve(referenceField.text.trim(), documents);
        if (!target) { referenceStatus = "REFUSED // INVALID, STALE OR OUTSIDE LIBRARY"; return; }
        referenceStatus = "VERIFYING REFERENCED SOURCE";
        openDocument(target.document, target.line);
    }
    function selectReferenceText() {
        if (!currentReference || busy) return;
        referenceField.text = currentReference;
        referenceField.forceActiveFocus();
        referenceField.selectAll();
        referenceStatus = "SELECTED // CTRL+C TO COPY";
    }
    property bool searchOpen: false
    property var searchResults: []
    property string searchStatus: "ENTER QUERY // SEARCH"
    property string requestedQuery: ""
    property int pendingSearchLine: 0
    function toggleSearch() {
        if (busy) return;
        searchOpen = !searchOpen;
        referenceOpen = false;
        outlineOpen = false;
        navigation.flickable.cancelFlick();
        navigation.flickable.contentY = 0;
        if (searchOpen) searchField.forceActiveFocus();
        else searchField.focus = false;
    }
    function submitSearch() {
        const query = searchField.text.trim();
        if (!searchOpen || busy || !visible || !query || query.length > 120 || /[\x00-\x1f\x7f]/.test(query)) return;
        rememberPosition();
        ++readingEpoch;
        body = ""; selectedId = ""; revision = ""; rawSource = false; referenceLine = 0;
        searchResults = []; pendingSearchLine = 0; requestedQuery = query;
        searchStatus = "VERIFYING LOCAL SOURCES";
        start("search", {query: query});
    }
    function openSearchResult(row) {
        if (!searchOpen || busy || !searchResults.some(r => r.id === row.id && r.revision === row.revision && r.line === row.line)) return;
        // Catalog is the current manifest projection; load it explicitly first.
        const doc = documents.find(d => d.id === row.id && d.revision === row.revision);
        if (!doc) { searchStatus = "INDEX REQUIRED // SEARCH AGAIN"; return; }
        openDocument(doc, row.line);
    }
    readonly property var documentOutline: visible && outlineOpen && selectedId !== "" && integrity === "VERIFIED BY SNAPSHOT READER"
        ? Outline.outline(body) : ({rows: [], truncated: false})
    function toggleOutline() {
        if (busy || !selectedId || integrity !== "VERIFIED BY SNAPSHOT READER") return;
        searchOpen = false;
        referenceOpen = false;
        outlineOpen = !outlineOpen;
        navigation.flickable.cancelFlick();
        navigation.flickable.contentY = 0;
    }
    // Exact source offsets are independent of Qt rich-text normalization.
    // Heading navigation deliberately opens raw source, not a guessed match.
    function jumpToHeading(row) {
        if (!visible || busy || !outlineOpen || integrity !== "VERIFIED BY SNAPSHOT READER" || !documentOutline.rows.some(r => r.line === row.line && r.offset === row.offset)) return;
        referenceLine = row.line;
        jumpToOffset(row.offset);
    }
    function jumpToOffset(sourceOffset, preservePrevious) {
        if (!preservePrevious) rememberPosition();
        rawSource = true;
        const key = positionKey(true), epoch = ++readingEpoch;
        reading.flickable.cancelFlick();
        Qt.callLater(function() {
            if (!library.visible || library.busy || library.readingEpoch !== epoch || library.positionKey(library.rawSource) !== key || !library.rawSource || library.integrity !== "VERIFIED BY SNAPSHOT READER") return;
            // QTextDocument normalizes CRLF and CR to a single paragraph separator.
            const offset = library.body.slice(0, sourceOffset).replace(/\r\n/g, "\n").length;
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
    property string errorOutput: ""
    property string lastOperation: "NONE"
    property string integrity: "NOT CHECKED"
    property int receivedBytes: 0
    property bool errorDone: false
    property string resolvedPath: snapshotPath
    property string lastResult: "NOT REQUESTED"
    readonly property bool diagnosticsOpen: diagnosticSoul.informationOpen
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
    readonly property bool busy: requestId !== "" || Knowledge.KnowledgeExecution.busy
    readonly property var documents: catalog.filter(function(doc) {
        return rules ? doc.classification === "shared-rules-source"
                     : doc.classification !== "shared-rules-source";
    })
    function start(op, params) {
        if (!visible || busy) return;
        if ((op === "read" || op === "search" || op === "asset") && !snapshotPath) {
            lastOperation = op.toUpperCase(); lastResult = "FAILED";
            if (op === "search") searchStatus = "LOCAL STORAGE PATH UNAVAILABLE";
            integrity = "NOT CHECKED"; receivedBytes = 0;
            exitDone = false; streamDone = false; errorDone = false;
            errorOutput = "No absolute XDG_DATA_HOME or HOME is available.";
            status = "LOCAL STORAGE PATH UNAVAILABLE";
            return;
        }
        operation = op;
        streamDone = false;
        exitDone = false;
        exitCode = -1;
        errorOutput = "";
        errorDone = false;
        receivedBytes = 0;
        lastOperation = op.toUpperCase();
        lastResult = "RUNNING";
        resolvedPath = snapshotPath;
        integrity = "NOT CHECKED";
        status = op === "assets" ? "LOADING SVG INDEX" : op === "asset" ? "VERIFYING LOCAL SVG" : op === "search" ? "SEARCHING LOCAL SNAPSHOT" : "READING LOCAL " + (op === "list" ? "INDEX" : "DOCUMENT");
        requestId = Knowledge.KnowledgeExecution.request(clientId, op, params);
        if (op==="list") indexLifecycle={phase:requestId?"running":"failure",progress:-1,request:requestId||""};
        if (!requestId) {
            operation = "";
            lastResult = "REFUSED";
            status = "REQUEST UNAVAILABLE // RETRY";
            if (op === "search") searchStatus = status;
            pendingSearchLine = 0;
        }
    }
    function openDocument(doc, sourceLine) {
        if (busy || !doc || !documents.some(function(d) { return d.id === doc.id && d.revision === doc.revision && d.blob === doc.blob; })) return;
        rememberPosition();
        ++readingEpoch;
        outlineOpen = false;
        referenceLine = 0;
        pendingSearchLine = Number.isInteger(sourceLine) && sourceLine > 0 ? sourceLine : 0;
        if (!pendingSearchLine) searchOpen = false;
        selectedId = doc.id;
        revision = doc.revision;
        body = "";
        rawSource = false;
        reading.flickable.contentY = 0;
        start("read", {id: doc.id, revision: doc.revision, blob: doc.blob});
    }
    function settle(client, token, receipt) {
        if (client !== clientId || token !== requestId || !requestId) return;
        const op = operation;
        requestId = "";
        operation = "";
        receivedBytes = receipt.bytes;
        exitCode = receipt.exitCode;
        exitDone = receipt.stdoutComplete && receipt.stderrComplete;
        streamDone = receipt.stdoutComplete;
        errorDone = receipt.stderrComplete;
        errorOutput = String(receipt.error || "").slice(0, 4096);
        if (!visible) { lastResult = "DISCARDED"; if(op==="list") finishIndex(token,"cancelled"); return; }
        if (receipt.status !== "READY") {
            if(op==="list") finishIndex(token,receipt.status==="CANCELLED"?"cancelled":"failure");
            if(op==="list" && pendingRouteReference) { pendingRouteReference=""; referenceStatus="INDEX FAILED // RETRY"; }
            if (op === "asset" || op === "assets") clearAsset();
            if (op === "search") searchStatus = "SEARCH FAILED // VERIFY SNAPSHOT";
            if (referenceOpen && op === "read") referenceStatus = "REFERENCE READ FAILED // VERIFY SNAPSHOT";
            pendingSearchLine = 0;
            lastResult = receipt.status;
            status = receipt.status === "TIMED_OUT" ? "LOCAL READ TIMED OUT // RETRY" : op === "asset" || op === "assets" ? "SVG UNAVAILABLE // VERIFY SNAPSHOT" : op === "search" ? searchStatus : op === "list" ? "INDEX UNAVAILABLE // RETRY"
                : "DOCUMENT UNAVAILABLE // PREPARE OR VERIFY LOCAL SNAPSHOT";
            return;
        }
        if (op === "assets") {
            try {
                const parsed = receipt.data.rows;
                if (!Array.isArray(parsed) || parsed.length > 64 || !parsed.every(a => a && a.kind === "asset" && a.classification === "presentation" && typeof a.id === "string" && typeof a.path === "string" && a.id.endsWith(".svg") && /^[0-9a-f]{40}$/.test(a.revision) && /^[0-9a-f]{40}$/.test(a.blob) && a.id.startsWith("Meta-Apollo-Logos-Syntagma/") === rules)) throw Error("asset catalog");
                assets = parsed; status = "SELECT A VERIFIED SVG SOURCE"; lastResult = "ASSET INDEX READY";
            } catch (e) { assets = []; status = "INVALID SVG INDEX"; lastResult = "INVALID INDEX"; }
        } else if (op === "asset") {
            try {
                const reply = receipt.data.asset;
                if (!validAssetReceipt(reply)) throw Error("asset receipt");
                assetReceipt = reply; integrity = "VERIFIED SVG BY SNAPSHOT READER";
                status = "PINNED SVG // READ ONLY"; lastResult = "ASSET READY";
            } catch (e) { clearAsset(); status = "INVALID SVG RECEIPT"; lastResult = "INVALID ASSET"; }
        } else if (op === "list") {
            try {
                const parsed = receipt.data.rows;
                if (!Array.isArray(parsed) || parsed.length > 1000) throw Error("catalog");
                catalog = parsed.filter(function(d) {
                    return d && typeof d.id === "string" && typeof d.path === "string"
                        && typeof d.revision === "string" && d.kind === "document";
                });
                status = "SELECT A DOCUMENT";
                lastResult = "INDEX READY";
                finishIndex(token,"success");
            } catch (e) { catalog = []; status = "INVALID LOCAL INDEX"; lastResult = "INVALID INDEX"; finishIndex(token,"failure"); }
            if(pendingRouteReference) {
                const value=pendingRouteReference;
                pendingRouteReference="";
                if(lastResult==="INDEX READY" && visible && referenceOpen && referenceField.text===value) openReference();
                else referenceStatus="INDEX INVALID // RETRY";
            }
        } else if (op === "search") {
            try {
                const reply = receipt.data.search;
                if (!reply || reply.kind !== "knowledge-search-v1" || reply.scope !== (rules ? "rules" : "soul") || reply.query !== requestedQuery || !Array.isArray(reply.results) || reply.results.length > 100 || typeof reply.truncated !== "boolean" || reply.verifiedDocuments !== documents.length) throw Error("search");
                if (!reply.results.every(r => r && Number.isInteger(r.line) && r.line > 0 && typeof r.excerpt === "string" && r.excerpt.length <= 324 && documents.some(d => d.id === r.id && d.revision === r.revision))) throw Error("result");
                searchResults = reply.results;
                searchStatus = (reply.truncated ? "FIRST " : "") + searchResults.length + " MATCHING LINES // " + reply.verifiedDocuments + " VERIFIED DOCUMENTS";
                status = "SEARCH COMPLETE // READ ONLY"; lastResult = "SEARCH READY";
            } catch (e) { searchResults = []; searchStatus = "INVALID SEARCH RESPONSE // REFRESH INDEX"; status = searchStatus; lastResult = "INVALID SEARCH"; }
        } else {
            body = receipt.data.body;
            integrity = "VERIFIED BY SNAPSHOT READER";
            lastResult = "DOCUMENT READY";
            status = "PINNED SOURCE // READ ONLY";
            restorePosition();
            if (referenceOpen) referenceStatus = "VERIFIED DOCUMENT";
            const targetLine = pendingSearchLine;
            pendingSearchLine = 0;
            if (targetLine > 0) {
                const lines = body.split("\n");
                if (targetLine <= lines.length) {
                    let offset = 0;
                    for (let i = 0; i < targetLine - 1; ++i) offset += lines[i].length + 1;
                    // Invalidate the scheduled ordinary restore; preserve saved formatted position.
                    referenceLine = targetLine;
                    jumpToOffset(offset, true);
                    if (referenceOpen) referenceStatus = "VERIFIED SOURCE LINE " + targetLine;
                } else {
                    // An invalid line is not silently treated as a valid reference.
                    status = "SOURCE LINE OUT OF RANGE";
                    if (referenceOpen) referenceStatus = "REFUSED // SOURCE LINE OUT OF RANGE";
                }
            }
        }
    }
    onVisibleChanged: {
        if (!visible) {
            rememberPosition();
            ++readingEpoch;
            assetsOpen = false; assets = []; clearAsset();
            body = "";
            rawSource = false;
            outlineOpen = false;
            pendingRouteReference="";
            referenceOpen = false; referenceLine = 0; referenceField.text = "";
            searchOpen = false; searchResults = []; requestedQuery = ""; pendingSearchLine = 0;
            searchField.text = ""; searchStatus = "ENTER QUERY // SEARCH";
            selectedId = "";
            revision = "";
            status = "SELECT A DOCUMENT";
            if (requestId && operation==="list") finishIndex(requestId,"cancelled");
            if (requestId) Knowledge.KnowledgeExecution.cancel(clientId, requestId);
            requestId = ""; operation = "";
        }
    }
    Connections {
        target: Knowledge.KnowledgeExecution
        function onCompleted(client, token, receipt) { library.settle(client, token, receipt); }
    }
    Component.onDestruction: {
        if (requestId) Knowledge.KnowledgeExecution.cancel(clientId, requestId);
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
            BackDaggerButton {
                id: back
                visible: !library.rules
                width: 48
                height: 32
                objectName: "prismKnowledgeBack"
                Accessible.name: "Back to Soul"
                onBackRequested: library.backRequested()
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
            LoadingActionButton {
                contentGlowEnabled: true
                contentGlowIdleOpacity: 0.70
                contentGlowHoverOpacity: 0.85
                contentGlowRadius: 7
                contentGlowSamples: 9
                id: refresh
                objectName:"prismKnowledgeIndexRefresh"
                loadingPhase:library.indexLifecycle.phase
                loadingProgress:library.indexLifecycle.progress
                width: 82
                height: 32
                label: "INDEX"
                enabled: !library.busy
                acceptedButtons: Qt.LeftButton
                onLeftClicked: {
                    if (library.busy) return;
                    library.rememberPosition();
                    ++library.readingEpoch;
                    library.assetsOpen = false; library.assets = []; library.clearAsset();
                    library.body = "";
                    library.selectedId = "";
                    library.revision = "";
                    library.rawSource = false;
                    library.outlineOpen = false;
                    library.referenceOpen = false; library.referenceLine = 0; referenceField.text = "";
                    library.searchOpen = false; library.searchResults = []; library.requestedQuery = ""; library.pendingSearchLine = 0;
                    searchField.text = ""; library.searchStatus = "ENTER QUERY // SEARCH";
                    library.start("list", {});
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
        // Full-width prompt uses Forest's focus/hover states and App Control's
        // shared insertion cursor. No transport or automatic search on typing.
        Row {
            width: parent.width
            height: 40
            spacing: 6
            visible: library.searchOpen
            Rectangle {
                id: searchPrompt
                width: Math.max(0, parent.width - findButton.width - parent.spacing)
                height: parent.height
                color: Colors.dark
                border.color: searchField.activeFocus ? Colors.magenta : searchHover.hovered ? Colors.orange : Colors.cyan
                border.width: searchField.activeFocus ? 2 : 1
                HoverHandler { id: searchHover; enabled: library.visible && library.searchOpen }
                Item {
                    anchors.fill: parent
                    anchors.margins: 6
                    clip: true
                    Image {
                        objectName: "searchFieldMicroscope"
                        anchors.left: parent.left
                        anchors.leftMargin: 0
                        anchors.verticalCenter: parent.verticalCenter
                        width: 18; height: 18
                        source: "../assets/icons/local-search-microscope.svg"
                        fillMode: Image.PreserveAspectFit
                    }
                    TextInput {
                        id: searchField
                        objectName: "prismKnowledgeSearchPrompt"
                        anchors.fill: parent
                        anchors.leftMargin: 22
                        verticalAlignment: TextInput.AlignVCenter
                        color: Colors.magenta
                        font.family: "GohuFont 11 Nerd Font Mono"
                        font.pixelSize: 16
                        selectionColor: Colors.yellow
                        selectedTextColor: Colors.black
                        maximumLength: 120
                        clip: true
                        selectByMouse: true
                        enabled: library.visible && library.searchOpen && !library.busy
                        cursorVisible: activeFocus
                        cursorDelegate: Item { width: 0; height: 0; visible: false }
                        onAccepted: library.submitSearch()
                        Accessible.name: "Local document search query"
                    }
                    SafeDropShadow {
                        anchors.fill: searchField
                        safeSource: searchField
                        requestedVisible: library.visible && library.searchOpen && searchField.text.length > 0
                        horizontalOffset: 0; verticalOffset: 0
                        radius: 7; samples: 9
                        color: Colors.magenta; opacity: 0.30
                        transparentBorder: true
                    }
                    GohuText {
                        anchors.fill: searchField
                        verticalAlignment: Text.AlignVCenter
                        visible: searchField.text.length === 0 && !searchField.activeFocus
                        text: "SEARCH DOCUMENT TEXT..."
                        color: Colors.magenta
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                    AnimatedTextCursor { input: searchField }
                }
            }
            ActionButton {
                contentGlowEnabled: true
                contentGlowIdleOpacity: 0.70
                contentGlowHoverOpacity: 0.85
                contentGlowRadius: 7
                contentGlowSamples: 9
                id: findButton
                width: 58; height: parent.height
                label: "FIND"
                available: !library.busy && searchField.text.trim().length > 0
                acceptedButtons: Qt.LeftButton
                onLeftClicked: library.submitSearch()
            }
        }
        GohuText {
            width: parent.width
            visible: library.searchOpen
            text: (library.rules ? "SYNTAGMA" : "SOUL") + " // DOCUMENT TEXT ONLY"
            color: Colors.cyan
            font.pixelSize: 10
            wrapMode: Text.Wrap
        }
        GohuText {
            width: parent.width; visible: library.searchOpen
            text: library.searchStatus; color: Colors.orange; font.pixelSize: 10; wrapMode: Text.Wrap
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
                contentGlowEnabled: true
                contentGlowIdleOpacity: 0.70
                contentGlowHoverOpacity: 0.85
                contentGlowRadius: 7
                contentGlowSamples: 9
                width: choices.width; height: 32
                label: library.assetsOpen ? "DOCUMENTS" : "VISUAL ASSETS"
                accentColor: Colors.magenta; enabled: !library.busy
                acceptedButtons: Qt.LeftButton
                onLeftClicked: library.toggleAssets()
            }
            Repeater {
                model: library.assetsOpen ? library.assets : []
                delegate: ActionButton {
                    contentGlowEnabled: true
                    contentGlowIdleOpacity: 0.70
                    contentGlowHoverOpacity: 0.85
                    contentGlowRadius: 7
                    contentGlowSamples: 9
                    required property var modelData
                    width: choices.width; height: 40
                    label: modelData.path.split("/").pop()
                    labelPixelSize: 10; labelFontSizeMode: Text.HorizontalFit; labelMinimumPixelSize: 8
                    selected: library.selectedAsset && library.selectedAsset.id === modelData.id
                    enabled: !library.busy; acceptedButtons: Qt.LeftButton
                    Accessible.name: modelData.id
                    onLeftClicked: library.openAsset(modelData)
                }
            }
            ActionButton {
                contentGlowEnabled: true
                contentGlowIdleOpacity: 0.70
                contentGlowHoverOpacity: 0.85
                contentGlowRadius: 7
                contentGlowSamples: 9
                width: choices.width; height: 32
                visible: !library.assetsOpen && library.catalog.length > 0
                label: library.referenceOpen ? "DOCUMENTS" : "REFERENCE"
                accentColor: Colors.magenta
                enabled: !library.busy
                acceptedButtons: Qt.LeftButton
                onLeftClicked: library.toggleReference()
            }
            Rectangle {
                width: choices.width; height: 64
                visible: library.referenceOpen
                color: Colors.dark; border.color: Colors.magenta
                ApolloTextInput {
                    id: referenceField
                    objectName:"prismKnowledgeReferencePrompt"
                    anchors.fill: parent; anchors.margins: 4
                    color: Colors.white; font.family: "GohuFont 11 Nerd Font Mono"; font.pixelSize: 10
                    maximumLength: 401; selectByMouse: true; clip: true; enabled: !library.busy
                    Accessible.name: "Portable source reference"
                }
            }
            ActionButton {
                contentGlowEnabled: true
                contentGlowIdleOpacity: 0.70
                contentGlowHoverOpacity: 0.85
                contentGlowRadius: 7
                contentGlowSamples: 9
                width: choices.width; height: 32
                visible: library.referenceOpen
                label: "SELECT TO COPY"; labelPixelSize: 10
                enabled: !library.busy && library.currentReference !== ""
                acceptedButtons: Qt.LeftButton
                onLeftClicked: library.selectReferenceText()
            }
            OpenButton {
                contentGlowEnabled: true
                contentGlowIdleOpacity: 0.70
                contentGlowHoverOpacity: 0.85
                contentGlowRadius: 7
                contentGlowSamples: 9
                width: choices.width; height: 32
                visible: library.referenceOpen
                label: "OPEN REFERENCE"; labelPixelSize: 10
                enabled: !library.busy && referenceField.text.length > 0 && referenceField.text.length <= 400
                acceptedButtons: Qt.LeftButton
                onLeftClicked: library.openReference()
            }
            GohuText {
                width: choices.width; visible: library.referenceOpen
                text: library.referenceStatus; color: Colors.orange; font.pixelSize: 10; wrapMode: Text.Wrap
            }
            ActionButton {
                contentGlowEnabled: true
                contentGlowIdleOpacity: 0.70
                contentGlowHoverOpacity: 0.85
                contentGlowRadius: 7
                contentGlowSamples: 9
                width: choices.width; height: 32
                visible: !library.assetsOpen && !library.referenceOpen && library.catalog.length > 0
                label: library.searchOpen ? "DOCUMENTS" : "SEARCH"
                accentColor: Colors.cyan
                enabled: !library.busy
                acceptedButtons: Qt.LeftButton
                onLeftClicked: library.toggleSearch()
            }
            Repeater {
                model: library.searchOpen ? library.searchResults : []
                delegate: ActionButton {
                    contentGlowEnabled: true
                    contentGlowIdleOpacity: 0.70
                    contentGlowHoverOpacity: 0.85
                    contentGlowRadius: 7
                    contentGlowSamples: 9
                    required property var modelData
                    width: choices.width; height: 56
                    label: modelData.id.split("/").pop() + ":" + modelData.line + "\n" + modelData.excerpt.replace(/</g, "‹").replace(/>/g, "›")
                    labelPixelSize: 10; labelFontSizeMode: Text.HorizontalFit; labelMinimumPixelSize: 8
                    enabled: !library.busy; acceptedButtons: Qt.LeftButton
                    Accessible.name: modelData.id + " line " + modelData.line + " " + modelData.excerpt
                    onLeftClicked: library.openSearchResult(modelData)
                }
            }
            ActionButton {
                contentGlowEnabled: true
                contentGlowIdleOpacity: 0.70
                contentGlowHoverOpacity: 0.85
                contentGlowRadius: 7
                contentGlowSamples: 9
                width: choices.width
                height: 32
                visible: !library.referenceOpen && !library.searchOpen && library.selectedId !== "" && library.integrity === "VERIFIED BY SNAPSHOT READER"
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
                    contentGlowEnabled: true
                    contentGlowIdleOpacity: 0.70
                    contentGlowHoverOpacity: 0.85
                    contentGlowRadius: 7
                    contentGlowSamples: 9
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
                model: library.assetsOpen || library.outlineOpen || library.searchOpen || library.referenceOpen ? [] : library.documents
                delegate: ActionButton {
                    contentGlowEnabled: true
                    contentGlowIdleOpacity: 0.70
                    contentGlowHoverOpacity: 0.85
                    contentGlowRadius: 7
                    contentGlowSamples: 9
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
                    contentGlowEnabled: true
                    contentGlowIdleOpacity: 0.70
                    contentGlowHoverOpacity: 0.85
                    contentGlowRadius: 7
                    contentGlowSamples: 9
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
            visible: !library.assetsOpen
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
        Item {
            anchors.top: source.bottom; anchors.topMargin: 6
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            visible: library.assetsOpen
            Image {
                id: assetImage
                anchors.fill: parent; anchors.margins: 4
                source: library.assetSource
                sourceSize: library.assetReceipt ? Qt.size(library.assetReceipt.width, library.assetReceipt.height) : Qt.size(0,0)
                fillMode: Image.PreserveAspectFit
                cache: false; asynchronous: true
            }
            GohuText {
                anchors.centerIn: parent; width: parent.width
                visible: assetImage.status !== Image.Ready
                text: assetImage.status === Image.Error ? "SVG RENDER FAILED" : library.busy ? "VERIFYING SOURCE" : "SELECT AN SVG ASSET"
                color: Colors.orange; wrapMode: Text.Wrap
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
