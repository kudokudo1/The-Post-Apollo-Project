import QtQuick
import "../components"

// Landing prose owned by Projector; host keeps navigation and geometry.
Column {
    id: landing
    property string page: "overview"
    property color structuralColor: Colors.white
    spacing: 12
    // Only static explanation text is admitted: no Projector control,
    // placement, theme, effect, or external data authority belongs here.
    component LandingText: SelectableGohuText {
        textFormat: text.indexOf("<") >= 0 ? Text.AutoText : Text.PlainText
        selectedTextDraftHandoff: typeof SelectedTextDraftRouter.notesDestination === "function"
            && typeof SelectedTextDraftRouter.cherryDestination === "function"
            ? function(destination, text) { return SelectedTextDraftRouter.request(destination, text); }
            : null
    }
    LandingText {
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
    LandingText {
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
    LandingText {
        width: parent.width
        text: landing.page === "overview"
            ? "TESSERACT // SIZE AND SPATIAL MANAGEMENT IS AVAILABLE IN THE HEADER CONTROL.\nPRISM // COLOR LANGUAGE AND CONTEXTUAL HELP LIVES IN THE PRISM SECTION."
            : "NOT CONNECTED // NO BACKEND OR GLOBAL SETTING IS CHANGED BY THIS PAGE."
        color: Colors.cyan
        font.pixelSize: 10
        wrapMode: Text.WordWrap
    }
}
