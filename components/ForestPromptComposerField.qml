import QtQuick

// Forest's common prompt assembly. This component owns presentation and
// selection only. Each mount must independently authorize every operation.
PromptComposerField {
    id: field
    property bool chatMode: true
    property bool attachmentShown: true
    property Item alternateTrailingControl: null
    property alias speechDial: dial
    property alias modelPicker: modelButton
    property alias attachmentIngress: pickerIngress
    property alias speechInteractive: dial.interactive
    property alias speechActivationEnabled: dial.activationEnabled
    property alias speechCaptureActive: dial.speechCaptureActive
    property alias speechObjectName: dial.objectName
    property alias modelObjectName: modelButton.objectName
    property alias modelPickerOpen: modelButton.open
    property alias attachmentAvailable: pickerIngress.buttonAvailable
    property alias attachmentDropEnabled: pickerIngress.dropEnabled
    property alias attachmentDropHandler: pickerIngress.handleDrop
    property alias pickerTitle: pickerIngress.pickerTitle
    property string speechAccessibleName: "Speech mode: "+(dial.currentIndex===0?"Talk":dial.currentIndex===2?"Dictate":"Neutral")
    property string speechAccessibleDescription: "Rotate or scroll to select. Click or press Space to start or finish selected speech mode."
    property string modelAccessibleName: modelButton.open ? "Close Forest model menu" : "Open Forest model menu"
    signal modelPickerRequested()
    signal speechSelectionChanging()
    signal speechPressed()
    signal speechCanceled()
    signal speechActivated()
    signal attachmentPressed()
    signal attachmentRequested()
    signal attachmentFilesSelected(var urls)
    signal attachmentSelectionRejected()
    function resetSpeechSelection() {
        dial.stopMotion(); dial.dragging=false; dial.currentIndex=1; dial.snapToCurrent();
    }

    clip: true
    leftInset: attachmentShown ? VisualLanguage.forestAttachmentInset : 6
    trailingControl: chatMode ? modelButton : alternateTrailingControl

    SelectorDial {
        id: dial
        objectName: "forestSpeechModeDial"
        visible: field.chatMode
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: VisualLanguage.forestSpeechDialSize
        height: VisualLanguage.forestSpeechDialSize
        clip: true
        z: 2
        forestSpeechFace: true
        interactive: false
        activationEnabled: false
        Accessible.role: Accessible.Button
        Accessible.name: field.speechAccessibleName
        Accessible.description: field.speechAccessibleDescription
        onSelectionRequested: (index,value) => {
            field.speechSelectionChanging();
            if(interactive && index>=0 && index<=2) currentIndex=index;
            snapToCurrent();
        }
        onActivationPressed: field.speechPressed()
        onActivationCanceled: field.speechCanceled()
        onActivationRequested: field.speechActivated()
    }
    // Continue the prompt's border across the inset dial. Draw on the
    // plate edges (not in the shared 6px clearances), so both gaps remain
    // equal. The right edge also stays visible over the mounting plate.
    Rectangle {
        objectName: "forestSpeechDialLeftDivider"
        visible: dial.visible && field.border.width > 0
        anchors.left: dial.left
        anchors.top: dial.top
        anchors.bottom: dial.bottom
        width: field.border.width
        color: field.border.color
        z: dial.z + 1
    }
    Rectangle {
        objectName: "forestSpeechDialRightDivider"
        visible: dial.visible && field.border.width > 0
        anchors.right: dial.right
        anchors.top: dial.top
        anchors.bottom: dial.bottom
        width: field.border.width
        color: field.border.color
        z: dial.z + 1
    }
    ForestModelPickerButton {
        id: modelButton
        objectName: "forestModelPickerButton"
        visible: field.chatMode
        anchors.right: dial.left
        anchors.rightMargin: VisualLanguage.forestSpeechDialGap
        anchors.bottom: parent.bottom
        anchors.bottomMargin: VisualLanguage.forestComposerControlBottomGap
        Accessible.name: field.modelAccessibleName
        onLeftClicked: field.modelPickerRequested()
    }
    PromptAttachmentIngress {
        id: pickerIngress
        anchors.fill: field.viewport
        buttonHost: field.attachmentShown ? field : null
        buttonAvailable: false
        dropEnabled: false
        onButtonPressed: field.attachmentPressed()
        onButtonRequested: field.attachmentRequested()
        onFilesSelected: urls => field.attachmentFilesSelected(urls)
        onSelectionRejected: field.attachmentSelectionRejected()
    }
}
