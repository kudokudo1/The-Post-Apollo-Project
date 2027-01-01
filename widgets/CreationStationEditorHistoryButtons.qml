import QtQuick
import "../components"

Row {
    id:rail
    required property var owner
    property string namePrefix:"creationStationEditor"
    spacing:3
    width:67;height:24
    CreationStationArrowButton {
        objectName:rail.namePrefix+"Undo"
        width:32;height:rail.height;direction:"left";decreaseAccentColor:Colors.red
        enabled:rail.owner?.canUndoEdit===true;opacity:enabled?1:.4
        acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
        Accessible.name:"Undo last editor edit (Ctrl+Z)"
        activeFocusOnTab:visible&&enabled;keyboardSelected:activeFocus
        onLeftClicked:{forceActiveFocus();rail.owner.undoEdit()}
    }
    CreationStationArrowButton {
        objectName:rail.namePrefix+"Redo"
        width:32;height:rail.height;direction:"right";increaseAccentColor:Colors.green
        enabled:rail.owner?.canRedoEdit===true;opacity:enabled?1:.4
        acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
        Accessible.name:"Redo last editor edit (Alt+Z or Ctrl+Shift+Z)"
        activeFocusOnTab:visible&&enabled;keyboardSelected:activeFocus
        onLeftClicked:{forceActiveFocus();rail.owner.redoEdit()}
    }
}
