import QtQuick
import "../../components"
import "../../services/hub/ApolloHubNotesPolicy.js" as NotesPolicy
import "NoteChecklistPolicy.js" as ChecklistPolicy
import "NoteMarkdownToolbarPolicy.js" as ToolbarPolicy
import "NoteAttachmentDraftPolicy.js" as AttachmentDraft
import "NoteAttachmentPresentationPolicy.js" as AttachmentPresentation

// B8 quick-notes presentation. The injected singleton owns ALL durable
// storage and revision checks. No autosave, polling, hidden writes or AI.
// Editor text is a local draft until onSaved publishes a confirmed snapshot.
Item {
    id: notesMini
    // Keep vertical scroll containment; allow horizontal halo air.
    readonly property int rowGlowGutter: 12
    // The host may explicitly admit ordinary selected text into a new,
    // unsent destination draft; this widget does not own the route.
    property var selectedTextDraftHandoff: null
    readonly property Item folderNameInput: folderNameEntry.editor

    // The layout slot owns a glyph and its sibling sampler, never a
    // sampler of itself. This keeps effects out of Row/Column positioning.
    component NotesGlowText: Item {
        id: glowText
        property alias text: glyph.text
        property alias color: glyph.color
        property alias font: glyph.font
        property alias elide: glyph.elide
        property alias textFormat: glyph.textFormat
        property alias wrapMode: glyph.wrapMode
        property alias verticalAlignment: glyph.verticalAlignment
        property alias horizontalAlignment: glyph.horizontalAlignment
        // Full Notes ordinary text is selectable unless its actual role
        // conflicts with text interaction (e.g. row button or input overlay).
        property bool surfaceSelectable: notesMini.fullNotebookMode
        property string surfaceRole: "ordinary"
        property var selectedTextDraftHandoff: notesMini.selectedTextDraftHandoff
        implicitWidth: glyph.implicitWidth
        implicitHeight: glyph.implicitHeight
        SelectableGohuText {
            id: glyph
            anchors.fill: parent
            surfaceSelectable: glowText.surfaceSelectable
            surfaceRole: glowText.surfaceRole
            selectedTextDraftHandoff: glowText.selectedTextDraftHandoff
        }
        TextHashGlow {
            safeSource: glowText.visible && glyph.text.length > 0 ? glyph : null
            foregroundColor: glyph.color
            requestedVisible: glowText.visible && glyph.text.length > 0
        }
    }

    component NotesGlowAction: ActionButton {
        softGlowEnabled: true
        contentGlowRadius: VisualLanguage.textHashRadius
        contentGlowSamples: VisualLanguage.textHashSamples
        contentGlowIdleOpacity: VisualLanguage.textHashOpacity
        contentGlowHoverOpacity: VisualLanguage.textHashOpacity
    }


    property var todoStore: null
    property var pendingTaskTransfer: null
    property string taskTransferFeedback: ""
    signal openImportedTasks()
    readonly property bool taskTransferReady: fullNotebookMode && visible && editorOpen &&
        writable && !draftDirty && openedId!=="" && !visualSectionOpen &&
        !moveOpen && !metadataOpen && !linksOpen && todoStore!==null &&
        (todoStore.storageState==="ready" || todoStore.storageState==="empty") &&
        pendingTaskTransfer===null
    function createTasksFromNote() {
        if (!taskTransferReady) return;
        const batch=ChecklistPolicy.prepareTaskTransfer(bodyInput.text,openedBody,openedId,openedRevision);
        if (!batch.ok) {taskTransferFeedback=batch.reason;return;}
        pendingTaskTransfer={store:todoStore,noteId:openedId,revision:openedRevision};
        const result=todoStore.importNoteTasks(batch);
        if (!result.ok) {
            pendingTaskTransfer=null;
            taskTransferFeedback=result.reason==="ALREADY_IMPORTED"?"ALREADY IN TASKS":result.reason;
        } else if (pendingTaskTransfer!==null) {
            taskTransferFeedback="CREATING TASKS...";
        }
    }
    Connections {
        target: notesMini.todoStore
        function onStorageStateChanged() {
            const pending=notesMini.pendingTaskTransfer;
            if (!pending || pending.store!==notesMini.todoStore) return;
            const state=notesMini.todoStore.storageState;
            if (state==="saving") return;
            notesMini.pendingTaskTransfer=null;
            notesMini.taskTransferFeedback=(state==="ready" || state==="empty")
                ?"TASKS CREATED":"TASK WRITE NOT CONFIRMED";
        }
    }
    onTodoStoreChanged: {pendingTaskTransfer=null;taskTransferFeedback="";}
    onOpenedIdChanged: taskTransferFeedback=""
    // Escape all user text before applying presentation-only punctuation spans.
    function noteRowMarkup(value) {
        return String(value).split(/([!-/:-@[-`{-~\u2000-\u206f\u2e00-\u2e7f]+)/).map(function(part,index) {
            const safe=part.replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;");
            return index%2 ? '<font color="'+Colors.white+'">'+safe+'</font>' : safe;
        }).join("");
    }
    property var knowledgeReferenceOpener: null
    property var notesStore: null
    property var notesSnapshot: null
    property bool editorOpen: false
    readonly property bool pagedNotebook: notesStore !== null && notesStore.pagedNotebook === true
    readonly property bool asyncNotebook: notesStore !== null && notesStore.asyncNotebook === true
    property string pendingOpenId: ""
    property bool pendingOpenRelated: false
    property bool fullNotebookMode: false
    property bool previewMode: false
    property bool recoveryOpen: false
    property bool activationOpen: false
    readonly property bool activationAvailable: fullNotebookMode && notesStore !== null && notesStore.attachmentActivationReady === true
    // Keep a submitted activation result visible until the operator leaves.
    // The panel independently disables requests when its permission is lost.
    function openActivation() {
        if (!visible || !activationAvailable || editorOpen || recoveryOpen || fileBusy || pendingAction!=="" || folderEdit!=="" || notesStore.attachmentBusy || (storeState!=="ready" && storeState!=="empty")) return;
        activationOpen=true;
    }
    readonly property bool recoveryAvailable: fullNotebookMode && notesStore !== null && notesStore.attachmentRecoveryReady === true
    onRecoveryAvailableChanged: if (!recoveryAvailable) recoveryOpen=false
    onNotesStoreChanged: {recoveryOpen=false;activationOpen=false;cancelSelectedTextPending();}
    function openRecovery() {
        if (!visible || !recoveryAvailable || editorOpen || fileBusy || pendingAction!=="" || folderEdit!=="" || notesStore.attachmentBusy) return;
        recoveryOpen=true;
    }
    property string fileAction: ""
    property string exportBody: ""
    readonly property bool fileBusy: fileAction !== "" || imageRequest !== null
    property var imageRequest: null
    property bool imageContextHidden: false
    readonly property bool imageImportReady: notesStore !== null && notesStore.attachmentImportReady === true
    property string selectedFolderId: ""
    property string draftFolderId: ""
    property string openedFolderId: ""
    property string folderEdit: ""
    property string folderEditId: ""
    property int folderEditRevision: 0
    property bool folderDeleteArmed: false
    property string folderDeleteId: ""
    property int folderDeleteRevision: 0
    property bool moveOpen: false
    property string pendingMoveTarget: ""
    property bool fileContextHidden: false
    property bool favoritesOnly: false
    property bool metadataOpen: false
    property bool linksOpen: false
    property bool graphOpen: false
    property bool allLinkTargets: false
    property var openedLinks: []
    property var pendingLinks: []
    readonly property var relationshipRows: fullNotebookMode && visible && linksOpen
        ? (pagedNotebook ? (notesStore.relationRevision >= 0 ? notesStore.relations(openedId,allLinkTargets ? "all" : "related",linkSearchInput.text) : []) : NotesPolicy.relationshipRows(entries,openedId,allLinkTargets ? "all" : "related",linkSearchInput.text)) : []
    property bool openedFavorite: false
    property var openedTags: []
    property bool draftFavorite: false
    readonly property var draftTags: NotesPolicy.parseTags(tagInput.text)
    readonly property bool metadataDirty: metadataOpen && (draftFavorite !== openedFavorite || tagInput.text !== openedTags.join(", "))
    readonly property var folders: notesSnapshot && Array.isArray(notesSnapshot.folders) ? notesSnapshot.folders : []
    readonly property var currentFolder: NotesPolicy.folderById(folders,selectedFolderId)
    readonly property bool searching: searchInput.text.trim().length > 0
    readonly property bool catalogMatches: !pagedNotebook || (notesStore.searchRevision >= 0 && (graphOpen ? notesStore.page.mode === "graph" && !notesStore.busy : (searching || favoritesOnly) ? notesStore.searchMatches(searchInput.text,favoritesOnly) : notesStore.folderMatches(selectedFolderId || null)))
    readonly property var visibleEntries: !fullNotebookMode ? entries
        : !visible || editorOpen || graphOpen || !catalogMatches ? [] : asyncNotebook && (favoritesOnly || searching)
            ? (notesStore.searchRevision >= 0 ? notesStore.cachedSearch(searchInput.text,favoritesOnly) : [])
            : favoritesOnly && notesStore
            ? (notesSnapshot ? notesStore.searchFavorites(searchInput.text) : []) : searching && notesStore
            ? (notesSnapshot ? notesStore.searchNotes(searchInput.text) : [])
            : NotesPolicy.folderRows(entries,folders,currentFolder ? selectedFolderId : null)
    readonly property var moveTargets: fullNotebookMode && moveOpen
        ? [{id:"",name:"NOTES"}].concat(folders.map(function(f) {
            return {id:f.id,name:NotesPolicy.folderPath(folders,f.id)};
          }).sort(function(a,b){return a.name.localeCompare(b.name);})) : []
    property string openedId: ""
    property int openedRevision: 0
    property string openedTitle: ""
    property string openedBody: ""
    property string pendingAction: ""
    property string feedback: ""
    property bool deleteArmed: false
    property bool discardArmed: false

    signal textFocusChanged(bool focused)

    // Same revision-safe Notes editor. Taller chassis only changes sizing.
    readonly property int densityLevel: height >= 300 ? 3
                                        : height >= 180 ? 2 : 1

    readonly property string storeState:
        notesSnapshot && notesSnapshot.state
        ? String(notesSnapshot.state) : "loading"
    readonly property bool writable:
        notesStore !== null && notesSnapshot !== null
        && notesSnapshot.writable === true
        && (storeState === "ready" || storeState === "empty")
        && pendingAction === "" && !fileBusy && !recoveryOpen && !activationOpen && (!asyncNotebook || !notesStore.busy)
        && notesStore.attachmentBusy !== true
    readonly property var entries:
        notesSnapshot && Array.isArray(notesSnapshot.items)
        ? notesSnapshot.items : []
    readonly property bool typing:
        (readLoader.item && readLoader.item.imageTextFocus === true) || titleInput.activeFocus || bodyInput.activeFocus || searchInput.activeFocus || folderNameInput.activeFocus || tagInput.activeFocus || linkSearchInput.activeFocus
    onTypingChanged: textFocusChanged(typing)

    readonly property bool titleValid:
        titleInput.text.trim().length > 0
        && titleInput.text.trim().length <= 120
        && !/[\x00-\x1f\x7f]/.test(titleInput.text)
    readonly property bool bodyValid:
        bodyInput.text.length <= (notesStore ? notesStore.maxBodyLength : 0)
        && !/[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]/.test(bodyInput.text)
    readonly property bool draftDirty:
        titleInput.text !== openedTitle || bodyInput.text !== openedBody
    readonly property bool visualSectionOpen: readLoader.item !== null && readLoader.item.sectionOpen === true
    readonly property bool canSave:
        !visualSectionOpen && writable && editorOpen && !metadataOpen && !linksOpen && titleValid && bodyValid
        && (openedId === "" || draftDirty)
    readonly property string statusLine: {
        if (fileBusy) return "NOTES // " + feedback;
        if (storeState === "saving")
            return "NOTES // SAVING // NOT YET CONFIRMED";
        if (storeState === "unsupported" || storeState === "error")
            return "NOTES // " + storeState.toUpperCase() + " // WRITES LOCKED";
        if (storeState === "loading" || storeState === "unchecked")
            return "NOTES // LOADING";
        if (feedback.length)
            return "NOTES // " + feedback;
        if (editorOpen)
            return openedId === "" ? "NOTES // UNSAVED NEW DRAFT"
                : "NOTES // REV " + openedRevision
                  + (draftDirty ? " // UNSAVED CHANGES" : " // SAVED");
        return "NOTES // " + entries.length + " CONFIRMED";
    }

    function chooseImage() {
        if (!imageImportReady || !fullNotebookMode || !visible || !editorOpen || visualSectionOpen || imageRequest || !writable || !bodyValid || moveOpen || metadataOpen || linksOpen) return;
        imageContextHidden=false;
        imageRequest={store:notesStore,id:openedId,revision:openedRevision,body:bodyInput.text,title:titleInput.text,folder:draftFolderId,submitted:false};
        feedback="SELECT IMAGE";
        imagePicker.begin();
    }
    function submitImage(url) {
        if (!imageRequest || imageRequest.submitted || imageContextHidden || !visible || imageRequest.store!==notesStore) return;
        const snapshot=imageRequest;
        imageRequest=Object.assign({},snapshot,{submitted:true});
        feedback="IMPORTING IMAGE // NOT CONFIRMED";
        if (!notesStore.requestAttachment(url)) {
            imageRequest=null;
            feedback="IMAGE IMPORT NOT STARTED";
        }
    }
    function imageFailureMessage(error) {
        if (error==="MEDIA_REJECTED") return "UNSUPPORTED IMAGE // PNG, JPEG, WEBP, GIF, BMP, TIFF OR STATIC SVG; MAX 4096 PX / 8 MP / 2 MiB";
        if (error==="IMAGE_DECODER_UNAVAILABLE") return "RASTER DECODER UNAVAILABLE // USE PNG OR INSTALL PILLOW";
        if (error==="NORMALIZED_IMAGE_TOO_LARGE") return "CONVERTED IMAGE EXCEEDS 2 MiB // RESIZE AND RETRY";
        if (error==="ATTACHMENT_NOT_ACTIVATED") return "IMAGE PROTECTION NOT ACTIVE // RELOAD";
        if (error==="SOURCE_CHANGED") return "NOTEBOOK CHANGED // RELOAD";
        if (error==="MISSING_ASSET") return "IMAGE FILE NOT FOUND";
        if (error==="RESULT_NOT_CONFIRMED") return "IMAGE IMPORT NOT CONFIRMED // CHECK BEFORE RETRY";
        return error || "IMAGE RESULT NOT CONFIRMED";
    }
    function finishImage(receipt,error) {
        const snapshot=imageRequest;
        if (!snapshot || !snapshot.submitted) return;
        imageRequest=null;
        if (error || !receipt) {feedback=imageFailureMessage(error);return;}
        if (imageContextHidden || !visible || !editorOpen || !writable || snapshot.store!==notesStore ||
                snapshot.id!==openedId || snapshot.revision!==openedRevision || snapshot.title!==titleInput.text || snapshot.folder!==draftFolderId) {
            feedback="IMAGE RETAINED // DRAFT CHANGED";return;
        }
        const edit=AttachmentDraft.insert(bodyInput.text,snapshot.body,receipt.ref,"Image",notesStore.maxBodyLength);
        if (!edit) {feedback="IMAGE RETAINED // INSERTION REFUSED";return;}
        bodyInput.insert(edit.offset,edit.text);
        discardArmed=false;deleteArmed=false;
        feedback="IMAGE INSERTED // SAVE TO KEEP";
    }
    NoteImageFileDialog {
        id: imagePicker
        onSelected: function(url) {notesMini.submitImage(url);}
        onCancelled: {
            if (notesMini.imageRequest && !notesMini.imageRequest.submitted) {
                notesMini.imageRequest=null;notesMini.feedback="IMAGE SELECTION CANCELLED";
            }
        }
    }
    Connections {
        target: notesMini.imageRequest ? notesMini.imageRequest.store : null
        ignoreUnknownSignals: true
        function onAttachmentImported(receipt,error) {notesMini.finishImage(receipt,error);}
    }

    // File transfer is separate from notebook persistence. No implicit SAVE.
    function chooseFile(action) {
        if (visualSectionOpen) {feedback="APPLY OR CANCEL TEXT FIRST";return;}
        if (!fullNotebookMode || !visible || fileBusy || pendingAction !== "") return;
        if (action === "import" && (!writable || editorOpen || folderEdit !== "")) return;
        if (action === "export" && (!editorOpen || !bodyValid)) return;
        if (action !== "import" && action !== "export") return;
        fileContextHidden = false;
        if (action === "import") draftFolderId = currentFolder ? selectedFolderId : "";
        exportBody = action === "export" ? bodyInput.text : "";
        fileAction = action;
        feedback = "OPENING FILE PICKER";
    }

    function finishFile(result) {
        const action = fileAction;
        fileAction = "";
        exportBody = "";
        if (!result || result.ok !== true) {
            feedback = result && result.code ? String(result.code) : "FILE RESULT NOT CONFIRMED";
            return;
        }
        if (action === "import") {
            if (fileContextHidden || !visible || editorOpen || !writable || !NotesPolicy.validBodyForLimit(result.body,notesStore.maxBodyLength)
                    || !NotesPolicy.validTitle(result.title)) {
                feedback = "IMPORT NOT APPLIED // RETRY WHEN READY";
                return;
            }
            const target = draftFolderId;
            clearEditor();
            draftFolderId = target;
            editorOpen = true;
            titleInput.text = result.title;
            bodyInput.text = result.body;
            feedback = "IMPORTED // UNSAVED DRAFT";
        } else if (action === "export") {
            feedback = "EXPORTED // MARKDOWN COPY";
        }
    }

    Loader {
        id: noteFileDialog
        active: notesMini.fileAction !== ""
        source: "NoteMarkdownFileDialog.qml"
        onLoaded: {
            item.completed.connect(function(result) {
                // Retire the loader outside the child signal stack.
                Qt.callLater(function() { notesMini.finishFile(result); });
            });
            item.notice.connect(function(message) { notesMini.feedback = message; });
            if (notesMini.fileContextHidden || !notesMini.visible) {
                Qt.callLater(function() { notesMini.finishFile({ok:false,code:"FILE SELECTION CANCELLED"}); });
            } else item.begin(notesMini.fileAction, notesMini.exportBody, notesMini.notesStore.maxBodyLength);
        }
        onStatusChanged: {
            if (active && status === Loader.Error)
                Qt.callLater(function() {
                    if (notesMini.fileBusy)
                        notesMini.finishFile({ok:false,code:"FILE PICKER UNAVAILABLE"});
                });
        }
    }

    function clearEditor() {
        editorOpen = false;
        previewMode = false;
        openedId = "";
        draftFolderId = "";
        openedFolderId = "";
        moveOpen = false;
        metadataOpen = false;
        linksOpen = false;
        allLinkTargets = false;
        openedLinks = [];
        pendingLinks = [];
        linkSearchInput.text = "";
        openedFavorite = false;
        openedTags = [];
        draftFavorite = false;
        tagInput.text = "";
        openedRevision = 0;
        openedTitle = "";
        openedBody = "";
        titleInput.text = "";
        bodyInput.text = "";
        deleteArmed = false;
        discardArmed = false;
        feedback = "";
    }

    function toggleGraph() {
        if (!fullNotebookMode || !visible || editorOpen || folderEdit !== "" || fileBusy || pendingAction !== "") return;
        graphOpen = !graphOpen;
        if (pagedNotebook) {
            if (graphOpen) notesStore.requestGraph();
            else if (searching || favoritesOnly) notesStore.requestSearch(searchInput.text,favoritesOnly);
            else notesStore.requestFolder(selectedFolderId || null);
        }
        folderDeleteArmed = false;
        searchInput.focus = false;
    }

    // One explicit cold-load intent, held only by the visible destination.
    // It is never a writer, store grant, or durable request.
    property var selectedTextPending: null
    Timer {
        id: selectedTextPendingTimeout
        interval: 5000
        repeat: false
        onTriggered: notesMini.cancelSelectedTextPending()
    }
    function cancelSelectedTextPending() {
        if (selectedTextPending === null) return;
        selectedTextPending = null;
        selectedTextPendingTimeout.stop();
        feedback = "SELECTION NOT OPENED // RETRY";
    }
    function selectedTextDraftContextReady() {
        return visible && !!notesStore && !editorOpen && folderEdit === "" && !graphOpen
            && pendingOpenId === "" && pendingAction === "" && !fileBusy
            && !activationOpen && !recoveryOpen && notesStore.attachmentBusy !== true;
    }
    function selectedTextValid(text) {
        return typeof text === "string" && text.length > 0 && text.length <= 65536
            && !!notesStore && text.length <= notesStore.maxBodyLength
            && !/[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]/.test(text);
    }
    function requestSelectedTextDraft(text) {
        if (selectedTextPending !== null || !selectedTextDraftContextReady() || !selectedTextValid(text)) {
            feedback = "SELECTION NOT OPENED // FINISH EXISTING DRAFT OR RETRY";
            return false;
        }
        if (writable) return beginSelectedTextDraft(text);
        if (storeState !== "unchecked" && storeState !== "loading") {
            feedback = "SELECTION NOT OPENED // NOTES NOT READY";
            return false;
        }
        selectedTextPending = Object.freeze({store:notesStore, text:text, folder:selectedFolderId});
        selectedTextPendingTimeout.start();
        feedback = "OPENING SELECTION // WAITING FOR NOTEBOOK";
        return true;
    }
    function settleSelectedTextPending() {
        const intent=selectedTextPending;
        if (intent === null) return;
        if (!selectedTextDraftContextReady() || intent.store !== notesStore || intent.folder !== selectedFolderId) {
            cancelSelectedTextPending(); return;
        }
        if (storeState === "unchecked" || storeState === "loading") return;
        // Consume before any draft mutation, so callbacks cannot replay it.
        selectedTextPending = null;
        selectedTextPendingTimeout.stop();
        if (!writable) { feedback = "SELECTION NOT OPENED // NOTES NOT READY"; return; }
        beginSelectedTextDraft(intent.text);
    }
    onStoreStateChanged: Qt.callLater(notesMini.settleSelectedTextPending)
    onEditorOpenChanged: if (editorOpen) cancelSelectedTextPending()
    onFolderEditChanged: if (folderEdit !== "") cancelSelectedTextPending()
    onSelectedFolderIdChanged: cancelSelectedTextPending()
    onGraphOpenChanged: cancelSelectedTextPending()
    onSearchingChanged: cancelSelectedTextPending()
    onFavoritesOnlyChanged: cancelSelectedTextPending()
    onPendingOpenIdChanged: if (pendingOpenId !== "") cancelSelectedTextPending()
    onPendingActionChanged: if (pendingAction !== "") cancelSelectedTextPending()
    onFileBusyChanged: if (fileBusy) cancelSelectedTextPending()
    function beginSelectedTextDraft(text) {
        // Do not replace any editor, including an existing clean note.
        if (!selectedTextDraftContextReady() || !writable || !selectedTextValid(text)) {
            feedback = "SELECTION NOT OPENED // FINISH EXISTING DRAFT OR RETRY";
            return false;
        }
        newNote();
        if (!editorOpen || openedId !== "") return false;
        titleInput.text = "Selected text";
        bodyInput.text = text;
        if (bodyInput.text !== text) {
            clearEditor();
            feedback = "SELECTION NOT OPENED // EXACT TEXT NOT RETAINED";
            return false;
        }
        feedback = "UNSAVED // SELECTED TEXT";
        Qt.callLater(function() { if (notesMini.visible && notesMini.editorOpen && openedId === "")
            bodyInput.forceActiveFocus(); });
        return true;
    }
    function newNote() {
        if (!writable || editorOpen || folderEdit !== "")
            return;
        clearEditor();
        draftFolderId = currentFolder ? selectedFolderId : "";
        editorOpen = true;
        titleInput.forceActiveFocus();
    }

    function openNote(item) {
        if (!writable || editorOpen || folderEdit !== "" || !item || typeof item.id !== "string")
            return;
        if (asyncNotebook) { startAsyncOpen(item.id,false); return; }
        // getNote is detached and includes the revision at open time.
        const detail = notesStore.getNote(item.id);
        if (!detail || detail.id !== item.id
                || typeof detail.revision !== "number") {
            feedback = "NOTE NOT AVAILABLE";
            return;
        }
        applyOpenedDetail(detail,false);
    }

    function applyOpenedDetail(detail,related) {
        clearEditor();
        openedId = detail.id;
        openedFolderId = detail.folderId || "";
        openedFavorite = detail.favorite === true;
        openedTags = detail.tags || [];
        openedLinks = detail.links || [];
        openedRevision = detail.revision;
        openedTitle = detail.title;
        openedBody = detail.body;
        titleInput.text = detail.title;
        bodyInput.text = detail.body;
        editorOpen = true;
        linksOpen = related;
        if (related && pagedNotebook) Qt.callLater(function(){ notesMini.refreshRelations(0); });
    }

    function startAsyncOpen(id,related) {
        if (!asyncNotebook || pendingOpenId !== "") return;
        pendingOpenId = id;
        pendingOpenRelated = related;
        if (!notesStore.requestDetail(id)) {
            pendingOpenId = "";
            feedback = "NOTE READ NOT STARTED";
        }
    }
    function runAsyncSearch() {
        if (!asyncNotebook || !visible || editorOpen || graphOpen || !writable) return;
        if (pagedNotebook && !searching && !favoritesOnly) {
            notesStore.requestFolder(selectedFolderId || null); return;
        }
        if (!notesStore.requestSearch(searchInput.text,favoritesOnly)) feedback = "SEARCH NOT STARTED";
    }
    Connections {
        target: notesMini.asyncNotebook ? notesMini.notesStore : null
        function onDetailReady(id,detail) {
            if (id !== notesMini.pendingOpenId) return;
            const related = notesMini.pendingOpenRelated;
            notesMini.pendingOpenId = "";
            if (!notesMini.visible || (related && (!notesMini.editorOpen || notesMini.draftDirty || !notesMini.linksOpen)) ||
                    (!related && notesMini.editorOpen)) return;
            if (!detail || detail.id !== id) { notesMini.feedback = "NOTE READ NOT CONFIRMED"; return; }
            notesMini.applyOpenedDetail(detail,related);
        }
    }

    function exitEditor() {
        if (visualSectionOpen) {feedback="APPLY OR CANCEL TEXT FIRST";return;}
        if (!editorOpen || pendingAction !== "" || fileBusy || (asyncNotebook && notesStore.busy))
            return;
        if (linksOpen) { linksOpen = false; linkSearchInput.focus = false; return; }
        if (metadataOpen) { closeMetadata(); return; }
        if (moveOpen) { moveOpen = false; return; }
        if (draftDirty && !discardArmed) {
            discardArmed = true;
            deleteArmed = false;
            feedback = "PRESS BACK AGAIN TO DISCARD";
            return;
        }
        clearEditor();
    }

    function beginMetadata() {
        if (visualSectionOpen) {feedback="APPLY OR CANCEL TEXT FIRST";return;}
        if (!writable || !editorOpen || openedId === "" || draftDirty || moveOpen) return;
        draftFavorite = openedFavorite;
        tagInput.text = openedTags.join(", ");
        metadataOpen = true;
    }
    function closeMetadata() {
        if (pendingAction !== "") return;
        if (metadataDirty && !discardArmed) {
            discardArmed = true;
            feedback = "PRESS BACK AGAIN TO DISCARD TAG EDITS";
            return;
        }
        metadataOpen = false;
        discardArmed = false;
        tagInput.focus = false;
        feedback = "";
    }
    function saveMetadata() {
        if (!writable || !metadataOpen || draftDirty || draftTags === null || !metadataDirty) return;
        pendingAction = "metadata";
        discardArmed = false;
        deleteArmed = false;
        if (!notesStore.saveNoteMetadata(openedId,openedRevision,draftTags,draftFavorite)) {
            pendingAction = "";
            feedback = notesStore.lastRejection || "METADATA SAVE REJECTED";
        }
    }

    function beginLinks() {
        if (visualSectionOpen) {feedback="APPLY OR CANCEL TEXT FIRST";return;}
        if (!writable || !editorOpen || openedId === "" || draftDirty || metadataOpen || moveOpen) return;
        deleteArmed = false;
        discardArmed = false;
        linkSearchInput.text = "";
        allLinkTargets = false;
        linksOpen = true;
        if (pagedNotebook) refreshRelations(0);
    }
    function refreshRelations(direction) {
        if (!pagedNotebook || !visible || !linksOpen || !writable) return;
        notesStore.requestRelations(openedId,allLinkTargets ? "all" : "related",linkSearchInput.text,direction);
    }
    function toggleLink(id) {
        if (!writable || !linksOpen || draftDirty || openedId === "" || id === openedId) return;
        const row = relationshipRows.find(function(n){return n.id === id;});
        if (!row || row.outgoing !== (openedLinks.indexOf(id)>=0)) {
            feedback = "LINK STATE CHANGED // REOPEN NOTE";
            return;
        }
        const next = openedLinks.slice();
        if (row.outgoing) next.splice(next.indexOf(id),1);
        else {
            if (next.length>=32) { feedback = "LINK LIMIT // 32"; return; }
            next.push(id);
        }
        pendingLinks = next;
        pendingAction = "links";
        feedback = "";
        if (!notesStore.saveNoteLinks(openedId,openedRevision,next)) {
            pendingAction = "";
            pendingLinks = [];
            feedback = notesStore.lastRejection || "LINK SAVE REJECTED";
        }
    }
    function openRelatedNote(id) {
        if (!writable || !linksOpen || draftDirty || id === openedId) return;
        const row = relationshipRows.find(function(n){return n.id===id;});
        if (!row || (!row.outgoing && !row.incoming)) return;
        if (asyncNotebook) { startAsyncOpen(id,true); return; }
        // Validate before leaving the current clean editor. The target uses
        // its current identity/title; no URL, path or external action.
        if (!notesStore.getNote(id)) { feedback = "NOTE NOT AVAILABLE"; return; }
        clearEditor();
        openNote({id:id});
        if (editorOpen) linksOpen = true;
    }

    // READ checklist interaction changes only the same detached SOURCE draft.
    function applyMarkdownFormat(action) {
        if (!fullNotebookMode || !visible || !editorOpen || previewMode || !writable || !bodyValid || moveOpen || metadataOpen || linksOpen) return;
        const edit = ToolbarPolicy.edit(bodyInput.text, bodyInput.selectionStart, bodyInput.selectionEnd, action, notesStore.maxBodyLength);
        if (!edit) { feedback = "FORMAT NOT AVAILABLE FOR SELECTION"; return; }
        if (edit.source === bodyInput.text) return;
        // Use native edit operations rather than assigning text, to preserve undo history.
        if (edit.to > edit.from) bodyInput.remove(edit.from, edit.to);
        if (edit.replacement.length) bodyInput.insert(edit.from, edit.replacement);
        bodyInput.forceActiveFocus();
        bodyInput.select(edit.start, edit.end);
        discardArmed = false;
        deleteArmed = false;
        feedback = "";
    }

    function toggleReadChecklist(expected, offset, checked) {
        if (!fullNotebookMode || !visible || !editorOpen || !previewMode || !writable || !bodyValid || moveOpen || metadataOpen || linksOpen) return;
        const next = ChecklistPolicy.toggle(bodyInput.text, expected, offset, checked);
        if (next === null || next === bodyInput.text) return;
        bodyInput.text = next;
        discardArmed = false;
        deleteArmed = false;
        feedback = "";
    }

    function editReadAttachment(expected,start,end,ref,action,label) {
        if (!fullNotebookMode || !visible || !editorOpen || !previewMode || !writable || !bodyValid || !imageImportReady || moveOpen || metadataOpen || linksOpen) return;
        const edit=AttachmentDraft.edit(bodyInput.text,expected,start,end,ref,action,label,notesStore.maxBodyLength);
        if (!edit) {feedback="IMAGE EDIT REFUSED // CHECK DRAFT";return;}
        bodyInput.remove(edit.from,edit.to);
        if (edit.replacement.length) bodyInput.insert(edit.from,edit.replacement);
        discardArmed=false;deleteArmed=false;
        feedback="IMAGE DRAFT UPDATED // SAVE TO KEEP";
    }

    function editVisualText(expected,start,end,replacement) {
        if (!fullNotebookMode || !visible || !editorOpen || !previewMode || !writable || !bodyValid || visualSectionOpen || moveOpen || metadataOpen || linksOpen) return;
        const edit=AttachmentPresentation.textEdit(bodyInput.text,expected,start,end,replacement,ChecklistPolicy.project(bodyInput.text),notesStore.maxBodyLength);
        if (!edit) {feedback="TEXT EDIT REFUSED // CHECK DRAFT";return;}
        if (edit.to>edit.from) bodyInput.remove(edit.from,edit.to);
        if (edit.replacement.length) bodyInput.insert(edit.from,edit.replacement);
        discardArmed=false;deleteArmed=false;
        feedback="TEXT DRAFT UPDATED // SAVE TO KEEP";
    }

    function saveDraft() {
        if (!canSave)
            return;
        const title = titleInput.text.trim();
        const body = bodyInput.text;
        const action = openedId === "" ? "create" : "update";
        pendingAction = action;
        deleteArmed = false;
        discardArmed = false;
        feedback = "";
        // A true result only starts an asynchronous write. No draft is
        // cleared until the singleton transitions out of SAVING on onSaved.
        const started = action === "create"
            ? (fullNotebookMode && draftFolderId !== ""
                ? notesStore.createNoteInFolder(title,body,draftFolderId)
                : notesStore.createNote(title, body))
            : notesStore.saveNote(openedId, openedRevision, title, body);
        if (!started) {
            pendingAction = "";
            feedback = "SAVE REJECTED // " + (notesStore.lastRejection || "CHECK REVISION");
        }
    }

    function deleteNote() {
        if (visualSectionOpen) {feedback="APPLY OR CANCEL TEXT FIRST";return;}
        if (!writable || openedId === "" || metadataOpen || linksOpen)
            return;
        if (!deleteArmed) {
            deleteArmed = true;
            discardArmed = false;
            feedback = "CONFIRM DELETE";
            return;
        }
        pendingAction = "delete";
        feedback = "";
        // Revision-safe, deliberately confirmed. First DEL never writes.
        if (!notesStore.deleteNote(openedId, openedRevision, true)) {
            pendingAction = "";
            feedback = "DELETE REJECTED // " + (notesStore.lastRejection || "CHECK REVISION");
            deleteArmed = false;
        }
    }

    function navigateFolder(id) {
        if (!writable || editorOpen || folderEdit !== "") return;
        if (id !== "" && !NotesPolicy.folderById(folders,id)) return;
        selectedFolderId = id;
        searchInput.text = "";
        if (pagedNotebook) notesStore.requestFolder(id || null);
        folderDeleteArmed = false;
        feedback = "";
    }
    function beginFolderEdit(kind) {
        if (!writable || editorOpen || searching || favoritesOnly || folderEdit !== "") return;
        if (kind === "rename" && !currentFolder) return;
        folderEdit = kind;
        folderEditId = currentFolder ? currentFolder.id : "";
        folderEditRevision = currentFolder ? currentFolder.revision : 0;
        folderNameInput.text = kind === "rename" ? currentFolder.name : "";
        folderDeleteArmed = false;
        feedback = "";
        folderNameInput.forceActiveFocus();
    }
    function cancelFolderEdit() {
        if (pendingAction !== "") return;
        folderEdit = "";
        folderNameInput.text = "";
        folderNameInput.focus = false;
    }
    function saveFolder() {
        if (!writable || !folderEdit || !NotesPolicy.validFolderName(folderNameInput.text.trim())) return;
        const name = folderNameInput.text.trim();
        pendingAction = "folder-" + folderEdit;
        const started = folderEdit === "create"
            ? notesStore.createFolder(folderEditId || null,name)
            : notesStore.renameFolder(folderEditId,folderEditRevision,name);
        if (!started) {
            pendingAction = "";
            feedback = notesStore.lastRejection || "FOLDER SAVE REJECTED";
        }
    }
    function deleteCurrentFolder() {
        if (!writable || !currentFolder || searching || favoritesOnly || folderEdit !== "" ||
                currentFolder.total !== 0 || currentFolder.children !== 0) return;
        if (!folderDeleteArmed || folderDeleteId !== currentFolder.id || folderDeleteRevision !== currentFolder.revision) {
            folderDeleteArmed = true;
            folderDeleteId = currentFolder.id;
            folderDeleteRevision = currentFolder.revision;
            feedback = "PRESS YES TO DELETE EMPTY FOLDER";
            return;
        }
        const folder = currentFolder;
        folderEditId = folder.parentId || "";
        folderDeleteArmed = false;
        pendingAction = "folder-delete";
        if (!notesStore.deleteFolder(folder.id,folderDeleteRevision,true)) {
            pendingAction = "";
            feedback = notesStore.lastRejection || "FOLDER DELETE REJECTED";
        }
    }
    function moveOpenedNote(id) {
        if (!writable || !editorOpen || !moveOpen || draftDirty || openedId === "" ||
                id === openedFolderId || (id !== "" && !NotesPolicy.folderById(folders,id))) return;
        pendingMoveTarget = id;
        pendingAction = "move";
        moveOpen = false;
        if (!notesStore.moveNote(openedId,openedRevision,id || null)) {
            pendingAction = "";
            feedback = notesStore.lastRejection || "MOVE REJECTED";
        }
    }

    function reloadNotes() {
        if (visualSectionOpen) {feedback="APPLY OR CANCEL TEXT FIRST";return;}
        if (!notesStore || storeState === "saving" || pendingAction !== "" || fileBusy || (asyncNotebook && notesStore.busy))
            return;
        // Reload is explicit recovery; it must NOT clear a draft/revision.
        if (notesStore.reloadFromDisk()) {
            deleteArmed = false;
            discardArmed = false;
            feedback = editorOpen ? "DRAFT HELD // RECHECK REVISION" : "";
        }
    }

    onNotesSnapshotChanged: {
        const snapshotState = notesSnapshot ? notesSnapshot.state : "loading";
        if (!pendingAction) {
            if (folderDeleteArmed && (snapshotState !== "ready" && snapshotState !== "empty" ||
                    !NotesPolicy.folderById(notesSnapshot.folders,folderDeleteId) ||
                    NotesPolicy.folderById(notesSnapshot.folders,folderDeleteId).revision !== folderDeleteRevision))
                folderDeleteArmed = false;
            if ((snapshotState === "ready" || snapshotState === "empty") && selectedFolderId !== "" &&
                    !NotesPolicy.folderById(notesSnapshot.folders,selectedFolderId)) selectedFolderId = "";
            return;
        }
        if (snapshotState === "ready" || snapshotState === "empty") {
            const action = pendingAction;
            pendingAction = "";
            if (action.indexOf("folder-") === 0) {
                if (action === "folder-delete") selectedFolderId = folderEditId;
                cancelFolderEdit();
                feedback = "FOLDER SAVED";
            } else if (action === "links") {
                const updated = notesStore.getNote(openedId);
                if (updated && updated.revision === openedRevision + 1 &&
                        JSON.stringify(updated.links) === JSON.stringify(pendingLinks)) {
                    openedRevision = updated.revision;
                    openedLinks = updated.links;
                    feedback = "RELATIONSHIP SAVED";
                } else feedback = "RELATIONSHIP NOT VERIFIED";
                pendingLinks = [];
                if (pagedNotebook) Qt.callLater(function(){notesMini.refreshRelations(0);});
            } else if (action === "metadata") {
                const updated = notesStore.getNote(openedId);
                if (updated && updated.revision === openedRevision + 1 &&
                        updated.favorite === draftFavorite &&
                        JSON.stringify(updated.tags) === JSON.stringify(draftTags)) {
                    openedRevision = updated.revision;
                    openedFavorite = updated.favorite;
                    openedTags = updated.tags;
                    metadataOpen = false;
                    tagInput.focus = false;
                    feedback = "TAGS / FAVORITE SAVED";
                } else feedback = "METADATA NOT VERIFIED";
            } else if (action === "move") {
                const updated = notesStore.getNote(openedId);
                if (updated && updated.revision === openedRevision + 1 && (updated.folderId || "") === pendingMoveTarget) {
                    openedRevision = updated.revision;
                    openedFolderId = pendingMoveTarget;
                    if (!pagedNotebook) selectedFolderId = pendingMoveTarget;
                    searchInput.text = "";
                    feedback = "NOTE MOVED";
                } else feedback = "MOVE NOT VERIFIED";
                pendingMoveTarget = "";
            } else if (action === "delete" || action === "create") {
                clearEditor();
                feedback = action === "create" ? "SAVED" : "DELETED";
            } else if (action === "update") {
                const updated = notesStore.getNote(openedId);
                if (updated && updated.id === openedId) {
                    openedRevision = updated.revision;
                    openedTitle = updated.title;
                    openedBody = updated.body;
                    // Keep any local draft if typed values differ; avoid a
                    // forced text replacement after an asynchronous save.
                }
                feedback = updated && updated.id === openedId ? "SAVED" : "SAVE NOT VERIFIED";
            }
        } else if (snapshotState === "error" || snapshotState === "unsupported") {
            // Failed disk writes retain title, body and original revision.
            pendingAction = "";
            feedback = "SAVE FAILED // DRAFT RETAINED";
        }
    }

    // Explicit opt-in only for production surfaces that own notebook demand.
    property bool loadNotebookWhenVisible: false
    readonly property bool notebookDemand: loadNotebookWhenVisible && visible && notesStore !== null
    function refreshNotebookOnEntry() {
        if (notebookDemand && notesStore && typeof notesStore.requestConsumerRefresh === "function")
            notesStore.requestConsumerRefresh();
    }
    onNotebookDemandChanged: refreshNotebookOnEntry()

    onVisibleChanged: {
        if (!visible) {
            cancelSelectedTextPending();
            recoveryOpen=false;
            activationOpen=false;
            pendingOpenId = "";
            titleInput.focus = false;
            bodyInput.focus = false;
            searchInput.focus = false;
            folderNameInput.focus = false;
            tagInput.focus = false;
            linkSearchInput.focus = false;
            folderDeleteArmed = false;
            if (imageRequest) {
                imageContextHidden=true;
                if (!imageRequest.submitted) {imageRequest=null;imagePicker.cancel();}
            }
            if (fileAction !== "") {
                fileContextHidden = true;
                if (noteFileDialog.item) noteFileDialog.item.contextHidden();
            }
            textFocusChanged(false);
        }
    }

    // List mode: max three recent rows fit the half-width 140px tile.
    Item {
        anchors.fill: parent
        visible: !notesMini.editorOpen && !notesMini.recoveryOpen && !notesMini.activationOpen

        Flow {
            id: listHeader
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            readonly property int controlHeight: notesMini.fullNotebookMode ? 30 : (notesMini.densityLevel === 3 ? 30 : notesMini.densityLevel === 2 ? 25 : 21)
            height: implicitHeight
            spacing: 5

            NotesGlowText {
                objectName: "notesListStatus"
                textFormat: Text.PlainText
                width: notesMini.fullNotebookMode ? parent.width : Math.max(0, parent.width - newButton.width
                                - listReloadButton.width - 2 * parent.spacing
                                - (importButton.visible ? importButton.width + parent.spacing : 0)
                                - (graphButton.visible ? graphButton.width + parent.spacing : 0)
                                - (recoveryButton.visible ? recoveryButton.width + parent.spacing : 0)
                                - (activationButton.visible ? activationButton.width + parent.spacing : 0))
                height: listHeader.controlHeight
                verticalAlignment: Text.AlignVCenter
                font.pixelSize: notesMini.fullNotebookMode ? 13 : 11
                color: notesMini.storeState === "error" || notesMini.storeState === "unsupported" ? Colors.orange : Colors.white
                elide: Text.ElideRight
                text: notesMini.storeState === "error"
                      || notesMini.storeState === "unsupported"
                      ? "STORAGE // " + String(notesMini.notesSnapshot.error || "ERROR")
                      : notesMini.asyncNotebook && notesMini.notesStore.busy ? "READING // NOT CONFIRMED"
                      : notesMini.pagedNotebook && !notesMini.catalogMatches ? "PRESS ENTER TO REFRESH"
                      : notesMini.feedback.length ? notesMini.feedback
                      : notesMini.graphOpen ? notesMini.entries.length + " GRAPH NODES" : notesMini.entries.length + " RECENT NOTES"
            }

            NotesGlowAction {
                id: listReloadButton
                objectName:"notesListReload"
                width: notesMini.fullNotebookMode ? 68 : 48
                height: listHeader.controlHeight
                trackLabelGlowLocally: true
                labelPixelSize: notesMini.fullNotebookMode ? 12 : 9
                repeatArtwork: true
                repeatLifecycle: notesMini.notesStore?.reloadLifecycle ?? null
                label: "RELOAD"; accentColor: Colors.green
                available: notesMini.notesStore !== null
                           && notesMini.notesStore.reloadAvailable !== false
                           && notesMini.storeState !== "saving"
                           && notesMini.pendingAction === "" && !notesMini.fileBusy
                onLeftClicked: notesMini.reloadNotes()
            }

            NotesGlowAction {
                id: activationButton
                visible: notesMini.activationAvailable
                width: visible ? 92 : 0
                height: listHeader.controlHeight
                labelPixelSize: notesMini.fullNotebookMode ? 12 : 9
                label: "ENABLE IMG"
                available: !notesMini.fileBusy && notesMini.pendingAction==="" && notesMini.folderEdit==="" && !notesMini.notesStore.attachmentBusy && (notesMini.storeState==="ready" || notesMini.storeState==="empty")
                onLeftClicked: notesMini.openActivation()
            }
            NotesGlowAction {
                id: recoveryButton
                visible: notesMini.recoveryAvailable
                width: visible ? 92 : 0
                height: listHeader.controlHeight
                labelPixelSize: notesMini.fullNotebookMode ? 12 : 9
                label: "RECOVERY"; accentColor: Colors.yellow
                available: !notesMini.fileBusy && notesMini.pendingAction==="" && notesMini.folderEdit==="" && !notesMini.notesStore.attachmentBusy && (notesMini.storeState==="ready" || notesMini.storeState==="empty")
                onLeftClicked: notesMini.openRecovery()
            }
            NotesGlowAction {
                id: graphButton
                visible: notesMini.fullNotebookMode
                width: visible ? 72 : 0
                height: listHeader.controlHeight
                labelPixelSize: notesMini.fullNotebookMode ? 12 : 9
                label: notesMini.graphOpen ? "LIST" : "GRAPH"
                accentColor: Colors.magenta
                available: notesMini.writable && notesMini.folderEdit === ""
                onLeftClicked: notesMini.toggleGraph()
            }
            NotesGlowAction {
                id: importButton
                visible: notesMini.fullNotebookMode && !notesMini.graphOpen
                width: visible ? 78 : 0
                height: listHeader.controlHeight
                labelPixelSize: notesMini.fullNotebookMode ? 12 : 9
                label: "IMPORT"; accentColor: Colors.blue
                available: notesMini.writable && notesMini.folderEdit === "" && (notesMini.pagedNotebook ? notesMini.notesSnapshot.total < 10000 : notesMini.entries.length < 100)
                onLeftClicked: notesMini.chooseFile("import")
            }
            NotesGlowAction {
                id: newButton
                visible: !notesMini.graphOpen
                width: visible ? (notesMini.fullNotebookMode ? 58 : 43) : 0
                height: listHeader.controlHeight
                trackLabelGlowLocally: true
                labelPixelSize: notesMini.fullNotebookMode ? 12 : 10
                label: "NEW"; accentColor: Colors.green
                available: notesMini.writable && notesMini.folderEdit === "" && (notesMini.pagedNotebook ? notesMini.notesSnapshot.total < 10000 : notesMini.entries.length < 100)
                onLeftClicked: notesMini.newNote()
            }
        }

        Rectangle {
            id: searchFrame
            visible: notesMini.fullNotebookMode && !notesMini.graphOpen
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: listHeader.bottom
            anchors.topMargin: 3
            height: visible ? 30 : 0
            color: Colors.black
            border.color: searchInput.activeFocus ? Colors.magenta : Colors.cyan
            border.width: 1
            Image {
                objectName: "searchInputMicroscope"
                anchors.left: parent.left
                anchors.leftMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                width: 18; height: 18
                source: "../../assets/icons/local-search-microscope.svg"
                fillMode: Image.PreserveAspectFit
            }
            PromptCompactInput {
                id: searchInput
                externalWritingCaret: true
                objectName: "notesCatalogQuery"
                // The existing search owner accepts exact native query text.
                // Do not apply name validation or multiline normalization.
                rejectLineSeparators: false
                localTextMenu: notesMini.fullNotebookMode
                accessibleName: "Search notes"
                anchors.fill: parent
                anchors.margins: 5
                anchors.leftMargin: 26
                verticalAlignment: TextInput.AlignVCenter
                font.family: "GohuFont 11 Nerd Font Mono"
                font.pixelSize: 12
                color: Colors.magenta
                selectionColor: Colors.yellow
                selectedTextColor: Colors.black
                maximumLength: 160
                onAccepted: notesMini.runAsyncSearch()
            }
            AnimatedTextCursor { input: searchInput }
            TextHashGlow {
                safeSource: searchInput.visible && searchInput.text.length > 0 ? searchInput : null
                foregroundColor: searchInput.color
                requestedVisible: notesMini.visible && searchInput.visible && searchInput.text.length > 0
            }
            NotesGlowText {
                objectName: "notesCatalogPlaceholder"
                surfaceRole: "control"
                anchors.fill: searchInput
                verticalAlignment: Text.AlignVCenter
                visible: searchInput.text.length === 0 && !searchInput.activeFocus
                text: notesMini.asyncNotebook ? "SEARCH NOTES // ENTER" : "SEARCH NOTES"
                color: Colors.cyan
                font.pixelSize: 11
            }
        }

        Column {
            id: folderBar
            visible: notesMini.fullNotebookMode && !notesMini.graphOpen
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: searchFrame.bottom
            anchors.topMargin: 3
            height: visible ? implicitHeight : 0
            spacing: 3
            NotesGlowText {
                objectName: "notesFolderPath"
                width: parent.width
                height: 18
                text: notesMini.favoritesOnly ? "FAVORITES // ALL NOTES" : notesMini.searching ? "SEARCH // ALL NOTES" : NotesPolicy.folderPath(notesMini.folders,notesMini.selectedFolderId)
                color: Colors.white
                elide: Text.ElideLeft
                textFormat: Text.PlainText
                font.pixelSize: 11
            }
            Row {
                visible: notesMini.folderEdit === ""
                width: parent.width
                height: visible ? 25 : 0
                spacing: 3
                NotesGlowAction {
                    width: 38; height: parent.height
                    label: "UP"
                    available: notesMini.writable && !notesMini.favoritesOnly && notesMini.currentFolder !== null
                    onLeftClicked: notesMini.navigateFolder(notesMini.currentFolder.parentId || "")
                }
                NotesGlowAction {
                    width: 68; height: parent.height
                    label: "+ FOLDER"; accentColor: Colors.green
                    labelPixelSize: 10
                    available: notesMini.writable && !notesMini.searching && !notesMini.favoritesOnly
                    onLeftClicked: notesMini.beginFolderEdit("create")
                }
                NotesGlowAction {
                    width: 64; height: parent.height
                    label: "RENAME"; accentColor: Colors.yellow
                    labelPixelSize: 10
                    available: notesMini.writable && !notesMini.searching && !notesMini.favoritesOnly && notesMini.currentFolder !== null
                    onLeftClicked: notesMini.beginFolderEdit("rename")
                }
                NotesGlowAction {
                    width: 48; height: parent.height
                    label: notesMini.folderDeleteArmed ? "YES" : "DEL"
                    destructive: true
                    accentColor: Colors.red
                    available: notesMini.writable && !notesMini.searching && !notesMini.favoritesOnly && notesMini.currentFolder !== null &&
                        notesMini.currentFolder.total === 0 && notesMini.currentFolder.children === 0
                    onLeftClicked: notesMini.deleteCurrentFolder()
                }
                NotesGlowAction {
                    visible: notesMini.folderDeleteArmed
                    width: visible ? 30 : 0; height: parent.height
                    label: "NO"
                    onLeftClicked: { notesMini.folderDeleteArmed = false; notesMini.feedback = ""; }
                }
            }
            NotesGlowAction {
                width: parent.width; height: 25
                label: notesMini.favoritesOnly ? "★ FAVORITES // ON" : "☆ FAVORITES // OFF"
                accentColor: Colors.magenta
                available: notesMini.writable && notesMini.folderEdit === ""
                onLeftClicked: { notesMini.favoritesOnly = !notesMini.favoritesOnly; notesMini.folderDeleteArmed = false; if (notesMini.asyncNotebook) notesMini.runAsyncSearch(); }
            }
            Row {
                visible: notesMini.folderEdit !== ""
                width: parent.width
                height: visible ? 28 : 0
                spacing: 3
                Item {
                    width: Math.max(20,parent.width-104)
                    height: parent.height
                    PromptTextEditor {
                        id: folderNameEntry
                        anchors.fill: parent
                        singleLine: true
                        localTextMenu: notesMini.fullNotebookMode
                        textColor: Colors.white
                        fontPixelSize: 12
                        maximumLength: 80
                        enabled: notesMini.writable
                        editorObjectName: "notesFolderNameInput"
                        accessibleName: "Folder name"
                        onAccepted: notesMini.saveFolder()
                        onEditingEscape: notesMini.cancelFolderEdit()
                    }
                    TextHashGlow {
                        safeSource: folderNameInput.visible && folderNameInput.text.length > 0 ? folderNameInput : null
                        foregroundColor: folderNameInput.color
                    }
                }
                NotesGlowAction {
                id: savePresentationAction0
                    width: 48; height: parent.height
                    label: "SAVE"; accentColor: Colors.green
                showLabel:false
                Accessible.name:label
                contentGlowEnabled:false
                SaveActionContent{
                    id:savePresentationContent0;anchors.fill:parent
                    caption:savePresentationAction0.label;compactIconOnly:true
                    captionPixelSize:savePresentationAction0.labelPixelSize
                    lightFace:Qt.colorEqual(savePresentationAction0.fillColor,Colors.yellow)
                    captionColor:lightFace?Colors.black:savePresentationAction0.foregroundColor
                    maximumCardHeight:18;maximumCardWidth:14
                    horizontalPadding:4
                    captionGlowEnabled:showsCaption
                    captionGlowColor:savePresentationAction0.contentGlowColor
                    captionGlowOpacity:savePresentationAction0.effectiveContentGlowOpacity
                    captionGlowRadius:savePresentationAction0.contentGlowRadius
                    captionGlowSamples:savePresentationAction0.contentGlowSamples
                    showToolTip:savePresentationAction0.hovered
                }
                    available: notesMini.writable && NotesPolicy.validFolderName(folderNameInput.text.trim())
                    onLeftClicked: notesMini.saveFolder()
                }
                NotesGlowAction {
                    width: 48; height: parent.height
                    label: "BACK"
                    available: notesMini.pendingAction === ""
                    onLeftClicked: notesMini.cancelFolderEdit()
                }
            }
        }
        Row {
            id: catalogPager
            visible: notesMini.pagedNotebook
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: visible ? 28 : 0
            spacing: 4
            NotesGlowAction {
                width: 56; height: parent.height
                label: "PREV"
                available: notesMini.pagedNotebook && notesMini.writable && notesMini.catalogMatches && notesMini.notesStore.pageHistory.length>0
                onLeftClicked: notesMini.notesStore.turnPage(-1)
            }
            NotesGlowText {
                objectName: "notesCatalogPageStatus"
                textFormat: Text.PlainText
                width: Math.max(0,parent.width-120);height: parent.height
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                text: notesMini.pagedNotebook ? "PAGE "+(notesMini.notesStore.pageHistory.length+1)+" // "+notesMini.entries.length+" SHOWN / "+notesMini.notesSnapshot.total+" TOTAL" : ""
                color: Colors.cyan
                font.pixelSize: 10
            }
            NotesGlowAction {
                width: 56; height: parent.height
                label: "NEXT"
                available: notesMini.pagedNotebook && notesMini.writable && notesMini.catalogMatches && notesMini.notesStore.nextAfter!==null
                onLeftClicked: notesMini.notesStore.turnPage(1)
            }
        }
        // Graph receives compact confirmed metadata only and has no writer.
        Loader {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: listHeader.bottom
            anchors.topMargin: 3
            anchors.bottom: catalogPager.top
            active: notesMini.fullNotebookMode && notesMini.visible && !notesMini.editorOpen && notesMini.graphOpen
            sourceComponent: Component {
                NoteKnowledgeGraph {
                    notes: notesMini.entries
                    partialGraph: notesMini.pagedNotebook
                    visible: notesMini.catalogMatches
                    canOpen: notesMini.writable && notesMini.catalogMatches
                    onOpenRequested: function(id) {
                        if (notesMini.writable && notesMini.graphOpen)
                            notesMini.openNote({id:id});
                    }
                }
            }
        }
        ListView {
            id: noteList
            visible: !notesMini.graphOpen
            anchors {
                top: notesMini.fullNotebookMode ? folderBar.bottom : listHeader.bottom
                topMargin: 3
                left: parent.left
                right: parent.right
                leftMargin: -notesMini.rowGlowGutter
                rightMargin: -notesMini.rowGlowGutter
                bottom: catalogPager.top
            }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            spacing: 2
            model: notesMini.visibleEntries
            delegate: Item {
                id: noteDelegate
                required property var modelData
                width: noteList.width
                height: notesMini.densityLevel === 3 ? 45
                        : notesMini.densityLevel === 2 ? 35 : 26

                ActionButton {
                    id: noteRow
                    readonly property var modelData: noteDelegate.modelData
                    x: notesMini.rowGlowGutter
                    width: Math.max(0, parent.width - 2 * notesMini.rowGlowGutter)
                    height: parent.height
                    softGlowEnabled: false
                    contentGlowEnabled: false
                    idleFillColor: Colors.black
                    idleBorderWidth: 0
                    hoverBorderWidth: 0
                    pressedBorderWidth: 0
                    hoverFillColor: Colors.yellow
                    secondaryHoverFillColor: Colors.yellow
                    onLeftClicked: {
                        if (modelData.kind === "folder") notesMini.navigateFolder(modelData.id);
                        else notesMini.openNote(modelData);
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width; height: 1; color: Colors.cyan
                        HaloGlow {
                            color: Colors.cyan
                            baseOpacity: 0.15
                            spread: 1
                        }
                    }
                    Column {
                        anchors {
                            fill: parent
                            leftMargin: 5
                            rightMargin: 5
                        }
                        spacing: 0
                        NotesGlowText {
                            objectName: "notesCatalogRowTitle"
                            surfaceRole: "control"
                            width: parent.width
                            height: notesMini.densityLevel === 3 ? 24
                                    : notesMini.densityLevel === 2 ? 19 : 14
                            font.pixelSize: notesMini.densityLevel === 3 ? 15
                                            : notesMini.densityLevel === 2 ? 13 : 11
                            color: noteRow.hovered ? Colors.orange : Colors.magenta
                            elide: Text.ElideRight
                            textFormat: Text.StyledText
                            text: notesMini.noteRowMarkup((noteRow.modelData.kind === "folder" ? "▸ " : noteRow.modelData.favorite === true ? "★ " : "") + String(noteRow.modelData.title || ""))
                        }
                        NotesGlowText {
                            objectName: "notesCatalogRowPreview"
                            surfaceRole: "control"
                            width: parent.width
                            height: notesMini.densityLevel === 3 ? 18
                                    : notesMini.densityLevel === 2 ? 15 : 12
                            font.pixelSize: notesMini.densityLevel === 3 ? 12
                                            : notesMini.densityLevel === 2 ? 10 : 9
                            color: Colors.orange
                            opacity: 1.0
                            elide: Text.ElideRight
                            textFormat: Text.StyledText
                            text: notesMini.noteRowMarkup(((notesMini.searching || notesMini.favoritesOnly) && notesMini.fullNotebookMode ? NotesPolicy.folderPath(notesMini.folders,noteRow.modelData.folderId) + " // " : "") + ((noteRow.modelData.tags || []).length ? "#" + noteRow.modelData.tags.join(" #") + " // " : "") + String(noteRow.modelData.preview || ""))
                        }
                    }
                }
            }
        }

        NotesGlowText {
            anchors.centerIn: noteList
            objectName: "notesEmptyStatus"
            textFormat: Text.PlainText
            width: parent.width
            height: 22
            visible: !notesMini.graphOpen && notesMini.visibleEntries.length === 0
            font.pixelSize: 11
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: Colors.orange
            text: notesMini.storeState === "empty" ? "NO NOTES // CLICK NEW"
                  : (notesMini.storeState === "loading" || notesMini.storeState === "unchecked") ? "LOADING NOTES..."
                  : notesMini.storeState === "unsupported" ? "UNSUPPORTED FILE"
                  : notesMini.storeState === "error" ? "STORAGE LOCKED"
                  : notesMini.pagedNotebook && !notesMini.catalogMatches ? "PRESS ENTER TO REFRESH"
                  : notesMini.pagedNotebook && notesMini.notesStore.nextAfter!==null ? "NO MATCHES ON PAGE // NEXT"
                  : notesMini.favoritesOnly ? "NO MATCHING FAVORITES" : notesMini.searching ? "NO MATCHING NOTES" : "EMPTY FOLDER // NEW OR IMPORT"
        }
    }

    // Editor: title and body are detached local drafts, not bindings to
    // snapshot items. Save/Delete are user-only, revision-guarded actions.
    Item {
        id: editorPane
        anchors.fill: parent
        visible: notesMini.editorOpen

        Row {
            id: editorHeader
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: notesMini.densityLevel === 3 ? 30
                    : notesMini.densityLevel === 2 ? 25 : 21
            spacing: 5

            Rectangle {
                width: Math.max(20, editorHeader.width
                                - saveButton.width - backButton.width
                                - 2 * editorHeader.spacing)
                height: parent.height
                color: Colors.black
                border.color: titleInput.activeFocus ? Colors.magenta : Colors.cyan
                border.width: 1

                PromptCompactInput {
                    id: titleInput
                    objectName: "notesTitleInput"
                    // Keep the original raw title draft and owner validation.
                    rejectLineSeparators: false
                    useNativeCaret: false
                    captureEscape: true
                    localTextMenu: notesMini.fullNotebookMode
                    accessibleName: "Note title"
                    anchors.fill: parent
                    anchors.leftMargin: 5
                    anchors.rightMargin: 5
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: "GohuFont 11 Nerd Font Mono"
                    font.pixelSize: notesMini.densityLevel === 3 ? 15
                                    : notesMini.densityLevel === 2 ? 13 : 11
                    color: Colors.white
                    selectionColor: Colors.magenta
                    selectedTextColor: Colors.black
                    maximumLength: 120
                    enabled: notesMini.writable && !notesMini.metadataOpen && !notesMini.linksOpen
                    onAccepted: notesMini.saveDraft()
                    onEscapeRequested: notesMini.exitEditor()
                }
                TextHashGlow {
                    safeSource: titleInput.visible && titleInput.text.length > 0 ? titleInput : null
                    foregroundColor: titleInput.color
                    requestedVisible: notesMini.visible && titleInput.visible && titleInput.text.length > 0
                }
            }

            NotesGlowAction {
                id: saveButton
                width: notesMini.fullNotebookMode ? 58 : 43
                height: parent.height
                trackLabelGlowLocally: true
                labelPixelSize: notesMini.fullNotebookMode ? 12 : 10
                label: "SAVE"; accentColor: Colors.green
                showLabel:false
                Accessible.name:label
                contentGlowEnabled:false
                SaveActionContent{
                    id:savePresentationContent1;anchors.fill:parent
                    caption:saveButton.label;compactIconOnly:true
                    captionPixelSize:saveButton.labelPixelSize
                    lightFace:Qt.colorEqual(saveButton.fillColor,Colors.yellow)
                    captionColor:lightFace?Colors.black:saveButton.foregroundColor
                    maximumCardHeight:18;maximumCardWidth:14
                    horizontalPadding:4
                    captionGlowEnabled:showsCaption
                    captionGlowColor:saveButton.contentGlowColor
                    captionGlowOpacity:saveButton.effectiveContentGlowOpacity
                    captionGlowRadius:saveButton.contentGlowRadius
                    captionGlowSamples:saveButton.contentGlowSamples
                    showToolTip:saveButton.hovered
                }
                available: notesMini.canSave
                onLeftClicked: notesMini.saveDraft()
            }
            BackDaggerButton {
                id: backButton
                objectName: "notesEditorBack"
                width: 43
                height: parent.height
                backCaption: notesMini.discardArmed ? "DISCARD" : ""
                Accessible.name: notesMini.discardArmed ? "Discard note draft" : "Back to notes"
                available: notesMini.pendingAction === "" && !notesMini.fileBusy
                onBackRequested: notesMini.exitEditor()
            }
        }

        Row {
            id: documentActions
            visible: notesMini.fullNotebookMode
            anchors.top: editorHeader.bottom
            anchors.topMargin: 3
            anchors.left: parent.left
            anchors.right: parent.right
            height: visible ? 28 : 0
            spacing: 5
            NotesGlowAction {
                width: 65; height: parent.height
                label: notesMini.previewMode ? "SOURCE" : "READ"
                accentColor: Colors.magenta
                available: !notesMini.visualSectionOpen && notesMini.pendingAction === "" && !notesMini.fileBusy
                onLeftClicked: {
                    bodyInput.focus = false;
                    notesMini.previewMode = !notesMini.previewMode;
                }
            }
            NotesGlowAction {
                width: 90; height: parent.height
                label: "COPY MD"
                available: notesMini.pendingAction === "" && !notesMini.fileBusy
                onLeftClicked: {
                    bodyInput.selectAll();
                    bodyInput.copy();
                    bodyInput.deselect();
                }
            }
            NotesGlowAction {
                width: 72; height: parent.height
                label: "EXPORT MD"; accentColor: Colors.blue
                labelPixelSize: 9
                available: notesMini.pendingAction === "" && !notesMini.fileBusy && notesMini.bodyValid
                onLeftClicked: notesMini.chooseFile("export")
            }
            NotesGlowText {
                objectName: "notesBodyStatus"
                textFormat: Text.PlainText
                width: Math.max(0,parent.width-242)
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                text: notesMini.previewMode ? (bodyInput.text.length>65536 ? "PREVIEW // FIRST 64K UNITS" : "SAFE PREVIEW") : bodyInput.text.length + " CHARS"
                color: Colors.white
                font.pixelSize: 11
            }
        }

        Row {
            id: moveBar
            visible: notesMini.fullNotebookMode
            anchors.top: documentActions.bottom
            anchors.topMargin: 3
            anchors.left: parent.left
            anchors.right: parent.right
            height: visible ? 26 : 0
            spacing: 5
            Item {
                id: moveControl
                width: 64; height: parent.height
                readonly property bool enabledAction: !notesMini.visualSectionOpen && notesMini.writable && !notesMini.metadataOpen && !notesMini.linksOpen && notesMini.openedId !== "" && !notesMini.draftDirty && notesMini.folders.length>0
                NotesGlowAction {
                    anchors.fill:parent;visible:!notesMini.moveOpen
                    label:"MOVE";accentColor:Colors.yellow;available:moveControl.enabledAction
                    onLeftClicked:notesMini.moveOpen=true
                }
                BackDaggerButton {
                    objectName:"notesMoveBack"
                    anchors.fill:parent;visible:notesMini.moveOpen
                    Accessible.name:"Back to note editor";available:moveControl.enabledAction
                    onBackRequested:notesMini.moveOpen=false
                }
            }
            NotesGlowAction {
                width: 64; height: parent.height
                label: notesMini.openedFavorite ? "★ TAGS" : "☆ TAGS"
                accentColor: Colors.magenta
                available: !notesMini.visualSectionOpen && notesMini.writable && notesMini.openedId !== "" && !notesMini.draftDirty && !notesMini.moveOpen && !notesMini.linksOpen
                onLeftClicked: { if (notesMini.metadataOpen) notesMini.closeMetadata(); else notesMini.beginMetadata(); }
            }
            Item {
                id: linksControl
                width: 65; height: parent.height
                readonly property bool enabledAction:notesMini.writable && notesMini.openedId !== "" && !notesMini.draftDirty && !notesMini.metadataOpen && !notesMini.moveOpen
                NotesGlowAction {
                    anchors.fill:parent;visible:!notesMini.linksOpen
                    label:"LINKS";accentColor:Colors.cyan;available:linksControl.enabledAction
                    onLeftClicked:notesMini.beginLinks()
                }
                BackDaggerButton {
                    objectName:"notesLinksBack"
                    anchors.fill:parent;visible:notesMini.linksOpen
                    Accessible.name:"Back to note editor";available:linksControl.enabledAction
                    onBackRequested:notesMini.linksOpen=false
                }
            }
            NotesGlowText {
                objectName: "notesEditorPath"
                width: Math.max(0,parent.width-208)
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                textFormat: Text.PlainText
                elide: Text.ElideLeft
                text: NotesPolicy.folderPath(notesMini.folders,notesMini.openedId === "" ? notesMini.draftFolderId : notesMini.openedFolderId)
                color: Colors.white
                font.pixelSize: 11
            }
        }
        Flow {
            id: formatBar
            visible: notesMini.fullNotebookMode && !notesMini.moveOpen && !notesMini.metadataOpen && !notesMini.linksOpen
            anchors.top: moveBar.bottom
            anchors.topMargin: visible ? 3 : 0
            anchors.left: parent.left
            anchors.right: parent.right
            height: visible ? implicitHeight : 0
            spacing: 4
            Repeater {
                model: [{label:"BOLD",action:"bold"},{label:"ITALIC",action:"italic"},{label:"H2",action:"heading"},{label:"CODE",action:"code"},{label:"LIST",action:"bullet"},{label:"TASK",action:"task"}]
                delegate: NotesGlowAction {
                    required property var modelData
                    visible: !notesMini.previewMode
                    width: 51; height: 24
                    label: modelData.label
                    accentColor: modelData.action === "bold" ? Colors.blue : Colors.yellow
                    labelPixelSize: 10
                    available: notesMini.writable && notesMini.bodyValid
                    onLeftClicked: notesMini.applyMarkdownFormat(modelData.action)
                }
            }
            NotesGlowAction {
                visible: notesMini.todoStore!==null && notesMini.previewMode && ChecklistPolicy.project(bodyInput.text).length>0
                width: 116; height: 28; label: "CREATE TASKS"; accentColor: Colors.green; labelPixelSize: 12
                available: notesMini.taskTransferReady
                onLeftClicked: notesMini.createTasksFromNote()
            }
            OpenButton {
                softGlowEnabled: true
                contentGlowRadius: VisualLanguage.textHashRadius
                contentGlowSamples: VisualLanguage.textHashSamples
                contentGlowIdleOpacity: VisualLanguage.textHashOpacity
                contentGlowHoverOpacity: VisualLanguage.textHashOpacity
                visible: notesMini.todoStore!==null && notesMini.previewMode &&
                    (notesMini.taskTransferFeedback==="TASKS CREATED" || notesMini.taskTransferFeedback==="ALREADY IN TASKS")
                width: 104; height: 28; label: "OPEN TASKS"; labelPixelSize: 12
                onLeftClicked: notesMini.openImportedTasks()
            }
            NotesGlowText {
                objectName: "notesTaskTransferStatus"
                visible: notesMini.todoStore!==null && notesMini.previewMode && notesMini.taskTransferFeedback!==""
                text: notesMini.taskTransferFeedback
                width: Math.min(implicitWidth, parent.width); elide: Text.ElideRight
                color: notesMini.taskTransferFeedback==="TASKS CREATED" ? Colors.green : Colors.white; font.pixelSize: 12; height: 28
                verticalAlignment: Text.AlignVCenter
            }
            NotesGlowAction {
                visible: notesMini.imageImportReady
                width: 96; height: 24; label: "INSERT IMAGE"; accentColor: Colors.green; labelPixelSize: 10
                available: notesMini.writable && notesMini.bodyValid && !notesMini.visualSectionOpen && !notesMini.imageRequest
                onLeftClicked: notesMini.chooseImage()
            }
            NotesGlowAction {
                visible: !notesMini.previewMode
                width: 51; height: 24; label: "UNDO"; accentColor: Colors.red; labelPixelSize: 10
                available: notesMini.writable && bodyInput.canUndo
                onLeftClicked: { bodyInput.undo(); bodyInput.forceActiveFocus(); notesMini.discardArmed = false; notesMini.deleteArmed = false; notesMini.feedback = ""; }
            }
            NotesGlowAction {
                visible: !notesMini.previewMode
                width: 51; height: 24; label: "REDO"; accentColor: Colors.green; labelPixelSize: 10
                available: notesMini.writable && bodyInput.canRedo
                onLeftClicked: { bodyInput.redo(); bodyInput.forceActiveFocus(); notesMini.discardArmed = false; notesMini.deleteArmed = false; notesMini.feedback = ""; }
            }
        }
        Rectangle {
            id: bodyFrame
            anchors {
                top: notesMini.fullNotebookMode ? formatBar.bottom : editorHeader.bottom
                topMargin: 3
                left: parent.left
                right: parent.right
                bottom: bottomRow.top
                bottomMargin: 3
            }
            color: Colors.black
            border.color: bodyInput.activeFocus ? Colors.magenta : Colors.cyan
            border.width: 1
            clip: true

            Flickable {
                id: bodyFlick
                visible: !notesMini.previewMode && !notesMini.moveOpen && !notesMini.metadataOpen && !notesMini.linksOpen
                anchors.fill: parent
                anchors.margins: 4
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                contentWidth: width
                contentHeight: Math.max(height, bodyInput.contentHeight + 4)

                TextEdit {
                    id: bodyInput
                    objectName: "notesSelectedTextDraftBody"
                    Loader {
                        anchors.fill: parent
                        active: notesMini.fullNotebookMode && bodyInput.enabled
                        sourceComponent: TextInteractionMenu { textTarget: bodyInput }
                    }
                    width: bodyFlick.width
                    height: Math.max(bodyFlick.height, contentHeight + 4)
                    font.family: "GohuFont 11 Nerd Font Mono"
                    font.pixelSize: notesMini.densityLevel === 3 ? 15
                                    : notesMini.densityLevel === 2 ? 13 : 11
                    color: Colors.white
                    wrapMode: TextEdit.Wrap
                    textFormat: TextEdit.PlainText
                    selectByMouse: true
                    selectionColor: Colors.magenta
                    selectedTextColor: Colors.black
                    enabled: notesMini.writable
                    Keys.onEscapePressed: function(event) {
                        notesMini.exitEditor();
                        event.accepted = true;
                    }
                }
                TextHashGlow {
                    // Bound the actual source attachment, not just effect opacity.
                    safeSource: bodyInput.visible && bodyInput.width <= 1024 && bodyInput.height <= 512
                                && bodyInput.text.length > 0 ? bodyInput : null
                    foregroundColor: bodyInput.color
                }
            }
        }

        // Render only on explicit READ while visible; preserve detached source.
        Loader {
            id: readLoader
            anchors.fill: bodyFrame
            anchors.margins: 5
            active: notesMini.visible && notesMini.editorOpen && notesMini.previewMode && !notesMini.moveOpen && !notesMini.metadataOpen && !notesMini.linksOpen
            sourceComponent: Component {
                Item {
                    NoteKnowledgeReferences {
                        id: referencePanel
                        anchors.top: parent.top
                        width: parent.width
                        height: implicitHeight
                        sourceBody: bodyInput.text
                        openSource: notesMini.knowledgeReferenceOpener
                    }
                    Loader {
                        anchors.top: referencePanel.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        sourceComponent: notesMini.fullNotebookMode ? interactiveReadComponent : legacyReadComponent
                    }
                }
            }
        }
        Component {
            id: interactiveReadComponent
            NoteInteractiveRead {
                id: readView
                attachmentPresentationEnabled: notesMini.imageImportReady
                attachmentReceipts: readSession.receipts
                imageEditingEnabled: notesMini.fullNotebookMode && notesMini.imageImportReady
                textEditingEnabled: notesMini.fullNotebookMode
                contextMenuEnabled: notesMini.fullNotebookMode
                onTextEditRequested: function(expected,start,end,replacement) { notesMini.editVisualText(expected,start,end,replacement); }
                onAttachmentEditRequested: function(expected,start,end,ref,action,label) { notesMini.editReadAttachment(expected,start,end,ref,action,label); }
                NoteAttachmentReadSession {
                    id: readSession
                    store: notesMini.notesStore
                    enabledForRead: readView.attachmentPresentationEnabled
                    segments: readView.attachmentSegments
                }
                sourceBody: bodyInput.text
                writable: notesMini.writable && notesMini.bodyValid
                textColor: Colors.white
                accentColor: Colors.magenta
                backgroundColor: Colors.black
                onToggleRequested: function(expected, offset, checked) { notesMini.toggleReadChecklist(expected, offset, checked); }
            }
        }
        Component {
            id: legacyReadComponent
                Flickable {
                    id: renderedFlick
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    contentWidth: width
                    contentHeight: Math.max(height, renderedText.contentHeight + 4)
                    TextEdit {
                        id: renderedText
                        width: renderedFlick.width
                        height: Math.max(renderedFlick.height,contentHeight)
                        readOnly: true
                        selectByMouse: true
                        wrapMode: TextEdit.Wrap
                        textFormat: TextEdit.RichText
                        color: Colors.white
                        font.pixelSize: 14
                        text: bodyInput.text.length<=65536 ? NotesPolicy.markdownPreview(bodyInput.text) : NotesPolicy.boundedMarkdownPreview(bodyInput.text)
                    }
                    TextHashGlow {
                        // Bound the actual source attachment, not just effect opacity.
                        safeSource: renderedText.visible && renderedText.width <= 1024 && renderedText.height <= 512
                                    && renderedText.text.length > 0 ? renderedText : null
                        foregroundColor: renderedText.color
                    }
                }
        }

        ListView {
            anchors.fill: bodyFrame
            anchors.margins: 4
            anchors.leftMargin: 4 - notesMini.rowGlowGutter
            anchors.rightMargin: 4 - notesMini.rowGlowGutter
            visible: notesMini.moveOpen
            clip: true
            spacing: 3
            model: notesMini.moveTargets
            delegate: Item {
                id: moveDelegate
                required property var modelData
                width: ListView.view.width
                height: 30
                NotesGlowAction {
                    readonly property var modelData: moveDelegate.modelData
                    x: notesMini.rowGlowGutter
                    width: Math.max(0, parent.width - 2 * notesMini.rowGlowGutter)
                    height: parent.height
                    label: (modelData.id === notesMini.openedFolderId ? "CURRENT // " : "MOVE HERE // ") + modelData.name
                    labelPixelSize: 10
                    available: notesMini.writable && modelData.id !== notesMini.openedFolderId
                    onLeftClicked: notesMini.moveOpenedNote(modelData.id)
                }
            }
        }
        Column {
            anchors.fill: bodyFrame
            anchors.margins: 6
            visible: notesMini.metadataOpen
            spacing: 6
            NotesGlowText {
                objectName: "notesMetadataHeading"
                textFormat: Text.PlainText
                width: parent.width
                text: "TAGS // COMMA SEPARATED"
                color: Colors.white
                wrapMode: Text.WordWrap
            }
            Rectangle {
                width: parent.width; height: 32
                color: Colors.black
                border.color: tagInput.activeFocus ? Colors.magenta : Colors.cyan
                PromptCompactInput {
                    id: tagInput
                    objectName: "notesTagInput"
                    // Existing comma-separated parser owns whitespace, case,
                    // duplicate and control-character admission.
                    rejectLineSeparators: false
                    useNativeCaret: false
                    captureEscape: true
                    localTextMenu: notesMini.fullNotebookMode
                    accessibleName: "Note tags"
                    anchors.fill: parent
                    anchors.margins: 4
                    color: Colors.white
                    maximumLength: 512
                    enabled: notesMini.writable
                    onEscapeRequested: notesMini.closeMetadata()
                }
                TextHashGlow {
                    safeSource: tagInput.visible && tagInput.text.length > 0 ? tagInput : null
                    foregroundColor: tagInput.color
                    requestedVisible: notesMini.visible && tagInput.visible && tagInput.text.length > 0
                }
            }
            NotesGlowText {
                objectName: "notesMetadataTagStatus"
                textFormat: Text.PlainText
                width: parent.width
                text: notesMini.draftTags === null ? "INVALID // MAX 12 UNIQUE TAGS, 32 CHARACTERS EACH" : "SEARCH EXACT TAG WITH #tag"
                color: notesMini.draftTags === null ? Colors.orange : Colors.white
                wrapMode: Text.WordWrap
            }
            NotesGlowAction {
                width: parent.width; height: 30
                label: notesMini.draftFavorite ? "★ FAVORITE" : "☆ NOT FAVORITE"
                accentColor: Colors.magenta
                available: notesMini.writable
                onLeftClicked: notesMini.draftFavorite = !notesMini.draftFavorite
            }
            NotesGlowAction {
                id: savePresentationAction2
                width: parent.width; height: 30
                label: "SAVE TAGS / FAVORITE"; accentColor: Colors.green
                showLabel:false
                Accessible.name:label
                contentGlowEnabled:false
                SaveActionContent{
                    id:savePresentationContent2;anchors.fill:parent
                    caption:savePresentationAction2.label;compactIconOnly:false
                    captionPixelSize:savePresentationAction2.labelPixelSize
                    lightFace:Qt.colorEqual(savePresentationAction2.fillColor,Colors.yellow)
                    captionColor:lightFace?Colors.black:savePresentationAction2.foregroundColor
                    maximumCardHeight:18;maximumCardWidth:14
                    horizontalPadding:4
                    captionGlowEnabled:showsCaption
                    captionGlowColor:savePresentationAction2.contentGlowColor
                    captionGlowOpacity:savePresentationAction2.effectiveContentGlowOpacity
                    captionGlowRadius:savePresentationAction2.contentGlowRadius
                    captionGlowSamples:savePresentationAction2.contentGlowSamples
                    showToolTip:savePresentationAction2.hovered
                }
                available: notesMini.writable && notesMini.metadataDirty && notesMini.draftTags !== null && !notesMini.draftDirty
                onLeftClicked: notesMini.saveMetadata()
            }
            BackDaggerButton {
                objectName:"notesMetadataBack"
                width: parent.width; height: 30
                backCaption: notesMini.discardArmed ? "DISCARD" : ""
                Accessible.name:notesMini.discardArmed ? "Discard metadata draft" : "Back to note editor"
                available: notesMini.pendingAction === ""
                onBackRequested: notesMini.closeMetadata()
            }
        }
        Item {
            anchors.fill: bodyFrame
            anchors.margins: 5
            visible: notesMini.linksOpen
            Row {
                id: relationshipHeader
                anchors.top: parent.top
                width: parent.width
                height: 28
                spacing: 4
                NotesGlowAction {
                    width: 88; height: parent.height
                    label: notesMini.allLinkTargets ? "RELATED" : "+ LINK"
                    available: notesMini.writable
                    onLeftClicked: { notesMini.allLinkTargets = !notesMini.allLinkTargets; notesMini.refreshRelations(0); }
                }
                Rectangle {
                    width: Math.max(0,parent.width-92); height: parent.height
                    color: Colors.black
                    border.color: linkSearchInput.activeFocus ? Colors.magenta : Colors.cyan
                    Image {
                        objectName: "linkSearchInputMicroscope"
                        anchors.left: parent.left
                        anchors.leftMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        width: 18; height: 18
                        source: "../../assets/icons/local-search-microscope.svg"
                        fillMode: Image.PreserveAspectFit
                    }
                    PromptCompactInput {
                        id: linkSearchInput
                        externalWritingCaret: true
                        objectName: "notesRelationshipQuery"
                        rejectLineSeparators: false
                        captureEscape: true
                        accessibleName: "Find related documents"
                        anchors.fill: parent
                        anchors.margins: 4
                        anchors.leftMargin: 26
                        color: Colors.magenta
                        selectionColor: Colors.yellow
                        selectedTextColor: Colors.black
                        maximumLength: 160
                        onAccepted: notesMini.refreshRelations(0)
                        onEscapeRequested: notesMini.linksOpen=false
                    }
                    AnimatedTextCursor { input: linkSearchInput }
                    TextHashGlow {
                        safeSource: linkSearchInput.visible && linkSearchInput.text.length > 0 ? linkSearchInput : null
                        foregroundColor: linkSearchInput.color
                        requestedVisible: notesMini.visible && linkSearchInput.visible && linkSearchInput.text.length > 0
                    }
                    NotesGlowText {
                        objectName: "notesRelationPlaceholder"
                        surfaceRole: "control"
                        anchors.fill: parent
                        visible: linkSearchInput.text === "" && !linkSearchInput.activeFocus
                        text: notesMini.pagedNotebook ? "FIND DOCUMENT // ENTER" : "FIND DOCUMENT"
                        color: Colors.cyan
                        font.pixelSize: 10
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
            Row {
                id: relationPager
                anchors.bottom: parent.bottom
                width: parent.width
                visible: notesMini.pagedNotebook
                height: visible ? 26 : 0
                spacing: 4
                NotesGlowAction { width: 52; height: parent.height; label: "PREV"; available: notesMini.pagedNotebook && notesMini.writable && notesMini.notesStore.relationHistory.length>0; onLeftClicked: notesMini.refreshRelations(-1) }
                NotesGlowAction {
                    objectName:"notesRelationsRefresh"
                    width:68; height:parent.height; label: "REFRESH"; accentColor: Colors.green
                    repeatArtwork:true
                    readonly property bool exactScope: notesMini.pagedNotebook
                        && notesMini.notesStore.relationPage?.ident===notesMini.openedId
                        && notesMini.notesStore.relationPage?.mode===(notesMini.allLinkTargets?"all":"related")
                        && notesMini.notesStore.relationPage?.query===linkSearchInput.text
                    repeatLifecycle:exactScope?(notesMini.notesStore.relationLifecycle??null):null
                    available:notesMini.pagedNotebook&&notesMini.writable&&notesMini.notesStore.relationReloadAvailable!==false
                    onLeftClicked:notesMini.refreshRelations(0)
                }
                NotesGlowAction { width: 52; height: parent.height; label: "NEXT"; available: notesMini.pagedNotebook && notesMini.writable && notesMini.notesStore.relationNext!==null; onLeftClicked: notesMini.refreshRelations(1) }
            }
            ListView {
                id: relationList
                anchors.top: relationshipHeader.bottom
                anchors.topMargin: 4
                anchors.bottom: relationPager.top
                x: -notesMini.rowGlowGutter
                width: parent.width + 2 * notesMini.rowGlowGutter
                clip: true
                spacing: 3
                model: notesMini.relationshipRows
                delegate: Item {
                    id: relationDelegate
                    required property var modelData
                    width: relationList.width
                    height: 44
                    Row {
                        readonly property var modelData: relationDelegate.modelData
                        x: notesMini.rowGlowGutter
                        width: Math.max(0, parent.width - 2 * notesMini.rowGlowGutter)
                        height: parent.height
                        spacing: 3
                        Column {
                            width: Math.max(0,parent.width-103)
                            NotesGlowText {
                                objectName: "notesRelationRowTitle"
                                width: parent.width
                                text: modelData.title
                                textFormat: Text.PlainText
                                color: Colors.white
                                elide: Text.ElideRight
                                font.pixelSize: 12
                            }
                            NotesGlowText {
                                objectName: "notesRelationRowPath"
                                width: parent.width
                                text: (modelData.outgoing ? "OUT " : "") +
                                    (modelData.incoming ? "BACKLINK " : "") +
                                    NotesPolicy.folderPath(notesMini.folders,modelData.folderId)
                                textFormat: Text.PlainText
                                color: Colors.cyan
                                elide: Text.ElideRight
                                font.pixelSize: 10
                            }
                        }
                        OpenButton {
                            softGlowEnabled: true
                            contentGlowRadius: VisualLanguage.textHashRadius
                            contentGlowSamples: VisualLanguage.textHashSamples
                            contentGlowIdleOpacity: VisualLanguage.textHashOpacity
                            contentGlowHoverOpacity: VisualLanguage.textHashOpacity
                            width: 48; height: 28
                            label: "OPEN";
                            labelPixelSize: 9
                            available: notesMini.writable && (modelData.outgoing || modelData.incoming)
                            onLeftClicked: notesMini.openRelatedNote(modelData.id)
                        }
                        NotesGlowAction {
                            width: 49; height: 28
                            label: modelData.outgoing ? "UNLINK" : "LINK"
                            labelPixelSize: 9
                            available: notesMini.writable && !notesMini.draftDirty
                            onLeftClicked: notesMini.toggleLink(modelData.id)
                        }
                    }
                }
            }
            NotesGlowText {
                objectName: "notesRelationEmptyStatus"
                textFormat: Text.PlainText
                anchors.centerIn: relationList
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                visible: notesMini.relationshipRows.length === 0
                text: notesMini.allLinkTargets ? "NO MATCHING DOCUMENTS" : "NO RELATIONSHIPS // + LINK"
                color: Colors.orange
                font.pixelSize: 10
            }
        }
        Row {
            id: bottomRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: notesMini.densityLevel === 3 ? 28
                    : notesMini.densityLevel === 2 ? 24 : 20
            spacing: 5

            NotesGlowText {
                objectName: "notesSaveStatus"
                textFormat: Text.PlainText
                width: Math.max(20, parent.width - reloadButton.width
                                - deleteButton.width - cancelDeleteButton.width
                                  * (cancelDeleteButton.visible ? 1 : 0)
                                - (cancelDeleteButton.visible ? 3 : 2) * parent.spacing)
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                font.pixelSize: 9
                color: notesMini.draftDirty ? Colors.yellow : Colors.white
                elide: Text.ElideRight
                text: notesMini.fileBusy ? notesMini.feedback
                      : notesMini.pendingAction !== "" ? "SAVING // NOT CONFIRMED"
                      : !notesMini.titleValid ? "TITLE REQUIRED // MAX 120"
                      : !notesMini.bodyValid ? (bodyInput.text.length > notesMini.notesStore.maxBodyLength
                          ? "BODY TOO LONG" : "INVALID CONTROL CHARACTER")
                      : notesMini.feedback.length && (notesMini.feedback !== "SAVED" || !notesMini.draftDirty) ? notesMini.feedback
                      : bodyInput.text.length + " CHARS // "
                        + (notesMini.draftDirty ? "DRAFT" : "SAVED")
            }
            NotesGlowAction {
                id: reloadButton
                objectName:"notesEditorReload"
                width: 48
                height: parent.height
                trackLabelGlowLocally: true
                labelPixelSize: 9
                repeatArtwork: true
                repeatLifecycle: notesMini.notesStore?.reloadLifecycle ?? null
                label: "RELOAD"; accentColor: Colors.yellow
                available: notesMini.notesStore !== null
                           && notesMini.notesStore.reloadAvailable !== false
                           && notesMini.storeState !== "saving"
                           && notesMini.pendingAction === "" && !notesMini.fileBusy
                onLeftClicked: notesMini.reloadNotes()
            }
            NotesGlowAction {
                id: cancelDeleteButton
                width: 38
                height: parent.height
                visible: notesMini.deleteArmed
                trackLabelGlowLocally: true
                labelPixelSize: 9
                label: "NO"
                available: notesMini.writable
                onLeftClicked: {
                    notesMini.deleteArmed = false;
                    notesMini.feedback = "";
                }
            }
            NotesGlowAction {
                id: deleteButton
                width: 38
                height: parent.height
                trackLabelGlowLocally: true
                destructive: true
                accentColor: Colors.red
                labelPixelSize: 9
                label: notesMini.deleteArmed ? "YES" : "DEL"
                available: notesMini.writable && !notesMini.metadataOpen && !notesMini.linksOpen && notesMini.openedId !== ""
                onLeftClicked: notesMini.deleteNote()
            }
        }
    }
    Loader {
        anchors.fill: parent
        active: notesMini.visible && notesMini.recoveryAvailable && notesMini.recoveryOpen && !notesMini.editorOpen
        sourceComponent: Component {
            NoteAttachmentRecoveryPanel {
                store: notesMini.notesStore
                contextActive: notesMini.visible && notesMini.recoveryOpen && notesMini.recoveryAvailable
                onCloseRequested: notesMini.recoveryOpen=false
            }
        }
    }
    Loader {
        anchors.fill: parent
        active: notesMini.visible && notesMini.activationOpen && !notesMini.editorOpen
        sourceComponent: Component {
            NoteAttachmentActivationPanel {
                store: notesMini.notesStore
                contextActive: notesMini.visible && notesMini.activationOpen
                onCloseRequested: notesMini.activationOpen=false
            }
        }
    }
}
