import QtQuick
import QtQuick.Controls as Controls
import "../components"

Item {
    id:pane
    objectName:"networkRailSettings"
    required property var preferences
    required property var modes
    property string selectedFolder:""
    property string selectedMode:""
    property string destination:""
    property string removeKey:""
    readonly property var folders:preferences.document.folders
    readonly property var folder:folders.find(f=>f.id===selectedFolder)??null
    readonly property var destinations:folders.filter(f=>f.id!==selectedFolder)
    readonly property bool writable:preferences.writable
    function selectFolder(id){selectedFolder=id;selectedMode="";destination="";removeKey="";titleField.text=folder?.name??""}
    function selectedName(id){return modes.find(m=>m.id===id)?.label??id}
    function mutation(op,id,value,extra){removeKey="";return preferences.edit(op,id,value,extra)}
    Connections{target:pane.preferences;function onDocumentChanged(){pane.removeKey="";if(!pane.folder)pane.selectFolder(pane.folders[0]?.id??"");else{if(!pane.folder.modeIds.includes(pane.selectedMode))pane.selectedMode="";titleField.text=pane.folder.name;if(!pane.destinations.some(f=>f.id===pane.destination))pane.destination="";}}}
    Component.onCompleted:selectFolder(folders[0]?.id??"")
    Column{
        id:header;anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;spacing:4
        NetworkHashText{width:parent.width;text:"NETWORK SETTINGS";font.pixelSize:15;color:Colors.cyan;elide:Text.ElideRight}
        NetworkHashText{width:parent.width;text:"FOLDERS // ORGANIZATION ONLY";font.pixelSize:10;color:Colors.white;elide:Text.ElideRight}
        Rectangle{width:parent.width;height:1;color:Colors.cyan;opacity:.55}
    }
    Flickable{
        id:scroll;objectName:"networkRailSettingsView";anchors{top:header.bottom;left:parent.left;right:parent.right;bottom:parent.bottom;topMargin:4}
        anchors.rightMargin:bar.visible?bar.reservedExtent:0;clip:true;contentWidth:width;contentHeight:body.implicitHeight;boundsBehavior:Flickable.StopAtBounds
        Column{
            id:body;width:scroll.width;spacing:5
            NetworkHashText{width:parent.width;text:"FOLDERS";font.pixelSize:10;color:Colors.cyan}
            Repeater{model:pane.folders
                Item{required property var modelData;required property int index;width:parent.width;height:stacked?61:29
                    readonly property bool stacked:width<132
                    readonly property real arrowWidth:Math.min(28,Math.max(0,(width-3)/2))
                    readonly property real labelWidth:stacked?width:Math.max(0,width-2*arrowWidth-6)
                    NetworkSettingsModeButton{objectName:"networkSettingsFolder_"+parent.modelData.id;width:parent.labelWidth;height:29;textOnly:true;bordered:true;labelText:parent.modelData.name+"  //  "+parent.modelData.modeIds.length;selected:pane.selectedFolder===parent.modelData.id;onTriggered:pane.selectFolder(parent.modelData.id)}
                    NetworkSettingsModeButton{objectName:"networkSettingsFolderUp_"+parent.modelData.id;x:parent.stacked?Math.max(0,parent.width-2*parent.arrowWidth-3):parent.labelWidth+3;y:parent.stacked?32:0;width:parent.arrowWidth;height:29;textOnly:true;bordered:true;labelText:"↑";interactive:pane.writable&&parent.index>0;onTriggered:pane.mutation("reorder-folder",parent.modelData.id,-1)}
                    NetworkSettingsModeButton{objectName:"networkSettingsFolderDown_"+parent.modelData.id;x:parent.width-parent.arrowWidth;y:parent.stacked?32:0;width:parent.arrowWidth;height:29;textOnly:true;bordered:true;labelText:"↓";interactive:pane.writable&&parent.index<pane.folders.length-1;onTriggered:pane.mutation("reorder-folder",parent.modelData.id,1)}
                }
            }
            NetworkHashText{width:parent.width;text:"FOLDER NAME";font.pixelSize:9;color:Colors.cyan}
            Rectangle{width:parent.width;height:29;color:Colors.black;border.width:1;border.color:titleField.activeFocus?Colors.magenta:Colors.cyan
                ApolloTextInput{id:titleField;objectName:"networkSettingsFolderName";anchors.fill:parent;anchors.margins:4;clip:true;color:Colors.white;maximumLength:36;selectByMouse:true;enabled:pane.writable}
            }
            Grid{width:parent.width;columns:width<132?1:2;height:columns===1?62:29;spacing:4
                NetworkSettingsModeButton{objectName:"networkSettingsAddFolder";width:parent.columns===1?parent.width:(parent.width-4)/2;height:29;labelText:"NEW FOLDER";textOnly:true;bordered:true;interactive:pane.writable&&!!titleField.text.trim();onTriggered:pane.mutation("add","",titleField.text)}
                NetworkSettingsModeButton{objectName:"networkSettingsRenameFolder";width:parent.columns===1?parent.width:(parent.width-4)/2;height:29;labelText:"RENAME";textOnly:true;bordered:true;interactive:pane.writable&&!!pane.folder&&!!titleField.text.trim();onTriggered:pane.mutation("rename",pane.selectedFolder,titleField.text)}
            }
            NetworkHashText{width:parent.width;text:"ENTRIES // "+(pane.folder?.name??"");font.pixelSize:10;color:Colors.cyan;elide:Text.ElideRight}
            Repeater{model:pane.folder?.modeIds??[]
                Item{required property string modelData;required property int index;width:parent.width;height:stacked?59:28
                    readonly property bool stacked:width<132
                    readonly property real arrowWidth:Math.min(28,Math.max(0,(width-3)/2))
                    readonly property real labelWidth:stacked?width:Math.max(0,width-2*arrowWidth-6)
                    NetworkSettingsModeButton{objectName:"networkSettingsMode_"+parent.modelData;width:parent.labelWidth;height:28;textOnly:true;bordered:true;labelText:pane.selectedName(parent.modelData);selected:pane.selectedMode===parent.modelData;onTriggered:{pane.selectedMode=parent.modelData;pane.removeKey=""}}
                    NetworkSettingsModeButton{objectName:"networkSettingsModeUp_"+parent.modelData;x:parent.stacked?Math.max(0,parent.width-2*parent.arrowWidth-3):parent.labelWidth+3;y:parent.stacked?31:0;width:parent.arrowWidth;height:28;textOnly:true;bordered:true;labelText:"↑";interactive:pane.writable&&parent.index>0;onTriggered:pane.mutation("reorder-mode",pane.selectedFolder,parent.modelData,-1)}
                    NetworkSettingsModeButton{objectName:"networkSettingsModeDown_"+parent.modelData;x:parent.width-parent.arrowWidth;y:parent.stacked?31:0;width:parent.arrowWidth;height:28;textOnly:true;bordered:true;labelText:"↓";interactive:pane.writable&&parent.index<(pane.folder?.modeIds.length??0)-1;onTriggered:pane.mutation("reorder-mode",pane.selectedFolder,parent.modelData,1)}
                }
            }
            NetworkHashText{width:parent.width;visible:pane.folder?.modeIds.includes("wifi")===true;text:"Hotspot follows Wi-Fi. Memory and Settings stay pinned.";font.pixelSize:9;color:Colors.white;wrapMode:Text.Wrap}
            NetworkHashText{width:parent.width;text:"MOVE TO / REHOME INTO";font.pixelSize:9;color:Colors.cyan}
            SoulCanvasCombo{objectName:"networkSettingsFolderDestination";width:parent.width;implicitWidth:parent.width;height:28;model:[{id:"",name:"Select destination"}].concat(pane.destinations);textRole:"name";currentIndex:model.findIndex(f=>f.id===pane.destination);enabled:pane.writable;onActivated:i=>{pane.destination=model[i].id;pane.removeKey=""}}
            NetworkSettingsModeButton{objectName:"networkSettingsMoveMode";width:parent.width;height:29;textOnly:true;bordered:true;labelText:"MOVE SELECTED ENTRY";interactive:pane.writable&&!!pane.selectedMode&&!!pane.destination;onTriggered:pane.mutation("move",pane.selectedFolder,pane.selectedMode,pane.destination)}
            ActionButton{objectName:"networkSettingsRemoveFolder";width:parent.width;height:29;Accessible.name:label;Controls.ToolTip.visible:hovered&&labelItem.truncated;Controls.ToolTip.text:label;Controls.ToolTip.delay:500;label:pane.removeKey?"CONFIRM REMOVE FOLDER":"REMOVE FOLDER";labelFontSizeMode:Text.HorizontalFit;accentColor:Colors.red;washSafePerimeter:true;perimeterGlowEnabled:true;available:pane.writable&&pane.folders.length>1&&!!pane.folder&&(!pane.folder.modeIds.length||!!pane.destination)
                onTriggered:{const target=pane.folder.modeIds.length?pane.destination:"",key=pane.selectedFolder+"|"+target;if(pane.removeKey!==key)pane.removeKey=key;else pane.mutation("remove",pane.selectedFolder,target)}}
            NetworkHashText{width:parent.width;text:pane.removeKey?"Only the folder is removed. Its network entries are retained in the selected destination.":pane.preferences.notice||"Layout changes never configure, connect or remove a network.";font.pixelSize:9;color:Colors.yellow;wrapMode:Text.Wrap}
        }
    }
    NeonScrollBar{id:bar;objectName:"networkRailSettingsScrollbar";flickable:scroll;geometryHost:pane;rightInset:Math.round(edgeInset/2);visible:scroll.contentHeight>scroll.height}
}
