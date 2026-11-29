import QtQuick
import "../components"
import "../services/prism/SoulOrigins.js" as Origins

// Read-only commentary in the existing Prism surface; no second window.
Item {
    id: reader
    objectName: "prismSoulReader"
    readonly property var entry: Origins.orange()
    property bool expanded: false
    property bool selfHelp: false
    property int sizeLevel: 0
    property bool tesseractOpen: false
    readonly property var sizeOptions: [
        { id: "compact", label: "COMPACT" },
        { id: "expanded", label: "EXPANDED" },
        { id: "full", label: "FULL" }
    ]
    function stepSize(delta) {
        if (sizeMenu.descendantOpen || (delta !== -1 && delta !== 1)) return;
        sizeLevel = Math.max(0, Math.min(sizeOptions.length - 1, sizeLevel + delta));
    }
    function closeDescendant() {
        if (!tesseractOpen) return false;
        if (!sizeMenu.closeDescendant()) tesseractOpen = false;
        return true;
    }
    onVisibleChanged: if (!visible) tesseractOpen = false
    property string chapterId: "favorites"
    readonly property var currentChapter: Origins.chapter(entry, chapterId)
    readonly property real railWidth: Math.min(112, Math.max(0, Math.floor((width - 6) * 0.34)))

    function resetReading() {
        reading.flickable.cancelFlick();
        reading.flickable.contentY = 0;
    }
    function showSelfHelp() {
        if (!expanded || tesseractOpen || selfHelp) return;
        selfHelp = true;
        resetReading();
    }
    function selectChapter(id) {
        if (tesseractOpen || !Origins.chapter(entry, id) || (id === chapterId && !selfHelp)) return;
        selfHelp = false;
        chapterId = id;
        resetReading();
    }
    function showOrigins(value) {
        if (tesseractOpen || expanded === value) return;
        expanded = value;
        selfHelp = false;
        resetReading();
    }

    // Standard Soul detents, contained in this reader host. No outer
    // Prism geometry, monitor, placement or lock authority is inherited.
    Item {
        id: surface
        objectName: "prismSoulSurface"
        width: reader.width
        height: Math.max(0, Math.min(reader.height, reader.sizeLevel === 2 ? reader.height
            : reader.sizeLevel === 1 ? Math.max(360, Math.floor(reader.height * 0.78))
            : Math.max(360, Math.floor(reader.height * 0.55))))
        clip: true

        Row {
            id: heading
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 34
            spacing: 6
            GohuText {
                width: Math.max(0, heading.width - soulControl.width - cube.width - 2 * heading.spacing)
                height: heading.height
                text: "SOUL // ORANGE"
                color: Colors.orange
                font.bold: true
                font.pixelSize: 15
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }
            SoulButton {
                id: soulControl
                objectName: "prismSoulDepth"
                anchors.verticalCenter: parent.verticalCenter
                // Click controls explicit reader depth, not the hover/pin popup.
                informationEnabled: false
                selected: reader.expanded
                interactive: !reader.tesseractOpen
                activeFocusOnTab: visible && interactive
                keyboardSelected: activeFocus
                Accessible.name: reader.expanded ? "Return to Soul excerpt" : "Read deeper Soul commentary"
                onLeftClicked: reader.showOrigins(!reader.expanded)
                Keys.onReturnPressed: reader.showOrigins(!reader.expanded)
                Keys.onSpacePressed: reader.showOrigins(!reader.expanded)
            }
            ResizeCubeButton {
                id: cube
                objectName: "prismSoulTesseract"
                anchors.verticalCenter: parent.verticalCenter
                managementEnabled: true
                selected: reader.tesseractOpen
                activeFocusOnTab: visible && enabled
                keyboardSelected: activeFocus
                Accessible.name: "Soul Tesseract"
                onResizeStepRequested: delta => reader.stepSize(delta)
                onMenuRequested: {
                    if (!reader.closeDescendant()) reader.tesseractOpen = true;
                }
                Keys.onReturnPressed: reader.stepSize(1)
                Keys.onSpacePressed: reader.stepSize(1)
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
        GohuText {
            id: status
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 2
            anchors.left: parent.left
            anchors.right: parent.right
            text: reader.selfHelp ? "SYSTEM INFORMATION" : "CREATOR COMMENTARY // AUTHOR REVIEW"
            color: Colors.white
            font.pixelSize: 9
            elide: Text.ElideRight
        }

        Item {
            id: panes
            enabled: !reader.tesseractOpen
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
                            selected: !reader.selfHelp && reader.chapterId === modelData.id
                            acceptedButtons: Qt.LeftButton
                            activeFocusOnTab: reader.expanded && visible && enabled
                            keyboardSelected: activeFocus
                            Accessible.name: modelData.title
                            onLeftClicked: reader.selectChapter(modelData.id)
                            Keys.onReturnPressed: reader.selectChapter(modelData.id)
                            Keys.onSpacePressed: reader.selectChapter(modelData.id)
                        }
                    }
                    ActionButton {
                        width: chapters.width
                        height: 36
                        label: "SOUL // HELP"
                        accentColor: Colors.orange
                        selected: reader.selfHelp
                        acceptedButtons: Qt.LeftButton
                        activeFocusOnTab: reader.expanded && visible && enabled
                        keyboardSelected: activeFocus
                        Accessible.name: "About Soul"
                        onLeftClicked: reader.showSelfHelp()
                        Keys.onReturnPressed: reader.showSelfHelp()
                        Keys.onSpacePressed: reader.showSelfHelp()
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
                            text: reader.selfHelp ? "SOUL // ABOUT SOUL" : reader.expanded && reader.currentChapter ? reader.currentChapter.title : "My favorite colors"
                            color: Colors.orange
                            font.bold: true
                            font.pixelSize: 14
                            wrapMode: Text.Wrap
                        }
                        Grid {
                            id: swatchGrid
                            width: parent.width
                            readonly property var samples: reader.selfHelp ? [] : reader.expanded && reader.currentChapter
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
                            text: reader.selfHelp ? "CONTEXTUAL HELP // SYSTEM INFORMATION" : reader.expanded && reader.currentChapter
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
                            text: reader.selfHelp ? "Soul explains the reasons behind Post Apollo: creator commentary, artistic origins and design relationships. Use the Soul button in the header to switch between the short excerpt and the complete chapters. Each chapter has its own reading area. Tesseract changes this reading surface, not the surrounding widget. Middle-click or hold its cube to manage dimensions; the nested Tesseract manages its immediate menu. This help entry is system information, not an additional authored Orange chapter." : reader.expanded && reader.currentChapter ? reader.currentChapter.text : reader.entry.excerpt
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
    TesseractMenu {
        id: sizeMenu
        open: reader.tesseractOpen
        contextActive: reader.visible
        widgetName: "SOUL"
        hostWidth: surface.width
        hostHeight: surface.height
        compactTop: surface.height >= 360 ? heading.height + 6 : 0
        expandedTop: 0
        sizeOptions: reader.sizeOptions
        currentSize: reader.sizeOptions[reader.sizeLevel].id
        onSizeRequested: function(level) {
            if (descendantOpen) return;
            const index = reader.sizeOptions.findIndex(option => option.id === level);
            if (index >= 0) reader.sizeLevel = index;
        }
        onCloseRequested: reader.tesseractOpen = false
    }
}
