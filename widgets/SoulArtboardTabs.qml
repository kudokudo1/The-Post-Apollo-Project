import QtQuick
import "../components"

// The central strip is independent of both full-width upper rails. Stable
// square names and exact IDs come from the real document owner.
Item{
    id:tabs
    objectName:"soulArtboardTabs"
    required property var doc
    readonly property bool pointerWithin:tabHover.hovered
    readonly property bool keyboardWithin:list.activeFocus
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
            width:104;height:list.height
            ModeButton{
            id:tab
            readonly property string modelData:tabRow.modelData
            objectName:"soulArtboardTab_"+modelData
            width:84;height:parent.height
            textOnly:true;bordered:false;labelFontSize:10
            labelText:"Square "+modelData.slice(7)
            selected:tabs.doc.selectedId===modelData
            Accessible.name:labelText+" artboard tab"
            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
            onActiveFocusChanged:if(activeFocus)list.reveal(modelData)
            function choose(){if(tabs.doc.select(modelData))tabs.tabActivated(modelData);}
            onTriggered:choose();Keys.onReturnPressed:choose();Keys.onSpacePressed:choose()
            }
            ModeButton{
                objectName:"soulArtboardTabClose_"+tabRow.modelData
                anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter;width:20;height:parent.height
                textOnly:true;bordered:false;labelFontSize:11;labelText:"×"
                Accessible.name:"Close Square "+tabRow.modelData.slice(7)+" (reopen in manager)"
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

