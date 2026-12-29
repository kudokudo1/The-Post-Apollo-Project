import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import "../../components"
import "NoteChecklistPolicy.js" as Checklist
import "NoteAttachmentPresentationPolicy.js" as Attachments
import "NoteAttachmentDraftPolicy.js" as Draft
import "NoteAttachmentReadPolicy.js" as ReadPolicy
import "../../services/hub/ApolloHubNotesPolicy.js" as NotesPolicy

// Presentation only. The parent owns the single draft and all save operations.
Flickable {
    id: root
    component ReadGlowButton: Button {
        id: control
        contentItem: Item {
            implicitWidth: actionLabel.implicitWidth
            implicitHeight: actionLabel.implicitHeight
            Text {
                id: actionLabel
                anchors.fill: parent
                text: control.text
                font: control.font
                color: control.down ? Colors.black : control.hovered ? Colors.orange : Colors.cyan
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            TextHashGlow {
                safeSource: control.visible && control.enabled ? actionLabel : null
                foregroundColor: actionLabel.color
            }
        }
        background: Rectangle {
            color: control.down ? Colors.magenta : control.hovered ? Colors.yellow : Colors.black
            border.color: control.highlighted ? Colors.magenta : Colors.cyan
            opacity: control.enabled ? 1 : 0.45
            implicitWidth: 32
            implicitHeight: 24
            HaloGlow {
                color: parent.border.color
                baseOpacity: 0.5
                glowEnabled: control.enabled && control.visible
            }
        }
    }
    property string sourceBody: ""
    property bool writable: false
    property bool imageEditingEnabled: false
    property bool textEditingEnabled: false
    property bool contextMenuEnabled: false
    property bool sectionOpen: false
    property int sectionStart: -1
    property string sectionExpected: ""
    readonly property bool imageTextFocus: activeFocusItemForCaption !== null || sectionOpen
    signal textEditRequested(string expected, int start, int end, string replacement)
    function closeSection() { sectionOpen=false; sectionStart=-1; sectionExpected=""; }
    onSourceBodyChanged: closeSection()
    onTextEditingEnabledChanged: if (!textEditingEnabled) closeSection()
    readonly property bool sectionWritable: writable && !sectionOpen
    readonly property var visualSections: Attachments.segments(sourceBody, Checklist.project(sourceBody))
    property var activeFocusItemForCaption: null
    signal attachmentEditRequested(string expected, int start, int end, string ref, string action, string label)
    property color textColor: "white"
    property color accentColor: "#ff00ff"
    property color backgroundColor: "black"
    // Disabled until an authorized resolver is connected by the parent.
    property bool attachmentPresentationEnabled: false
    // Parent supplies only confirmed resolver receipts for the current draft.
    property var attachmentReceipts: ({})
    function imageSource(ref) {
        if (!attachmentPresentationEnabled || !/^asset:[0-9a-f]{64}\.(png|svg)$/.test(ref)) return "";
        const r=attachmentReceipts[ref];
        if (!r || r.ref!==ref || !Number.isInteger(r.bytes) || r.bytes<1 || r.bytes>2097152 || typeof r.base64!=="string" || r.base64.length!==4*Math.ceil(r.bytes/3) || !/^[A-Za-z0-9+/]+={0,2}$/.test(r.base64) || (r.base64.endsWith("==")?2:r.base64.endsWith("=")?1:0)!==(3-r.bytes%3)%3) return "";
        return "data:"+(ref.endsWith(".png")?"image/png":"image/svg+xml")+";base64,"+r.base64;
    }
    readonly property var attachmentSegments: attachmentPresentationEnabled ? Attachments.segments(sourceBody, Checklist.project(sourceBody)) : null
    readonly property var segments: attachmentSegments !== null ? attachmentSegments : Checklist.segments(sourceBody)
    readonly property int taskCount: segments.filter(s=>s.kind==="task").length
    readonly property int completedCount: segments.filter(s=>s.kind==="task" && s.task.checked).length
    signal toggleRequested(string expected, int offset, bool checked)
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    contentWidth: width
    contentHeight: Math.max(height, content.implicitHeight + 4)

    Column {
        id: content
        width: root.width
        spacing: 3
        Text {
            id: checklistSummary
            layer.enabled: checklistSummary.visible && checklistSummary.width > 0 && checklistSummary.height > 0 && checklistSummary.width <= 1024 && checklistSummary.height <= 128
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: checklistSummary.color === Colors.magenta ? Colors.magenta : checklistSummary.color === Colors.white ? Colors.cyan : checklistSummary.color
                shadowOpacity: 0.84
                shadowBlur: 0.5
                shadowHorizontalOffset: 0
                shadowVerticalOffset: 0
            }
            visible: root.taskCount > 0
            width: parent.width
            text: root.completedCount + " / " + root.taskCount + " CHECKLIST ITEMS // SAVE TO KEEP"
            color: root.accentColor
            font.pixelSize: 11
            wrapMode: Text.Wrap
        }
        Repeater {
            model: root.attachmentSegments !== null && root.attachmentSegments.length || root.taskCount > 0 ? root.segments : [{kind:"text",start:0,end:root.sourceBody.length,text:root.sourceBody}]
            delegate: Loader {
                required property var modelData
                width: content.width
                sourceComponent: modelData.kind === "task" ? taskComponent : modelData.kind === "attachment" ? attachmentComponent : textComponent
                property var segment: modelData
                property string expectedBody: root.sourceBody
            }
        }
    }
    Component {
        id: textComponent
        Column {
            id: textSection
            property var row: parent.segment
            property bool editing: root.sectionOpen && root.sectionStart===row.start
            width: parent.width
            spacing: 4
            TextEdit {
                id: sectionText
                objectName: "notesReadSectionText"
                Loader {
                    anchors.fill: parent
                    active: root.contextMenuEnabled && sectionText.visible && sectionText.enabled
                    sourceComponent: TextInteractionMenu { textTarget: sectionText }
                }
                layer.enabled: sectionText.visible && sectionText.width > 0 && sectionText.height > 0 && sectionText.width <= 1024 && sectionText.height <= 512
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: sectionText.color === Colors.magenta ? Colors.magenta : sectionText.color === Colors.white ? Colors.cyan : sectionText.color
                    shadowOpacity: 0.84
                    shadowBlur: 0.5
                    shadowHorizontalOffset: 0
                    shadowVerticalOffset: 0
                }
                width: parent.width
                height: contentHeight
                visible: !textSection.editing
                readOnly: true
                selectByMouse: true
                wrapMode: TextEdit.Wrap
                textFormat: TextEdit.RichText
                color: root.textColor
                font.pixelSize: 14
                text: textSection.row.text.length<=65536 ? NotesPolicy.markdownPreview(textSection.row.text) : NotesPolicy.boundedMarkdownPreview(textSection.row.text)
            }
            ReadGlowButton {
                objectName: "notesTextSectionEdit"
                text: "EDIT TEXT"
                visible: root.textEditingEnabled && !textSection.editing && root.visualSections!==null && Number.isInteger(textSection.row.start)
                enabled: root.sectionWritable
                onClicked: {
                    sectionInput.text=textSection.row.text;
                    root.sectionExpected=root.sourceBody;
                    root.sectionStart=textSection.row.start;
                    root.sectionOpen=true;
                    sectionInput.forceActiveFocus();
                }
            }
            TextArea {
                id: sectionInput
                Loader {
                    anchors.fill: parent
                    active: root.contextMenuEnabled && sectionInput.visible && sectionInput.enabled
                    sourceComponent: TextInteractionMenu { textTarget: sectionInput }
                }
                layer.enabled: sectionInput.visible && sectionInput.width > 0 && sectionInput.height > 0 && sectionInput.width <= 1024 && sectionInput.height <= 512
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: sectionInput.color === Colors.magenta ? Colors.magenta : sectionInput.color === Colors.white ? Colors.cyan : sectionInput.color
                    shadowOpacity: 0.84
                    shadowBlur: 0.5
                    shadowHorizontalOffset: 0
                    shadowVerticalOffset: 0
                }
                objectName: "notesTextSectionInput"
                visible: textSection.editing
                width: parent.width
                height: visible ? Math.max(80, Math.min(240, contentHeight+16)) : 0
                enabled: root.writable
                textFormat: TextEdit.PlainText
                wrapMode: TextEdit.Wrap
                selectByMouse: true
                placeholderText: "Markdown text"
            }
            Row {
                visible: textSection.editing
                spacing: 4
                ReadGlowButton {
                    objectName: "notesTextSectionApply"
                    text: "APPLY TEXT"
                    enabled: root.writable && Attachments.textEdit(root.sourceBody,root.sectionExpected,textSection.row.start,textSection.row.end,sectionInput.text,Checklist.project(root.sourceBody),65536)!==null
                    onClicked: {
                        const expected=root.sectionExpected, from=textSection.row.start, to=textSection.row.end, replacement=sectionInput.text;
                        root.closeSection();
                        root.textEditRequested(expected,from,to,replacement);
                    }
                }
                ReadGlowButton {
                    objectName: "notesTextSectionCancel"
                    text: "CANCEL"
                    onClicked: root.closeSection()
                }
            }
        }
    }
    Component {
        id: attachmentComponent
        Rectangle {
            id: attachmentCard
            objectName: "notesReadAttachment"
            property var row: parent.segment
            width: parent.width
            height: imageArea.height + (editControls.visible ? editControls.height+8 : 0) + 12
            property bool removeArmed: false
            property string expectedBody: root.sourceBody
            onExpectedBodyChanged: removeArmed=false
            onRowChanged: removeArmed=false
            color: root.backgroundColor
            border.color: root.accentColor
            Column {
                id: imageArea
                x: 5; y: 5
                width: Math.max(0,parent.width-10)
                spacing: 3
            Text {
                id: caption
                layer.enabled: caption.visible && caption.width > 0 && caption.height > 0 && caption.width <= 1024 && caption.height <= 128
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: caption.color === Colors.magenta ? Colors.magenta : caption.color === Colors.white ? Colors.cyan : caption.color
                    shadowOpacity: 0.84
                    shadowBlur: 0.5
                    shadowHorizontalOffset: 0
                    shadowVerticalOffset: 0
                }
                width: parent.width
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: root.textColor
                text: attachmentCard.row.label + (image.status===Image.Ready ? "" : "\nATTACHMENT // UNAVAILABLE")
            }
            Image {
                id: image
                objectName: "notesReadAttachmentImage"
                width: parent.width * attachmentCard.row.widthPercent / 100
                x: attachmentCard.row.alignment==="left" ? 0 : attachmentCard.row.alignment==="right" ? parent.width-width : (parent.width-width)/2
                readonly property var previewGeometry: ReadPolicy.previewGeometry(attachmentCard.row.ref,root.attachmentReceipts[attachmentCard.row.ref])
                height: status===Image.Ready && previewGeometry ? Math.min(320,width*previewGeometry.ratio) : 0
                horizontalAlignment: attachmentCard.row.alignment==="left" ? Image.AlignLeft : attachmentCard.row.alignment==="right" ? Image.AlignRight : Image.AlignHCenter
                source: previewGeometry ? root.imageSource(attachmentCard.row.ref) : ""
                visible: status===Image.Ready
                fillMode: Image.PreserveAspectFit
                // Bound retained display pixels independently of the original asset.
                // A fixed request avoids decode churn when the user changes layout.
                sourceSize: previewGeometry ? Qt.size(previewGeometry.width,previewGeometry.height) : Qt.size(0,0)
                cache: false
                asynchronous: true
                Rectangle {
                    id: resizeGrip
                    objectName: "notesImageResizeGrip"
                    visible: root.imageEditingEnabled && root.sectionWritable && image.visible
                    width: 18; height: 18
                    anchors.bottom: parent.bottom
                    x: attachmentCard.row.alignment==="right" ? 0 : parent.width-width
                    color: root.accentColor
                    border.color: root.backgroundColor
                    Text { anchors.centerIn: parent; text: "↔"; color: root.backgroundColor }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.SizeHorCursor
                        preventStealing: true
                        property real origin: 0
                        property string snapshot: ""
                        property int initial: 0
                        property int next: 0
                        property string alignment: ""
                        onPressed: function(mouse) {
                            origin=mapToItem(root,mouse.x,mouse.y).x;
                            snapshot=root.sourceBody;initial=attachmentCard.row.widthPercent;next=initial;alignment=attachmentCard.row.alignment;
                        }
                        onPositionChanged: function(mouse) {
                            if(pressed) next=Draft.resizePreset(initial,mapToItem(root,mouse.x,mouse.y).x-origin,imageArea.width,alignment);
                        }
                        onReleased: {
                            if(root.sectionWritable && root.imageEditingEnabled && snapshot===root.sourceBody && next!==initial && next!==null)
                                root.attachmentEditRequested(snapshot,attachmentCard.row.start,attachmentCard.row.end,attachmentCard.row.ref,"layout",next+":"+alignment);
                        }
                    }
                }
            }
            }
            Column {
                id: editControls
                visible: root.imageEditingEnabled
                enabled: root.sectionWritable
                onEnabledChanged: if (!enabled) attachmentCard.removeArmed=false
                onVisibleChanged: if (!visible) attachmentCard.removeArmed=false
                anchors.top: imageArea.bottom
                anchors.topMargin: 4
                x: 5; width: Math.max(0,parent.width-10)
                spacing: 4
                Flow {
                    width: parent.width
                    spacing: 4
                    Repeater {
                        model: [25,50,75,100]
                        delegate: ReadGlowButton {
                            required property int modelData
                            objectName: "notesImageWidth"+modelData
                            text: modelData+"%"
                            highlighted: attachmentCard.row.widthPercent===modelData
                            enabled: editControls.enabled && !highlighted
                            onClicked: root.attachmentEditRequested(attachmentCard.expectedBody,attachmentCard.row.start,attachmentCard.row.end,attachmentCard.row.ref,"layout",modelData+":"+attachmentCard.row.alignment)
                        }
                    }
                }
                Flow {
                    width: parent.width
                    spacing: 4
                    Repeater {
                        model: ["left","center","right"]
                        delegate: ReadGlowButton {
                            required property string modelData
                            objectName: "notesImageAlign"+modelData
                            text: modelData.toUpperCase()
                            highlighted: attachmentCard.row.alignment===modelData
                            enabled: editControls.enabled && !highlighted
                            onClicked: root.attachmentEditRequested(attachmentCard.expectedBody,attachmentCard.row.start,attachmentCard.row.end,attachmentCard.row.ref,"layout",attachmentCard.row.widthPercent+":"+modelData)
                        }
                    }
                }
                Row {
                    spacing: 4
                    Repeater {
                        model: ["up","down"]
                        delegate: ReadGlowButton {
                            required property string modelData
                            objectName: "notesImageMove"+modelData
                            text: "MOVE "+modelData.toUpperCase()
                            enabled: editControls.enabled && Draft.edit(root.sourceBody,attachmentCard.expectedBody,attachmentCard.row.start,attachmentCard.row.end,attachmentCard.row.ref,"move",modelData,65536)!==null
                            onClicked: root.attachmentEditRequested(attachmentCard.expectedBody,attachmentCard.row.start,attachmentCard.row.end,attachmentCard.row.ref,"move",modelData)
                        }
                    }
                }
                Rectangle {
                    objectName: "notesImageDragGrip"
                    width: parent.width; height: 26
                    color: root.backgroundColor
                    border.color: root.accentColor
                    Text { anchors.centerIn: parent; text: "↕ DRAG TO MOVE ONE BLOCK"; color: root.accentColor; font.pixelSize: 10 }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.SizeVerCursor
                        preventStealing: true
                        enabled: root.sectionWritable && (Draft.edit(root.sourceBody,attachmentCard.expectedBody,attachmentCard.row.start,attachmentCard.row.end,attachmentCard.row.ref,"move","up",65536)!==null || Draft.edit(root.sourceBody,attachmentCard.expectedBody,attachmentCard.row.start,attachmentCard.row.end,attachmentCard.row.ref,"move","down",65536)!==null)
                        property real origin: 0
                        property string snapshot: ""
                        onPressed: function(mouse) { origin=mapToItem(root,mouse.x,mouse.y).y;snapshot=root.sourceBody; }
                        onReleased: function(mouse) {
                            const delta=mapToItem(root,mouse.x,mouse.y).y-origin;
                            if(Math.abs(delta)<24 || snapshot!==root.sourceBody || !root.sectionWritable || !root.imageEditingEnabled) return;
                            const direction=delta<0?"up":"down";
                            if(Draft.edit(root.sourceBody,snapshot,attachmentCard.row.start,attachmentCard.row.end,attachmentCard.row.ref,"move",direction,65536)!==null)
                                root.attachmentEditRequested(snapshot,attachmentCard.row.start,attachmentCard.row.end,attachmentCard.row.ref,"move",direction);
                        }
                    }
                }
                TextField {
                    id: captionInput
                    objectName: "notesImageCaptionInput"
                    width: parent.width
                    text: attachmentCard.row.label
                    maximumLength: 120
                    placeholderText: "Image caption"
                    selectByMouse: true
                    onTextEdited: attachmentCard.removeArmed=false
                    onActiveFocusChanged: {
                        if (activeFocus) root.activeFocusItemForCaption=captionInput;
                        else if (root.activeFocusItemForCaption===captionInput) root.activeFocusItemForCaption=null;
                    }
                    Component.onDestruction: if (root.activeFocusItemForCaption===captionInput) root.activeFocusItemForCaption=null
                }
                Row {
                    spacing: 4
                    ReadGlowButton {
                        objectName: "notesImageCaptionApply"
                        text: "CAPTION"
                        enabled: editControls.visible && editControls.enabled && captionInput.text.trim()!==attachmentCard.row.label
                        onClicked: root.attachmentEditRequested(attachmentCard.expectedBody,attachmentCard.row.start,attachmentCard.row.end,attachmentCard.row.ref,"caption",captionInput.text)
                    }
                    ReadGlowButton {
                        objectName: "notesImageRemove"
                        text: attachmentCard.removeArmed ? "CONFIRM REMOVE" : "REMOVE"
                        enabled: editControls.visible && editControls.enabled
                        onClicked: {
                            if (!attachmentCard.removeArmed) { attachmentCard.removeArmed=true; return; }
                            attachmentCard.removeArmed=false;
                            root.attachmentEditRequested(attachmentCard.expectedBody,attachmentCard.row.start,attachmentCard.row.end,attachmentCard.row.ref,"remove","");
                        }
                    }
                }
            }
        }
    }
    Component {
        id: taskComponent
        CheckBox {
            id: taskControl
            objectName: "notesReadTask"
            property var row: parent.segment.task
            // Declarative model state is the authority; click is only a request.
            checked: row.checked
            enabled: root.sectionWritable
            width: parent.width
            padding: 2
            leftPadding: 2 + row.indent * 8
            spacing: 8
            text: row.label
            Accessible.name: row.label
            indicator: Rectangle {
                x: taskControl.leftPadding
                y: (taskControl.height-height)/2
                width: 18; height: 18
                color: root.backgroundColor
                border.color: taskControl.enabled ? root.accentColor : root.textColor
                border.width: taskControl.activeFocus ? 2 : 1
                radius: 3
                Text {
                    anchors.centerIn: parent
                    text: taskControl.row.checked ? "✓" : ""
                    color: root.accentColor
                    font.pixelSize: 16
                }
            }
            contentItem: Text {
                id: checklistLabel
                layer.enabled: checklistLabel.visible && checklistLabel.width > 0 && checklistLabel.height > 0 && checklistLabel.width <= 1024 && checklistLabel.height <= 128
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: checklistLabel.color === Colors.magenta ? Colors.magenta : checklistLabel.color === Colors.white ? Colors.cyan : checklistLabel.color
                    shadowOpacity: 0.84
                    shadowBlur: 0.5
                    shadowHorizontalOffset: 0
                    shadowVerticalOffset: 0
                }
                text: NotesPolicy.previewInline(taskControl.row.label)
                textFormat: Text.RichText
                color: root.textColor
                font.pixelSize: 14
                leftPadding: taskControl.indicator.width + taskControl.spacing
                wrapMode: Text.Wrap
                verticalAlignment: Text.AlignVCenter
            }
            background: null
            // Disable implicit control mutation; the source projection owns state.
            nextCheckState: function() { return row.checked ? Qt.Checked : Qt.Unchecked }
            onClicked: root.toggleRequested(parent.expectedBody,row.offset,!row.checked)
        }
    }
}
