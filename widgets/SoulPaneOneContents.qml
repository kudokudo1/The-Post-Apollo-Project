import QtQuick
import QtQuick.Controls as Controls
import "../components"
import "SoulToolPacking.js" as Packing

// All five sections belong to numbered pane 1. The native buttons are
// unassigned specimens (exclusive open/closed state, hover and press, no external action).
// The bottom pair are a second square button specimen, with distinct idle faces.
Item{
    id:root
    objectName:"soulPaneOneContents"
    required property var draft
    property var guideViewport:null
    clip:true
    readonly property int minimumCell:16
    // Presentation order is independent of stable tool IDs used by the
    // document, shortcuts and contextual toolbox. Cross-group moves retain IDs.
    readonly property var toolRows:[[[0,0]],...draft.toolRows.map(row=>row.map(id=>id==="pixel"?[-1,0]:id.split(":").map(Number))),[[4,0],[4,1]]]
    readonly property var leadingRows:[0,0,toolRows[2].length>=2&&stableSection(2,0)===3&&stableIndex(2,0)===0&&stableSection(2,1)===3&&stableIndex(2,1)===8?2:0,0]
    property string draggingTool:""
    property int dropGroup:-1
    property int dropIndex:-1
    property real dropX:0
    property real dropY:0
    property real dropWidth:0
    property real dropHeight:2
    property point lastDragPoint:Qt.point(0,0)
    function stableId(section,index){return pixelButton(section,index)?"pixel":stableSection(section,index)+":"+stableIndex(section,index);}
    function cancelToolDrag(){draggingTool="";dropGroup=-1;dropIndex=-1;edgeScroll.stop();}
    function updateToolDrag(point){
        lastDragPoint=point;
        const q=root.mapToItem(body,point.x,Math.max(1,Math.min(root.height-1,point.y)));
        dropGroup=-1;dropIndex=-1;
        if(point.x<0||point.x>bodyView.width||point.y<0||point.y>root.height)return;
        for(let n=1;n<=3;n++){
            const section=groupsRepeater.itemAt(n);
            if(!section||q.y<section.y||q.y>section.y+section.height)continue;
            const view=section.viewItem, cells=view.cellsItem, count=toolRows[n].length;
            let best=1e20, chosen=count, markX=view.x,markY=section.y+view.y,markWidth=view.width,markHeight=2;
            for(let i=0;i<count;i++){
                const cell=cells.cellAt(i);if(!cell)continue;
                const p=cell.mapToItem(body,0,0);
                const middleX=p.x+cell.width/2,middleY=p.y+cell.height/2;
                const distance=Math.pow(q.x-middleX,2)+Math.pow(q.y-middleY,2);
                if(distance<best){
                    best=distance;
                    const horizontal=section.columns>1&&i>=leadingRows[n],after=horizontal?q.x>=middleX:q.y>=middleY;
                    chosen=i+(after?1:0);
                    markX=p.x+(horizontal&&after?cell.width:0)-(horizontal?1:0);markY=p.y+(!horizontal&&after?cell.height:0)-(!horizontal?1:0);markWidth=horizontal?2:cell.width;markHeight=horizontal?cell.height:2;
                }
            }
            dropGroup=n-1;dropIndex=chosen;dropX=markX;dropY=markY;dropWidth=markWidth;dropHeight=markHeight;
            break;
        }
    }
    function finishToolDrag(point){
        updateToolDrag(point);
        const id=draggingTool,group=dropGroup,index=dropIndex;
        cancelToolDrag();
        if(group>=0&&index>=0)draft.movePaneOneTool(id,group,index);
    }
    Timer{id:edgeScroll;interval:35;repeat:true;running:root.draggingTool!=="";onTriggered:{
        const p=root.lastDragPoint,dy=p.y<18?-5:p.y>root.height-18?5:0;
        if(dy){bodyView.contentY=Math.max(0,Math.min(bodyView.contentHeight-bodyView.height,bodyView.contentY+dy));root.updateToolDrag(p);}
    }}
    readonly property var visualCounts:toolRows.map(row=>row.length)
    function stableSection(section,index){return toolRows[section][index][0];}
    function stableIndex(section,index){return toolRows[section][index][1];}
    function pixelButton(section,index){return stableSection(section,index)===-1;}
    function toolName(section,index){if(pixelButton(section,index))return "Pixel Brush";const group=stableSection(section,index);index=stableIndex(section,index);return group===1?["Pen","Pencil","Brush","Eraser","Spray Paint","Magick FX","Blend","Mesh Transform"][index]??"":group===2?["Lasso","Magick Wand","Bucket","Gradient","Shape Selector"][index]??"":group===3?["Select","Figure","Text","Text Bubble","Protractor","Angle Selector","Hand","Eyedropper","Camera"][index]??"":"";}

    function toolGlyph(section,index){const name=toolName(section,index);return name==="Magick FX"?"effects":name==="Magick Wand"?"wand":name.toLowerCase();}

    readonly property int maximumCell:22
    readonly property int spacing:2
    readonly property int padding:3
    readonly property int verticalPadding:5
    readonly property int gutter:17
    function swatchPadding(width){return Math.max(0,Math.min(padding,Math.floor((width-17)/2)));}
    function plan(width,height){
        const w=Math.max(0,Math.min(36,width-2*swatchPadding(width))),compact=w<26,offset=compact ? .25 : .40;
        let side=Math.max(0,Math.min(22,Math.floor((w-(compact?2:4))/(1+offset))));
        function required(s){const tight=compact||s<=16;return s+Math.max(1,Math.round(s*(tight ? .25 : .40)))+2+Math.max(8,Math.floor(s*.42))+(tight?2:4)+8;}
        const minCore=Packing.paneOnePlan(visualCounts.slice(0,4).map(count=>Math.max(1,count)),width,0,leadingRows).height;
        while(side>16&&minCore+required(side)>height)side--;
        const swatchHeight=required(side);
        const core=Packing.paneOnePlan(visualCounts.slice(0,4).map(count=>Math.max(1,count)),width,Math.max(0,height-swatchHeight),leadingRows);
        return {height:core.height+swatchHeight,heights:core.heights.concat([swatchHeight]),groups:core.groups.concat([{columns:2,rows:1,cell:side,height:swatchHeight}])};
    }
    readonly property var ungutteredPlan:plan(width,height)
    readonly property bool needsScroll:ungutteredPlan.height>height+.01
    readonly property bool showGutter:needsScroll&&width>=minimumCell+2*padding+gutter
    readonly property var layoutPlan:showGutter?plan(width-gutter,height):ungutteredPlan
    function sectionStart(index){return layoutPlan.heights.slice(0,index).reduce((a,b)=>a+b,0);}
    Flickable{
        id:bodyView
        objectName:"soulPaneOneBodyViewport"
        anchors.fill:parent
        anchors.rightMargin:root.showGutter?root.gutter:0
        clip:true;boundsBehavior:Flickable.StopAtBounds
        flickableDirection:Flickable.VerticalFlick
        contentWidth:width;contentHeight:root.layoutPlan.height
        interactive:contentHeight>height&&root.draggingTool===""
        Item{
            id:body;width:bodyView.contentWidth;height:bodyView.contentHeight
            Repeater{
                id:groupsRepeater
                model:root.visualCounts
                Item{
                    id:section
                    required property int index
                    required property int modelData
                    objectName:"soulPaneOneSection_"+(index+1)
                    width:body.width;height:root.layoutPlan.heights[index];y:root.sectionStart(index)
                    clip:true
                    readonly property bool first:index===0
                    readonly property bool passive:index===4
                    readonly property int count:modelData
                    readonly property alias viewItem:sectionView
                    readonly property var packed:root.layoutPlan.groups[index]
                    readonly property int columns:packed?packed.columns:1
                    readonly property real cell:packed?packed.cell:0
                    readonly property int rowGap:packed?.spacing??root.spacing
                    readonly property int inset:packed?.verticalPadding??root.verticalPadding
                    Item{
                        id:sectionView
                        readonly property alias cellsItem:cells
                        objectName:"soulPaneOneSectionViewport_"+(section.index+1)
                        x:section.passive?root.swatchPadding(section.width):Packing.paneOnePadding(section.width);y:section.passive?4:section.inset;width:Math.max(0,section.width-2*x);height:Math.max(0,section.height-2*y)
                        function reveal(item){const p=item.mapToItem(body,0,0);bodyView.contentY=Math.max(0,Math.min(bodyView.contentHeight-bodyView.height,p.y<bodyView.contentY?p.y:p.y+item.height>bodyView.contentY+bodyView.height?p.y+item.height-bodyView.height:bodyView.contentY));}
                        Item{
                            id:cells
                            visible:!section.passive
                            readonly property int columns:section.columns
                            readonly property int leading:root.leadingRows[section.index]??0
                            readonly property int rows:leading+Math.ceil((section.count-leading)/columns)
                            function cellAt(i){return cellRepeater.itemAt(i);}
                            width:Math.max(0,Math.min(section.count,columns)*(section.cell+section.rowGap)-section.rowGap)
                            height:Math.max(0,rows*(section.cell+section.rowGap)-section.rowGap)
                            x:Math.max(0,(sectionView.width-width)/2)
                            y:Math.max(0,(sectionView.height-height)/2)
                            Repeater{
                                id:cellRepeater
                                model:section.passive?0:section.count
                                Loader{
                                    id:cellLoader
                                    required property int index
                                    width:section.cell;height:section.cell
                                    x:index<cells.leading?(cells.width-width)/2:((index-cells.leading)%section.columns)*(width+section.rowGap)
                                    y:(index<cells.leading?index:cells.leading+Math.floor((index-cells.leading)/section.columns))*(height+section.rowGap)
                                    active:width>=root.minimumCell&&height>=root.minimumCell
                                    readonly property real worldY:section.y+sectionView.y+cells.y+y
                                    // Never display a cut-off box at either scroll edge.
                                    visible:Packing.complete(worldY,height,bodyView.contentY,bodyView.height)
                                    DragHandler{
                                        id:toolDrag
                                        enabled:section.index>=1&&section.index<=3
                                        target:null;acceptedButtons:Qt.LeftButton;dragThreshold:5
                                        onActiveChanged:{
                                            if(active){root.draggingTool=root.stableId(section.index,cellLoader.index);root.updateToolDrag(cellLoader.mapToItem(root,centroid.position.x,centroid.position.y));}
                                            else if(root.draggingTool!==""){const p=cellLoader.mapToItem(root,centroid.position.x,centroid.position.y);Qt.callLater(()=>{if(root.draggingTool!=="")root.finishToolDrag(p);});}
                                        }
                                        onActiveTranslationChanged:if(active)root.updateToolDrag(cellLoader.mapToItem(root,centroid.position.x,centroid.position.y))
                                        onCanceled:root.cancelToolDrag()
                                    }
                                    sourceComponent:section.passive?squareButton:physicalButton
                                    Component{
                                        id:physicalButton
                                        ActionButton{
                                            id:specimen
                                            objectName:root.pixelButton(section.index,cellLoader.index)?"soulPixelBrushButton":root.stableSection(section.index,cellLoader.index)===0?"soulPaneOneButton":"soulPaneOneSection_"+(root.stableSection(section.index,cellLoader.index)+1)+"_button_"+(root.stableIndex(section.index,cellLoader.index)+1)
                                            width:cellLoader.width;height:cellLoader.height
                                            opacity:root.draggingTool!==""&&root.draggingTool===root.stableId(section.index,cellLoader.index)?.45:1
                                            label:root.toolName(section.index,cellLoader.index)==="Pencil"?"✎":root.toolName(section.index,cellLoader.index)==="Pen"?"✒":"";showLabel:label!=="";labelPixelSize:Math.max(12,Math.min(18,Math.round(width*.95)));contentPadding:2;accentColor:root.toolName(section.index,cellLoader.index)!==""?Colors.cyan:Colors.white
                                            // Capture the untransformed host containing the mirrored glyph.
                                            // Sampling labelItem itself loses its own Scale in the shadow texture.
                                            // The original native glyph, state ink and shared halo stay intact.
                                            labelItem.transform:Scale{origin.x:specimen.labelItem.width/2;xScale:-1}
                                            contentGlowSource:specimen.contentItem
                                            contentGlowEnabled:root.toolName(section.index,cellLoader.index)!=="Magick FX"
                                            trackCustomGlowLocally:specimen.showLabel
                                            Loader{
                                                anchors.fill:parent;active:root.toolName(section.index,cellLoader.index)!==""&&!["Pencil","Pen"].includes(root.toolName(section.index,cellLoader.index))
                                                sourceComponent:root.toolName(section.index,cellLoader.index)==="Camera"?cameraIcon:root.toolName(section.index,cellLoader.index)==="Select"?soulOperationIcon:root.toolName(section.index,cellLoader.index)==="Magick FX"?magickIcon:drawingIcon
                                                Component{id:cameraIcon;Item{CameraGlyph{anchors.centerIn:parent;width:parent.width-3;height:width*.75;compact:true;bodyColor:specimen.foregroundColor;lensColor:bodyColor;ornamentColor:bodyColor}}}
                                                Component{
                                                    id:soulOperationIcon
                                                    Image{
                                                        objectName:"soulOperationArtwork";anchors.centerIn:parent;width:Math.min(parent.width,parent.height);height:width
                                                        source:Qt.resolvedUrl(Qt.colorEqual(specimen.foregroundColor,Colors.black)?"../assets/prism/soul-kudo-compact-active.svg":Qt.colorEqual(specimen.foregroundColor,Colors.magenta)?"../assets/prism/soul-kudo-compact-tool-magenta.svg":Qt.colorEqual(specimen.foregroundColor,Colors.orange)?"../assets/prism/soul-kudo-compact-tool-orange.svg":"../assets/prism/soul-kudo-compact-tool-cyan.svg")
                                                        fillMode:Image.PreserveAspectFit;smooth:true;asynchronous:false;sourceSize:Qt.size(96,96)
                                                    }
                                                }
                                                Component{id:magickIcon;MagickArtwork{
                                                    compactArtwork:true
                                                    wandState:specimen.pressed?"press":specimen.selected?"active":specimen.hovered?"hover":"idle"
                                                    wandGlowState:specimen.selected?"active":specimen.hovered?"hover":"idle"
                                                }}
                                                Component{id:drawingIcon;SoulDrawingToolIcon{tool:root.toolGlyph(section.index,cellLoader.index);ink:specimen.foregroundColor}}
                                            }
                                            selected:root.pixelButton(section.index,cellLoader.index)?root.draft.paneOneActiveButton==="pixel":root.draft.paneButtonOpen(root.stableSection(section.index,cellLoader.index),root.stableIndex(section.index,cellLoader.index))
                                            onLeftClicked:if(root.draggingTool===""){root.pixelButton(section.index,cellLoader.index)?root.draft.togglePixelBrush():root.draft.togglePaneButton(root.stableSection(section.index,cellLoader.index),root.stableIndex(section.index,cellLoader.index));}
                                            onWheel:wheel=>bodyBar.handleWheel(wheel)
                                            acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                                            Accessible.name:root.toolName(section.index,cellLoader.index)||("Unassigned pane 1 section "+(section.index+1)+" button "+(cellLoader.index+1))
                                            Controls.ToolTip.visible:specimen.hovered&&!specimen.pressed&&root.toolName(section.index,cellLoader.index)!==""
                                            Controls.ToolTip.delay:500;Controls.ToolTip.text:root.toolName(section.index,cellLoader.index)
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
                                            onWheel:wheel=>bodyBar.handleWheel(wheel)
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
                        Loader{
                            id:inkPair
                            active:section.passive;anchors.centerIn:parent
                            width:Math.min(sectionView.width,36);height:item?.implicitHeight??0
                            visible:active&&item?.side>=12&&Packing.complete(section.y+sectionView.y+y,height,bodyView.contentY,bodyView.height)
                            sourceComponent:SoulInkSwatches{draft:root.draft.colorDraft;sideLimit:section.cell;guideViewport:root.guideViewport}
                        }
                    }
                }
            }
            Rectangle{
                objectName:"soulToolDropIndicator";z:10
                visible:root.draggingTool!==""&&root.dropGroup>=0
                x:root.dropX;y:root.dropY;width:root.dropWidth;height:root.dropHeight;color:Colors.magenta
            }
            Repeater{
                model:4
                Item{
                    required property int index
                    objectName:"soulPaneOneDivider_"+(index+1)
                    x:Math.min(4,parent.width/4)
                    y:root.sectionStart(index+1)-height/2
                    width:Math.max(0,parent.width-2*x);height:Math.min(5,parent.height/5)
                    clip:true;z:3
                    PrismBorderGlow{anchors.fill:parent;flameMode:true;divider:true;compact:true;strength:.55}
                }
            }
        }
    }
    NeonScrollBar{
        id:bodyBar;objectName:"soulPaneOneBodyScrollbar";flickable:bodyView;visible:root.showGutter;geometryHost:root;handleStyle:"star";starSceneGraphRenderer:true;edgeInset:1;railWidth:2
        railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false
    }
}
