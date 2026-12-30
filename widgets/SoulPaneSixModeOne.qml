import QtQuick
import QtQuick.Controls as Controls
import "../components"
import "SoulToolPacking.js" as Packing
import "SoulTransparencyPaint.js" as Guide

// Independent neutral settings for Pane 6 / Mode 1. No artwork or audio writes.
Item{
    id:root
    objectName:"soulPane6ModeOne"
    required property var draft
    property var viewport:null
    readonly property var board:viewport?.doc.selectedBoard??null
    readonly property int guideOpacity:board?.guideOpacity??100
    function setOpacity(value){return viewport?.doc.setGuideOpacity(value)??false;}
    clip:true
    component Choice:Controls.ComboBox{
        id:choice
        required property int choiceIndex
        objectName:"soulPane6Choice_"+(choiceIndex+1)
        model:["1","2","3"]
        currentIndex:root.draft.pane6Choices[choiceIndex]-1
        font.pixelSize:10;leftPadding:2;rightPadding:8;topPadding:0;bottomPadding:0
        Accessible.name:"Pane 6 choice "+(choiceIndex+1)
        onActivated:index=>root.draft.setPane6Choice(choiceIndex,index+1)
        background:Rectangle{color:Colors.dark;border.color:choice.activeFocus?Colors.yellow:Colors.rose;border.width:1}
        contentItem:GohuText{text:choice.displayText;color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight;leftPadding:choice.leftPadding}
        indicator:GohuText{x:choice.width-width-1;y:0;width:8;height:choice.height;text:"▾";color:Colors.yellow;font.pixelSize:9;verticalAlignment:Text.AlignVCenter}
        delegate:Controls.ItemDelegate{
            required property int index
            required property string modelData
            objectName:"soulPane6Choice_"+(choice.choiceIndex+1)+"Option_"+(index+1)
            width:choice.popup.width;height:24;text:modelData
            highlighted:choice.highlightedIndex===index
        }
        popup.width:Math.max(64,width)
    }
    readonly property bool inlineOpacity:width>=112
    Row{
        id:choiceRow
        anchors.top:parent.top;anchors.left:parent.left
        width:root.inlineOpacity?58:root.width
        height:24;spacing:2
        visible:root.width>=30&&root.height>=24
        Choice{choiceIndex:0;width:root.inlineOpacity?24:Math.floor((choiceRow.width-choiceRow.spacing)*.40);height:choiceRow.height}
        Choice{choiceIndex:1;width:root.inlineOpacity?32:choiceRow.width-choiceRow.spacing-Math.floor((choiceRow.width-choiceRow.spacing)*.40);height:choiceRow.height}
    }
    Item{
        id:opacityRow
        x:root.inlineOpacity?choiceRow.width+2:0;y:root.inlineOpacity?0:choiceRow.height+4
        width:Math.max(0,root.width-x)
        height:24;visible:choiceRow.visible&&root.height>=y+height
        Controls.Slider{
        id:opacitySlider
        objectName:"soulPane6OpacitySlider"
        anchors.left:parent.left;anchors.right:readback.left;anchors.rightMargin:1;anchors.verticalCenter:parent.verticalCenter
        height:16;visible:width>=12
        from:0;to:100;stepSize:1;value:root.guideOpacity;enabled:!!root.board
        leftPadding:3;rightPadding:3;topPadding:0;bottomPadding:0
        Accessible.name:"Pane 6 opacity"
        onMoved:root.setOpacity(value)
        background:Rectangle{
            x:opacitySlider.leftPadding;y:opacitySlider.topPadding+opacitySlider.availableHeight/2-height/2
            width:opacitySlider.availableWidth;height:10;color:Colors.black
            border.color:Colors.dark;border.width:1
            Canvas{
                id:guideTrack
                objectName:"soulPane6OpacityGuideTrack"
                anchors.fill:parent;anchors.margins:1
                readonly property var mode:root.board?.skyGuide??null
                readonly property int seed:root.board?.skySeed??0
                readonly property var stars:root.viewport?.guideStars??[]
                onModeChanged:requestPaint()
                onSeedChanged:requestPaint()
                onStarsChanged:requestPaint()
                onWidthChanged:requestPaint()
                onHeightChanged:requestPaint()
                renderTarget:Canvas.Image
                onPaint:{
                    const ctx=getContext("2d");
                    if(width<=0||height<=0)return;
                    ctx.save();
                    // Paint the real guide at compact scale. AstroTerm uses
                    // the viewport's existing star receipt, not a second request.
                    const span=Math.max(100,width),oy=mode&&mode.mode!=="checker"?(span-height)/2:0;
                    Guide.paint(ctx,width,height,.40,seed,mode,stars,0,oy,span,span,6);
                    const gradient=ctx.createLinearGradient(0,0,width,0);
                    gradient.addColorStop(0,"rgba(0,0,0,0)");
                    gradient.addColorStop(1,"rgba(0,0,0,1)");
                    ctx.globalCompositeOperation="destination-in";
                    ctx.fillStyle=gradient;ctx.fillRect(0,0,width,height);
                    ctx.restore();
                }
            }
        }
        handle:Rectangle{
            objectName:"soulPane6OpacityHandle"
            x:opacitySlider.leftPadding+opacitySlider.visualPosition*(opacitySlider.availableWidth-width)
            y:opacitySlider.topPadding+opacitySlider.availableHeight/2-height/2
            width:6;height:10;color:opacitySlider.pressed?Colors.yellow:Colors.white
            border.width:1;border.color:Colors.rose;radius:0
        }
    }
        GohuText{
            id:readback
            objectName:"soulPane6OpacityReadback"
            anchors.right:arrows.left;anchors.rightMargin:1;anchors.verticalCenter:parent.verticalCenter
            width:root.inlineOpacity?24:Math.min(24,Math.max(16,opacityRow.width*.32));height:parent.height
            text:root.board?root.guideOpacity+"%":"—";font.pixelSize:8;color:Colors.white;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
            WheelHandler{
                target:null;blocking:true;acceptedModifiers:Qt.KeyboardModifierMask
                onWheel:event=>{const delta=event.angleDelta.y||event.pixelDelta.y;if(delta)root.setOpacity(root.guideOpacity+(delta>0?1:-1));event.accepted=true;}
            }
        }
        Column{
            id:arrows
            anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter
            width:root.inlineOpacity?12:Math.min(12,Math.max(8,opacityRow.width*.18));spacing:1
            Repeater{
                model:["▲","▼"]
                ModeButton{
                    required property int index
                    required property string modelData
                    objectName:"soulPane6OpacityArrow_"+(index===0?"up":"down")
                    width:arrows.width;height:11;textOnly:true;bordered:false;labelFontSize:8;labelText:modelData
                    Accessible.name:index===0?"Increase Pane 6 opacity":"Decrease Pane 6 opacity"
                    enabled:!!root.board;onTriggered:root.setOpacity(root.guideOpacity+(index===0?1:-1))
                }
            }
        }
    }
    Item{
        id:lowerHost
        anchors.top:opacityRow.bottom;anchors.topMargin:4;anchors.left:parent.left;anchors.right:parent.right
        height:Math.max(0,Math.min(bodyMinimum+8,root.height-opacityRow.y-opacityRow.height-8-36))
        visible:opacityRow.visible&&height>=16;clip:true
        function plan(w,h){
            const side=w>=190,firstW=side?116:w,choiceW=side?w-firstW-2:w;
            const first=Packing.packing(5,firstW,0,true,5),cols=Math.max(1,Math.min(3,Math.floor(choiceW/30)));
            const single=Math.min(18,Math.max(16,(w-2)/2));
            const clusterW=Math.max(0,w-single-2)+6,cluster=Packing.packing(8,clusterW,0,true,8);
            const firstMin=first?first.rows*18-2+10:10,clusterMin=cluster?cluster.rows*18-2+10:0;
            const choice= Math.ceil(3/cols)*25;
            const minimum=(side?Math.max(firstMin,choice+4):firstMin+choice)+8+Math.max(single,clusterMin);
            const naturalFirst=first?first.height:10,naturalCluster=cluster?cluster.height:0;
            const natural=(side?Math.max(naturalFirst,choice+4):naturalFirst+choice)+8+Math.max(single,naturalCluster);
            const fraction=Math.max(0,Math.min(1,(h-minimum)/Math.max(1,natural-minimum)));
            return {minimum,firstHeight:Math.floor(firstMin+(naturalFirst-firstMin)*fraction),
                clusterHeight:Math.floor(clusterMin+(naturalCluster-clusterMin)*fraction)};
        }
        readonly property real bodyMinimum:plan(width,0).minimum
        readonly property bool scrollNeeded:bodyMinimum>height
        readonly property bool gutter:scrollNeeded&&width>=55
        Flickable{
            id:lowerView;objectName:"soulPane6LowerViewport"
            anchors.fill:parent;anchors.rightMargin:lowerHost.gutter?17:0
            clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
            contentWidth:width;contentHeight:Math.max(height,secondRow.y+secondRow.height)
            interactive:contentHeight>height
            Item{
                id:lowerGrid
                readonly property bool sideBySide:lowerView.width>=190
                width:sideBySide?116:lowerView.width
                readonly property var fit:Packing.packing(5,width,lowerHost.plan(lowerView.width,lowerView.height).firstHeight,false,5)
                readonly property real cell:fit?fit.cell:0
                readonly property int columns:fit?fit.columns:1
                height:fit?fit.height:10
                Repeater{
                    model:5
                    ActionButton{
                        required property int index
                        objectName:"soulPane6LowerButton_"+(index+1)
                        width:lowerGrid.cell;height:width
                        x:(lowerGrid.width-(lowerGrid.columns*(width+2)-2))/2+(index%lowerGrid.columns)*(width+2)
                        y:5+Math.floor(index/lowerGrid.columns)*(height+2)
                        visible:width>=16&&Packing.complete(y,height,lowerView.contentY,lowerView.height)
                        label:"";showLabel:false;accentColor:Colors.white
                        acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                        Accessible.name:"Unassigned Pane 6 button "+(index+1)
                    }
                }
            }
            Item{
                id:lowerChoices
                x:lowerGrid.sideBySide?lowerGrid.width+2:0;y:lowerGrid.sideBySide?4:lowerGrid.height
                width:lowerGrid.sideBySide?lowerView.width-x:lowerView.width;height:Math.ceil(3/columns)*25
                readonly property int columns:Math.max(1,Math.min(3,Math.floor(width/30)))
                Repeater{
                    model:3
                    Choice{
                        required property int index
                        choiceIndex:index+2;width:(lowerChoices.width-(lowerChoices.columns-1)*2)/lowerChoices.columns;height:24
                        x:(index%lowerChoices.columns)*(width+2);y:Math.floor(index/lowerChoices.columns)*25
                        visible:Packing.complete(parent.y+y,height,lowerView.contentY,lowerView.height)
                    }
                }
            }
            Item{
                id:secondRow
                objectName:"soulPane6SecondRow"
                y:Math.max(lowerGrid.height,lowerChoices.y+lowerChoices.height)+4;width:lowerView.width
                readonly property real solitaryCell:Math.min(18,Math.max(16,(width-2)/2))
                readonly property real clusterWidth:Math.max(0,width-solitaryCell-2)
                readonly property var fit:Packing.packing(8,clusterWidth+6,lowerHost.plan(lowerView.width,lowerView.height).clusterHeight,false,8)
                readonly property real cell:fit?fit.cell:0
                readonly property int columns:fit?fit.columns:1
                height:Math.max(solitaryCell,fit?fit.height:0)+4
                ActionButton{
                    objectName:"soulPane6SecondLeft"
                    x:0;y:5;width:secondRow.solitaryCell;height:width
                    visible:width>=16&&Packing.complete(secondRow.y+y,height,lowerView.contentY,lowerView.height)
                    label:"";showLabel:false;accentColor:Colors.white
                    acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                    Accessible.name:"Unassigned Pane 6 second-row left button"
                }
                Repeater{
                    model:8
                    ActionButton{
                        required property int index
                        objectName:"soulPane6SecondRight_"+(index+1)
                        width:secondRow.cell;height:width
                        x:secondRow.width-(secondRow.columns*(width+2)-2)+(index%secondRow.columns)*(width+2)
                        y:5+Math.floor(index/secondRow.columns)*(height+2)
                        visible:width>=16&&Packing.complete(secondRow.y+y,height,lowerView.contentY,lowerView.height)
                        label:"";showLabel:false;accentColor:Colors.white
                        acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                        Accessible.name:"Unassigned Pane 6 second-row right button "+(index+1)
                    }
                }
            }
        }
        NeonScrollBar{
            objectName:"soulPane6LowerScrollbar";flickable:lowerHost.gutter?lowerView:null;geometryHost:lowerHost
            handleStyle:"star";starSceneGraphRenderer:true;edgeInset:1;railWidth:2
            railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false
        }
    }
    Item{
        id:listHost
        objectName:"soulPane6ListHost"
        anchors.top:lowerHost.bottom;anchors.topMargin:4;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
        visible:height>=12;clip:true
        readonly property string mode:root.draft.pane6ListScrollbarMode
        readonly property bool overflow:list.contentHeight>list.height+.1
        readonly property bool reserve:mode!=="overflow"||overflow
        ListView{
            id:list
            objectName:"soulPane6List"
            anchors.fill:parent;anchors.rightMargin:listHost.reserve?listBar.reservedExtent:0
            clip:true;spacing:2;boundsBehavior:Flickable.StopAtBounds
            interactive:listHost.overflow
            model:10
            delegate:AngelActionButton{
                required property int index
                objectName:"soulPane6ListItem_"+(index+1)
                width:list.width;height:24
                label:"ITEM "+(index+1);labelPixelSize:9
                labelHorizontalAlignment:Text.AlignLeft;contentPadding:2
                accentColor:Colors.white;idleBorderColor:Colors.rose
                idleContentGlowColor:Colors.rose;idleSoftGlowColor:Colors.rose
                selected:root.draft.pane6SelectedItem===index+1
                highlightWhenSelected:true;selectedForegroundColor:Colors.magenta;selectedBorderColor:Colors.magenta
                onLeftClicked:root.draft.setPane6ListItem(index+1)
                Accessible.name:"Neutral Pane 6 item "+(index+1)
            }
        }
        NeonScrollBar{
            id:listBar
            objectName:"soulPane6ListScrollbar"
            flickable:list;geometryHost:listHost;accountForContentOrigin:true
            handleStyle:"star";starSceneGraphRenderer:true;edgeInset:1;railWidth:2
            railColor:Colors.orange;handleColor:Colors.rose
            railGlowEnabled:false;handleGlowEnabled:false
            visibilityMode:listHost.mode==="fade"?"reveal":"persistent"
            revealMode:"combined"
            visible:listHost.mode!=="overflow"||listHost.overflow
        }
    }
}
