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
        width: 30
        height: 28
        contentPadding: 2
        labelPixelSize: 15
        acceptedButtons: Qt.LeftButton
        normalFace: true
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
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 5
            Tool { label: "←"; accentColor: Colors.red; Accessible.name: "Back (not connected)" }
            Tool { label: "→"; accentColor: Colors.green; Accessible.name: "Forward (not connected)" }
            Tool { label: "↑"; accentColor: Colors.yellow; Accessible.name: "Parent (not connected)" }
            SectionFrame {
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                Layout.minimumWidth: 0
                borderColor: Colors.blue
                borderWidth: 1
                inset: 5
                GohuText {
                    anchors.fill: parent
                    text: "HOME / Documents /"
                    color: Colors.white
                    font.pixelSize: 11
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                }
            }
            Tool { label: "\uf002"; accentColor: Colors.cyan; Accessible.name: "Search (not connected)" }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            SectionFrame {
                id: places
                Layout.preferredWidth: Math.min(180, Math.max(96, root.width * 0.23))
                Layout.minimumWidth: 0
                Layout.fillHeight: true
                borderColor: Colors.cyan
                borderWidth: 1
                inset: 6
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
                        clip: true
                        model: ["Home","Desktop","Documents","Downloads","Pictures","Music","Videos","Trash"]
                        delegate: Item {
                            required property string modelData
                            width: placeList.width
                            height: 24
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
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.fillHeight: true
                borderColor: Colors.blue
                borderWidth: 1
                inset: 6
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
                        clip: true
                        model: root.examples
                        cellWidth: root.gridMode ? width / Math.max(1, Math.floor(width / 82)) : width
                        cellHeight: root.gridMode ? 76 : 27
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
                                height: root.gridMode ? 38 : parent.height
                                text: modelData.glyph
                                color: entryButton.pressed ? Colors.black : modelData.tone
                                font.pixelSize: root.gridMode ? 28 : 16
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            GohuText {
                                x: root.gridMode ? 3 : 32
                                y: root.gridMode ? 45 : 0
                                width: Math.max(0, parent.width - x - 3)
                                height: root.gridMode ? 22 : parent.height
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
                Layout.preferredWidth: Math.min(220, Math.max(100, root.width * 0.25))
                Layout.minimumWidth: 0
                Layout.fillHeight: true
                borderColor: Colors.magenta
                borderWidth: 1
                inset: 6
                clipContent: true
                ColumnLayout {
                    anchors.fill: parent
                    spacing: 5
                    Heading { Layout.fillWidth: true; text: "DETAILS //" }
                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Colors.cyan }
                    GohuText {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 52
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
                    Item { Layout.fillHeight: true }
                }
            }
        }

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
                text: "PREVIEW // " + root.examples.length + " SAMPLE ITEMS"
                color: Colors.yellow
                font.pixelSize: 10
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideRight
            }
            Tool { label: "\uf1f8"; accentColor: Colors.red; Accessible.name: "Trash (not connected)" }
        }
    }
}
