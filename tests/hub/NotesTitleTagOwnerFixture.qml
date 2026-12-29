import QtQuick
import QtQuick.Window
import "../../widgets/hub"

Window {
    id: fixture
    width: 650; height: 500; visible: true
    property alias actualNotes: notes
    property int createCalls: 0
    property int updateCalls: 0
    property int metadataCalls: 0
    property string lastTitle: ""
    property string lastBody: ""
    property string lastId: ""
    property int lastRevision: -1
    property var lastTags: []
    property bool lastFavorite: false
    property bool admit: true
    property var detail: ({id:"n1",revision:5,title:"Existing α",body:"Original body",folderId:null,tags:["seed"],favorite:false,links:[]})
    QtObject {
        id: fakeStore
        property bool pagedNotebook: false
        property bool asyncNotebook: false
        property bool busy: false
        property bool attachmentBusy: false
        property int maxBodyLength: 100000
        property string lastRejection: "SYNTHETIC REFUSAL"
        function createNote(title,body) {
            fixture.createCalls++; fixture.lastTitle=title;fixture.lastBody=body;return fixture.admit
        }
        function saveNote(id,revision,title,body) {
            fixture.updateCalls++;fixture.lastId=id;fixture.lastRevision=revision
            fixture.lastTitle=title;fixture.lastBody=body;return fixture.admit
        }
        function saveNoteMetadata(id,revision,tags,favorite) {
            fixture.metadataCalls++;fixture.lastId=id;fixture.lastRevision=revision
            fixture.lastTags=tags;fixture.lastFavorite=favorite;return fixture.admit
        }
        function getNote(id) { return id===fixture.detail.id ? fixture.detail : null }
        function searchNotes(query) {return []}
        function searchFavorites(query) {return []}
        signal attachmentImported(var receipt, string error)
        signal detailReady(string id,var detail)
    }
    ApolloHubNotesMini {
        id: notes
        objectName: "actualNotes"
        anchors.fill: parent; anchors.margins: 8
        fullNotebookMode: true
        notesStore: fakeStore
        notesSnapshot: ({state:"ready",writable:true,items:[],folders:[],total:0})
    }
    TextInput { objectName: "nativeDefaultStyleProbe"; visible: false }
    function observe(state,writable) {
        notes.notesSnapshot = ({state:state,writable:writable,items:[],folders:[],total:0})
    }
    function openExisting() {notes.applyOpenedDetail(detail,false)}
    function confirmUpdate() {
        detail=Object.assign({},detail,{revision:detail.revision+1,title:lastTitle,body:lastBody})
        observe("ready",true)
    }
    function confirmMetadata() {
        detail=Object.assign({},detail,{revision:detail.revision+1,tags:lastTags,favorite:lastFavorite})
        observe("ready",true)
    }
    function pointFor(item) { return item.mapToItem(contentItem,item.width/2,item.height/2) }
    function menuPoint(menu,index) { return pointFor(menu.itemAt(index)) }
}
