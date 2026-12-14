import QtQuick
import QtQuick.Layouts
import "../components"

// S2: isolated presentation fixture. No filesystem access or file operations.
// Preview records deliberately never leave this component.
Item {
    id: root
    objectName: "shelfExplorerLayout"
    property bool gridMode: true
    property int selectedIndex: -1
    // Use the actual managed body, not screen size or requested window mode.
    readonly property bool compactLayout: width < 620 || height < 380
    readonly property bool narrowLayout: width < 420
    readonly property bool shortLayout: height < 300
    property string compactPane: "explorer"
    readonly property int toolSize: narrowLayout ? 24 : compactLayout ? 26 : 30
    readonly property int toolHeight: compactLayout ? 24 : 28
    readonly property int paneInset: compactLayout ? 4 : 6
    readonly property var material: Colors.forestPlastic("post-apollo-black")
    readonly property int deckInset: compactLayout ? 4 : 6
    readonly property bool showPlaces: !compactLayout || compactPane === "places"
    readonly property bool showExplorer: !compactLayout || compactPane === "explorer"
    readonly property bool showDetails: !compactLayout || compactPane === "details"
    readonly property var examples: [
        {name:"Projects", kind:"Folder", glyph:"\uf07b", size:"—", tone:Colors.orange},
        {name:"Personal", kind:"Folder", glyph:"\uf07b", size:"—", tone:Colors.orange},
        {name:"Archive", kind:"Folder", glyph:"\uf07b", size:"—", tone:Colors.orange},
        {name:"Notes.md", kind:"Text file", glyph:"\uf15c", size:"4 KiB", tone:Colors.cyan},
        {name:"Design.svg", kind:"Vector image", glyph:"\uf03e", size:"24 KiB", tone:Colors.magenta},
        {name:"Data.csv", kind:"Table", glyph:"\uf0ce", size:"8 KiB", tone:Colors.green}
    ]
    readonly property var selectedEntry: selectedIndex >= 0 && selectedIndex < examples.length
        ? examples[selectedIndex] : null

    component Tool: ActionButton {
        implicitWidth: root.toolSize
        implicitHeight: root.toolHeight
        Layout.preferredWidth: implicitWidth
        Layout.preferredHeight: implicitHeight
        Layout.minimumWidth: implicitWidth
        Layout.maximumWidth: implicitWidth
        Layout.minimumHeight: implicitHeight
        Layout.maximumHeight: implicitHeight
        contentPadding: 2
        labelPixelSize: 15
        acceptedButtons: Qt.LeftButton
        normalFace: true
        idleFillColor: root.material.base
        contentGlowEnabled: false
        softGlowEnabled: false
        wideGlowEnabled: false
        available: false
        Accessible.name: label
    }
    component Heading: GohuText {
        color: Colors.magenta
        font.pixelSize: 12
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: root.compactLayout ? 4 : 6

        Item {
            id: navigationDeck
            Layout.fillWidth: true
            Layout.preferredHeight: navigationColumn.implicitHeight + 2 * root.deckInset
            PlasticTopDeck {
                anchors.fill: parent
                plastic: root.material.base
                plasticEdge: root.material.edge
                plasticHighlight: root.material.highlight
                recessShadow: root.material.recess
                recessInset: 2
                railX: navigationColumn.x
                railY: navigationColumn.y
                railWidth: navigationColumn.width
                railHeight: navigationColumn.height
            }
            ColumnLayout {
                id: navigationColumn
                anchors.fill: parent
                anchors.margins: root.deckInset
                spacing: 4
                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.compactLayout ? 3 : 5
                    Tool { label: "←"; accentColor: Colors.red; Accessible.name: "Back (not connected)" }
                    Tool { label: "→"; accentColor: Colors.green; Accessible.name: "Forward (not connected)" }
                    Tool { label: "↑"; accentColor: Colors.yellow; Accessible.name: "Parent (not connected)" }
                    // Shared recessed prompt/search surface, read-only for this fixture.
                    PromptComposerField {
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.toolHeight
                        Layout.minimumWidth: 0
                        promptSurfaceColor: root.material.base
                        promptRecessColor: root.material.recess
                        recessedDisplay: true
                        leftInset: 7
                        rightInset: 7
                        verticalInset: 4
                        viewport.fontPixelSize: 11
                        editor.wrapMode: TextEdit.NoWrap
                        editor.verticalAlignment: TextEdit.AlignVCenter
                        enabled: false
                        editor.readOnly: true
                        text: "HOME / Documents /"
                        accessibleName: "Preview directory path"
                    }
                    Tool { label: "\uf002"; accentColor: Colors.cyan; Accessible.name: "Search (not connected)" }
                }

                // Compact mode exposes every pane without squeezing three columns.
                RowLayout {
                    visible: root.compactLayout
                    Layout.fillWidth: true
                    spacing: 4
                    Repeater {
                        model: [{key:"places", label:"PLACES"}, {key:"explorer", label:"FILES"}, {key:"details", label:"DETAILS"}]
                        delegate: Tool {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.maximumWidth: Infinity
                            Layout.preferredWidth: 1
                            label: modelData.label
                            labelPixelSize: 10
                            accentColor: modelData.key === "details" ? Colors.magenta : Colors.cyan
                            available: true
                            selected: root.compactPane === modelData.key
                            onLeftClicked: root.compactPane = modelData.key
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 0
            spacing: root.compactLayout ? 4 : 6

            SectionFrame {
                id: places
                visible: root.showPlaces
                Layout.fillWidth: root.compactLayout
                Layout.preferredWidth: root.compactLayout ? 1 : Math.min(180, Math.max(96, root.width * 0.23))
                Layout.minimumWidth: 0
                Layout.fillHeight: true
                Layout.minimumHeight: 0
                borderColor: Colors.cyan
                borderWidth: 1
                inset: root.paneInset
                clipContent: true
                ColumnLayout {
                    anchors.fill: parent
                    spacing: 4
                    Heading { Layout.fillWidth: true; text: "PLACES //" }
                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Colors.cyan }
                    ListView {
                        id: placeList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 0
                        clip: true
                        model: ["Home","Desktop","Documents","Downloads","Pictures","Music","Videos","Trash"]
                        delegate: Item {
                            required property string modelData
                            width: placeList.width
                            height: root.compactLayout ? 21 : 24
                            GohuText {
                                anchors.fill: parent
                                anchors.leftMargin: 2
                                text: "\uf07b  " + modelData
                                color: modelData === "Documents" ? Colors.orange : Colors.white
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }
                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Colors.cyan }
                    Heading { Layout.fillWidth: true; text: "DEVICES //" }
                    GohuText {
                        Layout.fillWidth: true
                        text: "\uf0a0  Local disk"
                        color: Colors.blue
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }
            }

            SectionFrame {
                id: explorer
                visible: root.showExplorer
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.fillHeight: true
                Layout.minimumHeight: 0
                borderColor: Colors.blue
                borderWidth: 1
                inset: root.paneInset
                clipContent: true

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 5
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Heading { Layout.fillWidth: true; Layout.minimumWidth: 0; text: "DOCUMENTS //" }
                        Tool {
                            label: "\uf03a"; accentColor: Colors.yellow
                            available: true
                            selected: !root.gridMode
                            Accessible.name: "Preview list view"
                            onLeftClicked: root.gridMode = false
                        }
                        Tool {
                            label: "\uf00a"; accentColor: Colors.cyan
                            available: true
                            selected: root.gridMode
                            Accessible.name: "Preview grid view"
                            onLeftClicked: root.gridMode = true
                        }
                    }
                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Colors.cyan }
                    GridView {
                        id: files
                        objectName: "shelfPreviewEntries"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 0
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.examples
                        cellWidth: root.gridMode ? width / Math.max(1, Math.floor(width / (root.compactLayout ? 74 : 82))) : width
                        cellHeight: root.gridMode ? (root.compactLayout ? 62 : 76) : (root.compactLayout ? 24 : 27)
                        currentIndex: root.selectedIndex
                        interactive: true
                        delegate: ActionButton {
                            id: entryButton
                            required property int index
                            required property var modelData
                            width: Math.max(0, files.cellWidth - 3)
                            height: files.cellHeight - 3
                            normalFace: true
                            accentColor: modelData.tone
                            selected: root.selectedIndex === index
                            contentGlowEnabled: false
                            softGlowEnabled: false
                            wideGlowEnabled: false
                            acceptedButtons: Qt.LeftButton
                            Accessible.name: "Preview " + modelData.name
                            onLeftClicked: root.selectedIndex = index
                            GohuText {
                                x: root.gridMode ? 0 : 5
                                y: root.gridMode ? 6 : 0
                                width: root.gridMode ? parent.width : 22
                                height: root.gridMode ? (root.compactLayout ? 29 : 38) : parent.height
                                text: modelData.glyph
                                color: entryButton.pressed ? Colors.black : modelData.tone
                                font.pixelSize: root.gridMode ? (root.compactLayout ? 23 : 28) : 16
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            GohuText {
                                x: root.gridMode ? 3 : 32
                                y: root.gridMode ? (root.compactLayout ? 35 : 45) : 0
                                width: Math.max(0, parent.width - x - 3)
                                height: root.gridMode ? (root.compactLayout ? 19 : 22) : parent.height
                                text: modelData.name
                                color: root.selectedIndex === index ? Colors.black : Colors.white
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                horizontalAlignment: root.gridMode ? Text.AlignHCenter : Text.AlignLeft
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }
                }
            }

            SectionFrame {
                id: details
                visible: root.showDetails
                Layout.fillWidth: root.compactLayout
                Layout.preferredWidth: root.compactLayout ? 1 : Math.min(220, Math.max(100, root.width * 0.25))
                Layout.minimumWidth: 0
                Layout.fillHeight: true
                Layout.minimumHeight: 0
                borderColor: Colors.magenta
                borderWidth: 1
                inset: root.paneInset
                clipContent: true
                Flickable {
                    id: detailScroll
                    anchors.fill: parent
                    clip: true
                    contentWidth: width
                    contentHeight: detailColumn.implicitHeight
                    flickableDirection: Flickable.VerticalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    ColumnLayout {
                        id: detailColumn
                        width: detailScroll.width
                        spacing: root.compactLayout ? 3 : 5
                        Heading { Layout.fillWidth: true; text: "DETAILS //" }
                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Colors.cyan }
                        GohuText {
                            visible: !root.shortLayout
                            Layout.fillWidth: true
                            Layout.preferredHeight: root.compactLayout ? 38 : 52
                            text: root.selectedEntry ? root.selectedEntry.glyph : "\uf15b"
                            color: root.selectedEntry ? root.selectedEntry.tone : Colors.blue
                            font.pixelSize: 35
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        GohuText {
                            Layout.fillWidth: true
                            text: root.selectedEntry ? root.selectedEntry.name : "Select a sample"
                            color: Colors.white
                            font.pixelSize: 11
                            wrapMode: Text.WrapAnywhere
                        }
                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Colors.cyan }
                        Repeater {
                            model: [{label:"TYPE", value:root.selectedEntry ? root.selectedEntry.kind : "—"},
                                    {label:"SIZE", value:root.selectedEntry ? root.selectedEntry.size : "—"},
                                    {label:"PERMISSIONS", value:"Not inspected"}]
                            delegate: ColumnLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 2
                                GohuText { Layout.fillWidth: true; text: modelData.label; color: Colors.orange; font.pixelSize: 10; elide: Text.ElideRight }
                                GohuText { Layout.fillWidth: true; text: modelData.value; color: Colors.white; font.pixelSize: 11; wrapMode: Text.WrapAnywhere }
                            }
                        }
                    }
                }
            }
        }

        Item {
            id: actionDeck
            Layout.fillWidth: true
            Layout.preferredHeight: actionColumn.implicitHeight + 2 * root.deckInset
            PlasticTopDeck {
                anchors.fill: parent
                plastic: root.material.base
                plasticEdge: root.material.edge
                plasticHighlight: root.material.highlight
                recessShadow: root.material.recess
                recessInset: 2
                railX: actionColumn.x
                railY: actionColumn.y
                railWidth: actionColumn.width
                railHeight: actionColumn.height
            }
            ColumnLayout {
                id: actionColumn
                anchors.fill: parent
                anchors.margins: root.deckInset
                spacing: 3
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Tool { label: "+"; accentColor: Colors.green; Accessible.name: "Create (not connected)" }
                    Tool { label: "\uf0c5"; accentColor: Colors.cyan; Accessible.name: "Copy (not connected)" }
                    Tool { label: "\uf0c4"; accentColor: Colors.yellow; Accessible.name: "Cut (not connected)" }
                    Tool { label: "\uf0ea"; accentColor: Colors.green; Accessible.name: "Paste (not connected)" }
                    Tool { label: "\uf040"; accentColor: Colors.yellow; Accessible.name: "Rename (not connected)" }
                    GohuText {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        visible: !root.narrowLayout
                        text: "PREVIEW // " + root.examples.length + " SAMPLE ITEMS"
                        color: Colors.yellow
                        font.pixelSize: 10
                        horizontalAlignment: Text.AlignRight
                        elide: Text.ElideRight
                    }
                    Tool { label: "\uf1f8"; accentColor: Colors.red; Accessible.name: "Trash (not connected)" }
                    Item { visible: root.narrowLayout; Layout.fillWidth: true; Layout.minimumWidth: 0 }
                }
                GohuText {
                    visible: root.narrowLayout
                    Layout.fillWidth: true
                    text: "PREVIEW // " + root.examples.length + " SAMPLE ITEMS"
                    color: Colors.yellow
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }
            }
        }
    }
}
