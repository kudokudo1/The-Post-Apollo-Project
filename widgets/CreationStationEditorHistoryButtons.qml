import QtQuick
import "../components"

Row {
    id:rail
    required property var owner
    property string namePrefix:"creationStationEditor"
    spacing:3
    width:67;height:24
    ActionButton {
        objectName:rail.namePrefix+"Undo"
        width:32;height:rail.height;label:"←";labelPixelSize:12;accentColor:Colors.red
        enabled:rail.owner?.canUndoEdit===true;opacity:enabled?1:.4
        acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
        Accessible.name:"Undo last editor edit (Ctrl+Z)"
        activeFocusOnTab:visible&&enabled;keyboardSelected:activeFocus
        onLeftClicked:{forceActiveFocus();rail.owner.undoEdit()}
    }
    ActionButton {
        objectName:rail.namePrefix+"Redo"
        width:32;height:rail.height;label:"→";labelPixelSize:12;accentColor:Colors.green
        enabled:rail.owner?.canRedoEdit===true;opacity:enabled?1:.4
        acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
        Accessible.name:"Redo last editor edit (Alt+Z or Ctrl+Shift+Z)"
        activeFocusOnTab:visible&&enabled;keyboardSelected:activeFocus
        onLeftClicked:{forceActiveFocus();rail.owner.redoEdit()}
    }
}
