import QtQuick
import "../components"
import "../services/prism/SoulOrigins.js" as Origins

// Read-only commentary in the existing Prism surface; no second window.
Item {
    id: reader
    objectName: "prismSoulReader"
    property var documentSelectionOwner: null
    onSubjectIdChanged: if(documentSelectionOwner) documentSelectionOwner.clear()
    onChapterIdChanged: if(documentSelectionOwner) documentSelectionOwner.clear()
    onSelfHelpChanged: if(documentSelectionOwner) documentSelectionOwner.clear()
    onExpandedChanged: if(documentSelectionOwner) documentSelectionOwner.clear()
    onVisibleChanged: if (!visible) tesseractOpen = false
    Connections {
        target:reader
        function onVisibleChanged() { if(!reader.visible && reader.documentSelectionOwner) reader.documentSelectionOwner.clear(); }
        function onTesseractOpenChanged() { if(reader.documentSelectionOwner) reader.documentSelectionOwner.clear(); }
    }
    component SoulDocumentText: GohuText {
        id: documentText
        property int documentSequence: 0
        DocumentSelectionFragment {
            owner:reader.documentSelectionOwner
            source:documentText
            sequence:documentText.documentSequence
        }
    }
    signal knowledgeRequested()
    property string subjectId: "orange"
    property string previousArtifactSubject: "orange"
    property bool previousArtifactSelfHelp: false
    readonly property var entry: Origins.subject(subjectId)
    property bool expanded: true
    property var chapterMemory: ({})
    property var scrollMemory: ({})
    property int readingEpoch: 0
    readonly property real navigationReserve: 43
    readonly property color subjectColor: subjectId === "artifact" ? Colors.orange : subjectId === "prism" ? Colors.cyan : Colors[subjectId]
    property bool selfHelp: false
    property int sizeLevel: 0
    property bool tesseractOpen: false
    readonly property var sizeOptions: [
        { id: "normal", label: "NORMAL" },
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

    property string chapterId: "favorites"
    readonly property var currentChapter: Origins.chapter(entry, chapterId)
    readonly property bool projectorExhibitActive: expanded && !selfHelp && subjectId === "artifact"
        && currentChapter !== null && currentChapter.kind === "exhibit" && currentChapter.id === "projector"
    readonly property bool soulExhibitActive: expanded && !selfHelp && subjectId === "artifact"
        && currentChapter !== null && currentChapter.kind === "exhibit" && currentChapter.id === "the-soul"
    readonly property real railWidth: Math.min(112, Math.max(0, Math.floor((width - 6) * 0.34)))

    function resetReading() {
        reading.flickable.cancelFlick();
        reading.flickable.contentY = 0;
    }
    function readingKey() { return subjectId + "/" + (selfHelp ? "help" : expanded ? chapterId : "excerpt"); }
    function rememberReading() {
        scrollMemory[readingKey()] = reading.flickable.contentY;
        chapterMemory[subjectId] = chapterId;
    }
    function restoreReading() {
        resetReading();
        const key = readingKey();
        const epoch = ++readingEpoch;
        Qt.callLater(function() {
            if (reader.readingEpoch === epoch && reader.readingKey() === key) reading.flickable.contentY = Math.max(0, Math.min(reader.scrollMemory[key] || 0, reading.contentExtent - reading.height));
        });
    }
    function selectSubject(id) {
        const next = Origins.subject(id);
        if (tesseractOpen || sizeLevel !== 0 || id === subjectId || !next) return;
        rememberReading();
        if (id === "artifact") {
            previousArtifactSubject = subjectId;
            previousArtifactSelfHelp = selfHelp;
        }
        subjectId = id;
        selfHelp = false;
        chapterId = Origins.chapter(next, chapterMemory[id]) ? chapterMemory[id] : (next.chapters.length ? next.chapters[0].id : "");
        restoreReading();
    }
    function returnFromArtifact() {
        if (subjectId !== "artifact" || tesseractOpen || sizeLevel !== 0) return;
        selectSubject(previousArtifactSubject);
        if (previousArtifactSelfHelp && subjectId === previousArtifactSubject) {
            selfHelp = true;
            restoreReading();
        }
    }
    function toggleArtifact() {
        if (subjectId === "artifact") returnFromArtifact();
        else selectSubject("artifact");
    }
    function showSelfHelp() {
        if (!expanded || tesseractOpen || selfHelp) return;
        rememberReading();
        selfHelp = true;
        restoreReading();
    }
    function selectChapter(id) {
        if (tesseractOpen || !Origins.chapter(entry, id) || (id === chapterId && !selfHelp)) return;
        rememberReading();
        selfHelp = false;
        chapterId = id;
        restoreReading();
    }
    function showOrigins(value) {
        if (tesseractOpen || expanded === value) return;
        rememberReading();
        expanded = value;
        selfHelp = false;
        restoreReading();
    }

    // Standard Soul detents, contained in this reader host. No outer
    // Prism geometry, monitor, placement or lock authority is inherited.
    Item {
        id: surface
        objectName: "prismSoulSurface"
        width: reader.width
        height: Origins.surfaceHeight(reader.height, reader.navigationReserve, reader.sizeLevel === 1)
        z: 1
        clip: true

        SoulDocumentText {
            documentSequence: 900
            id: status
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 2
            anchors.left: parent.left
            anchors.right: parent.right
            text: reader.selfHelp ? "SYSTEM INFORMATION" : reader.projectorExhibitActive || reader.soulExhibitActive ? "NATIVE ARTWORK EXHIBIT" : reader.entry.status === "author-approved" ? "CREATOR COMMENTARY" : reader.entry.status === "not-authored" ? "NOT YET AUTHORED" : "CREATOR COMMENTARY // AUTHOR REVIEW"
            color: Colors.white
            font.pixelSize: 9
            elide: Text.ElideRight
        }

        Item {
            id: panes
            anchors.top: parent.top
            anchors.topMargin: 0
            anchors.bottom: status.top
            anchors.bottomMargin: 8
            anchors.left: parent.left
            anchors.right: parent.right

            // Only the rail itself may scroll on unusually short screens.
            NeonScrollPaneV2 {
                id: navigation
                objectName: "prismSoulChapterRail"
                visible: reader.entry.chapters.length > 0
                enabled: reader.expanded && !reader.tesseractOpen
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                width: reader.railWidth
                contentExtent: chapters.implicitHeight
                contentGutter: 16
                Connections {
                    target:navigation.flickable
                    function onContentYChanged() { if(reader.documentSelectionOwner) reader.documentSelectionOwner.geometryChanged(); }
                }
                Column {
                    id: chapters
                    width: Math.max(0, navigation.width -
                        (navigation.contentExtent > navigation.height ? navigation.contentGutter : 0))
                    spacing: 6
                    SoulDocumentText {
                        documentSequence: 100
                        width: chapters.width
                        text: reader.entry.title
                        color: reader.subjectColor
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                    Repeater {
                        model: reader.entry.chapters
                        delegate: ActionButton {
                            id: chapterButton
                            required property int index
                            required property var modelData
                            DocumentSelectionFragment {
                                parent:chapterButton
                                owner:reader.documentSelectionOwner
                                source:chapterButton.labelItem
                                value:chapterButton.label
                                sequence:101+chapterButton.index
                            }
                            width: chapters.width
                            height: 36
                            label: modelData.label
                            labelPixelSize: 10
                            labelFontSizeMode: Text.HorizontalFit
                            labelMinimumPixelSize: 9
                            contentPadding: 3
                            accentColor: reader.subjectColor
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
                        id: documentsButton
                        DocumentSelectionFragment {
                            parent:documentsButton
                            owner:reader.documentSelectionOwner
                            source:documentsButton.labelItem
                            value:documentsButton.label
                            sequence:180
                        }
                        width: chapters.width
                        height: 36
                        label: "DOCUMENTS"
                        visible: reader.subjectId === "artifact"
                        accentColor: Colors.orange
                        acceptedButtons: Qt.LeftButton
                        onLeftClicked: reader.knowledgeRequested()
                    }
                    ActionButton {
                        id: helpButton
                        DocumentSelectionFragment {
                            parent:helpButton
                            owner:reader.documentSelectionOwner
                            source:helpButton.labelItem
                            value:helpButton.label
                            sequence:181
                        }
                        width: chapters.width
                        height: 36
                        label: "SOUL // HELP"
                        visible: reader.subjectId === "orange"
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
                anchors.left: navigation.visible ? navigation.right : parent.left
                anchors.leftMargin: navigation.visible ? 6 : 0
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                fillColor: Colors.dark
                borderColor: Colors.cyan
                radius: 0
                inset: 8
                clipContent: true

                Row {
                    id: heading
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 34
                    spacing: 6
                    SoulDocumentText {
                        documentSequence: 200
                        width: Math.max(0, heading.width - soulControl.width - cube.width - 2 * heading.spacing)
                        height: heading.height
                        text: reader.selfHelp ? "ABOUT SOUL" : reader.currentChapter ? reader.currentChapter.title : reader.entry.title
                        color: reader.subjectColor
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
                        interactive: !reader.tesseractOpen && reader.entry.chapters.length > 0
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

                NeonScrollPaneV2 {
                    id: reading
                    objectName: "prismSoulReadingPane"
                    anchors.top: divider.bottom
                    anchors.topMargin: 6
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    enabled: !reader.tesseractOpen
                    contentExtent: prose.implicitHeight
                    contentGutter: 20
                    activeFocusOnTab: true
                    Keys.onUpPressed: reading.flickable.contentY = Math.max(0, reading.flickable.contentY - 40)
                    Keys.onDownPressed: reading.flickable.contentY = Math.min(
                        Math.max(0, reading.contentExtent - reading.height), reading.flickable.contentY + 40)
                    Connections {
                        target:reading.flickable
                        function onContentYChanged() { if(reader.documentSelectionOwner) reader.documentSelectionOwner.geometryChanged(); }
                    }
                    Column {
                        id: prose
                        width: Math.max(0, reading.width - reading.contentGutter)
                        spacing: 10
                        Grid {
                            id: swatchGrid
                            width: parent.width
                            readonly property var samples: reader.selfHelp ? [] : reader.expanded && reader.currentChapter
                                ? reader.currentChapter.swatches : (reader.entry.chapters.length ? reader.entry.chapters[0].swatches
                                    : reader.subjectId === "rose" ? [["Rose", String(Colors.rose).toUpperCase()]] : [])
                            visible: samples.length > 0
                            columns: Math.max(1, Math.min(3, Math.floor(width / 60)))
                            spacing: 4
                            Repeater {
                                model: swatchGrid.samples
                                delegate: Column {
                                    id: swatchColumn
                                    required property int index
                                    required property var modelData
                                    width: Math.max(0, (swatchGrid.width - (swatchGrid.columns - 1) * swatchGrid.spacing) / swatchGrid.columns)
                                    spacing: 3
                                    Rectangle {
                                        width: parent.width
                                        height: 38
                                        color: modelData[1]
                                    }
                                    SoulDocumentText {
                                        documentSequence: 300 + swatchColumn.index * 2
                                        width: parent.width
                                        text: modelData[0]
                                        color: Colors.white
                                        font.pixelSize: 10
                                        wrapMode: Text.Wrap
                                    }
                                    SoulDocumentText {
                                        documentSequence: 301 + swatchColumn.index * 2
                                        width: parent.width
                                        text: modelData[1]
                                        color: Colors.white
                                        font.pixelSize: 9
                                        wrapMode: Text.Wrap
                                    }
                                }
                            }
                        }
                        SoulDocumentText {
                            documentSequence: 350
                            width: parent.width
                            text: reader.selfHelp ? "CONTEXTUAL HELP // SYSTEM INFORMATION" : reader.expanded && reader.currentChapter
                                ? reader.currentChapter.note : reader.subjectId === "orange" ? "Original Post Apollo color variants." : ""
                            visible: text.length > 0
                            color: Colors.white
                            opacity: 0.75
                            font.pixelSize: 10
                            wrapMode: Text.Wrap
                        }
                        Loader {
                            objectName: "prismProjectorExhibitLoader"
                            width: prose.width
                            active: reader.visible && reader.projectorExhibitActive
                            visible: active
                            sourceComponent: PrismProjectorExhibit { width: prose.width }
                        }
                        Loader {
                            objectName: "prismSoulExhibitLoader"
                            width: prose.width
                            active: reader.visible && reader.soulExhibitActive
                            visible: active
                            sourceComponent: PrismSoulExhibit { width: prose.width }
                        }
                        Repeater {
                            model: reader.projectorExhibitActive ? [] : Origins.blocks(reader.selfHelp
                                ? "Soul contains creator commentary and design relationships. The header Soul button switches between the excerpt and full commentary. Tesseract expands only this reading surface. Middle-click or hold the cube for dimension management."
                                : reader.expanded && reader.currentChapter ? reader.currentChapter.text : reader.entry.excerpt)
                            delegate: SelectableGohuText {
                                id: paragraph
                                required property int index
                                required property var modelData
                                surfaceSelectable: !reader.documentSelectionOwner
                                DocumentSelectionFragment {
                                    owner:reader.documentSelectionOwner
                                    source:paragraph
                                    sequence:400+paragraph.index
                                }
                                width: prose.width
                                textFormat: Text.PlainText
                                selectedTextDraftHandoff: typeof SelectedTextDraftRouter.notesDestination === "function"
                                    && typeof SelectedTextDraftRouter.cherryDestination === "function"
                                    ? function(destination, text) { return SelectedTextDraftRouter.request(destination, text); }
                                    : null
                                text: modelData.text
                                color: modelData.heading ? reader.subjectColor : Colors.white
                                font.bold: modelData.heading
                                font.pixelSize: modelData.heading ? 14 : 13
                                lineHeight: 1.25
                                wrapMode: Text.Wrap
                            }
                        }
                    }
                }
            }
        }
    }
    // Normal size exposes the subject rail; full size hides it, including input.
    Item {
        id: subjects
        objectName: "prismSoulSubjectRail"
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: reader.navigationReserve
        visible: reader.sizeLevel === 0
        enabled: visible && !reader.tesseractOpen
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 1
            color: Colors.cyan
            PrismBorderGlow { anchors.fill: parent; divider: true }
        }
        Row {
            id: subjectRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            readonly property var colorSubjects: Origins.subjectIds().slice(0, -2)
            readonly property int tileCount: colorSubjects.length + 2
            readonly property real tile: Math.max(0, (width - (tileCount - 1) * spacing) / tileCount)
            Repeater {
                model: subjectRow.colorSubjects
                delegate: ActionButton {
                    required property string modelData
                    width: subjectRow.tile
                    height: 28
                    showLabel: false
                    accentColor: Colors[modelData]
                    idleFillColor: Colors[modelData]
                    idleBorderColor: Colors.white
                    selected: reader.subjectId === modelData
                    acceptedButtons: Qt.LeftButton
                    keyboardActivationSignal: "leftClicked"
                    Accessible.name: modelData.toUpperCase() + " commentary"
                    onLeftClicked: reader.selectSubject(modelData)
                }
            }
            PrismButton {
                width: subjectRow.tile
                height: 28
                selected: reader.subjectId === "prism"
                Accessible.name: "Prism palette commentary"
                onLeftClicked: reader.selectSubject("prism")
            }
            SoulButton {
                objectName: "prismSoulArtifact"
                width: subjectRow.tile
                height: 28
                informationEnabled: false
                selected: reader.subjectId === "artifact"
                Accessible.name: reader.subjectId === "artifact" ? "Return from Artifact" : "Open Artifact"
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onLeftClicked: reader.toggleArtifact()
                onRightClicked: reader.returnFromArtifact()
            }
        }
    }
    TesseractMenu {
        id: sizeMenu
        z: 5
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
