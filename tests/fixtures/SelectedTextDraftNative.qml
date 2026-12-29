import QtQuick
import Quickshell
import "components"
import "modules" as Modules
import "widgets/hub" as Hub
import "widgets/forest/ui2" as ForestUI

ShellRoot {
    id: testRoot
    property int stage: 0
    property int ticks: 0
    property string specimen: "  αβ 🌌\nLine 2\n"
    property int writes: 0
    property int sends: 0
    QtObject {
        id: fakeStore
        property bool pagedNotebook: false
        property bool asyncNotebook: false
        property bool busy: false
        property bool attachmentBusy: false
        property int maxBodyLength: 100000
        property string lastRejection: ""
        function createNote(title,body) { testRoot.writes++; return false }
        function saveNote(id,revision,title,body) { testRoot.writes++; return false }
        function searchNotes(query) {return []}
        function searchFavorites(query) {return []}
        signal attachmentImported(var receipt, string error)
        signal detailReady(string id,var detail)
    }
    Window {
        visible: true; width: 650; height: 500
        Hub.ApolloHubNotesMini {
            id: notes
            fullNotebookMode: true
            anchors.fill: parent
            notesStore: fakeStore
            notesSnapshot: ({state:"ready",writable:true,items:[],folders:[],total:0})
        }
    }
    Window {
        width: 500; height: 600; visible: true
        ForestUI.CherryCompactSurface {
            id: localCherry
            anchors.fill: parent
            onGestureRequested: testRoot.sends++
        }
    }
    Modules.HyperVoice {
        id: cherry
        screen: Quickshell.screens[0]
        heldCompactPreview: true
        allowDevelopmentChat: false
    }
    Component.onCompleted: {
        SelectedTextDraftRouter.notesDestination = function(text) { return notes.beginSelectedTextDraft(text) }
        SelectedTextDraftRouter.cherryDestination = function(text) { return cherry.openSelectedTextDraft(text) }
    }
    function find(item,name) {
        if (!item) return null
        if (item.objectName===name) return item
        for (const child of (item.children || [])) { let result=find(child,name); if(result)return result }
        return null
    }
    function check(ok,msg) {
        if(!ok){console.error("SELECTED_TEXT_DRAFT_FAIL "+msg);Qt.callLater(()=>Qt.exit(1))}
        return ok
    }
    Timer {
        interval: 300; running: true; repeat: true
        onTriggered: {
            if(++testRoot.ticks>35){testRoot.check(false,"timeout");return}
            switch(testRoot.stage++) {
            case 0:
                notes.notesSnapshot=({state:"error",writable:false,items:[],folders:[],total:0})
                if(!testRoot.check(!SelectedTextDraftRouter.request("notes",testRoot.specimen) && !notes.editorOpen,"protected Notes refusal"))return
                notes.notesSnapshot=({state:"ready",writable:true,items:[],folders:[],total:0})
                if(!testRoot.check(SelectedTextDraftRouter.request("notes",testRoot.specimen) && notes.editorOpen && notes.draftDirty && notes.openedId==="" && testRoot.writes===0,"unsaved Notes draft"))return
                break
            case 1:
                const body = testRoot.find(notes,"notesSelectedTextDraftBody")
                if(!testRoot.check(body && body.text===testRoot.specimen,"exact Notes Unicode and newline"))return
                if(!testRoot.check(!SelectedTextDraftRouter.request("notes","replacement") && notes.editorOpen && notes.draftDirty && body.text===testRoot.specimen && testRoot.writes===0,"collision preserves editor"))return
                if(!testRoot.check(SelectedTextDraftRouter.request("cherry",testRoot.specimen) && cherry.menuOpen,"open Cherry and prefill"))return
                break
            case 2:
                const view=cherry.heldPreviewMounted
                if(!testRoot.check(view && !cherry.developmentRequested && !cherry.heldPreviewInteractive,"Cherry no authority"))return
                if(!testRoot.check(!SelectedTextDraftRouter.request("cherry","replacement") && !SelectedTextDraftRouter.request("unknown","x"),"refuse collision/unknown destination"))return
                if(!testRoot.check(localCherry.beginSelectedTextDraft(testRoot.specimen)
                        && localCherry.chatDraft===testRoot.specimen && localCherry.editor.text===testRoot.specimen
                        && !localCherry.beginSelectedTextDraft("replacement")
                        && localCherry.chatDraft===testRoot.specimen && testRoot.sends===0,"exact unsent Cherry draft retained"))return
                localCherry.chatDraft=""
                localCherry.pickerCapture=({})
                if(!testRoot.check(!localCherry.beginSelectedTextDraft("busy") && localCherry.chatDraft==="" && testRoot.sends===0,"busy local Cherry refused"))return
                console.info("SELECTED_TEXT_DRAFT_NATIVE_PASS")
                Qt.callLater(()=>Qt.exit(0))
                break
            }
        }
    }
}
