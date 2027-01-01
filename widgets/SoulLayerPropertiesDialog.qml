import QtQuick
import QtQuick.Controls as Controls
import "../components"
import "SoulBlendPolicy.js" as Blend
import "SoulHalftonePolicy.js" as Tone
import "SoulAdjustmentPolicy.js" as Adjustment

// A local, exact layer property draft. Type-specific fields are real owner
// values; no conversion, drawing, or effect activation on open/cancel.
Controls.Popup{
    id:panel
    objectName:"soulLayerPropertiesDialog"
    required property var owner
    property string targetBoard:""
    property string targetLayer:""
    property string layerKind:""
    property bool folderMode:false
    property var expected:null
    property var tags:[]
    property bool coverage:false
    property bool halftone:false
    property bool adjustment:false
    readonly property bool fillRecipeAvailable:!folderMode&&owner?.isFillLayer(selected)===true
    readonly property bool shapeFillAvailable:!folderMode&&owner?.shapeFillLayer(selected)===true
    property bool shapeFillEnabled:false
    readonly property bool rulerFrame:owner?.isRulerFrame(selected)??false
    readonly property bool fillAvailable:!folderMode&&owner?.layerFillSupported(selected)===true&&!owner.printMark(owner.selectedBoard)
    property bool positionLocked:false
    readonly property bool positionLockAvailable:!folderMode&&owner?.positionLockEligible(owner.selectedBoard,selected)===true
    property bool draftLayer:false
    property string notice:""
    property bool maskEnabled:false
    property bool maskExists:false
    readonly property var selected:folderMode?owner?.folders(owner.selectedBoard).find(v=>v.id===targetLayer)??null:owner?.layerList(owner.selectedBoard).find(v=>v.id===targetLayer)??null
    readonly property bool targetMatches:owner?.selectedBoard?.id===targetBoard&&selected?.id===targetLayer
    readonly property bool editable:targetMatches&&!(folderMode?owner.folderLocked(owner.selectedBoard,targetLayer):owner.layerLocked(owner.selectedBoard,selected))&&!owner.pendingStroke&&!owner.pendingRaster&&!owner.pendingGradient&&!owner.pendingBlend&&!owner.transformDraft&&!owner.maskEditing
    signal styleRequested(string boardId,string layerId)
    signal maskRequested(string boardId,string layerId)
    popupType:Controls.Popup.Item;focus:true
    width:Math.max(160,Math.min(280,(parent?.Window.width??290)-10))
    height:Math.min(400,Math.max(145,(parent?.Window.height??410)-10),body.implicitHeight+64)
    margins:5;padding:5
    closePolicy:Controls.Popup.CloseOnEscape|Controls.Popup.CloseOnPressOutside
    background:Rectangle{color:Colors.black;border.width:1;border.color:Colors.rose;PrismBorderGlow{anchors.fill:parent;compact:true;flameMode:true;strength:.65}}
    function edit(board,layer){
        if(!board||!layer)return false;
        folderMode=false;targetBoard=board.id;targetLayer=layer.id;expected=owner.layerPropertiesRecord(layer);
        layerKind=owner.layerType(layer);coverage=owner.coverageLayer(layer);halftone=layer.storageType==="halftone";adjustment=owner.adjustmentLayer(layer);
        tags=owner.tagList(board);positionLocked=layer.positionLocked===true;draftLayer=layer.draftLayer===true;maskExists=!!layer.mask;maskEnabled=!!layer.mask?.enabled;
        if(owner.isFillLayer(layer))recipeFields.load(layer.content[0].recipe);
        else if(owner.shapeFillLayer(layer)){shapeFillEnabled=layer.content[0].figure.fill;recipeFields.load(owner.shapeFillRecipe(layer.content[0].figure));}
        nameField.text=layer.name;opacityField.text=String(layer.opacity);fillField.text=String(layer.fill??100);
        blend.currentIndex=Math.max(0,Blend.modes.findIndex(m=>m.id===(layer.blendMode??"normal")));
        tag.currentIndex=Math.max(0,tags.findIndex(t=>t.id===(layer.tagId??"none")));
        tintField.text=layer.coverageTint??"#000000";
        const t=Tone.normalize(layer.halftoneRecipe)??Tone.defaults();
        shape.currentIndex=["circle","square","diamond"].indexOf(t.shape);
        spacingField.text=String(t.spacing);sizeField.text=String(t.size);angleField.text=String(t.angle);originXField.text=String(t.originX);originYField.text=String(t.originY);
        const a=Adjustment.valid(layer.adjustment)?layer.adjustment:Adjustment.defaults();
        brightnessField.text=String(a.brightness);contrastField.text=String(a.contrast);hueField.text=String(a.hue);saturationField.text=String(a.saturation);
        notice="";form.contentY=0;open();return true;
    }
    function editFolder(board,folder){
        if(!board||!folder)return false;
        folderMode=true;targetBoard=board.id;targetLayer=folder.id;expected=owner.folderPropertiesRecord(folder);
        layerKind="Folder";coverage=false;halftone=false;adjustment=false;draftLayer=false;maskExists=false;tags=[];
        nameField.text=folder.name;opacityField.text=String(folder.opacity??100);notice="";form.contentY=0;open();return true;
    }
    function apply(){
        if(!editable){notice="LAYER CHANGED OR LOCKED";return false;}
        if(folderMode){if(!nameField.text.trim()||!opacityField.valid||!owner.setFolderProperties(targetBoard,targetLayer,expected,{name:nameField.text,opacity:Number(opacityField.text)})){notice=owner.notice||"CHECK PROPERTY VALUES";return false;}close();return true;}
        const input={name:nameField.text,opacity:Number(opacityField.text),blendMode:adjustment?"normal":Blend.modes[blend.currentIndex]?.id,tagId:tags[tag.currentIndex]?.id,draftLayer:draftLayer};
        if(!nameField.text.trim()||!opacityField.valid||fillAvailable&&!fillField.valid||coverage&&!tintField.valid||halftone&&![spacingField,sizeField,angleField,originXField,originYField].every(v=>v.valid)||adjustment&&![brightnessField,contrastField,hueField,saturationField].every(v=>v.valid)){notice="CHECK PROPERTY VALUES";return false;}
        if(shapeFillAvailable){if(!recipeFields.valid){notice="CHECK SHAPE FILL RECIPE";return false;}input.shapeFill={enabled:shapeFillEnabled,recipe:recipeFields.value};}
        if(fillRecipeAvailable){if(!recipeFields.valid){notice="CHECK FILL RECIPE VALUES";return false;}input.fillRecipe=recipeFields.value;}
        if(positionLockAvailable)input.positionLocked=positionLocked;
        if(fillAvailable)input.fill=Number(fillField.text);
        if(coverage)input.coverageTint=tintField.text;
        if(halftone)input.halftoneRecipe={version:1,shape:["circle","square","diamond"][shape.currentIndex],spacing:Number(spacingField.text),size:Number(sizeField.text),angle:Number(angleField.text),originX:Number(originXField.text),originY:Number(originYField.text)};
        if(adjustment)input.adjustment={version:1,brightness:Number(brightnessField.text),contrast:Number(contrastField.text),hue:Number(hueField.text),saturation:Number(saturationField.text)};
        if(!owner.setLayerProperties(targetBoard,targetLayer,expected,input)){notice=owner.notice;return false;}
        close();return true;
    }
    component Field:Item{
        id:field
        required property string caption
        required property string inputName
        property alias text:input.text
        property alias validator:input.validator
        property alias maximumLength:input.maximumLength
        readonly property bool valid:input.acceptableInput&&input.text.length>0
        width:parent.width;height:24
        GohuText{width:Math.min(90,parent.width*.4);height:parent.height;text:field.caption;color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight}
        Rectangle{
            x:Math.min(90,parent.width*.4);width:parent.width-x;height:parent.height
            color:Colors.dark;border.width:1;border.color:input.activeFocus?Colors.yellow:Colors.rose
            ApolloTextInput{id:input;objectName:field.inputName;anchors.fill:parent;anchors.margins:3;selectByMouse:true;clip:true;color:Colors.white;font.pixelSize:10;verticalAlignment:TextInput.AlignVCenter;enabled:panel.editable;maximumLength:48;Accessible.name:field.caption}
        }
    }
    component FormButton:ModeButton{onWheel:wheel=>scrollbar.handleWheel(wheel)}
    Column{
        anchors.fill:parent;spacing:3
        GohuText{width:parent.width;height:17;text:"LAYER PROPERTIES · "+panel.layerKind.toUpperCase();color:Colors.yellow;font.pixelSize:11;elide:Text.ElideRight}
        Item{
            id:host;width:parent.width;height:Math.max(20,parent.height-60)
            readonly property bool overflow:form.contentHeight>form.height+.1
            Flickable{
                id:form;objectName:"soulLayerPropertiesScroll";anchors.fill:parent;anchors.rightMargin:host.overflow?scrollbar.reservedExtent:0
                contentWidth:width;contentHeight:body.implicitHeight;clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
                Column{
                    id:body;width:form.width;spacing:4
                    Field{id:nameField;caption:"Name";inputName:"soulLayerPropertyName";maximumLength:48}
                    Field{id:opacityField;caption:"Opacity %";inputName:"soulLayerPropertyOpacity";maximumLength:3;validator:IntValidator{bottom:0;top:100}}
                    Field{id:fillField;caption:"Fill %";inputName:"soulLayerPropertyFill";visible:panel.fillAvailable;maximumLength:3;validator:IntValidator{bottom:0;top:100}}
                    Row{
                        width:parent.width;height:24;visible:!panel.folderMode&&!panel.adjustment&&!panel.rulerFrame
                        GohuText{width:Math.min(90,parent.width*.4);height:parent.height;text:"Blend";color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
                        SoulCanvasCombo{id:blend;objectName:"soulLayerPropertyBlend";width:parent.width-parent.children[0].width;height:24;model:Blend.modes;textRole:"label";enabled:panel.editable}
                    }
                    Row{
                        width:parent.width;height:24;visible:!panel.folderMode
                        GohuText{width:Math.min(90,parent.width*.4);height:parent.height;text:"Tag";color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
                        SoulCanvasCombo{id:tag;objectName:"soulLayerPropertyTag";width:parent.width-parent.children[0].width;height:24;model:panel.tags;textRole:"name";squareSwatches:true;starGroups:panel.tags.map(t=>[t.hex]);enabled:panel.editable}
                    }
                    FormButton{objectName:"soulShapeFillEnabled";visible:panel.shapeFillAvailable;width:parent.width;height:24;textOnly:true;bordered:true;labelText:"Shape Fill · "+(panel.shapeFillEnabled?"ON":"OFF");selected:panel.shapeFillEnabled;enabled:panel.editable;onTriggered:panel.shapeFillEnabled=!panel.shapeFillEnabled}
                    SoulFillRecipeFields{id:recipeFields;visible:panel.fillRecipeAvailable||panel.shapeFillAvailable;width:parent.width;editable:panel.editable}
                    FormButton{objectName:"soulLayerPropertyPositionLock";visible:panel.positionLockAvailable;width:parent.width;height:24;textOnly:true;bordered:true;labelText:"Lock Position · "+(panel.positionLocked?"ON":"OFF");selected:panel.positionLocked;enabled:panel.editable;onTriggered:panel.positionLocked=!panel.positionLocked}
                    FormButton{objectName:"soulLayerPropertyDraft";visible:!panel.folderMode&&!panel.rulerFrame;width:parent.width;height:24;textOnly:true;bordered:true;labelText:"Draft Layer · "+(panel.draftLayer?"ON":"OFF");selected:panel.draftLayer;enabled:panel.editable;onTriggered:panel.draftLayer=!panel.draftLayer}
                    GohuText{width:parent.width;height:24;visible:!panel.folderMode&&!panel.rulerFrame;text:"Draft remains visible here; excluded from artwork exports.";color:Colors.white;font.pixelSize:9;wrapMode:Text.Wrap}
                    Column{
                        width:parent.width;spacing:3;visible:panel.coverage
                        Field{id:tintField;caption:"Tint HEX";inputName:"soulLayerPropertyTint";maximumLength:7;validator:RegularExpressionValidator{regularExpression:/^#[0-9a-fA-F]{6}$/}}
                        Rectangle{width:parent.width;height:10;color:tintField.valid?tintField.text:Colors.dark;border.width:1;border.color:Colors.rose}
                    }
                    Column{
                        width:parent.width;spacing:3;visible:panel.halftone
                        GohuText{width:parent.width;height:15;text:"HALFTONE SCREEN";color:Colors.yellow;font.pixelSize:10}
                        SoulCanvasCombo{id:shape;objectName:"soulLayerPropertyHalftoneShape";width:parent.width;height:24;model:["Circle","Square","Diamond"];enabled:panel.editable}
                        Field{id:spacingField;caption:"Spacing px";inputName:"soulLayerPropertyHalftoneSpacing";maximumLength:2;validator:IntValidator{bottom:3;top:64}}
                        Field{id:sizeField;caption:"Size %";inputName:"soulLayerPropertyHalftoneSize";maximumLength:3;validator:IntValidator{bottom:25;top:200}}
                        Field{id:angleField;caption:"Angle °";inputName:"soulLayerPropertyHalftoneAngle";maximumLength:3;validator:IntValidator{bottom:0;top:179}}
                        Field{id:originXField;caption:"Origin X";inputName:"soulLayerPropertyHalftoneOriginX";maximumLength:8;validator:IntValidator{bottom:-1000000;top:1000000}}
                        Field{id:originYField;caption:"Origin Y";inputName:"soulLayerPropertyHalftoneOriginY";maximumLength:8;validator:IntValidator{bottom:-1000000;top:1000000}}
                    }
                    Column{
                        width:parent.width;spacing:3;visible:panel.adjustment
                        GohuText{width:parent.width;height:15;text:"ADJUSTMENT";color:Colors.yellow;font.pixelSize:10}
                        Field{id:brightnessField;caption:"Brightness";inputName:"soulLayerPropertyBrightness";maximumLength:4;validator:IntValidator{bottom:-100;top:100}}
                        Field{id:contrastField;caption:"Contrast";inputName:"soulLayerPropertyContrast";maximumLength:4;validator:IntValidator{bottom:-100;top:100}}
                        Field{id:hueField;caption:"Hue °";inputName:"soulLayerPropertyHue";maximumLength:4;validator:IntValidator{bottom:-180;top:180}}
                        Field{id:saturationField;caption:"Saturation";inputName:"soulLayerPropertySaturation";maximumLength:4;validator:IntValidator{bottom:-100;top:100}}
                    }
                    FormButton{
                        objectName:"soulLayerPropertyStyle";visible:!panel.folderMode&&!panel.adjustment&&!panel.rulerFrame;width:parent.width;height:24;textOnly:true;labelText:"Apply & open Layer Style";enabled:panel.editable
                        onTriggered:{const b=panel.targetBoard,l=panel.targetLayer;if(panel.apply())panel.styleRequested(b,l);}
                    }
                    FormButton{
                        objectName:"soulLayerPropertyMask";visible:!panel.folderMode&&!panel.rulerFrame;width:parent.width;height:24;textOnly:true;labelText:"Apply & "+(panel.maskExists?"edit":"create")+" mask";enabled:panel.editable
                        onTriggered:{const b=panel.targetBoard,l=panel.targetLayer;if(panel.apply())panel.maskRequested(b,l);}
                    }
                }
            }
            NeonScrollBar{id:scrollbar;objectName:"soulLayerPropertiesScrollbar";flickable:host.overflow?form:null;geometryHost:host;handleStyle:"star";starSceneGraphRenderer:true;railWidth:2;edgeInset:1;railColor:Colors.orange;handleColor:Colors.rose;railGlowEnabled:false;handleGlowEnabled:false}
        }
        GohuText{width:parent.width;height:13;text:panel.notice||(panel.editable?"":"Layer locked or changed");color:Colors.yellow;font.pixelSize:9;elide:Text.ElideRight}
        Row{
            width:parent.width;height:24;spacing:3
            ModeButton{objectName:"soulLayerPropertiesApply";width:(parent.width-3)/2;height:24;textOnly:true;labelText:"APPLY";enabled:panel.editable;onTriggered:panel.apply()}
            SoulCancelButton{objectName:"soulLayerPropertiesCancel";width:(parent.width-3)/2;height:24;label:"CANCEL";onTriggered:panel.close()}
        }
    }
}
