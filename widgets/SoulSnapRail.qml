import QtQuick
import QtQuick.Controls as Controls
import "../components"
import "CreationStationPickerIcons.js" as Icons

// The secondary bar is a local instrument, not a replacement for arbitrary
// rail tools. Three independently adjustable dividers reserve its groups.
Item{
    id:root
    objectName:"soulSnapRail"
    required property var draft
    required property var viewport
    readonly property real desiredWidth:draft.snapRail.history+draft.snapRail.bank+draft.snapRail.dropdown+draft.snapRail.aa+Math.max(165,draft.snapRail.stabilizer)+120
    readonly property real side:Math.max(14,Math.min(28,height-4))
    readonly property int selectedMode:draft.snapGrid.mode
    readonly property var selectedLayer:viewport?.doc.selectedLayer(viewport.doc.selectedBoard)??null
    clip:true
    readonly property bool calibrationAvailable:selectedMode!==1&&selectedMode!==11&&!!viewport?.doc.selectedBoard&&!viewport.doc.pendingStroke&&!viewport.doc.pendingGradient&&!viewport.doc.transformActive
    function choose(mode){
        const doc=viewport?.doc;if(doc&&(doc.pendingStroke||doc.pendingGradient||doc.transformActive))return false;
        return draft.selectSnapMode(mode);
    }
    function recalibrate(){
        if(!calibrationAvailable)return false;
        if(!draft.armSnap(selectedMode,viewport.doc.selectedBoard.id))return false;
        viewport.cancelFlick();viewport.forceActiveFocus();return true;
    }
    Flickable{
        id:strip;objectName:"soulSnapRailScroll";anchors.fill:parent;clip:true;boundsBehavior:Flickable.StopAtBounds
        flickableDirection:Flickable.HorizontalFlick;contentWidth:groups.width;contentHeight:height;interactive:contentWidth>width
        Row{
            id:groups;height:strip.height;spacing:0
            Item{
                width:root.draft.snapRail.history;height:groups.height;clip:true
                Row{
                    anchors.left:parent.left;anchors.leftMargin:2;anchors.verticalCenter:parent.verticalCenter;spacing:2
                    HistoryStep{
                        objectName:"soulSnapUndo";direction:"left";width:root.side;height:width;labelPixelSize:Math.max(11,width-4)
                        decreaseAccentColor:Colors.red;available:!!root.viewport?.doc&&(!!root.viewport.doc.transformDraft||!!root.viewport.rasterJob||!!root.viewport.doc.nextHistoryEntry(true))
                        opacity:available?1:.38;Accessible.name:"Undo last canvas edit";activeFocusOnTab:available
                        onResizeRequested:root.viewport.undoEdit()
                    }
                    HistoryStep{
                        objectName:"soulSnapRedo";direction:"right";width:root.side;height:width;labelPixelSize:Math.max(11,width-4)
                        increaseAccentColor:Colors.green;available:!!root.viewport?.doc&&(!!root.viewport.doc.transformDraft||!!root.viewport.rasterJob||!!root.viewport.doc.nextHistoryEntry(false))
                        opacity:available?1:.38;Accessible.name:"Redo last canvas edit";activeFocusOnTab:available
                        onResizeRequested:root.viewport.redoEdit()
                    }
                }
            }
            Divider{division:"history";low:40;high:180}
            Item{
                id:bank;width:root.draft.snapRail.bank;height:groups.height;clip:true
                Flickable{
                    id:choices;objectName:"soulSnapModeBank";anchors.left:parent.left;anchors.leftMargin:2;anchors.right:star.left;anchors.rightMargin:2;anchors.top:parent.top;anchors.bottom:parent.bottom
                    clip:true;contentWidth:buttons.width;contentHeight:height;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.HorizontalFlick;interactive:contentWidth>width
                    Row{
                        id:buttons;anchors.verticalCenter:parent.verticalCenter;spacing:2
                        Repeater{
                            model:[1,2,6,4,5,3,7,9,8,10,11]
                            ModeButton{
                                id:button;required property int index;required property int modelData
                                readonly property int mode:modelData
                                readonly property string title:(["Off","Parallel lines","Vanishing point from two reference lines","Diverging / radial lines","Concentric circles","Hash grid","Arc through three points","Room / horizon perspective","Point / perspective vanishing grid","3D Perspective camera grid","3D Perspective layer"])[index]
                                objectName:"soulSnapMode_"+mode;width:root.side;height:width;bordered:true
                                selected:root.selectedMode===mode;interactive:true;opacity:1
                                textOnly:true;labelFontSize:mode===1?Math.max(10,width-4):10;labelText:mode===1?"⏻":""
                                customArtwork:mode>=2;customPrimaryGlowSource:symbol;primaryGlowHost:button.customArtwork?symbolSlot:null
                                Accessible.name:title;activeFocusOnTab:interactive&&visible;keyboardActive:activeFocus;keyboardSelected:activeFocus
                                Controls.ToolTip.visible:hovered&&!pressed;Controls.ToolTip.text:title
                                Item{id:symbolSlot;anchors.fill:parent
                                Canvas{
                                    id:symbol;anchors.centerIn:parent;width:Math.max(0,button.width-5);height:width;visible:button.customArtwork;enabled:false
                                    property color ink:button.primaryColor
                                    onInkChanged:requestPaint();onWidthChanged:requestPaint();onHeightChanged:requestPaint()
                                    onPaint:{
                                        const c=getContext("2d");c.reset();c.clearRect(0,0,width,height);if(!visible||width<=0)return;
                                        c.strokeStyle=ink;c.lineWidth=1.3;c.beginPath();
                                        if(button.mode===2){for(let y of [.2,.5,.8]){c.moveTo(1,height*y);c.lineTo(width-1,height*y);}}
                                        else if(button.mode===3){for(let p of [.25,.5,.75]){c.moveTo(width*p,1);c.lineTo(width*p,height-1);c.moveTo(1,height*p);c.lineTo(width-1,height*p);}}
                                        else if(button.mode===6){for(const x of [.08,.32,.68,.92]){c.moveTo(width*.5,height*.18);c.lineTo(width*x,height*.93);}c.moveTo(width*.5-1,height*.18);c.lineTo(width*.5+1,height*.18);}
                                        else if(button.mode===5){for(const r of [.12,.27,.43]){c.moveTo(width/2+width*r,height/2);c.arc(width/2,height/2,width*r,0,Math.PI*2);}}
                                        else if(button.mode===7){c.moveTo(1,height*.8);c.quadraticCurveTo(width/2,-height*.6,width-1,height*.8);}
                                        else if(button.mode===11){c.strokeRect(width*.15,height*.28,width*.50,height*.55);c.strokeRect(width*.35,height*.12,width*.50,height*.55);for(const p of [[.15,.28],[.65,.28],[.15,.83],[.65,.83]]){c.moveTo(width*p[0],height*p[1]);c.lineTo(width*(p[0]+.2),height*(p[1]-.16));}}
                                        else if(button.mode===10){const cx=width*.48,cy=height*.4;c.moveTo(cx,cy);c.lineTo(width*.12,height*.16);c.moveTo(cx,cy);c.lineTo(width*.9,height*.18);c.moveTo(cx,cy);c.lineTo(cx,height*.95);c.moveTo(width*.12,height*.16);c.lineTo(width*.12,height*.62);c.lineTo(cx,height*.95);c.lineTo(width*.9,height*.62);c.lineTo(width*.9,height*.18);}
                                        else if(button.mode===9){c.moveTo(1,height*.27);c.lineTo(width-1,height*.27);for(const x of [.04,.25,.5,.75,.96]){c.moveTo(width/2,height*.27);c.lineTo(width*x,height-1);}for(const y of [.48,.64,.8]){c.moveTo(1,height*y);c.lineTo(width-1,height*y);}}
                                        else if(button.mode===8){for(const x of [.1,.9])for(const q of [.2,.5,.8]){c.moveTo(x*width,height*.15);c.lineTo(width*q,height-1);}c.moveTo(1,height*.15);c.lineTo(width-1,height*.15);}
                                        else {for(let a=0;a<Math.PI*2;a+=Math.PI/4){c.moveTo(width/2,height/2);c.lineTo(width/2+Math.cos(a)*(width*.45),height/2+Math.sin(a)*(height*.45));}}
                                        c.stroke();
                                    }
                                }
                                }
                                onTriggered:root.choose(mode)
                                Keys.onReturnPressed:if(interactive)root.choose(mode)
                                Keys.onSpacePressed:if(interactive)root.choose(mode)
                                onWheel:wheel=>{if(choices.contentWidth>choices.width){choices.contentX=Math.max(0,Math.min(choices.contentWidth-choices.width,choices.contentX-(wheel.pixelDelta.x||wheel.pixelDelta.y||wheel.angleDelta.y/120*24)));wheel.accepted=true;}else wheel.accepted=false;}
                            }
                        }
                    }
                }
                ModeButton{
                    id:star;objectName:"soulSnapReservedStar";anchors.right:parent.right;anchors.rightMargin:3;anchors.verticalCenter:parent.verticalCenter;width:root.side;height:width
                    bordered:false;textOnly:true;labelText:"";customArtwork:true;customPrimaryGlowSource:starArt;primaryGlowHost:starSlot
                    idleFillColor:"transparent";hoveredFillColor:"transparent";selectedFillColor:"transparent";pressedFillColor:"transparent";perimeterGlowColor:"transparent"
                    interactive:root.calibrationAvailable;selected:!!root.draft.snapCalibration;opacity:interactive?1:.5;Accessible.name:"Reset / Recalibrate active snap guide"
                    activeFocusOnTab:interactive;Controls.ToolTip.visible:hovered;Controls.ToolTip.text:"Recalibrate guide (Escape restores prior)"
                    Item{id:starSlot;anchors.fill:parent
                    Canvas{id:starArt;anchors.fill:parent;enabled:false;property color ink:star.primaryColor;onInkChanged:requestPaint();onWidthChanged:requestPaint();onHeightChanged:requestPaint()
                        onPaint:{const c=getContext("2d");c.reset();c.clearRect(0,0,width,height);Icons.fillSolarStar(c,width/2,height/2,Math.max(2,width*.42),ink);}}
                    }
                    onTriggered:root.recalibrate()
                    Keys.onReturnPressed:if(interactive)root.recalibrate()
                    Keys.onSpacePressed:if(interactive)root.recalibrate()
                }
            }
            Divider{division:"bank";low:88;high:420}
            Item{
                width:root.draft.snapRail.dropdown;height:groups.height;clip:true
                SoulCanvasCombo{
                    objectName:"soulSnapGestureDropdown";anchors.left:parent.left;anchors.leftMargin:2;anchors.right:parent.right;anchors.rightMargin:2;anchors.verticalCenter:parent.verticalCenter
                    height:root.side;model:["Freehand"];currentIndex:0;minimumPopupWidth:96
                    // Freehand is the existing drawing gesture. No alternate
                    // modes or additional owner state until they are defined.
                    Accessible.name:"Drawing gesture"
                }
            }
            Divider{division:"dropdown";low:48;high:220}
            Item{
                width:root.draft.snapRail.aa;height:groups.height;clip:true
                Row{
                    anchors.left:parent.left;anchors.leftMargin:3;anchors.verticalCenter:parent.verticalCenter;spacing:3
                    ModeButton{
                        id:aa;objectName:"soulSnapAntialias";width:root.side;height:width;textOnly:true;bordered:true;labelFontSize:10
                        readonly property bool supported:typeof root.draft.antiAliasAvailable==="function"&&root.draft.antiAliasAvailable(root.draft.activeStrokeKey,root.selectedLayer)
                        readonly property bool checked:supported&&root.draft.antiAliasFor(root.draft.activeStrokeKey)
                        labelText:"";selected:checked;interactive:supported;opacity:supported?1:.4
                        customArtwork:true;customPrimaryGlowSource:aaCheck;primaryGlowHost:aaCheckHost
                        Item{id:aaCheckHost;anchors.fill:parent
                            SoulRailCheckmark{id:aaCheck;objectName:"aaCheck";anchors.centerIn:parent;width:Math.max(0,aa.width-5);height:width;checked:aa.checked;ink:aa.primaryColor}
                        }
                        Accessible.name:"Anti-aliasing"+(supported?(checked?" enabled":" disabled"):" unavailable")
                        activeFocusOnTab:supported;onTriggered:root.draft.setAntiAlias(root.draft.activeStrokeKey,!checked,root.selectedLayer)
                        Keys.onReturnPressed:if(supported)root.draft.setAntiAlias(root.draft.activeStrokeKey,!checked,root.selectedLayer)
                        Keys.onSpacePressed:if(supported)root.draft.setAntiAlias(root.draft.activeStrokeKey,!checked,root.selectedLayer)
                    }
                    GohuText{height:aa.height;text:"ANTI-ALIASING";font.pixelSize:9;color:Colors.cyan;opacity:aa.supported?1:.42;verticalAlignment:Text.AlignVCenter}
                }
            }
            Divider{division:"aa";low:60;high:220}
            Item{
                width:Math.max(165,root.draft.snapRail.stabilizer);height:groups.height;clip:true
                readonly property bool supported:typeof root.draft.stabilizerAvailable==="function"&&root.draft.stabilizerAvailable(root.draft.activeStrokeKey)&&root.selectedMode===1
                GohuText{id:stabilizerLabel;objectName:"soulSnapStabilizerLabel";anchors.left:parent.left;anchors.leftMargin:3;anchors.verticalCenter:parent.verticalCenter;text:"Stabilizer (Universal)";font.pixelSize:9;color:Colors.cyan;opacity:parent.supported?1:.42}
                SoulSnapStabilizerControl{
                    objectName:"soulSnapStabilizer";anchors.left:stabilizerLabel.right;anchors.leftMargin:3;anchors.right:parent.right;anchors.rightMargin:3;anchors.verticalCenter:parent.verticalCenter;height:root.side
                    enabled:parent.supported;opacity:enabled?1:.42;Controls.ToolTip.visible:!enabled&&root.selectedMode!==1;Controls.ToolTip.text:"Stabilizer paused for snapped paths";value:typeof root.draft.stabilizerFor==="function"?root.draft.stabilizerFor(root.draft.activeStrokeKey):0
                    onValueRequested:next=>root.draft.setStabilizer(root.draft.activeStrokeKey,next)
                }
            }
            Divider{division:"stabilizer";low:165;high:260}
            Item{
                width:95;height:groups.height
                Row{anchors.left:parent.left;anchors.leftMargin:3;anchors.verticalCenter:parent.verticalCenter;spacing:3
                    ModeButton{
                        id:soft;objectName:"soulSnapSoftEdge";width:root.side;height:width;textOnly:true;bordered:true;labelFontSize:10
                        readonly property bool supported:typeof root.draft.softEdgeAvailable==="function"&&root.draft.softEdgeAvailable(root.draft.activeStrokeKey,root.selectedLayer)
                        readonly property bool checked:supported&&root.draft.softEdgeFor(root.draft.activeStrokeKey)
                        labelText:"";selected:checked;interactive:supported;opacity:supported?1:.4
                        customArtwork:true;customPrimaryGlowSource:softCheck;primaryGlowHost:softCheckHost
                        Item{id:softCheckHost;anchors.fill:parent
                            SoulRailCheckmark{id:softCheck;objectName:"softCheck";anchors.centerIn:parent;width:Math.max(0,soft.width-5);height:width;checked:soft.checked;ink:soft.primaryColor}
                        }
                        Accessible.name:"Soft Edge"+(supported?(checked?" enabled":" disabled"):" unavailable")
                        Accessible.description:root.draft.activeStrokeKey==="pixel"?"Integer pixel core with a one-cell fractional-alpha fringe":"Feathered stroke edge; 1-bit remains binary"
                        activeFocusOnTab:supported;onTriggered:root.draft.setSoftEdge(root.draft.activeStrokeKey,!checked,root.selectedLayer)
                        Keys.onReturnPressed:if(supported)root.draft.setSoftEdge(root.draft.activeStrokeKey,!checked,root.selectedLayer)
                        Keys.onSpacePressed:if(supported)root.draft.setSoftEdge(root.draft.activeStrokeKey,!checked,root.selectedLayer)
                    }
                    GohuText{height:soft.height;text:"SOFT EDGE";font.pixelSize:9;color:Colors.cyan;opacity:soft.supported?1:.42;verticalAlignment:Text.AlignVCenter}
                }
            }
        }
    }
    // Same quiet face and rim-only halo as adjacent mode tools. Directional
    // red/green glyph identity remains, but never fills the backing itself.
    component HistoryStep:ResizeButton{
        washSafePerimeter:true;perimeterGlowEnabled:true;wideGlowEnabled:false
        pressedFillColor:Colors.magenta
    }
    component Divider:Item{
        id:divider
        required property string division
        required property int low
        required property int high
        objectName:"soulSnapDivider_"+division;width:5;height:groups.height
        Rectangle{anchors.centerIn:parent;width:1;height:Math.max(0,parent.height-4);color:drag.pressed?Colors.yellow:Colors.orange}
        MouseArea{
            id:drag;anchors.fill:parent;acceptedButtons:Qt.LeftButton;preventStealing:true;cursorShape:Qt.SizeHorCursor;hoverEnabled:true
            property real start:0;property int original:0
            onPressed:mouse=>{start=mapToItem(root,mouse.x,mouse.y).x;original=Math.max(divider.low,root.draft.snapRail[divider.division]);}
            onPositionChanged:mouse=>{if(pressed)root.draft.resizeSnapDivision(divider.division,Math.max(divider.low,Math.min(divider.high,original+mapToItem(root,mouse.x,mouse.y).x-start)));}
        }
    }
}
