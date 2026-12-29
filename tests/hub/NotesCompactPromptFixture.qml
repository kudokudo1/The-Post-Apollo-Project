import QtQuick
import QtQuick.Window
import "../../components"

Window {
    id: fixture
    width: 600; height: 380; visible: true
    color: Colors.black
    property int accepts: 0
    property int escapes: 0
    property int outsideClicks: 0
    property int folderSaves: 0
    property int folderEscapes: 0
    property int multilineAccepts: 0
    property int multilineEscapes: 0
    property string callerText: "Multi <b>literal</b>\nSecond"
    property alias compactEditor: compact.editor
    property alias multiEditor: multi.editor
    property alias folderEditor: folder.editor
    PromptComposerField {
        id: compact
        objectName: "compact"
        x: 20; y: 20; width: 190; height: 34
        singleLine: true
        localTextMenu: true
        maximumLength: 80
        text: "Folder α"
        editorObjectName: "compactNative"
        fontPixelSize: 12
        textColor: Colors.white
        onAccepted: fixture.accepts++
        onEditingEscape: fixture.escapes++
    }
    PromptComposerField {
        id: multi
        objectName: "multi"
        x: 20; y: 75; width: 360; height: 100
        text: fixture.callerText
        editorObjectName: "multiNative"
        onAccepted: fixture.multilineAccepts++
        onEditingEscape: fixture.multilineEscapes++
    }
    PromptTextEditor {
        id: folder
        objectName: "folder"
        x: 20; y: 205; width: 320; height: 28
        singleLine: true
        localTextMenu: true
        maximumLength: 80
        textColor: Colors.white
        fontPixelSize: 12
        editorObjectName: "folderNative"
        onAccepted: fixture.folderSaves++
        onEditingEscape: fixture.folderEscapes++
    }
    Rectangle {
        x: 410; y: 20; width: 100; height: 40
        color: Colors.cyan
        MouseArea { anchors.fill: parent; onClicked: fixture.outsideClicks++ }
    }
    function editorPoint(editor, position) {
        const r = editor.positionToRectangle(position)
        return editor.mapToItem(contentItem, r.x + 1, r.y + r.height / 2)
    }
    function itemPoint(object) {
        return object.mapToItem(contentItem, object.width / 2, object.height / 2)
    }
    function menuItemPoint(menu, index) {
        const object = menu.itemAt(index)
        return itemPoint(object)
    }
}
