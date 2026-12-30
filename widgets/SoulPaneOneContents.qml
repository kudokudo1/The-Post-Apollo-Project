import QtQuick
import "../components"

// All five sections belong to numbered pane 1. The native buttons are
// unassigned specimens (exclusive open/closed state, hover and press, no external action).
// The bottom pair are a second square button specimen, with distinct idle faces.
Item{
    id:root
    objectName:"soulPaneOneContents"
    required property var draft
    clip:true
    Flickable{
        id:bodyView
        objectName:"soulPaneOneBodyViewport"
        anchors.fill:parent
        anchors.rightMargin:bodyBar.scrollable?bodyBar.reservedExtent:0
        clip:true;boundsBehavior:Flickable.StopAtBounds
        flickableDirection:Flickable.VerticalFlick
        contentWidth:width;contentHeight:Math.max(height,140)
        interactive:contentHeight>height
        Item{
            id:body;width:bodyView.contentWidth;height:bodyView.contentHeight
            readonly property real sectionHeight:height/5
            Repeater{
                model:root.draft.paneOneCounts
                Item{
                    id:section
                    required property int index
                    required property int modelData
                    objectName:"soulPaneOneSection_"+(index+1)
                    width:body.width;height:body.sectionHeight;y:index*height
                    clip:true
                    readonly property bool first:index===0
                    readonly property bool passive:index===4
                    readonly property int count:modelData
                    readonly property real baseWidth:Math.max(0,width-6)
                    readonly property real baseHeight:Math.max(0,height-6)
                    readonly property int baseColumns:first?1:Math.max(1,Math.min(2,Math.floor((baseWidth+2)/24)))
                    readonly property real baseCell:Math.max(0,Math.min(22,(baseWidth-(baseColumns-1)*2)/baseColumns))
                    readonly property bool overflow:Math.ceil(count/baseColumns)*(baseCell+2)-2>baseHeight
                    readonly property real usableWidth:Math.max(0,baseWidth-(overflow?17:0))
                    readonly property int columns:first?1:Math.max(1,Math.min(2,Math.floor((usableWidth+2)/24)))
                    readonly property real cell:Math.max(0,Math.min(22,(usableWidth-(columns-1)*2)/columns))
                    Flickable{
                        id:sectionView
                        objectName:"soulPaneOneSectionViewport_"+(section.index+1)
                        x:3;y:3;width:section.usableWidth;height:section.baseHeight
                        contentWidth:width;contentHeight:Math.max(height,cells.implicitHeight)
                        clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
                        interactive:contentHeight>height
                        function reveal(item){const p=item.mapToItem(sectionView,0,0);contentY=Math.max(0,Math.min(contentHeight-height,contentY+(p.y<0?p.y:p.y+item.height>height?p.y+item.height-height:0)));}
                        Grid{
                            id:cells
                            columns:section.columns;spacing:2
                            x:Math.max(0,(sectionView.width-implicitWidth)/2)
                            y:Math.max(0,(sectionView.height-implicitHeight)/2)
                            Repeater{
                                model:section.count
                                Loader{
                                    id:cellLoader
                                    required property int index
                                    width:section.cell;height:section.cell
                                    active:width>=6&&height>=6
                                    sourceComponent:section.passive?squareButton:physicalButton
                                    Component{
                                        id:physicalButton
                                        ActionButton{
                                            id:specimen
                                            objectName:section.first?"soulPaneOneButton":"soulPaneOneSection_"+(section.index+1)+"_button_"+(cellLoader.index+1)
                                            width:cellLoader.width;height:cellLoader.height
                                            label:"";showLabel:false;accentColor:Colors.white
                                            selected:root.draft.paneButtonOpen(section.index,cellLoader.index)
                                            onLeftClicked:root.draft.togglePaneButton(section.index,cellLoader.index)
                                            acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                                            Accessible.name:"Unassigned pane 1 section "+(section.index+1)+" button "+(cellLoader.index+1)
                                            activeFocusOnTab:visible&&enabled
                                            onActiveFocusChanged:if(activeFocus)sectionView.reveal(specimen)
                                        }
                                    }
                                    Component{
                                        id:squareButton
                                        ActionButton{
                                            id:square
                                            objectName:"soulPaneOneSquareButton_"+(cellLoader.index+1)
                                            width:cellLoader.width;height:cellLoader.height
                                            label:"";showLabel:false
                                            accentColor:Colors.white
                                            selected:root.draft.paneButtonOpen(section.index,cellLoader.index)
                                            onLeftClicked:root.draft.togglePaneButton(section.index,cellLoader.index)
                                            idleFillColor:cellLoader.index===0?Colors.dark:Colors.white
                                            idleBorderColor:Colors.white;idleBorderWidth:1
                                            acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                                            Accessible.name:"Unassigned pane 1 square button "+(cellLoader.index+1)
                                            activeFocusOnTab:visible&&enabled
                                            onActiveFocusChanged:if(activeFocus)sectionView.reveal(square)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    NeonScrollBar{
                        objectName:"soulPaneOneSectionScrollbar_"+(section.index+1)
                        flickable:section.overflow?sectionView:null
                        geometryHost:section;handleStyle:"star";starSceneGraphRenderer:true;edgeInset:1;railWidth:2
                        railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false
                    }
                }
            }
            Repeater{
                model:4
                Item{
                    required property int index
                    objectName:"soulPaneOneDivider_"+(index+1)
                    x:Math.min(4,parent.width/4)
                    y:parent.height*(index+1)/5-height/2
                    width:Math.max(0,parent.width-2*x);height:Math.min(5,parent.height/5)
                    clip:true;z:3
                    PrismBorderGlow{anchors.fill:parent;flameMode:true;divider:true;compact:true;strength:.55}
                }
            }
        }
    }
    NeonScrollBar{
        id:bodyBar;objectName:"soulPaneOneBodyScrollbar";flickable:bodyView;geometryHost:root;handleStyle:"star";starSceneGraphRenderer:true;edgeInset:1;railWidth:2
        railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false
    }
}
