import QtQuick
import QtQuick.Window
import "../../components"
import "../../widgets/hub"

Window {
    id: fixture
    width: 600; height: 420
    color: Colors.black
    visible: true
    property string label: "Heading α 🌌 / 42"
    property string body: "Status αβ\nSecond line 🌌"
    property int buttonClicks: 0
    property int handoffCalls: 0
    property string lastDestination: ""
    property string lastSelectedText: ""
    function recordHandoff(destination,text) {
        handoffCalls++;
        lastDestination=destination;
        lastSelectedText=text;
        return true;
    }
    SelectableGohuText {
        id: title
        objectName: "heading"
        x: 10; y: 10; width: 340; height: 32
        font.pixelSize: 16; color: Colors.white
        verticalAlignment: Text.AlignVCenter
        text: fixture.label; textFormat: Text.PlainText
        selectedTextDraftHandoff: fixture.recordHandoff
    }
    // Pixel baseline for the untouched renderer.
    GohuText {
        objectName: "baseline"
        x: 10; y: 50; width: title.width; height: title.height
        font: title.font; textFormat: title.textFormat; color: title.color
        verticalAlignment: title.verticalAlignment
        text: title.text
    }
    SelectableGohuText {
        objectName: "status"
        x: 10; y: 100; width: 340; height: 58
        font.pixelSize: 14; textFormat: Text.PlainText; color: Colors.white
        wrapMode: Text.Wrap; text: fixture.body
        surfaceSelectable: true
    }
    SelectableGohuText {
        objectName: "clipped"
        x: 10; y: 170; width: 65; height: 28
        font.pixelSize: 14; textFormat: Text.PlainText; color: Colors.white
        elide: Text.ElideRight
        text: fixture.label; surfaceSelectable: true
        selectedTextDraftHandoff: fixture.recordHandoff
    }
    SelectableGohuText {
        objectName: "formatted"
        x: 10; y: 205; width: 150; height: 28
        text: "<b>Styled row</b>"; textFormat: Text.StyledText
        surfaceSelectable: true
    }
    SelectableGohuText {
        objectName: "buttonLabel"
        x: 175; y: 170; width: 100; height: 28
        text: "Click me"; textFormat: Text.PlainText
        surfaceRole: "control"
        selectedTextDraftHandoff: fixture.recordHandoff
        MouseArea {
            anchors.fill: parent
            onClicked: fixture.buttonClicks++
        }
    }
    // Synthetic protected and unrecognized roles fail closed even with an
    // explicitly supplied callback. No real sensitive content used.
    SelectableGohuText {
        objectName: "protectedLabel"
        x: 370; y: 12; width: 140; height: 30
        text: "Protected sample"
        surfaceRole: "protected"
        selectedTextDraftHandoff: fixture.recordHandoff
    }
    SelectableGohuText {
        objectName: "unrecognizedLabel"
        x: 370; y: 52; width: 140; height: 30
        text: "Unknown role"
        surfaceRole: "unexpected"
        selectedTextDraftHandoff: fixture.recordHandoff
    }
    TextInput {
        id: syntheticPassword
        objectName: "protectedNativeInput"
        x: 370; y: 100; width: 140; height: 30
        text: "synthetic-only"
        echoMode: TextInput.Password
        TextInteractionMenu {
            anchors.fill: parent
            textTarget: syntheticPassword
            selectedTextDraftHandoff: fixture.recordHandoff
        }
    }
    TextInput {
        objectName: "input"
        id: draft
        x: 10; y: 240; width: 340; height: 28
        font.pixelSize: 16
        color: Colors.white
        selectByMouse: true
        text: "Draft alpha"
        TextInteractionMenu {
            anchors.fill: parent
            textTarget: draft
        }
    }
    // Actual existing shared input component, unchanged.
    PromptTextEditor {
        objectName: "prompt"
        x: 10; y: 280; width: 340; height: 64
        text: "Shared prompt"
        editorObjectName: "sharedPromptEditor"
    }
    property alias readTestWindow: readWindow
    property alias actualRead: read
    Window {
        id: readWindow
        objectName: "readTestWindow"
        width: 440; height: 400
        color: Colors.black
        visible: false
        NoteInteractiveRead {
            id: read
            objectName: "actualRead"
            anchors.fill: parent
            contextMenuEnabled: true
            textEditingEnabled: true
            writable: true
            sourceBody: "# Native heading\n\nPlain α 🌌"
        }
    }
    function hitRange(item, from, to) {
        const first = item.positionToRectangle(from);
        const last = item.positionToRectangle(to);
        return [item.mapToItem(null, first.x, first.y + first.height / 2),
                item.mapToItem(null, last.x, last.y + last.height / 2)];
    }
    function menuItemState(menu, i) {
        const item = menu.itemAt(i);
        return item ? {text: item.text, enabled: item.enabled} : {};
    }
    function menuItemPoint(menu, i) {
        const item = menu.itemAt(i);
        return item.mapToItem(null, item.width / 2, item.height / 2);
    }
}
