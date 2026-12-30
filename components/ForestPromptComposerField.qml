import QtQuick

// Forest's common prompt assembly. This component owns presentation and
// selection only. Each mount must independently authorize every operation.
PromptComposerField {
    id: field
    property bool chatMode: true
    property string plasticPreset: "post-apollo-black"
    readonly property var plasticMaterial: Colors.forestPlastic(plasticPreset)
    // Narrow mounts retain the legacy selector until their layout is widened.
    property bool mechanicalDeck: chatMode && width >= 300
    readonly property int deckHeight: mechanicalDeck ? 60 : 0
    readonly property int deckTopHeight: mechanicalDeck ? 6 : 0
    property real deckRightInset: 0
    property bool attachmentShown: true
    property Item alternateTrailingControl: null
    property alias speechDial: dial
    property alias modelPicker: modelButton
    property alias attachmentIngress: pickerIngress
    property alias speechKeyRecipe: cassetteTransport.keyRecipe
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
    trailingControl: mechanicalDeck ? null : chatMode ? modelButton : alternateTrailingControl
    leftInset: mechanicalDeck ? 8 : attachmentShown ? VisualLanguage.forestAttachmentInset : 6
    bottomInset: mechanicalDeck ? deckHeight + 4 : verticalInset
    verticalInset: mechanicalDeck ? deckTopHeight + 4 : 4
    rightInset: mechanicalDeck ? 8 : 6
    recessedDisplay: mechanicalDeck
    promptSurfaceColor: plasticMaterial.base
    promptRecessColor: plasticMaterial.recess
    color: flatPresentation ? "transparent" : promptSurfaceColor
    Rectangle {
        visible: field.mechanicalDeck
        x: 3; y: 3; width: parent.width - 6; height: 1
        color: field.plasticMaterial.highlight
    }
    Rectangle {
        visible: field.mechanicalDeck
        anchors.left: parent.left; anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: field.deckHeight
        color: field.plasticMaterial.base; border.color: field.plasticMaterial.edge
        PlasticGrain {
            anchors.fill: parent
            anchors.margins: 2
            strength: field.plasticMaterial.grain.strength
            density: field.plasticMaterial.grain.density
            mottleStrength: field.plasticMaterial.grain.mottle
        }
        z: 1
    }

    SelectorDial {
        id: dial
        objectName: "forestSpeechModeDial"
        visible: field.chatMode
        anchors.right: parent.right
        anchors.rightMargin: field.mechanicalDeck ? field.deckRightInset : 0
        anchors.bottom: parent.bottom
        width: field.mechanicalDeck ? 150 : VisualLanguage.forestSpeechDialSize
        height: field.mechanicalDeck ? field.deckHeight : VisualLanguage.forestSpeechDialSize
        opacity: field.mechanicalDeck ? 0 : 1
        enabled: !field.mechanicalDeck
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
    ForestCassetteTransport {
        id: cassetteTransport
        visible: field.mechanicalDeck
        anchors.fill: dial
        z: 3
        selector: dial
        plasticMaterial: field.plasticMaterial
        onChoose: index => {
            if (!dial.interactive || dial.speechCaptureActive) return;
            field.speechSelectionChanging();
            dial.stopMotion(); dial.currentIndex = index; dial.snapToCurrent();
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
        visible: !field.mechanicalDeck && dial.visible && field.border.width > 0
        anchors.left: dial.left
        anchors.top: dial.top
        anchors.bottom: dial.bottom
        width: field.border.width
        color: field.border.color
        z: dial.z + 1
    }
    Rectangle {
        objectName: "forestSpeechDialRightDivider"
        visible: !field.mechanicalDeck && dial.visible && field.border.width > 0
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
        anchors.bottomMargin: field.mechanicalDeck ? Math.round((field.deckHeight - height) / 2) : VisualLanguage.forestComposerControlBottomGap
        // The model key sits above the plastic rail, not behind it.
        z: 4
        closedFillColor: field.plasticMaterial.base
        Accessible.name: field.modelAccessibleName
        onLeftClicked: field.modelPickerRequested()
    }
    PromptAttachmentIngress {
        id: pickerIngress
        anchors.fill: field.viewport
        buttonHost: field.attachmentShown ? field : null
        mechanicalBay: field.mechanicalDeck
        plasticMaterial: field.plasticMaterial
        bayWidth: Math.max(30, modelButton.x - 12)
        buttonAvailable: false
        dropEnabled: false
        onButtonPressed: field.attachmentPressed()
        onButtonRequested: field.attachmentRequested()
        onFilesSelected: urls => field.attachmentFilesSelected(urls)
        onSelectionRejected: field.attachmentSelectionRejected()
    }
}
