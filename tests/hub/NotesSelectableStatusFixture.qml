import QtQuick
import QtQuick.Window
import "../../widgets/hub"

Window {
    id: fixture
    width: 650; height: 500; visible: true
    property alias actualNotes: notes
    property alias store: fakeStore
    property int pageCalls: 0
    property int lastPageDirection: 0
    property int writeCalls: 0
    property int detailCalls: 0
    property string lastDetailId: ""
    property int handoffCalls: 0
    property string lastDestination: ""
    property string lastSelectedText: ""
    function recordHandoff(destination,text) {
        handoffCalls++;
        lastDestination=destination;
        lastSelectedText=text;
        return true;
    }
    QtObject {
        id: fakeTodo
        property string storageState: "ready"
    }
    QtObject {
        id: fakeStore
        property bool pagedNotebook: true
        property bool asyncNotebook: true
        property bool busy: false
        property bool attachmentBusy: false
        property int maxBodyLength: 100000
        property int searchRevision: 0
        property int relationRevision: 0
        property var page: ({mode:"folder"})
        property var pageHistory: ["p1","p2"]
        property var relationHistory: []
        property var nextAfter: "p4"
        property var relationNext: null
        property var relationResult: []
        signal attachmentImported(var receipt,string error)
        signal detailReady(string id,var detail)
        function searchMatches(query,favorites) {return true}
        function folderMatches(id) {return true}
        function cachedSearch(query,favorites) {return []}
        function searchNotes(query) {return []}
        function searchFavorites(query) {return []}
        function requestSearch(query,favorites) {return true}
        function requestFolder(id) {return true}
        function requestDetail(id) {fixture.detailCalls++;fixture.lastDetailId=id;return true}
        function relations(id,mode,query) {return relationResult}
        function requestRelations(id,mode,query,direction) {return true}
        function turnPage(direction) {fixture.pageCalls++;fixture.lastPageDirection=direction;return true}
        function saveNoteMetadata(id,revision,tags,favorite) {fixture.writeCalls++;return false}
    }
    ApolloHubNotesMini {
        id: notes
        objectName: "actualNotes"
        anchors.fill: parent; anchors.margins: 8
        fullNotebookMode: true
        selectedTextDraftHandoff: fixture.recordHandoff
        notesStore: fakeStore
        notesSnapshot: ({state:"ready",writable:true,items:[],folders:[],total:10000})
    }
    function populateCatalog() {
        notes.notesSnapshot = ({state:"ready",writable:true,folders:[],total:10000,items:[
            {kind:"note",id:"n1",title:"Catalog title",preview:"Catalog preview",folderId:null,tags:[],links:[]}
        ]})
    }
    function openDetail() {
        notes.pendingOpenId="";
        notes.applyOpenedDetail({id:"n1",revision:5,title:"Existing",body:"Original body",
            folderId:null,favorite:false,tags:["seed"],links:[]},false)
    }
    function showRelations() {
        notes.beginLinks()
    }
    function showTaskTransferStatus() {
        notes.pendingOpenId="";
        notes.clearEditor();
        openDetail();
        notes.todoStore=fakeTodo;
        notes.previewMode=true;
        notes.taskTransferFeedback="SYNTHETIC TASK TRANSFER REFUSED";
    }
    function visualByName(name,root=notes) {
        if (root.objectName===name) return root;
        for (let child of root.children) {
            const found=visualByName(name,child);
            if (found) return found;
        }
        return null;
    }
    function pointFor(item,x,y) {return item.mapToItem(contentItem,x,y)}
    function editorPoint(editor,position) {
        const r=editor.positionToRectangle(position)
        return pointFor(editor,r.x+1,r.y+r.height/2)
    }
    function menuPoint(menu,index) {
        const o=menu.itemAt(index)
        return pointFor(o,o.width/2,o.height/2)
    }
    function originalDisplay(label) {
        label.surfaceSelectable=false
        label.textFormat=Text.AutoText
    }
    function resetSelectable(label) {
        label.textFormat=Text.PlainText
        label.surfaceSelectable=Qt.binding(function(){return notes.fullNotebookMode;})
    }
    function menuEnabled(menu,index) {return menu.itemAt(index).enabled}
}
