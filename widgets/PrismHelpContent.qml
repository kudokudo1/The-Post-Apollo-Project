import QtQuick
import "../components"
import "../services/prism/PrismAtlas.js" as PrismAtlas

// Shared help body. A future compact Prism or App Control help host may use
// this same component and catalog, without importing a second PanelWindow.
Item {
    id: help
    property var documentSelectionOwner: null
    readonly property bool soulDocumentSelectable: page === "soul" && !soulLibraryOpen && !soulReader.tesseractOpen
    property string page: "syntagma"
    property bool soulLibraryOpen: false
    readonly property bool knowledgeBusy: rulesLibrary.busy || soulLibrary.busy
    function openKnowledgeReference(value,rules) {
        if(knowledgeBusy || page!==(rules?"syntagma":"soul")) return false;
        if(!rules) soulLibraryOpen=true;
        return (rules?rulesLibrary:soulLibrary).acceptReference(value);
    }
    onPageChanged: soulLibraryOpen = false
    function closeDescendant() {
        if (page === "soul" && soulLibraryOpen) {
            soulLibraryOpen = false;
            return true;
        }
        return page === "soul" && soulReader.closeDescendant();
    }
    property color structuralColor: Colors.white
    // This component owns only static Atlas guide prose. The existing
    // router remains the destination owner; no reader content, widget
    // geometry, or control label is admitted here.
    component AtlasGuideText: SelectableGohuText {
        textFormat: text.indexOf("<") >= 0 ? Text.AutoText : Text.PlainText
        selectedTextDraftHandoff: typeof SelectedTextDraftRouter.notesDestination === "function"
            && typeof SelectedTextDraftRouter.cherryDestination === "function"
            ? function(destination, text) { return SelectedTextDraftRouter.request(destination, text); }
            : null
    }
    readonly property var atlasZones: PrismAtlas.mapZones()
    readonly property var guideEntries: PrismAtlas.guideEntries()
    property bool showLocations: false
    property bool showWidgets: false
    property var widgetRegistry: null
    property string guideKey: ""
    property var guideHistory: []
    readonly property var selectedGuide: PrismAtlas.guideFor(guideKey)

    function openGuide(key) {
        if (!PrismAtlas.guideFor(key) || key === guideKey) return;
        guideHistory = guideHistory.concat([guideKey]);
        guideKey = key;
        showLocations = false;
        showWidgets = false;
        atlas.contentY = 0;
    }
    function backGuide() {
        if (!guideHistory.length) {
            guideKey = "";
        } else {
            guideKey = guideHistory[guideHistory.length - 1];
            guideHistory = guideHistory.slice(0,-1);
        }
        atlas.contentY = 0;
    }
    function openIndex(locations) {
        guideKey = "";
        guideHistory = [];
        showLocations = locations;
        showWidgets = false;
        atlas.contentY = 0;
    }

    function openWidgets() {
        guideKey = "";
        guideHistory = [];
        showLocations = false;
        showWidgets = true;
        atlas.contentY = 0;
    }

    PrismKnowledgeReader {
        id: rulesLibrary
        anchors.fill: parent
        anchors.margins: 14
        rules: true
        visible: help.page === "syntagma"
    }

    PrismSoulReader {
        id: soulReader
        documentSelectionOwner: help.documentSelectionOwner
        anchors.fill: parent
        anchors.margins: 14
        visible: help.page === "soul" && !help.soulLibraryOpen
        onKnowledgeRequested: help.soulLibraryOpen = true
    }

    PrismKnowledgeReader {
        id: soulLibrary
        anchors.fill: parent
        anchors.margins: 14
        visible: help.page === "soul" && help.soulLibraryOpen
        onBackRequested: help.soulLibraryOpen = false
    }

    Flickable {
        id: atlas
        objectName: "prismAtlas"
        anchors.fill: parent
        anchors.margins: 14
        visible: help.page === "atlas"
        clip: true
        contentWidth: width
        contentHeight: atlasColumn.implicitHeight
        flickableDirection: Flickable.VerticalFlick

        Column {
            id: atlasColumn
            width: atlas.width
            spacing: 10

            AtlasGuideText {
                width: parent.width
                text: "ATLAS // POST APOLLO"
                font.pixelSize: 15
                font.bold: true
                color: help.structuralColor
                elide: Text.ElideRight
            }

            Row {
                id: atlasNavigation
                width: parent.width
                height: 32
                spacing: 6
                ModeButton {
                    width: Math.max(0, (atlasNavigation.width - 12) / 3)
                    height: atlasNavigation.height
                    textOnly: true
                    labelText: "GUIDE"
                    selected: !help.showLocations && !help.showWidgets
                    onTriggered: help.openIndex(false)
                }
                ModeButton {
                    width: Math.max(0, (atlasNavigation.width - 12) / 3)
                    height: atlasNavigation.height
                    textOnly: true
                    labelText: "LOCATIONS"
                    selected: help.showLocations
                    onTriggered: help.openIndex(true)
                }
                ModeButton {
                    width: Math.max(0, (atlasNavigation.width - 12) / 3)
                    height: atlasNavigation.height
                    textOnly: true
                    labelText: "WIDGETS"
                    selected: help.showWidgets
                    onTriggered: help.openWidgets()
                }
            }

            Column {
                id: guideIndex
                width: parent.width
                visible: !help.showLocations && !help.showWidgets && !help.selectedGuide
                spacing: 10
                AtlasGuideText {
                    width: parent.width
                    text: "WHAT DO YOU WANT TO UNDERSTAND?"
                    font.pixelSize: 11
                    color: help.structuralColor
                    wrapMode: Text.WordWrap
                }
                Repeater {
                    model: help.guideEntries
                    delegate: Column {
                        id: guideRow
                        required property var modelData
                        width: guideIndex.width
                        spacing: 4
                        ActionButton {
                            width: parent.width
                            height: 30
                            label: guideRow.modelData.title
                            acceptedButtons: Qt.LeftButton
                            Accessible.name: "Read about " + guideRow.modelData.title
                            onLeftClicked: help.openGuide(guideRow.modelData.key)
                        }
                        AtlasGuideText {
                            width: parent.width
                            text: guideRow.modelData.purpose
                            color: help.structuralColor
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }

            Column {
                id: guideDetail
                width: parent.width
                visible: !help.showLocations && !help.showWidgets && !!help.selectedGuide
                spacing: 12

                BackDaggerButton {
                    width: parent.width
                    height: 30
                    objectName: "prismAtlasBack"
                    Accessible.name: "Back to Atlas"
                    onBackRequested: help.backGuide()
                }
                AtlasGuideText {
                    width: parent.width
                    text: help.selectedGuide ? help.selectedGuide.title : ""
                    color: help.structuralColor
                    font.bold: true
                    font.pixelSize: 15
                    wrapMode: Text.Wrap
                }
                AtlasGuideText {
                    width: parent.width
                    text: help.selectedGuide ? help.selectedGuide.purpose : ""
                    color: Colors.cyan
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                }
                Rectangle {
                    width: parent.width
                    height: 1
                    color: help.structuralColor
                    PrismBorderGlow { anchors.fill: parent; divider: true }
                }
                AtlasGuideText {
                    width: parent.width
                    text: "HOW TO GET THERE"
                    color: Colors.orange
                    font.pixelSize: 11
                }
                AtlasGuideText {
                    width: parent.width
                    text: help.selectedGuide ? help.selectedGuide.path : ""
                    color: help.structuralColor
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                }
                AtlasGuideText {
                    width: parent.width
                    text: help.selectedGuide ? help.selectedGuide.detail : ""
                    color: help.structuralColor
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                }
                AtlasGuideText {
                    width: parent.width
                    visible: !!help.selectedGuide && help.selectedGuide.related.length > 0
                    text: "CONNECTED FEATURES"
                    color: Colors.orange
                    font.pixelSize: 11
                }
                Repeater {
                    model: help.selectedGuide ? help.selectedGuide.related : []
                    delegate: ActionButton {
                        required property string modelData
                        width: guideDetail.width
                        height: 32
                        label: PrismAtlas.guideFor(modelData).title
                        acceptedButtons: Qt.LeftButton
                        onLeftClicked: help.openGuide(modelData)
                    }
                }
            }

            PrismWidgetAtlas {
                width: parent.width
                visible: help.showWidgets
                rows: help.showWidgets && help.widgetRegistry ? help.widgetRegistry.rows : []
                structuralColor: help.structuralColor
            }
            // A miniature desktop: top left/center/right above the workspace,
            // bottom left/center/right below it. No live launcher or status.
            Rectangle {
                id: desktop
                visible: help.showLocations
                width: parent.width
                height: mapLayout.implicitHeight + 20
                color: Colors.black
                border.width: 1
                border.color: help.structuralColor
                PrismBorderGlow { anchors.fill: parent }

                Column {
                    id: mapLayout
                    x: 10
                    y: 10
                    width: Math.max(0, desktop.width - 20)
                    spacing: 8

                    Row {
                        id: topZones
                        width: mapLayout.width
                        spacing: 5
                        Repeater {
                            model: help.atlasZones.slice(0, 3)
                            delegate: zoneTile
                        }
                    }
                    Item {
                        width: parent.width
                        height: 62
                        AtlasGuideText {
                            anchors.centerIn: parent
                            text: "WORKSPACE"
                            color: Colors.cyan
                            opacity: 0.65
                            font.pixelSize: 11
                        }
                    }
                    Row {
                        id: bottomZones
                        width: mapLayout.width
                        spacing: 5
                        Repeater {
                            model: help.atlasZones.slice(3, 6)
                            delegate: zoneTile
                        }
                    }
                }
            }
            AtlasGuideText {
                width: parent.width
                visible: help.showLocations
                text: "Select a location to read its feature guide. Atlas never opens or controls the live module."
                color: help.structuralColor
                font.pixelSize: 10
                wrapMode: Text.WordWrap
            }
        }
    }

    Component {
        id: zoneTile
        Rectangle {
            id: tile
            required property var modelData
            width: Math.max(0, (mapLayout.width - 10) / 3)
            height: (modelData.id.indexOf("top-") === 0 ? 10 : 2) * 26 + 38
            color: Colors.dark
            border.width: 1
            border.color: help.structuralColor
            PrismBorderGlow { anchors.fill: parent; strength: 0.65 }

            Column {
                x: 5
                y: 6
                width: Math.max(0, tile.width - 10)
                spacing: 3
                AtlasGuideText {
                    width: parent.width
                    height: 23
                    text: tile.modelData.label
                    color: help.structuralColor
                    font.pixelSize: 10
                    font.bold: true
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                }
                Repeater {
                    model: tile.modelData.entries
                    delegate: ActionButton {
                        required property var modelData
                        width: parent.width
                        height: 23
                        label: modelData.name
                        labelPixelSize: 9
                        labelMinimumPixelSize: 8
                        labelFontSizeMode: Text.HorizontalFit
                        contentPadding: 2
                        acceptedButtons: Qt.LeftButton
                        Accessible.name: "Read about " + modelData.name
                        onLeftClicked: help.openGuide(modelData.mount)
                    }
                }
            }
        }
    }
}
