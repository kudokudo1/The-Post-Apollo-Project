import QtQuick
import "../components"

// The central strip is independent of both full-width upper rails. Stable
// square names and exact IDs come from the real document owner.
Item{
    id:tabs
    objectName:"soulArtboardTabs"
    required property var doc
    readonly property bool pointerWithin:tabHover.hovered
    property string editingId:""
    readonly property bool keyboardWithin:list.activeFocus||editingId!==""
    HoverHandler{id:tabHover;target:null}
    signal tabActivated(string id)
    implicitHeight:34
    Rectangle{anchors.fill:parent;color:Colors.dark;opacity:.8}
    PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true;strength:.65}
    ListView{
        id:list
        objectName:"soulArtboardTabList"
        anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:2
        height:24;orientation:ListView.Horizontal;spacing:2;clip:true
        boundsBehavior:Flickable.StopAtBounds
        model:tabs.doc.openBoardIds
        interactive:contentWidth>width
        function reveal(id){const index=tabs.doc.openBoardIds.indexOf(id);if(index>=0){positionViewAtIndex(index,ListView.Contain);forceLayout();}}
        delegate:Item{
            id:tabRow
            required property string modelData
            required property int index
            readonly property real baseLabelWidth:Math.min(200,Math.max(84,tabs.doc.label(modelData).length*7+18))
            readonly property real labelWidth:tabs.editingId===modelData?Math.min(200,Math.max(baseLabelWidth,renameInput.contentWidth+18)):baseLabelWidth
            width:labelWidth+20;height:list.height
            ModeButton{
            id:tab
            readonly property string modelData:tabRow.modelData
            objectName:"soulArtboardTab_"+modelData
            width:tabRow.labelWidth;height:parent.height
            interactive:tabs.editingId!==modelData
            textOnly:true;bordered:false;labelFontSize:10
            labelText:tabs.editingId===modelData?"":tabs.doc.label(modelData)
            labelMaximumWidth:width-12
            selected:tabs.doc.selectedId===modelData
            Accessible.name:tabs.doc.label(modelData)+" artboard tab"
            activeFocusOnTab:true;keyboardActive:activeFocus;keyboardSelected:activeFocus
            onActiveFocusChanged:if(activeFocus)list.reveal(modelData)
            function choose(){if(tabs.doc.select(modelData))tabs.tabActivated(modelData);}
            onTriggered:choose();Keys.onReturnPressed:choose();Keys.onSpacePressed:choose()
            doubleClickEnabled:true
            onDoubleTriggered:{renameInput.text=tabs.doc.label(tabRow.modelData);tabs.editingId=tabRow.modelData;Qt.callLater(()=>{renameInput.forceActiveFocus();renameInput.selectAll();});}
            }
            TextInput{
                id:renameInput
                objectName:"soulArtboardTabRename_"+tabRow.modelData
                x:6;width:tabRow.labelWidth-12;height:parent.height
                visible:tabs.editingId===tabRow.modelData
                color:tab.primaryColor;font:tab.documentLabelItem.font;verticalAlignment:TextInput.AlignVCenter
                horizontalAlignment:contentWidth>width?TextInput.AlignLeft:TextInput.AlignHCenter
                selectByMouse:true;clip:true;maximumLength:48
                Accessible.name:"Rename "+tabs.doc.label(tabRow.modelData)
                function commit(){if(tabs.doc.rename(tabRow.modelData,text)){tabs.editingId="";tab.forceActiveFocus();return true;}return false;}
                function cancel(){tabs.editingId="";tab.forceActiveFocus();}
                Keys.onReturnPressed:event=>{commit();event.accepted=true;}
                Keys.onEnterPressed:event=>{commit();event.accepted=true;}
                Keys.onEscapePressed:event=>{cancel();event.accepted=true;}
                onActiveFocusChanged:if(!activeFocus&&visible)tabs.editingId=""
            }
            ModeButton{
                objectName:"soulArtboardTabClose_"+tabRow.modelData
                anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter;width:20;height:parent.height
                textOnly:true;bordered:false;labelFontSize:11;labelText:"×"
                Accessible.name:"Close "+tabs.doc.label(tabRow.modelData)+" (reopen in manager)"
                activeFocusOnTab:visible&&enabled
                onTriggered:tabs.doc.closeTab(tabRow.modelData)
                Keys.onReturnPressed:tabs.doc.closeTab(tabRow.modelData)
                Keys.onSpacePressed:tabs.doc.closeTab(tabRow.modelData)
            }
        }
        Component.onCompleted:Qt.callLater(()=>reveal(tabs.doc.selectedId))
    }
    Connections{target:tabs.doc;function onSelectedIdChanged(){Qt.callLater(()=>list.reveal(tabs.doc.selectedId));}}
    NeonScrollBar{
        objectName:"soulArtboardTabScrollbar"
        flickable:list;geometryHost:tabs;accountForContentOrigin:true;orientation:Qt.Horizontal;placement:"bottom"
        barAreaWidth:5;barHandleWidth:4;edgeInset:1;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose
        railGlowEnabled:false;handleGlowEnabled:false
    }
}

