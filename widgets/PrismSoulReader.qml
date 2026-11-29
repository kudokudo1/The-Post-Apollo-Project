import QtQuick
import "../components"
import "../services/prism/SoulOrigins.js" as Origins

// Read-only commentary in the existing Prism surface; no second window.
Item {
    id: reader
    objectName: "prismSoulReader"
    readonly property var entry: Origins.orange()
    property bool expanded: false
    property string chapterId: "favorites"
    readonly property var currentChapter: Origins.chapter(entry, chapterId)
    readonly property real railWidth: Math.min(112, Math.max(0, Math.floor((width - 6) * 0.34)))

    function resetReading() {
        reading.flickable.cancelFlick();
        reading.flickable.contentY = 0;
    }
    function selectChapter(id) {
        if (!Origins.chapter(entry, id) || id === chapterId) return;
        chapterId = id;
        resetReading();
    }
    function showOrigins(value) {
        if (expanded === value) return;
        expanded = value;
        resetReading();
    }

    Row {
        id: heading
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 34
        spacing: 6
        Image {
            width: 28
            height: 28
            anchors.verticalCenter: parent.verticalCenter
            source: "../assets/prism/soul-kudo-compact.svg"
            fillMode: Image.PreserveAspectFit
        }
        GohuText {
            width: Math.max(0, heading.width - 34)
            height: heading.height
            text: "SOUL // ORANGE"
            color: Colors.orange
            font.bold: true
            font.pixelSize: 15
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
    }
    Rectangle {
        id: divider
        anchors.top: heading.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: 1
        color: Colors.cyan
        PrismBorderGlow { anchors.fill: parent; divider: true }
    }
    ActionButton {
        id: toggle
        objectName: "prismSoulOriginsToggle"
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: 34
        label: reader.expanded ? "BACK // EXCERPT" : "EXPLORE THE ORIGIN"
        labelPixelSize: 11
        accentColor: Colors.orange
        acceptedButtons: Qt.LeftButton
        activeFocusOnTab: visible && enabled
        keyboardSelected: activeFocus
        Accessible.name: label
        onLeftClicked: reader.showOrigins(!reader.expanded)
        Keys.onReturnPressed: reader.showOrigins(!reader.expanded)
        Keys.onSpacePressed: reader.showOrigins(!reader.expanded)
    }
    GohuText {
        id: status
        anchors.bottom: toggle.top
        anchors.bottomMargin: 6
        anchors.left: parent.left
        anchors.right: parent.right
        text: "CREATOR COMMENTARY // AUTHOR REVIEW"
        color: Colors.white
        font.pixelSize: 9
        elide: Text.ElideRight
    }

    Item {
        id: panes
        anchors.top: divider.bottom
        anchors.topMargin: 8
        anchors.bottom: status.top
        anchors.bottomMargin: 8
        anchors.left: parent.left
        anchors.right: parent.right

        // Only the rail itself may scroll on unusually short screens.
        NeonScrollPaneV2 {
            id: navigation
            objectName: "prismSoulChapterRail"
            visible: reader.expanded
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            width: reader.railWidth
            contentExtent: chapters.implicitHeight
            contentGutter: 16
            Column {
                id: chapters
                width: Math.max(0, navigation.width -
                    (navigation.contentExtent > navigation.height ? navigation.contentGutter : 0))
                spacing: 6
                Repeater {
                    model: reader.entry.chapters
                    delegate: ActionButton {
                        required property var modelData
                        width: chapters.width
                        height: 36
                        label: modelData.label
                        labelPixelSize: 10
                        labelFontSizeMode: Text.HorizontalFit
                        labelMinimumPixelSize: 9
                        contentPadding: 3
                        accentColor: Colors.orange
                        selected: reader.chapterId === modelData.id
                        acceptedButtons: Qt.LeftButton
                        activeFocusOnTab: reader.expanded && visible && enabled
                        keyboardSelected: activeFocus
                        Accessible.name: modelData.title
                        onLeftClicked: reader.selectChapter(modelData.id)
                        Keys.onReturnPressed: reader.selectChapter(modelData.id)
                        Keys.onSpacePressed: reader.selectChapter(modelData.id)
                    }
                }
            }
        }

        SectionFrame {
            id: readingFrame
            anchors.left: reader.expanded ? navigation.right : parent.left
            anchors.leftMargin: reader.expanded ? 6 : 0
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            fillColor: Colors.dark
            borderColor: Colors.cyan
            radius: 0
            inset: 8
            clipContent: true

            NeonScrollPaneV2 {
                id: reading
                objectName: "prismSoulReadingPane"
                anchors.fill: parent
                contentExtent: prose.implicitHeight
                contentGutter: 20
                activeFocusOnTab: true
                Keys.onUpPressed: reading.flickable.contentY = Math.max(0, reading.flickable.contentY - 40)
                Keys.onDownPressed: reading.flickable.contentY = Math.min(
                    Math.max(0, reading.contentExtent - reading.height), reading.flickable.contentY + 40)
                Column {
                    id: prose
                    width: Math.max(0, reading.width - reading.contentGutter)
                    spacing: 10
                    GohuText {
                        width: parent.width
                        text: reader.expanded && reader.currentChapter ? reader.currentChapter.title : "My favorite colors"
                        color: Colors.orange
                        font.bold: true
                        font.pixelSize: 14
                        wrapMode: Text.Wrap
                    }
                    Grid {
                        id: swatchGrid
                        width: parent.width
                        readonly property var samples: reader.expanded && reader.currentChapter
                            ? reader.currentChapter.swatches : reader.entry.chapters[0].swatches
                        visible: samples.length > 0
                        columns: Math.max(1, Math.min(3, Math.floor(width / 60)))
                        spacing: 4
                        Repeater {
                            model: swatchGrid.samples
                            delegate: Column {
                                required property var modelData
                                width: Math.max(0, (swatchGrid.width - (swatchGrid.columns - 1) * swatchGrid.spacing) / swatchGrid.columns)
                                spacing: 3
                                Rectangle {
                                    width: parent.width
                                    height: 38
                                    color: modelData[1]
                                }
                                GohuText {
                                    width: parent.width
                                    text: modelData[0]
                                    color: Colors.white
                                    font.pixelSize: 10
                                    wrapMode: Text.Wrap
                                }
                                GohuText {
                                    width: parent.width
                                    text: modelData[1]
                                    color: Colors.white
                                    font.pixelSize: 9
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                    }
                    GohuText {
                        width: parent.width
                        text: reader.expanded && reader.currentChapter
                            ? reader.currentChapter.note : "Original Post Apollo color variants."
                        visible: text.length > 0
                        color: Colors.white
                        opacity: 0.75
                        font.pixelSize: 10
                        wrapMode: Text.Wrap
                    }
                    GohuText {
                        width: parent.width
                        textFormat: Text.PlainText
                        text: reader.expanded && reader.currentChapter ? reader.currentChapter.text : reader.entry.excerpt
                        color: Colors.white
                        font.pixelSize: 13
                        lineHeight: 1.25
                        wrapMode: Text.Wrap
                    }
                }
            }
        }
    }
}
