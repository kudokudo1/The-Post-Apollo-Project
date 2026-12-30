import QtQuick
import QtQuick.Window
import "../../components/MenuKeyboardFocusPolicy.js" as MenuFocus
import "../../widgets/hub"

Window {
    id: fixture
    width: 650; height: 500; visible: true
    property alias actualNotes: notes
    property int menuShortcutCount:0
    readonly property bool menuShortcutAllowed:!MenuFocus.protectedFocus(activeFocusItem)
    Shortcut {sequence:"Shift+S";context:Qt.WindowShortcut;enabled:fixture.menuShortcutAllowed;onActivated:fixture.menuShortcutCount++}
    Shortcut {sequence:"Shift+Left";context:Qt.WindowShortcut;enabled:fixture.menuShortcutAllowed;onActivated:fixture.menuShortcutCount++}
    Shortcut {sequence:"Ctrl+Left";context:Qt.WindowShortcut;enabled:fixture.menuShortcutAllowed;onActivated:fixture.menuShortcutCount++}
    Shortcut {sequence:"Tab";context:Qt.WindowShortcut;enabled:fixture.menuShortcutAllowed;onActivated:fixture.menuShortcutCount++}
    Shortcut {sequence:"Shift+Tab";context:Qt.WindowShortcut;enabled:fixture.menuShortcutAllowed;onActivated:fixture.menuShortcutCount++}
    Shortcut {sequence:"Ctrl+Z";context:Qt.WindowShortcut;enabled:fixture.menuShortcutAllowed;onActivated:fixture.menuShortcutCount++}
    Shortcut {sequence:"Alt+Z";context:Qt.WindowShortcut;enabled:fixture.menuShortcutAllowed;onActivated:fixture.menuShortcutCount++}
    property alias store: fakeStore
    property int localCalls: 0
    property int asyncCalls: 0
    property int favoriteCalls: 0
    property int relationCalls: 0
    property int folderCalls: 0
    property string lastQuery: ""
    property string lastMode: ""
    property string lastId: ""
    property int lastDirection: -99
    property bool lastFavorites: false
    QtObject {
        id: fakeStore
        property bool pagedNotebook: false
        property bool asyncNotebook: false
        property bool busy: false
        property bool attachmentBusy: false
        property int maxBodyLength: 100000
        property int searchRevision: 0
        property int relationRevision: 0
        property var page: ({mode:"folder"})
        property var pageHistory: []
        property var relationHistory: []
        property var nextAfter: null
        property var relationNext: null
        signal detailReady(string id,var detail)
        signal attachmentImported(var receipt, string error)
        function searchNotes(query) { Qt.callLater(function(){fixture.localCalls++;fixture.lastQuery=query}); return [] }
        function searchFavorites(query) { Qt.callLater(function(){fixture.favoriteCalls++;fixture.lastQuery=query}); return [] }
        function searchMatches(query, favorites) { return true }
        function folderMatches(id) { return true }
        function cachedSearch(query,favorites) { return [] }
        function requestSearch(query,favorites) {fixture.asyncCalls++; fixture.lastQuery=query; fixture.lastFavorites=favorites; return true}
        function requestFolder(id) { fixture.folderCalls++; fixture.lastId=id||""; return true }
        function relations(id,mode,query) { return [] }
        function requestRelations(id,mode,query,direction) {
            fixture.relationCalls++;fixture.lastId=id;fixture.lastMode=mode;fixture.lastQuery=query;fixture.lastDirection=direction;return true
        }
    }
    ApolloHubNotesMini {
        id: notes
        objectName: "actualNotes"
        anchors.fill: parent
        anchors.margins: 8
        fullNotebookMode: true
        notesStore: fakeStore
        notesSnapshot: ({state:"ready",writable:true,items:[],folders:[],total:0})
    }
    function loadRelations() {
        notes.notesSnapshot = ({state:"ready",writable:true,folders:[],total:3,items:[
            {kind:"note",id:"doc-a",title:"Origin",preview:"Origin",folderId:null,links:["doc-b"],tags:[]},
            {kind:"note",id:"doc-b",title:"Alpha Beta",preview:"Alpha",folderId:null,links:[],tags:[]},
            {kind:"note",id:"doc-c",title:"Alpha Other",preview:"Other",folderId:null,links:[],tags:[]}
        ]})
    }
    function pointFor(item) { return item.mapToItem(contentItem,item.width/2,item.height/2) }
    function menuPoint(menu,index) { return pointFor(menu.itemAt(index)) }
}
