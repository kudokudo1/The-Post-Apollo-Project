import QtQuick
import QtQuick.Controls as Controls
import "../components"

// Pane 4 / mode 1 has pinned unassigned top-right and bottom-right controls,
// and a bounded real scroll target between them. No synthetic content.
Item{
    id:root
    objectName:"soulPane4ModeOne"
    required property var draft
    clip:true
    readonly property real actionCell:Math.max(0,Math.min(18,(width-18-4)/2,height*.20))
    component Buttons:Grid{
        required property int count
        required property string groupName
        required property real heightBudget
        columns:Math.max(1,Math.min(count,Math.floor((root.width+2)/(root.actionCell+2))))
        spacing:2
        readonly property int rowCount:Math.ceil(count/columns)
        readonly property real cell:root.actionCell
        visible:cell>=6
        Repeater{
            model:parent.count
            ActionButton{
                required property int index
                objectName:"soulPane4"+parent.groupName+"Button_"+(index+1)
                width:parent.cell;height:width
                label:"";showLabel:false;accentColor:Colors.white
                acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                Accessible.name:"Pane 4 mode 1 "+parent.groupName+" unassigned button "+(index+1)
                activeFocusOnTab:visible&&enabled
            }
        }
    }
    Row{
        id:topRow
        anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
        spacing:2
        readonly property real actionSize:root.actionCell
        height:Math.max(12,actionSize)
        visible:root.height>=18
        Controls.ComboBox{
            id:choice
            objectName:"soulPane4Choice"
            width:Math.max(1,topRow.width-2*topRow.actionSize-2*topRow.spacing);height:topRow.height
            model:["1","2","3"]
            currentIndex:root.draft.pane4Choice-1
            font.pixelSize:10;leftPadding:2;rightPadding:8;topPadding:0;bottomPadding:0
            Accessible.name:"Pane 4 mode 1 selection"
            onActivated:index=>root.draft.setPane4Choice(index+1)
            background:Rectangle{color:Colors.dark;border.color:choice.activeFocus?Colors.yellow:Colors.rose;border.width:1}
            contentItem:GohuText{text:choice.displayText;color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight;leftPadding:choice.leftPadding}
            indicator:GohuText{x:choice.width-width-1;y:0;width:8;height:choice.height;text:"▾";color:Colors.yellow;font.pixelSize:9;verticalAlignment:Text.AlignVCenter}
            delegate:Controls.ItemDelegate{
                required property int index;required property string modelData
                objectName:"soulPane4ChoiceOption_"+(index+1)
                width:choice.popup.width;height:24;text:modelData
                highlighted:choice.highlightedIndex===index
            }
            popup.width:Math.max(64,width)
        }
        Repeater{
            model:2
            ActionButton{
                required property int index
                objectName:"soulPane4TopButton_"+(index+1)
                width:root.actionCell;height:root.actionCell;visible:width>=6
                label:"";showLabel:false;accentColor:Colors.white
                acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                Accessible.name:"Pane 4 mode 1 top unassigned button "+(index+1)
                activeFocusOnTab:visible&&enabled
            }
        }
    }
    Buttons{
        id:bottom
        count:3;groupName:"Corner";heightBudget:Math.max(0,root.height*.35)
        anchors.right:parent.right;anchors.bottom:parent.bottom
    }
    Item{
        id:scrollHost
        anchors.left:parent.left;anchors.right:parent.right
        y:topRow.visible?topRow.height+3:0
        height:Math.max(0,root.height-y-(bottom.visible?bottom.height+3:0))
        clip:true
        Flickable{
            id:scroll
            objectName:"soulPane4ModeOneViewport"
            anchors.fill:parent;anchors.rightMargin:bar.reservedExtent
            contentWidth:width;contentHeight:Math.max(height,status.implicitHeight)
            clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
            GohuText{
                id:status
                objectName:"soulPane4ModeStatus"
                width:scroll.width;text:"MODE 1 // "+root.draft.pane4Choice;color:Colors.yellow;font.pixelSize:9;wrapMode:Text.Wrap
            }
        }
        NeonScrollBar{
            id:bar;objectName:"soulPane4ModeScrollbar";flickable:scroll;geometryHost:scrollHost
            handleStyle:"star";starSceneGraphRenderer:true;edgeInset:1;railWidth:2
            railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false
            visibilityMode:"persistent"
        }
    }
}
