import QtQuick
import QtQuick.Controls as Controls
import "../components"

// A view of existing retained Undo/Redo operations, not a second document
// checkpoint store. Current and future rows stay in the same owner journal.
Item {
    id:root
    objectName:"soulPane6History"
    required property var viewport
    readonly property var doc:viewport.doc
    readonly property var timeline:doc.historyTimeline()
    readonly property int rowHeight:27
    property string feedback:""
    onTimelineChanged:if(feedback&&timeline.boardId!==feedbackBoard)feedback=""
    property string feedbackBoard:""
    function activate(key,receipt){
        const boardId=timeline.boardId;
        feedbackBoard=boardId;
        // Replay may immediately reset the ListView model and retire its
        // clicked delegate. Complete feedback on the persistent pane.
        const moved=viewport.jumpHistory(boardId,key,receipt);
        feedback=moved?"":doc.notice||"EDIT BUSY";
    }
    readonly property bool overflow:timeline.rows.length*rowHeight>list.height
    clip:true
    Column {
        id:heading;anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;spacing:2
        GohuText{objectName:"soulPane6MemoryHeading";width:parent.width;height:14;text:"MEMORY";color:Colors.yellow;font.pixelSize:10;elide:Text.ElideRight}
        GohuText{width:parent.width;height:13;text:"Session · retained edits";color:Colors.white;font.pixelSize:9;elide:Text.ElideRight}
        GohuText{width:parent.width;height:feedback?24:0;visible:!!feedback;text:feedback;color:Colors.yellow;font.pixelSize:9;wrapMode:Text.Wrap;elide:Text.ElideRight}
    }
    Item{
        id:listHost;anchors.top:heading.bottom;anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right;clip:true
    ListView{
        id:list;objectName:"soulPane6HistoryList";anchors.fill:parent
        anchors.rightMargin:root.overflow?bar.reservedExtent:0
        clip:true;boundsBehavior:Flickable.StopAtBounds
        model:root.timeline.rows
        currentIndex:root.timeline.current
        highlightMoveDuration:0
        onCurrentIndexChanged:if(currentIndex>=0)positionViewAtIndex(currentIndex,ListView.Contain)
        delegate:ActionButton{
            id:row;required property int index;required property var modelData
            objectName:"soulPane6HistoryState_"+index
            width:list.width;height:root.rowHeight;label:"";showLabel:false
            selected:modelData.current;accentColor:Colors.magenta
            idleBorderColor:Colors.rose;idleBorderWidth:1
            acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
            onLeftClicked:root.activate(modelData.key,root.timeline.receipt)
            onWheel:wheel=>bar.handleWheel(wheel)
            Accessible.name:(modelData.current?"Current: ":modelData.future?"Redo to: ":"Undo to: ")+modelData.label
            Controls.ToolTip.visible:hovered&&!pressed;Controls.ToolTip.text:Accessible.name+(modelData.scope?" · "+modelData.scope:"")
            Column{
                anchors.fill:parent;anchors.margins:2;spacing:0
                GohuText{width:parent.width;height:12;text:(row.modelData.current?"● ":row.modelData.future?"▷ ":"  ")+row.modelData.label;color:row.modelData.current?Colors.magenta:row.modelData.future?Colors.cyan:Colors.white;font.pixelSize:10;elide:Text.ElideRight}
                GohuText{width:parent.width;height:10;text:row.modelData.current?"CURRENT":row.modelData.future?"REDO · "+row.modelData.scope:row.modelData.scope;color:Colors.white;font.pixelSize:8;elide:Text.ElideRight}
            }
        }
    }
    NeonScrollBar{
        id:bar;objectName:"soulPane6HistoryScrollbar";flickable:list;geometryHost:listHost;accountForContentOrigin:true;visible:root.overflow
        handleStyle:"star";starSceneGraphRenderer:true;edgeInset:1;railWidth:2
        railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false
    }
    }
}
