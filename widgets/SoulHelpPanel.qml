import QtQuick
import "../components"
import "SoulInstrumentIdentity.js" as Identity

FocusScope{
    id:panel
    objectName:"soulHelpPanel"
    signal closeRequested()
    property var shortcutDraft:null
    property string page:"guide"
    // A newly opened Help surface owns ordinary keyboard dismissal. The
    // shortcut capture and native text controls still consume their own keys
    // first; only an unhandled Escape reaches this scope.
    Keys.priority:Keys.AfterItem
    Keys.onEscapePressed:event=>{
        event.accepted=true;
        Qt.callLater(panel.closeRequested);
    }
    SoulMenuFrame{id:chrome;anchors.fill:parent;title:Identity.title+" // HELP";backObjectName:"soulHelpBack";headingObjectName:"soulHelpHeading";onBackRequested:panel.closeRequested()}
    Column{
        id:header;parent:chrome.bodyHost
        anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
        spacing:3
        Row{
            width:parent.width;height:25;spacing:3
            SoulSettingsModeButton{objectName:"soulHelpGuideTab";width:(parent.width-3)/2;height:parent.height;textOnly:true;labelText:"GUIDE";selected:panel.page==="guide";onTriggered:panel.page="guide"}
            SoulSettingsModeButton{objectName:"soulHelpHotkeysTab";width:(parent.width-3)/2;height:parent.height;textOnly:true;labelText:"HOTKEYS";selected:panel.page==="hotkeys";enabled:!!panel.shortcutDraft;onTriggered:panel.page="hotkeys"}
        }
    }
    Item{
      id:guide;parent:chrome.bodyHost
      anchors.top:header.bottom;anchors.topMargin:4;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
      visible:panel.page==="guide"
      Flickable{
        id:scroll;anchors.fill:parent;anchors.rightMargin:bar.reservedExtent+2
        clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
        contentWidth:width;contentHeight:body.implicitHeight
        Column{
            id:body;width:scroll.width;spacing:6
            Repeater{
                model:[
                    {label:"WORKSPACE",body:"Drag empty workspace to pan, or drag either scrollbar. Wheel over the artwork zooms at the pointer; Ctrl + wheel does the same. View offers camera controls; open HOTKEYS to inspect or change their current keyboard bindings."},
                    {label:"CANVAS MANAGER",body:"Use the framed star Canvas button to create an empty canvas, resize the selected canvas, set world bounds, or jump to coordinates. Close retains a canvas for reopening. Delete removes the selected canvas; Restore recovers the last deletion. Reset Number changes the next default name, not canvas identities. Each Canvas tab has its own retained view."},
                    {label:"SETTINGS",body:"Use the Settings board to hide, show and resize rails, move tools or numbered panes, control scrollbars, and choose when the artboard tab strip appears."},
                    {label:"PANES",body:"Drag rail boundaries for width/height. Drag between adjacent panes to redistribute their lengths; drag an individual end handle to leave free space. Pane modes retain their own local choice."},
                    {label:"BRUSH",body:"Select Pen, Pencil, Brush, Eraser, Spray Paint or Line in Tool Group One, choose ink in Wheel or Slider, and adjust the left thickness/opacity faders. Draw or tap the visible selected layer with mouse or pen. Open HOTKEYS to view or edit the local Undo and Redo chords. Eraser removes vector ink on the selected layer; image erasure is not yet supported. Deselect the tool to move the artboard; empty workspace still pans."},
                    {label:"RECOVERY",body:"F1 opens this help. Ctrl + ? opens Hotkeys (editable in Hotkeys). Ctrl + comma opens Settings. Esc closes contextual panels before leaving the Apollo Engine."}
                ]
                Column{
                    required property var modelData
                    width:body.width;spacing:2
                    SoulMenuHashText{width:parent.width;text:modelData.label;color:Colors.yellow;font.pixelSize:11;wrapMode:Text.Wrap}
                    SoulMenuHashText{width:parent.width;text:modelData.body;color:Colors.white;contextColor:Colors.orange;font.pixelSize:10;wrapMode:Text.Wrap}
                }
            }
        }
    }
      NeonScrollBar{id:bar;flickable:scroll;geometryHost:guide;barAreaWidth:8;barHandleWidth:5;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose}
    }
    Loader{
        parent:chrome.bodyHost;anchors.top:header.bottom;anchors.topMargin:4;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
        active:panel.page==="hotkeys"&&!!panel.shortcutDraft
        sourceComponent:SoulShortcutEditor{draft:panel.shortcutDraft;settingsBorders:true}
    }
}
