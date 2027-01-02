import QtQuick
import "../components"

Item {
    id:editor
    objectName:"soulLayoutEditor"
    required property var draft
    property var layoutPreferences:null
    property var canvasDoc:null
    property string selectedRail:"upper-1"
    property string selectedTool:"settings"
    property int selectedPane:2
    readonly property string paneRail:draft.paneLocation(selectedPane)
    property bool externalScrollbars:false
    property bool hotkeysMode:false
    readonly property Item scrollTarget:hotkeysMode?null:viewport
    signal doneRequested()
    readonly property var rail:draft.rail(selectedRail)
    readonly property string currentLocation:draft.location(selectedTool)
    SoulMenuFrame{id:chrome;anchors.fill:parent;title:"SETTINGS";backObjectName:"soulLayoutDone";onBackRequested:editor.doneRequested()}
    Item {
      id:settingsBody;parent:chrome.bodyHost;anchors.fill:parent
    Row{
        id:settingsModes;anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
        height:26;spacing:3
        SoulSettingsModeButton{objectName:"soulSettingsWorkspaceMode";width:(parent.width-3)/2;height:parent.height;textOnly:true;labelText:"WORKSPACE";selected:!editor.hotkeysMode;onTriggered:editor.hotkeysMode=false}
        SoulSettingsModeButton{objectName:"soulSettingsHotkeysMode";width:(parent.width-3)/2;height:parent.height;textOnly:true;labelText:"HOTKEYS";selected:editor.hotkeysMode;onTriggered:editor.hotkeysMode=true}
    }
    Loader{
        objectName:"soulSettingsHotkeysLoader";anchors.top:settingsModes.bottom;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.topMargin:4
        active:editor.hotkeysMode
        sourceComponent:SoulShortcutEditor{draft:editor.draft.shortcutDraft;settingsBorders:true}
    }
    Flickable{
        id:viewport
        visible:!editor.hotkeysMode;enabled:visible
        objectName:"soulLayoutEditorViewport"
        anchors.top:settingsModes.bottom;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.topMargin:4;anchors.rightMargin:editor.externalScrollbars?0:bar.reservedExtent+2
        clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
        contentWidth:width;contentHeight:controls.implicitHeight
        function reveal(item){const p=item.mapToItem(viewport,0,0);
            contentY=Math.max(0,Math.min(contentHeight-height,contentY+(p.y<0?p.y:p.y+item.height>height?p.y+item.height-height:0)));}
        Column{
            id:controls;width:viewport.width;spacing:3
            SoulMenuHashText{width:parent.width;text:editor.layoutPreferences?"SOUL SETTINGS // WORKSPACE":"SOUL SETTINGS // SESSION";font.pixelSize:12;color:Colors.white;elide:Text.ElideRight}
            SoulMenuHashText{objectName:"soulLayoutPreferencesStatus";visible:!!editor.layoutPreferences;width:parent.width;text:editor.layoutPreferences?.statusText??"";font.pixelSize:9;color:Colors.yellow;wrapMode:Text.Wrap}
            SoulWorkspaceBackgroundSettings{width:parent.width;draft:editor.draft;onRevealRequested:item=>viewport.reveal(item)}
            SoulSkyGuideSettings{width:parent.width;doc:editor.canvasDoc;settingsBorders:true;visible:!!editor.canvasDoc?.selectedBoard}
            Grid{
                width:parent.width;columns:2;spacing:2
                Repeater{
                    model:editor.draft.rails
                    SoulSettingsModeButton{
                        id:railSelect
                        required property var modelData
                        objectName:"soulLayoutSelectRail_"+modelData.id
                        width:(controls.width-2)/2;height:23
                        textOnly:true;labelFontSize:9
                        labelText:modelData.label+(editor.draft.visibleRail(modelData.id)?" • ON":" • OFF")
                        selected:editor.selectedRail===modelData.id
                        Accessible.name:modelData.label+" rail"
                        activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                        onActiveFocusChanged:if(activeFocus)viewport.reveal(railSelect)
                        onTriggered:editor.selectedRail=modelData.id
                        Keys.onReturnPressed:editor.selectedRail=modelData.id
                        Keys.onSpacePressed:editor.selectedRail=modelData.id
                    }
                }
            }
            Row{
                width:parent.width;height:24;spacing:2
                SoulSettingsModeButton{
                    id:visibilityButton;objectName:"soulLayoutVisibility"
                    width:Math.max(1,parent.width*.45-2);height:parent.height
                    textOnly:true;labelFontSize:9
                    labelText:editor.draft.visibleRail(editor.selectedRail)?"HIDE":"SHOW"
                    Accessible.name:"Toggle selected rail visibility"
                    activeFocusOnTab:visible&&enabled
                    onActiveFocusChanged:if(activeFocus)viewport.reveal(visibilityButton)
                    onTriggered:editor.draft.setRailVisible(editor.selectedRail,!editor.draft.visibleRail(editor.selectedRail));Keys.onReturnPressed:editor.draft.setRailVisible(editor.selectedRail,!editor.draft.visibleRail(editor.selectedRail));Keys.onSpacePressed:editor.draft.setRailVisible(editor.selectedRail,!editor.draft.visibleRail(editor.selectedRail))
                }
                SoulSettingsModeButton{
                    objectName:"soulLayoutExtentMinus";width:24;height:parent.height;textOnly:true;labelText:"−"
                    activeFocusOnTab:visible&&enabled
                    enabled:editor.draft.extent(editor.selectedRail)>editor.rail.min
                    onTriggered:editor.draft.setExtent(editor.selectedRail,editor.draft.extent(editor.selectedRail)-1);Keys.onReturnPressed:editor.draft.setExtent(editor.selectedRail,editor.draft.extent(editor.selectedRail)-1);Keys.onSpacePressed:editor.draft.setExtent(editor.selectedRail,editor.draft.extent(editor.selectedRail)-1)
                }
                SoulMenuHashText{objectName:"soulLayoutRailExtentLabel";width:Math.max(1,parent.width*.55-53);height:parent.height;text:editor.draft.extent(editor.selectedRail)+"px";color:Colors.cyan;font.pixelSize:10;verticalAlignment:Text.AlignVCenter;horizontalAlignment:Text.AlignHCenter;elide:Text.ElideRight}
                SoulSettingsModeButton{
                    objectName:"soulLayoutExtentPlus";width:24;height:parent.height;textOnly:true;labelText:"+"
                    activeFocusOnTab:visible&&enabled
                    enabled:editor.draft.extent(editor.selectedRail)<editor.rail.max
                    onTriggered:editor.draft.setExtent(editor.selectedRail,editor.draft.extent(editor.selectedRail)+1);Keys.onReturnPressed:editor.draft.setExtent(editor.selectedRail,editor.draft.extent(editor.selectedRail)+1);Keys.onSpacePressed:editor.draft.setExtent(editor.selectedRail,editor.draft.extent(editor.selectedRail)+1)
                }
            }
            SoulMenuHashText{width:parent.width;text:"TOOLS // "+(editor.currentLocation?editor.draft.rail(editor.currentLocation).label:"UNASSIGNED");color:Colors.yellow;font.pixelSize:10;elide:Text.ElideRight}
            Grid{
                width:parent.width;columns:2;spacing:2
                Repeater{
                    model:editor.draft.tools
                    SoulSettingsModeButton{
                        id:toolSelect
                        required property var modelData
                        objectName:"soulLayoutSelectTool_"+modelData.id
                        width:(controls.width-2)/2;height:23
                        textOnly:true;labelFontSize:9
                        labelText:modelData.label;selected:editor.selectedTool===modelData.id
                        Accessible.name:modelData.label+" tool"
                        activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                        onActiveFocusChanged:if(activeFocus)viewport.reveal(toolSelect)
                        onTriggered:editor.selectedTool=modelData.id
                        Keys.onReturnPressed:editor.selectedTool=modelData.id
                        Keys.onSpacePressed:editor.selectedTool=modelData.id
                    }
                }
            }
            Row{
                width:parent.width;height:23;spacing:2
                SoulSettingsModeButton{objectName:"soulLayoutPlaceTool";width:(parent.width-2)/2;height:parent.height;textOnly:true;labelFontSize:9;labelText:"PLACE";activeFocusOnTab:visible&&enabled;onTriggered:editor.draft.placeAtEnd(editor.selectedTool,editor.selectedRail);Keys.onReturnPressed:editor.draft.placeAtEnd(editor.selectedTool,editor.selectedRail);Keys.onSpacePressed:editor.draft.placeAtEnd(editor.selectedTool,editor.selectedRail)}
                SoulSettingsModeButton{objectName:"soulLayoutRemoveTool";width:(parent.width-2)/2;height:parent.height;textOnly:true;labelFontSize:9;labelText:"REMOVE";activeFocusOnTab:visible&&enabled;enabled:!!editor.currentLocation;onTriggered:editor.draft.moveTool(editor.selectedTool,"",0);Keys.onReturnPressed:editor.draft.moveTool(editor.selectedTool,"",0);Keys.onSpacePressed:editor.draft.moveTool(editor.selectedTool,"",0)}
            }
            Row{
                width:parent.width;height:23;spacing:2
                SoulSettingsModeButton{objectName:"soulLayoutToolEarlier";width:(parent.width-2)/2;height:parent.height;textOnly:true;labelFontSize:9;labelText:"EARLIER";activeFocusOnTab:visible&&enabled;enabled:!!editor.currentLocation&&editor.draft.toolsFor(editor.currentLocation).indexOf(editor.selectedTool)>0;onTriggered:editor.draft.reorder(editor.selectedTool,-1);Keys.onReturnPressed:editor.draft.reorder(editor.selectedTool,-1);Keys.onSpacePressed:editor.draft.reorder(editor.selectedTool,-1)}
                SoulSettingsModeButton{objectName:"soulLayoutToolLater";width:(parent.width-2)/2;height:parent.height;textOnly:true;labelFontSize:9;labelText:"LATER";activeFocusOnTab:visible&&enabled;enabled:!!editor.currentLocation&&editor.draft.toolsFor(editor.currentLocation).indexOf(editor.selectedTool)<editor.draft.toolsFor(editor.currentLocation).length-1;onTriggered:editor.draft.reorder(editor.selectedTool,1);Keys.onReturnPressed:editor.draft.reorder(editor.selectedTool,1);Keys.onSpacePressed:editor.draft.reorder(editor.selectedTool,1)}
            }
            Row{
                width:parent.width;height:23;spacing:2
                SoulSettingsModeButton{objectName:"soulLayoutShowAll";width:(parent.width-2)/2;height:parent.height;textOnly:true;labelFontSize:9;labelText:"ALL RAILS";activeFocusOnTab:visible&&enabled;onTriggered:editor.draft.showAll();Keys.onReturnPressed:editor.draft.showAll();Keys.onSpacePressed:editor.draft.showAll()}
                SoulSettingsModeButton{resetArtwork:true;objectName:"soulLayoutReset";width:(parent.width-2)/2;height:parent.height;textOnly:true;labelFontSize:9;labelText:"RESET LAYOUT";activeFocusOnTab:visible&&enabled;onTriggered:editor.draft.reset();Keys.onReturnPressed:editor.draft.reset();Keys.onSpacePressed:editor.draft.reset()}
            }
            SoulMenuHashText{width:parent.width;text:"PANES // "+(editor.paneRail?editor.draft.rail(editor.paneRail).label:"");font.pixelSize:10;color:Colors.yellow;elide:Text.ElideRight}
            Grid{
                width:parent.width;columns:3;spacing:2
                Repeater{
                    model:editor.draft.panes
                    SoulSettingsModeButton{
                        id:paneSelect
                        required property int modelData
                        objectName:"soulLayoutPane_"+modelData
                        width:(controls.width-4)/3;height:23
                        textOnly:true;labelFontSize:9
                        labelText:"P"+modelData+(editor.draft.paneVisible(modelData)?" • ON":" • OFF")
                        selected:editor.selectedPane===modelData
                        Accessible.name:"Pane "+modelData
                        activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                        onActiveFocusChanged:if(activeFocus)viewport.reveal(paneSelect)
                        onTriggered:editor.selectedPane=modelData
                        Keys.onReturnPressed:editor.selectedPane=modelData
                        Keys.onSpacePressed:editor.selectedPane=modelData
                    }
                }
            }
            Row{
                width:parent.width;height:23;spacing:2
                SoulSettingsModeButton{
                    objectName:"soulLayoutPaneVisibility";width:(parent.width-2)/2;height:parent.height
                    textOnly:true;labelFontSize:9
                    labelText:editor.draft.paneVisible(editor.selectedPane)?"HIDE PANE":"SHOW PANE"
                    activeFocusOnTab:visible&&enabled
                    onTriggered:editor.draft.setPaneVisible(editor.selectedPane,!editor.draft.paneVisible(editor.selectedPane))
                    Keys.onReturnPressed:editor.draft.setPaneVisible(editor.selectedPane,!editor.draft.paneVisible(editor.selectedPane))
                    Keys.onSpacePressed:editor.draft.setPaneVisible(editor.selectedPane,!editor.draft.paneVisible(editor.selectedPane))
                }
                SoulSettingsModeButton{
                    objectName:"soulLayoutPlacePane";width:(parent.width-2)/2;height:parent.height
                    textOnly:true;labelFontSize:9;labelText:editor.draft.paneGroup(editor.selectedPane)?"MOVE STACK":"MOVE PANE"
                    activeFocusOnTab:visible&&enabled
                    onTriggered:editor.draft.placePane(editor.selectedPane,editor.selectedRail)
                    Keys.onReturnPressed:editor.draft.placePane(editor.selectedPane,editor.selectedRail)
                    Keys.onSpacePressed:editor.draft.placePane(editor.selectedPane,editor.selectedRail)
                }
            }
            Row{
                width:parent.width;height:23;spacing:2
                SoulSettingsModeButton{objectName:"soulLayoutPaneEarlier";width:(parent.width-2)/2;height:parent.height;textOnly:true;labelFontSize:9;labelText:"PANE EARLIER";activeFocusOnTab:visible&&enabled;enabled:!!editor.paneRail&&editor.draft.paneSlots(editor.paneRail).indexOf(editor.draft.paneSlotId(editor.selectedPane))>0;onTriggered:editor.draft.reorderPane(editor.selectedPane,-1);Keys.onReturnPressed:editor.draft.reorderPane(editor.selectedPane,-1);Keys.onSpacePressed:editor.draft.reorderPane(editor.selectedPane,-1)}
                SoulSettingsModeButton{objectName:"soulLayoutPaneLater";width:(parent.width-2)/2;height:parent.height;textOnly:true;labelFontSize:9;labelText:"PANE LATER";activeFocusOnTab:visible&&enabled;enabled:!!editor.paneRail&&editor.draft.paneSlots(editor.paneRail).indexOf(editor.draft.paneSlotId(editor.selectedPane))<editor.draft.paneSlots(editor.paneRail).length-1;onTriggered:editor.draft.reorderPane(editor.selectedPane,1);Keys.onReturnPressed:editor.draft.reorderPane(editor.selectedPane,1);Keys.onSpacePressed:editor.draft.reorderPane(editor.selectedPane,1)}
            }
            SoulSettingsModeButton{objectName:"soulLayoutUnstackPane";width:parent.width;height:23;visible:!!editor.draft.paneGroup(editor.selectedPane);textOnly:true;labelFontSize:9;labelText:"UNSTACK P"+editor.selectedPane;activeFocusOnTab:visible;onTriggered:editor.draft.unstackPane(editor.selectedPane);Keys.onReturnPressed:editor.draft.unstackPane(editor.selectedPane);Keys.onSpacePressed:editor.draft.unstackPane(editor.selectedPane)}
            SoulMenuHashText{width:parent.width;text:"ARTBOARD TAB STRIP";color:Colors.yellow;font.pixelSize:10;elide:Text.ElideRight}
            SoulSettingsModeButton{objectName:"soulTabsHideSingle";width:parent.width;height:23;textOnly:true;labelFontSize:9;labelText:"HIDE WITH ONE PAGE";selected:editor.draft.hideSingleTab;activeFocusOnTab:visible&&enabled;onTriggered:editor.draft.setTabVisibility("single",!editor.draft.hideSingleTab);Keys.onReturnPressed:editor.draft.setTabVisibility("single",!editor.draft.hideSingleTab);Keys.onSpacePressed:editor.draft.setTabVisibility("single",!editor.draft.hideSingleTab)}
            SoulSettingsModeButton{objectName:"soulTabsAutoHide";width:parent.width;height:23;textOnly:true;labelFontSize:9;labelText:"AUTO-HIDE TABS";selected:editor.draft.autoHideTabs;activeFocusOnTab:visible&&enabled;onTriggered:editor.draft.setTabVisibility("auto",!editor.draft.autoHideTabs);Keys.onReturnPressed:editor.draft.setTabVisibility("auto",!editor.draft.autoHideTabs);Keys.onSpacePressed:editor.draft.setTabVisibility("auto",!editor.draft.autoHideTabs)}
            SoulMenuHashText{width:parent.width;text:"WORKSPACE SCROLLBARS";color:Colors.yellow;font.pixelSize:10;elide:Text.ElideRight}
            Repeater{
                model:["vertical","horizontal"]
                Row{
                    id:axisRow
                    required property string modelData
                    width:controls.width;height:24;spacing:2
                    Repeater{
                        model:["always","fade","off"]
                        SoulSettingsModeButton{
                            id:scrollMode
                            required property string modelData
                            objectName:"soulScrollbarMode_"+axisRow.modelData+"_"+modelData
                            width:(controls.width-4)/3;height:parent.height
                            textOnly:true;labelFontSize:9
                            labelText:(axisRow.modelData==="vertical"?"V ":"H ")+modelData.toUpperCase()
                            selected:editor.draft.scrollbarMode(axisRow.modelData)===modelData
                            Accessible.name:axisRow.modelData+" scrollbar "+modelData
                            activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                            onActiveFocusChanged:if(activeFocus)viewport.reveal(scrollMode)
                            onTriggered:editor.draft.setScrollbarMode(axisRow.modelData,modelData)
                            Keys.onReturnPressed:editor.draft.setScrollbarMode(axisRow.modelData,modelData)
                            Keys.onSpacePressed:editor.draft.setScrollbarMode(axisRow.modelData,modelData)
                        }
                    }
                }
            }
            SoulMenuHashText{width:parent.width;text:"PANE 6 LIST SCROLLBAR";color:Colors.yellow;font.pixelSize:10;elide:Text.ElideRight}
            Row{
                width:controls.width;height:24;spacing:2
                Repeater{
                    model:["always","fade","overflow"]
                    SoulSettingsModeButton{
                        id:listMode
                        required property string modelData
                        objectName:"soulPane6ListScrollbarMode_"+modelData
                        width:(controls.width-4)/3;height:parent.height
                        textOnly:true;labelFontSize:9;labelText:modelData.toUpperCase()
                        selected:editor.draft.pane6ListScrollbarMode===modelData
                        Accessible.name:"Pane 6 list scrollbar "+modelData
                        activeFocusOnTab:visible&&enabled
                        onActiveFocusChanged:if(activeFocus)viewport.reveal(listMode)
                        onTriggered:editor.draft.setPane6ListScrollbarMode(modelData)
                    }
                }
            }
            SoulMenuHashText{width:parent.width;text:"ALWAYS / fixed gutter • FADE / fixed gutter, reveal on interaction • OVERFLOW / gutter only when needed";color:Colors.white;font.pixelSize:9;wrapMode:Text.Wrap}
        }
    }
    NeonScrollBar{id:bar;objectName:"soulSettingsInternalBar";flickable:editor.externalScrollbars||editor.hotkeysMode?null:viewport;geometryHost:settingsBody;barAreaWidth:8;barHandleWidth:5;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose}
    }
}
