import QtQuick
import "../../components"
import "../../services/knowledge/SourceReference.js" as Reference

// Presentation only. No resolver, owner activation or note edits.
Item {
    id: root
    property string sourceBody: ""
    property var openSource: null
    property string routeStatus: ""
    onSelectedIndexChanged: routeStatus=""
    readonly property var references: Reference.noteReferences(sourceBody)
    property int selectedIndex: 0
    readonly property var selected: references.length ? references[Math.min(selectedIndex,references.length-1)] : null
    onSourceBodyChanged: { selectedIndex=0; routeStatus=""; }
    implicitHeight: selected ? body.implicitHeight+8 : 0
    visible: selected !== null
    Column {
        id: body
        x: 4; y: 4
        width: Math.max(0,root.width-8)
        spacing: 3
        GohuText { width: parent.width; text: "SOURCE REFERENCES // "+root.references.length+" (MAX 16)"; color: Colors.cyan; font.pixelSize: 11; wrapMode: Text.Wrap }
        GohuText { width: parent.width; text: root.selected ? root.selected.id+(root.selected.line?" // L"+root.selected.line:"") : ""; color: Colors.white; font.pixelSize: 12; elide: Text.ElideMiddle }
        GohuText { width: parent.width; text: "PINNED LOCATOR // VERIFY IN PROJECTOR"; color: Colors.yellow; font.pixelSize: 10; wrapMode: Text.Wrap }
        Row {
            width: parent.width
            spacing: 3
            ActionButton { width: Math.max(0,(parent.width-6)/3); height: 25; label: "PREV"; available: root.selectedIndex>0; onLeftClicked: root.selectedIndex-- }
            ActionButton { width: Math.max(0,(parent.width-6)/3); height: 25; label: "COPY"; available: !!root.selected; onLeftClicked: { if(root.selected) { copyField.selectAll(); copyField.copy(); copyField.deselect(); } } }
            ActionButton { width: Math.max(0,(parent.width-6)/3); height: 25; label: "NEXT"; available: root.selectedIndex+1<root.references.length; onLeftClicked: root.selectedIndex++ }
        }
        ActionButton {
            width: parent.width; height: 25; label: "OPEN SOURCE"
            available: !!root.selected && typeof root.openSource==="function"
            onLeftClicked: {
                if(root.selected && typeof root.openSource==="function")
                    root.routeStatus=root.openSource(root.selected.value)===true?"REQUESTED // SEE PROJECTOR":"REFUSED // BUSY OR UNAVAILABLE";
            }
        }
        GohuText { width: parent.width; visible: root.routeStatus!==""; text: root.routeStatus; color: Colors.yellow; font.pixelSize: 10; wrapMode: Text.Wrap }
        TextEdit {
            id: copyField
            visible: false
            readOnly: true
            textFormat: TextEdit.PlainText
            text: root.selected ? root.selected.value : ""
        }
    }
}
