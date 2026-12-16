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
    property var material: ({base:"#301C3A", edge:"#584363", highlight:"#907B9D", recess:"#0B0610"})
    property color screenColor: "#0B0410"
    property int outerBottomInset: 12
    readonly property int deckInset: compactLayout ? 4 : 6
    // Report actual allocated rail heights to the outer, edge-to-edge housing.
    readonly property real topDeckHeight: navigationDeck.y + navigationDeck.height
    readonly property real bottomDeckTop: actionDeck.y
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
    // Actual shared CRT hardware key; scale its fixed 84x62 face uniformly.
    // The layout wrapper permits a wider engraved tab without stretching the key.
    component HardwareKey: Item {
        id: key
        property string label: ""
        property string accessibleLabel: label
        property color accentColor: Colors.cyan
        property bool available: false
        property bool selected: false
        property bool wide: false
        signal triggered()
        readonly property real keyScale: root.narrowLayout ? 0.40 : root.compactLayout ? 0.46 : 0.54
        implicitWidth: Math.ceil(84 * keyScale)
        implicitHeight: Math.ceil(62 * keyScale)
        Layout.preferredWidth: implicitWidth
        Layout.minimumWidth: implicitWidth
        Layout.maximumWidth: wide ? Infinity : implicitWidth
        Layout.preferredHeight: implicitHeight
        Layout.minimumHeight: implicitHeight
        Layout.maximumHeight: implicitHeight
        DeckButton {
            anchors.centerIn: parent
            uiScale: key.keyScale
            width: implicitWidth
            height: implicitHeight
            available: key.available
            opacity: key.available ? 1 : 0.78
            accessibleLabel: key.accessibleLabel
            plastic: key.selected ? "#59405F" : root.material.base
            plasticEdge: key.selected ? Colors.magenta : root.material.edge
            plasticHighlight: root.material.highlight
            artwork: [
                GohuText {
                    visible: !key.wide
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -1
                    text: key.label
                    color: root.material.recess
                    font.pixelSize: 29
                },
                GohuText {
                    visible: !key.wide
                    anchors.centerIn: parent
                    text: key.label
                    color: key.selected ? Colors.yellow : key.accentColor
                    opacity: key.available ? 0.94 : 0.68
                    font.pixelSize: 29
                },
                ShelfEngravedText {
                    visible: key.wide
                    anchors.fill: parent
                    anchors.leftMargin: 2
                    anchors.rightMargin: 2
                    text: key.label
                    ink: key.selected ? Colors.yellow : key.accentColor
                    recess: root.material.recess
                    highlight: root.material.highlight
                    opacity: key.available ? 0.94 : 0.68
                    alignment: Text.AlignHCenter
                    pixelSize: 11
                }
            ]
            onTriggered: key.triggered()
        }
    }
    component EngravedStatus: Item {
        id: legend
        property string text: ""
        property int alignment: Text.AlignRight
        readonly property int fittedPixelSize: largerLegend.advanceWidth <= width ? 12 : 10
        readonly property bool fittedBold: compactLegend.advanceWidth <= width
        implicitHeight: 15
        Layout.minimumWidth: 0
        TextMetrics {
            id: largerLegend
            text: legend.text
            font.family: "GohuFont 11 Nerd Font Mono"
            font.pixelSize: 12
            font.bold: true
        }
        TextMetrics {
            id: compactLegend
            text: legend.text
            font.family: largerLegend.font.family
            font.pixelSize: 10
            font.bold: true
        }
        // No illuminated ink: the offset material lip shapes the recess.
        GohuText {
            anchors.fill: parent
            anchors.topMargin: 1
            text: legend.text
            textFormat: Text.PlainText
            color: root.material.highlight
            opacity: 0.70
            font.pixelSize: legend.fittedPixelSize
            font.bold: legend.fittedBold
            horizontalAlignment: legend.alignment
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        GohuText {
            anchors.fill: parent
            text: legend.text
            textFormat: Text.PlainText
            color: root.material.recess
            font.pixelSize: legend.fittedPixelSize
            font.bold: legend.fittedBold
            horizontalAlignment: legend.alignment
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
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
            ColumnLayout {
                id: navigationColumn
                anchors.fill: parent
                anchors.margins: root.deckInset
                spacing: 4
                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.compactLayout ? 3 : 5
                    HardwareKey { label: "←"; accentColor: Colors.red; accessibleLabel: "Back (not connected)" }
                    HardwareKey { label: "→"; accentColor: Colors.green; accessibleLabel: "Forward (not connected)" }
                    HardwareKey { label: "↑"; accentColor: Colors.yellow; accessibleLabel: "Parent (not connected)" }
                    // Passive single-line address display. Search donor is not yet confirmed.
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.ceil(62 * (root.narrowLayout ? 0.40 : root.compactLayout ? 0.46 : 0.54))
                        Layout.minimumWidth: 0
                        color: root.screenColor
                        border.color: root.material.edge
                        border.width: 1
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 1
                            height: 2
                            color: root.material.recess
                        }
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 1
                            height: 1
                            color: root.material.highlight
                        }
                        GohuText {
                            anchors.fill: parent
                            anchors.margins: 6
                            text: "HOME / Documents /"
                            color: Colors.magenta
                            font.pixelSize: 11
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                        }
                    }
                    HardwareKey { label: "\uf002"; accentColor: Colors.cyan; accessibleLabel: "Search (not connected)" }
                }

                // Compact mode exposes every pane without squeezing three columns.
                RowLayout {
                    visible: root.compactLayout
                    Layout.fillWidth: true
                    spacing: 4
                    Repeater {
                        model: [{key:"places", label:"PLACES"}, {key:"explorer", label:"FILES"}, {key:"details", label:"DETAILS"}]
                        delegate: HardwareKey {
                            required property var modelData
                            label: modelData.label
                            wide: true
                            accentColor: modelData.key === "details" ? Colors.magenta : Colors.cyan
                            available: true
                            selected: root.compactPane === modelData.key
                            onTriggered: root.compactPane = modelData.key
                        }
                    }
                    Item { Layout.fillWidth: true; Layout.minimumWidth: 0 }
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
                fillColor: root.screenColor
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
                fillColor: root.screenColor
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
                            idleFillColor: root.screenColor
                            label: "\uf03a"; accentColor: Colors.yellow
                            available: true
                            selected: !root.gridMode
                            Accessible.name: "Preview list view"
                            onLeftClicked: root.gridMode = false
                        }
                        Tool {
                            idleFillColor: root.screenColor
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
                            idleFillColor: root.screenColor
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
                fillColor: root.screenColor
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
            Layout.preferredHeight: actionColumn.implicitHeight + 2 * root.deckInset + root.outerBottomInset
            ColumnLayout {
                id: actionColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: root.deckInset
                anchors.rightMargin: root.deckInset
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: root.outerBottomInset / 2
                height: implicitHeight
                spacing: 3
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    HardwareKey { label: "+"; accentColor: Colors.green; accessibleLabel: "Create (not connected)" }
                    HardwareKey { label: "\uf0c5"; accentColor: Colors.cyan; accessibleLabel: "Copy (not connected)" }
                    HardwareKey { label: "\uf0c4"; accentColor: Colors.yellow; accessibleLabel: "Cut (not connected)" }
                    HardwareKey { label: "\uf0ea"; accentColor: Colors.green; accessibleLabel: "Paste (not connected)" }
                    HardwareKey { label: "\uf040"; accentColor: Colors.yellow; accessibleLabel: "Rename (not connected)" }
                    EngravedStatus {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        visible: !root.narrowLayout
                        text: "PREVIEW // " + root.examples.length + " SAMPLE ITEMS"
                    }
                    HardwareKey { label: "\uf1f8"; accentColor: Colors.red; accessibleLabel: "Trash (not connected)" }
                    Item { visible: root.narrowLayout; Layout.fillWidth: true; Layout.minimumWidth: 0 }
                }
                EngravedStatus {
                    visible: root.narrowLayout
                    Layout.fillWidth: true
                    text: "PREVIEW // " + root.examples.length + " SAMPLE ITEMS"
                    alignment: Text.AlignLeft
                }
            }
        }
    }
}
