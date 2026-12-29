import QtQuick
import QtQuick.Window
import "../../widgets"
import "../../services/tomograph/ServiceCatalog.js" as Catalog
Window {
    id: fixture
    width: 640; height: 760; visible: true
    property alias overview: overview
    property bool subjectMode: false
    property bool routesEnabled: true
    property int calls: 0
    property string destination: ""
    property string selected: ""
    property int instruments: 0
    property string selectedInstrument: ""
    function pointFor(item) { return item.mapToItem(contentItem,item.width/2,item.height/2) }
    function hitRange(item, from, to) {
        const a=item.positionToRectangle(from), b=item.positionToRectangle(to)
        return [item.mapToItem(contentItem,a.x,a.y+a.height/2),
                item.mapToItem(contentItem,b.x,b.y+b.height/2)]
    }
    function menuPoint(menu,i) { return pointFor(menu.itemAt(i)) }
    function recordHandoff(dest,text) {
        calls++; destination=dest; selected=text; return true
    }
    function reveal(item,viewport) {
        const y=item.mapToItem(viewport.contentItem,0,0).y
        viewport.contentY=Math.max(0,Math.min(viewport.contentHeight-viewport.height,y-40))
    }
    TomographSubjectOverview {
        id: overview
        objectName: "actualOverview"
        x: 15; y: 15; width: 560; height: 700
        subjectId: fixture.subjectMode ? "knowledge-execution" : ""
        subject: fixture.subjectMode ? Catalog.find(subjectId) : null
        catalog: Catalog.entries()
        observationText: fixture.subjectMode ? "PROVIDER FIELD // Synthetic private diagnostic" : ""
        selectedTextDraftHandoff: fixture.routesEnabled ? fixture.recordHandoff : null
        onInstrumentRequested: function(mode) { fixture.instruments++; fixture.selectedInstrument=mode }
    }
}
