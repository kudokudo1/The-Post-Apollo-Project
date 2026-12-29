import QtQuick
import QtQuick.Window
import "../../widgets"
import "../../components"
Window {
    id: fixture
    width: 930; height: 400; visible: true
    color: Colors.black
    property string page: "overview"
    property bool shown: true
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
    ProjectorLanding {
        objectName: "actualLanding"
        x: 15; y: 50; width: 420; height: 310
        visible: fixture.shown
        page: fixture.page
        structuralColor: Colors.orange
    }
    // Exact legacy landing Column, independent pixel comparison.
    Column {
        id: landing
        x: 485; y: 50; width: 420; height: 310
        property string page: fixture.page
        property color structuralColor: Colors.orange
        visible: fixture.shown
        spacing: 12
        GohuText {
            width: parent.width
            text: landing.page === "overview" ? "PROJECTOR // SYSTEM OVERVIEW"
                : landing.page === "hologram" ? "HOLOGRAM // PRESENTATION LAYER"
                : "LIGHT // SEMANTIC ROUTING"
            color: landing.structuralColor
            font.pixelSize: 14
            font.bold: true
            wrapMode: Text.Wrap
        }
        Rectangle { width: parent.width; height: 1; color: landing.structuralColor }
        GohuText {
            width: parent.width
            text: landing.page === "overview"
                ? "PROJECTOR coordinates the system-wide presentation layers: HOLOGRAM, LIGHT, TESSERACT and PRISM. Each keeps its own responsibility and existing owner."
                : landing.page === "hologram"
                    ? "HOLOGRAM // MATERIALS, COLOR TREATMENT AND PRESENTATION PROFILES. The owner controls are not mounted here yet."
                    : "LIGHT // SEMANTIC COLOR AND TEXT PRESENTATION. Contextual routing and shared formatter integration are not mounted here yet."
            color: Colors.white
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }
        GohuText {
            width: parent.width
            text: landing.page === "overview"
                ? "TESSERACT // SIZE AND SPATIAL MANAGEMENT IS AVAILABLE IN THE HEADER CONTROL.\nPRISM // COLOR LANGUAGE AND CONTEXTUAL HELP LIVES IN THE PRISM SECTION."
                : "NOT CONNECTED // NO BACKEND OR GLOBAL SETTING IS CHANGED BY THIS PAGE."
            color: Colors.cyan
            font.pixelSize: 10
            wrapMode: Text.WordWrap
        }
    }
}
