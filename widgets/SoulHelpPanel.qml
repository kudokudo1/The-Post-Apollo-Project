import QtQuick
import "../components"
import "SoulInstrumentIdentity.js" as Identity

Item{
    id:panel
    objectName:"soulHelpPanel"
    signal closeRequested()
    clip:true
    Rectangle{anchors.fill:parent;color:Colors.black;opacity:.98}
    PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true;strength:1}
    Flickable{
        id:scroll;anchors.fill:parent;anchors.margins:5;anchors.rightMargin:bar.reservedExtent+5
        clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
        contentWidth:width;contentHeight:body.implicitHeight
        Column{
            id:body;width:scroll.width;spacing:6
            Row{
                width:parent.width;height:34;spacing:3
                SelectableGohuText{objectName:"soulHelpHeading";width:Math.max(1,parent.width-48);height:parent.height;text:Identity.title+" // HELP";color:Colors.white;font.pixelSize:11;verticalAlignment:Text.AlignVCenter;wrapMode:Text.Wrap;elide:Text.ElideRight}
                ModeButton{objectName:"soulHelpBack";width:45;height:parent.height;textOnly:true;bordered:false;labelText:"BACK";labelFontSize:9;onTriggered:panel.closeRequested()}
            }
            Repeater{
                model:[
                    {label:"WORKSPACE",body:"Drag empty workspace to pan, or drag either scrollbar. Wheel over the artwork zooms at the pointer; Ctrl + wheel does the same. Ctrl + Plus/Minus/0 changes zoom."},
                    {label:"CANVAS MANAGER",body:"Use □ to create an empty canvas, resize the selected canvas, set world bounds, or jump to coordinates. Close retains a canvas for reopening. Delete removes the selected canvas; Restore recovers the last deletion. Reset Number changes the next default name, not canvas identities. Each Canvas tab has its own retained view."},
                    {label:"SETTINGS",body:"Use ⚙ to hide, show and resize rails, move tools or numbered panes, control scrollbars, and choose when the artboard tab strip appears."},
                    {label:"PANES",body:"Drag rail boundaries for width/height. Drag between adjacent panes to redistribute their lengths; drag an individual end handle to leave free space. Pane modes retain their own local choice."},
                    {label:"BRUSH",body:"Select Pen, Pencil, Brush, Eraser, Spray Paint or Line in Tool Group One, choose ink in Color Wheel, and adjust the left thickness/opacity faders. Draw or tap the visible selected layer with mouse or pen. Ctrl+Z undoes a mark; Ctrl+Shift+Z or Ctrl+Y redoes it. Eraser removes vector ink on the selected layer; image erasure is not yet supported. Deselect the tool to move the artboard; empty workspace still pans."},
                    {label:"RECOVERY",body:"F1 opens this help. Ctrl + comma opens Settings. Esc closes contextual panels before leaving the Apollo Engine."}
                ]
                Column{
                    required property var modelData
                    width:body.width;spacing:2
                    SelectableGohuText{width:parent.width;text:modelData.label;color:Colors.yellow;font.pixelSize:11;wrapMode:Text.Wrap}
                    SelectableGohuText{width:parent.width;text:modelData.body;color:Colors.white;font.pixelSize:10;wrapMode:Text.Wrap}
                }
            }
        }
    }
    NeonScrollBar{id:bar;flickable:scroll;geometryHost:panel;barAreaWidth:8;barHandleWidth:5;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose}
}
