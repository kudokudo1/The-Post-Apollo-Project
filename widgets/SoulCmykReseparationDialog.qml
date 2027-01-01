import QtQuick
import "../components"
FocusScope {
    id:root
    required property var exporter
    required property var canvas
    signal saveAsRequested()
    function saveAs(){exporter.cancelReseparation();saveAsRequested()}
    Rectangle{anchors.fill:parent;color:Colors.black;opacity:.98}
    PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true}
    Component.onCompleted:forceActiveFocus()
    Keys.onEscapePressed:root.exporter.cancelReseparation()
    Flickable{id:scroll;anchors.fill:parent;anchors.margins:8;contentWidth:width;contentHeight:body.implicitHeight;clip:true;boundsBehavior:Flickable.StopAtBounds
    Column{id:body;width:scroll.width;spacing:6
        SoulMenuHashText{width:parent.width;color:Colors.yellow;font.pixelSize:12;text:"CMYK // RE-SEPARATE EDITED FILE";wrapMode:Text.Wrap}
        SoulMenuHashText{width:parent.width;color:Colors.white;font.pixelSize:10;wrapMode:Text.Wrap;text:"This flattened CMYK file was opened as editable RGB. Its original ink channels, including black-only ink, cannot be reconstructed exactly from RGB. Saving edits here will calculate new CMYK channels using the embedded output profile and default Relative intent; the original export's correction and intent are not stored in the file."}
        SoulMenuHashText{width:parent.width;color:Colors.cyan;font.pixelSize:10;wrapMode:Text.Wrap;text:"Save As keeps the original file intact. Re-separate & Save replaces only the exact observed local file."}
        ModeButton{objectName:"soulCmykReseparateConfirm";width:parent.width;height:32;textOnly:true;labelText:"RE-SEPARATE & SAVE";activeFocusOnTab:true;keyboardSelected:activeFocus;Accessible.name:"Re-separate CMYK and overwrite original file";onTriggered:root.exporter.confirmReseparation(root.canvas);Keys.onReturnPressed:root.exporter.confirmReseparation(root.canvas);Keys.onSpacePressed:root.exporter.confirmReseparation(root.canvas)}
        ModeButton{objectName:"soulCmykReseparateSaveAs";width:parent.width;height:32;textOnly:true;labelText:"SAVE AS";activeFocusOnTab:true;keyboardSelected:activeFocus;onTriggered:root.saveAs();Keys.onReturnPressed:root.saveAs();Keys.onSpacePressed:root.saveAs()}
        SoulCancelButton{objectName:"soulCmykReseparateCancel";width:parent.width;height:26;label:"CANCEL";activeFocusOnTab:true;keyboardSelected:activeFocus;onTriggered:root.exporter.cancelReseparation();Keys.onReturnPressed:root.exporter.cancelReseparation();Keys.onSpacePressed:root.exporter.cancelReseparation()}
    }
    }
}
