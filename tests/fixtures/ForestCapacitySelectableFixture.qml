import QtQuick
import QtQuick.Window
import "../../widgets"
import "../../components"
Window {
    id: fixture
    width: 640; height: 770; visible:true; color: "#203040"
    property int notesCalls: 0
    property int cherryCalls: 0
    property int closes: 0
    property string selected: ""
    function recordNotes(text) { notesCalls++; selected=text; return true }
    function recordCherry(text) { cherryCalls++; selected=text; return true }
    Component.onCompleted: {
        SelectedTextDraftRouter.notesDestination=fixture.recordNotes
        SelectedTextDraftRouter.cherryDestination=fixture.recordCherry
    }
    Component.onDestruction: {
        SelectedTextDraftRouter.notesDestination=null
        SelectedTextDraftRouter.cherryDestination=null
    }
    function pointFor(item) { return item.mapToItem(contentItem,item.width/2,item.height/2) }
    function hitRange(item, from, to) {
        const a=item.positionToRectangle(from), b=item.positionToRectangle(to)
        return [item.mapToItem(contentItem,a.x,a.y+a.height/2),
                item.mapToItem(contentItem,b.x,b.y+b.height/2)]
    }
    function menuPoint(menu,i) { return pointFor(menu.itemAt(i)) }
    function reveal(item,viewport) {
        const y=item.mapToItem(viewport.contentItem,0,0).y
        viewport.contentY=Math.max(0,Math.min(viewport.contentHeight-viewport.height,y-35))
    }
    ForestDiagnosticsMenu {
        objectName: "actualDiagnostics"
        x:15; y:15; width:570; height:460
        selectedModelName:"SyntheticTree"
        checkEnabled:true
        onCloseRequested: fixture.closes++
    }
}
