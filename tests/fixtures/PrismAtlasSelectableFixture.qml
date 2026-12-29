import QtQuick
import QtQuick.Window
import "../../widgets"
import "../../components"
Window {
    id: fixture
    width: 640; height: 760; visible: true
    property alias help: help
    property int notesCalls: 0
    property int cherryCalls: 0
    property string selected: ""
    function captureNotes(text) { notesCalls++; selected=text; return true }
    function captureCherry(text) { cherryCalls++; selected=text; return true }
    function setRoutes(enabled) {
        SelectedTextDraftRouter.notesDestination = enabled ? fixture.captureNotes : null
        SelectedTextDraftRouter.cherryDestination = enabled ? fixture.captureCherry : null
    }
    Component.onCompleted: setRoutes(true)
    Component.onDestruction: setRoutes(false)
    function pointFor(item) { return item.mapToItem(contentItem,item.width/2,item.height/2) }
    function hitRange(item, from, to) {
        const a=item.positionToRectangle(from), b=item.positionToRectangle(to)
        return [item.mapToItem(contentItem,a.x,a.y+a.height/2),
                item.mapToItem(contentItem,b.x,b.y+b.height/2)]
    }
    function menuPoint(menu,i) { return pointFor(menu.itemAt(i)) }
    function reveal(item,viewport) {
        const y=item.mapToItem(viewport.contentItem,0,0).y
        viewport.contentY=Math.max(0,Math.min(viewport.contentHeight-viewport.height,y-40))
    }
    PrismHelpContent {
        id: help
        objectName: "actualPrismHelp"
        x: 15; y: 15; width: 560; height: 700
        page: "atlas"
    }
}
