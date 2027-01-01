import QtQuick
import QtQuick.Controls as Controls
import "../components"
import "SoulLayerStylePolicy.js" as Style

// Local dialog draft: no appearance mutation until explicit Apply to the
// exact selected layer and exact prior recipe.
Controls.Popup {
    id:root
    objectName:"soulLayerStyleDialog"
    required property var owner
    property string targetBoard:""
    property string targetLayer:""
    property var expected:null
    property bool overlayEnabled:false
    property string overlayColor:"#c74ec7"
    property int overlayOpacity:100
    property bool outlineEnabled:false
    property bool softMode:false
    property bool extraMode:false
    property bool toneEligible:false
    property string notice:""
    width:220;height:Math.min(344,Math.max(140,root.parent?root.parent.Window.height-10:344))
    onSoftModeChanged:styleView.contentY=0
    onExtraModeChanged:styleView.contentY=0
    margins:5;padding:5
    closePolicy:Controls.Popup.CloseOnEscape|Controls.Popup.CloseOnPressOutside
    function edit(board,layer){
        if(!board||!layer)return;
        targetBoard=board.id;targetLayer=layer.id;expected=layer.layerStyle?JSON.parse(JSON.stringify(layer.layerStyle)):null;
        const v=Style.normalize(expected)??Style.defaults();overlayEnabled=v.colorOverlay.enabled;overlayColor=v.colorOverlay.color;overlayOpacity=v.colorOverlay.opacity;
        colorInput.text=overlayColor;opacityInput.text=String(overlayOpacity);
        const line=v.outline??Style.outlineDefaults();outlineEnabled=line.enabled;outlineColor.text=line.color;outlineOpacity.text=String(line.opacity);outlineSize.text=String(line.size);
        outlineAA.checked=line.antiAlias!==false;
        shadowFields.load(v.dropShadow??Style.shadowDefaults());glowFields.load(v.outerGlow??Style.glowDefaults());
        const c=v.layerColor??Style.layerColorDefaults(),t=v.tone??Style.toneDefaults(),w=v.watercolorEdge??Style.watercolorDefaults();
        layerColorOn.checked=c.enabled;darkInk.text=c.dark;lightInk.text=c.light;
        toneEligible=Style.toneSupported(layer);toneOn.checked=t.enabled;toneInk.text=t.color;
        toneShape.currentIndex=["circle","square","diamond"].indexOf(t.recipe.shape);
        toneSpacing.text=String(t.recipe.spacing);toneSize.text=String(t.recipe.size);toneAngle.text=String(t.recipe.angle);toneOriginX.text=String(t.recipe.originX);toneOriginY.text=String(t.recipe.originY);
        waterOn.checked=w.enabled;waterSize.text=String(w.size);waterStrength.text=String(w.strength);softMode=false;extraMode=false;
        notice="";open();
    }
    function apply(){
        const o={enabled:outlineEnabled,color:outlineColor.text,opacity:Number(outlineOpacity.text),size:Number(outlineSize.text)};
        const d=shadowFields.value(),g=glowFields.value();
        const c={enabled:layerColorOn.checked,dark:darkInk.text,light:lightInk.text};
        const t={enabled:toneOn.checked,color:toneInk.text,recipe:{version:1,spacing:Number(toneSpacing.text),size:Number(toneSize.text),angle:Number(toneAngle.text),shape:["circle","square","diamond"][toneShape.currentIndex],originX:Number(toneOriginX.text),originY:Number(toneOriginY.text)}};
        const w={enabled:waterOn.checked,size:Number(waterSize.text),strength:Number(waterStrength.text)};
        const useV4=expected?.version===4||!outlineAA.checked||JSON.stringify(c)!==JSON.stringify(Style.layerColorDefaults())||JSON.stringify(t)!==JSON.stringify(Style.toneDefaults())||JSON.stringify(w)!==JSON.stringify(Style.watercolorDefaults());
        const useV3=useV4||expected?.version===3||JSON.stringify(d)!==JSON.stringify(Style.shadowDefaults())||JSON.stringify(g)!==JSON.stringify(Style.glowDefaults());
        const useV2=useV3||expected?.version===2||JSON.stringify(o)!==JSON.stringify(Style.outlineDefaults());
        const input={version:useV4?4:useV3?3:useV2?2:1,colorOverlay:{enabled:overlayEnabled,color:colorInput.text,opacity:Number(opacityInput.text)}};
        if(useV2)input.outline=o;
        if(useV3){input.dropShadow=d;input.outerGlow=g;}
        if(useV4){input.outline.antiAlias=outlineAA.checked;input.layerColor=c;input.tone=t;input.watercolorEdge=w;}
        const value=Style.normalize(input);
        if(!value||!colorInput.acceptableInput||!opacityInput.acceptableInput||!outlineColor.acceptableInput||!outlineOpacity.acceptableInput||!outlineSize.acceptableInput||!shadowFields.valid()||!glowFields.valid()||![darkInk,lightInk,toneInk,toneSpacing,toneSize,toneAngle,toneOriginX,toneOriginY,waterSize,waterStrength].every(f=>f.valid)||t.enabled&&!toneEligible){notice="INVALID STYLE SETTINGS";return false;}
        if(!owner.setLayerStyle(targetBoard,targetLayer,expected,value)){notice=owner.notice;return false;}
        close();return true;
    }
    component FormButton:ModeButton{onWheel:wheel=>styleScroll.handleWheel(wheel)}
    component FxField:Row{
        id:field
        required property string caption
        required property string inputName
        property alias text:input.text
        property alias validator:input.validator
        property alias maximumLength:input.maximumLength
        property bool editable:true
        property bool colorSwatch:false
        readonly property bool valid:input.acceptableInput
        height:24;spacing:3
        GohuText{width:70;height:parent.height;text:field.caption;color:Colors.white;font.pixelSize:9;verticalAlignment:Text.AlignVCenter}
        Rectangle{width:20;height:20;anchors.verticalCenter:parent.verticalCenter;visible:field.colorSwatch;color:field.valid?input.text:Colors.dark;border.color:Colors.white;border.width:1}
        Item{width:parent.width-73-(field.colorSwatch?23:0);height:parent.height
            Rectangle{anchors.fill:parent;color:Colors.dark;border.color:input.activeFocus?Colors.yellow:Colors.rose;border.width:1}
            ApolloTextInput{id:input;objectName:field.inputName;anchors.fill:parent;anchors.margins:3;selectByMouse:true;color:Colors.white;font.pixelSize:11;verticalAlignment:TextInput.AlignVCenter;enabled:field.editable}
        }
    }
    component SoftFields:Column{
        id:fields
        required property string prefix
        required property string title
        property bool offsets:false
        property bool fxEnabled:false
        spacing:3
        function load(v){fxEnabled=v.enabled;ink.text=v.color;size.text=String(v.size);strength.text=String(v.opacity);dx.text=String(v.offsetX??0);dy.text=String(v.offsetY??0);}
        function value(){const v={enabled:fxEnabled,color:ink.text,opacity:Number(strength.text),size:Number(size.text)};if(offsets){v.offsetX=Number(dx.text);v.offsetY=Number(dy.text);}return v;}
        function valid(){return ink.acceptableInput&&size.acceptableInput&&strength.acceptableInput&&(!offsets||dx.acceptableInput&&dy.acceptableInput);}
        FormButton{objectName:fields.prefix+"Enabled";width:parent.width;height:24;textOnly:true;bordered:true;labelText:fields.title+(fields.fxEnabled?" · ON":" · OFF");selected:fields.fxEnabled;onTriggered:fields.fxEnabled=!fields.fxEnabled}
        Row{
            width:parent.width;height:24;spacing:3
            Rectangle{width:23;height:parent.height;color:ink.acceptableInput?ink.text:Colors.dark;border.color:Colors.white;border.width:1}
            Item{width:parent.width-26;height:parent.height
                Rectangle{anchors.fill:parent;color:Colors.dark;border.color:ink.activeFocus?Colors.yellow:Colors.rose;border.width:1}
                ApolloTextInput{id:ink;objectName:fields.prefix+"Color";anchors.fill:parent;anchors.margins:3;selectByMouse:true;color:Colors.white;font.pixelSize:11;verticalAlignment:TextInput.AlignVCenter;maximumLength:7;validator:RegularExpressionValidator{regularExpression:/^#[0-9a-fA-F]{6}$/}}
            }
        }
        Row{
            width:parent.width;height:24;spacing:3
            GohuText{width:43;height:parent.height;text:"BLUR px";color:Colors.white;font.pixelSize:9;verticalAlignment:Text.AlignVCenter}
            Item{width:36;height:parent.height
                Rectangle{anchors.fill:parent;color:Colors.dark;border.color:size.activeFocus?Colors.yellow:Colors.rose;border.width:1}
                ApolloTextInput{id:size;objectName:fields.prefix+"Size";anchors.fill:parent;anchors.margins:3;selectByMouse:true;color:Colors.white;font.pixelSize:11;verticalAlignment:TextInput.AlignVCenter;maximumLength:2;validator:IntValidator{bottom:1;top:32}}
            }
            GohuText{width:55;height:parent.height;text:"OPACITY";color:Colors.white;font.pixelSize:9;verticalAlignment:Text.AlignVCenter}
            Item{width:39;height:parent.height
                Rectangle{anchors.fill:parent;color:Colors.dark;border.color:strength.activeFocus?Colors.yellow:Colors.rose;border.width:1}
                ApolloTextInput{id:strength;objectName:fields.prefix+"Opacity";anchors.fill:parent;anchors.margins:3;selectByMouse:true;color:Colors.white;font.pixelSize:11;verticalAlignment:TextInput.AlignVCenter;maximumLength:3;validator:IntValidator{bottom:0;top:100}}
            }
            GohuText{width:10;height:parent.height;text:"%";color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
        }
        Row{
            width:parent.width;height:24;spacing:3;visible:fields.offsets
            GohuText{width:43;height:parent.height;text:"X px";color:Colors.white;font.pixelSize:9;verticalAlignment:Text.AlignVCenter}
            Item{width:42;height:parent.height
                Rectangle{anchors.fill:parent;color:Colors.dark;border.color:dx.activeFocus?Colors.yellow:Colors.rose;border.width:1}
                ApolloTextInput{id:dx;objectName:fields.prefix+"X";anchors.fill:parent;anchors.margins:3;selectByMouse:true;color:Colors.white;font.pixelSize:11;verticalAlignment:TextInput.AlignVCenter;maximumLength:3;validator:IntValidator{bottom:-32;top:32}}
            }
            GohuText{width:43;height:parent.height;text:"Y px";color:Colors.white;font.pixelSize:9;verticalAlignment:Text.AlignVCenter}
            Item{width:42;height:parent.height
                Rectangle{anchors.fill:parent;color:Colors.dark;border.color:dy.activeFocus?Colors.yellow:Colors.rose;border.width:1}
                ApolloTextInput{id:dy;objectName:fields.prefix+"Y";anchors.fill:parent;anchors.margins:3;selectByMouse:true;color:Colors.white;font.pixelSize:11;verticalAlignment:TextInput.AlignVCenter;maximumLength:3;validator:IntValidator{bottom:-32;top:32}}
            }
        }
    }
    background:Rectangle{color:Colors.black;border.color:Colors.rose;border.width:1;PrismBorderGlow{anchors.fill:parent;compact:true;flameMode:true;strength:.65}}
    Column{
        anchors.fill:parent;spacing:4
        GohuText{width:parent.width;height:16;text:"LAYER STYLE";color:Colors.yellow;font.pixelSize:11}
        GohuText{width:parent.width;height:14;text:"Nondestructive appearance";color:Colors.white;font.pixelSize:9;elide:Text.ElideRight}
        Row{
            width:parent.width;height:24;spacing:3
            ModeButton{objectName:"soulLayerStyleEdgeTab";width:(parent.width-6)/3;height:parent.height;textOnly:true;bordered:true;labelText:"COLOR / EDGE";labelFontSize:8;selected:!root.softMode&&!root.extraMode;onTriggered:{root.softMode=false;root.extraMode=false}}
            ModeButton{objectName:"soulLayerStyleSoftTab";width:(parent.width-6)/3;height:parent.height;textOnly:true;bordered:true;labelText:"SHADOW / GLOW";labelFontSize:8;selected:root.softMode;onTriggered:{root.extraMode=false;root.softMode=true}}
            ModeButton{objectName:"soulLayerStyleExtraTab";width:(parent.width-6)/3;height:parent.height;textOnly:true;bordered:true;labelText:"LAYER FX";labelFontSize:8;selected:root.extraMode;onTriggered:{root.softMode=false;root.extraMode=true}}
        }
        Item{
            id:formHost;objectName:"soulLayerStyleFormHost";width:parent.width;height:Math.max(20,parent.height-125)
            readonly property bool overflow:styleView.contentHeight>styleView.height+.1
            Flickable{
                id:styleView;objectName:"soulLayerStyleFormScroll";anchors.fill:parent;anchors.rightMargin:formHost.overflow?styleScroll.reservedExtent:0
                contentWidth:width;contentHeight:forms.implicitHeight;clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
                Column{id:forms;width:styleView.width;spacing:4
        Column{
        width:parent.width;spacing:4;visible:!root.softMode&&!root.extraMode
        FormButton{objectName:"soulLayerStyleOverlayEnabled";width:parent.width;height:24;textOnly:true;bordered:true;labelText:root.overlayEnabled?"COLOR OVERLAY · ON":"COLOR OVERLAY · OFF";selected:root.overlayEnabled;onTriggered:root.overlayEnabled=!root.overlayEnabled}
        Row{
            width:parent.width;height:24;spacing:3
            Rectangle{width:23;height:parent.height;color:colorInput.acceptableInput?colorInput.text:Colors.dark;border.color:Colors.white;border.width:1}
            Item{width:parent.width-26;height:parent.height
                Rectangle{anchors.fill:parent;color:Colors.dark;border.color:colorInput.activeFocus?Colors.yellow:Colors.rose;border.width:1}
                ApolloTextInput{id:colorInput;objectName:"soulLayerStyleColor";anchors.fill:parent;anchors.margins:3;selectByMouse:true;color:Colors.white;font.pixelSize:11;verticalAlignment:TextInput.AlignVCenter;maximumLength:7;validator:RegularExpressionValidator{regularExpression:/^#[0-9a-fA-F]{6}$/}}
            }
        }
        Row{
            width:parent.width;height:20;spacing:2
            Repeater{model:[Colors.white,Colors.red,Colors.yellow,Colors.green,Colors.cyan,Colors.blue,Colors.magenta,Colors.black]
                FormButton{
                    required property color modelData;required property int index
                    objectName:"soulLayerStyleSwatch_"+index;width:Math.floor((parent.width-14)/8);height:parent.height
                    customArtwork:true;labelText:"";labelGlowEnabled:false;bordered:true;onTriggered:colorInput.text=String(modelData)
                    Rectangle{anchors.fill:parent;anchors.margins:3;color:modelData;border.color:Colors.white;border.width:1}
                }
            }
        }
        Row{
            width:parent.width;height:23;spacing:3
            GohuText{width:55;height:parent.height;text:"OPACITY";color:Colors.white;font.pixelSize:9;verticalAlignment:Text.AlignVCenter}
            Item{width:40;height:parent.height
                Rectangle{anchors.fill:parent;color:Colors.dark;border.color:opacityInput.activeFocus?Colors.yellow:Colors.rose;border.width:1}
                ApolloTextInput{id:opacityInput;objectName:"soulLayerStyleOpacity";anchors.fill:parent;anchors.margins:3;color:Colors.white;font.pixelSize:11;verticalAlignment:TextInput.AlignVCenter;selectByMouse:true;maximumLength:3;validator:IntValidator{bottom:0;top:100}}
            }
            GohuText{width:10;height:parent.height;text:"%";color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
            FormButton{objectName:"soulLayerStyleOpacityDown";width:23;height:parent.height;textOnly:true;bordered:true;labelText:"−";onTriggered:opacityInput.text=String(Math.max(0,Number(opacityInput.text)-10))}
            FormButton{objectName:"soulLayerStyleOpacityUp";width:23;height:parent.height;textOnly:true;bordered:true;labelText:"+";onTriggered:opacityInput.text=String(Math.min(100,Number(opacityInput.text)+10))}
        }
        Item{width:parent.width;height:4;PrismBorderGlow{anchors.fill:parent;divider:true;compact:true;flameMode:true;strength:.55}}
        FormButton{objectName:"soulLayerStyleOutlineEnabled";width:parent.width;height:24;textOnly:true;bordered:true;labelText:root.outlineEnabled?"OUTLINE · ON":"OUTLINE · OFF";selected:root.outlineEnabled;onTriggered:root.outlineEnabled=!root.outlineEnabled}
        Row{
            width:parent.width;height:24;spacing:3
            Rectangle{width:23;height:parent.height;color:outlineColor.acceptableInput?outlineColor.text:Colors.dark;border.color:Colors.white;border.width:1}
            Item{width:parent.width-26;height:parent.height
                Rectangle{anchors.fill:parent;color:Colors.dark;border.color:outlineColor.activeFocus?Colors.yellow:Colors.rose;border.width:1}
                ApolloTextInput{id:outlineColor;objectName:"soulLayerStyleOutlineColor";anchors.fill:parent;anchors.margins:3;selectByMouse:true;color:Colors.white;font.pixelSize:11;verticalAlignment:TextInput.AlignVCenter;maximumLength:7;validator:RegularExpressionValidator{regularExpression:/^#[0-9a-fA-F]{6}$/}}
            }
        }
        Row{
            width:parent.width;height:24;spacing:3
            GohuText{width:43;height:parent.height;text:"SIZE px";color:Colors.white;font.pixelSize:9;verticalAlignment:Text.AlignVCenter}
            Item{width:36;height:parent.height
                Rectangle{anchors.fill:parent;color:Colors.dark;border.color:outlineSize.activeFocus?Colors.yellow:Colors.rose;border.width:1}
                ApolloTextInput{id:outlineSize;objectName:"soulLayerStyleOutlineSize";anchors.fill:parent;anchors.margins:3;selectByMouse:true;color:Colors.white;font.pixelSize:11;verticalAlignment:TextInput.AlignVCenter;maximumLength:2;validator:IntValidator{bottom:1;top:32}}
            }
            GohuText{width:55;height:parent.height;text:"OPACITY";color:Colors.white;font.pixelSize:9;verticalAlignment:Text.AlignVCenter}
            Item{width:39;height:parent.height
                Rectangle{anchors.fill:parent;color:Colors.dark;border.color:outlineOpacity.activeFocus?Colors.yellow:Colors.rose;border.width:1}
                ApolloTextInput{id:outlineOpacity;objectName:"soulLayerStyleOutlineOpacity";anchors.fill:parent;anchors.margins:3;selectByMouse:true;color:Colors.white;font.pixelSize:11;verticalAlignment:TextInput.AlignVCenter;maximumLength:3;validator:IntValidator{bottom:0;top:100}}
            }
            GohuText{width:10;height:parent.height;text:"%";color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
        }
        ApolloCheckBox{id:outlineAA;objectName:"soulLayerStyleOutlineAA";width:parent.width;height:23;text:"Anti-Aliasing";checked:true}
        }
        Column{
            width:parent.width;spacing:4;visible:root.softMode
            SoftFields{id:shadowFields;width:parent.width;prefix:"soulLayerStyleShadow";title:"DROP SHADOW";offsets:true}
            Item{width:parent.width;height:4;PrismBorderGlow{anchors.fill:parent;divider:true;compact:true;flameMode:true;strength:.55}}
            SoftFields{id:glowFields;width:parent.width;prefix:"soulLayerStyleGlow";title:"OUTER GLOW"}
        }
        Column{
            width:parent.width;spacing:4;visible:root.extraMode
            ApolloCheckBox{id:layerColorOn;objectName:"soulLayerStyleLayerColorEnabled";width:parent.width;height:24;text:"Layer Color"}
            FxField{id:darkInk;width:parent.width;caption:"Dark ink";inputName:"soulLayerStyleDarkInk";maximumLength:7;colorSwatch:true;validator:RegularExpressionValidator{regularExpression:/^#[0-9a-fA-F]{6}$/}}
            FxField{id:lightInk;width:parent.width;caption:"Light ink";inputName:"soulLayerStyleLightInk";maximumLength:7;colorSwatch:true;validator:RegularExpressionValidator{regularExpression:/^#[0-9a-fA-F]{6}$/}}
            Item{width:parent.width;height:4;PrismBorderGlow{anchors.fill:parent;divider:true;compact:true;flameMode:true;strength:.55}}
            ApolloCheckBox{id:toneOn;objectName:"soulLayerStyleToneEnabled";width:parent.width;height:24;text:"Tone";enabled:root.toneEligible}
            GohuText{width:parent.width;height:18;text:"Dedicated coverage uses its own Tone";visible:!root.toneEligible;color:Colors.white;font.pixelSize:8;elide:Text.ElideRight}
            SoulCanvasCombo{id:toneShape;objectName:"soulLayerStyleToneShape";width:parent.width;height:24;model:["Circle","Square","Diamond"];enabled:root.toneEligible}
            FxField{id:toneInk;width:parent.width;caption:"Tone ink";inputName:"soulLayerStyleToneInk";maximumLength:7;colorSwatch:true;editable:root.toneEligible;validator:RegularExpressionValidator{regularExpression:/^#[0-9a-fA-F]{6}$/}}
            FxField{id:toneSpacing;width:parent.width;caption:"Spacing px";inputName:"soulLayerStyleToneSpacing";maximumLength:2;editable:root.toneEligible;validator:IntValidator{bottom:3;top:64}}
            FxField{id:toneSize;width:parent.width;caption:"Size %";inputName:"soulLayerStyleToneSize";maximumLength:3;editable:root.toneEligible;validator:IntValidator{bottom:25;top:200}}
            FxField{id:toneAngle;width:parent.width;caption:"Angle °";inputName:"soulLayerStyleToneAngle";maximumLength:3;editable:root.toneEligible;validator:IntValidator{bottom:0;top:179}}
            FxField{id:toneOriginX;width:parent.width;caption:"Origin X";inputName:"soulLayerStyleToneOriginX";maximumLength:8;editable:root.toneEligible;validator:IntValidator{bottom:-1000000;top:1000000}}
            FxField{id:toneOriginY;width:parent.width;caption:"Origin Y";inputName:"soulLayerStyleToneOriginY";maximumLength:8;editable:root.toneEligible;validator:IntValidator{bottom:-1000000;top:1000000}}
            Item{width:parent.width;height:4;PrismBorderGlow{anchors.fill:parent;divider:true;compact:true;flameMode:true;strength:.55}}
            ApolloCheckBox{id:waterOn;objectName:"soulLayerStyleWatercolorEnabled";width:parent.width;height:24;text:"Watercolor Edge"}
            FxField{id:waterSize;width:parent.width;caption:"Edge px";inputName:"soulLayerStyleWatercolorSize";maximumLength:2;validator:IntValidator{bottom:1;top:32}}
            FxField{id:waterStrength;width:parent.width;caption:"Strength %";inputName:"soulLayerStyleWatercolorStrength";maximumLength:3;validator:IntValidator{bottom:0;top:100}}
        }
                }
            }
            NeonScrollBar{id:styleScroll;objectName:"soulLayerStyleScrollbar";geometryHost:formHost;flickable:styleView;visible:formHost.overflow;handleStyle:"star";starSceneGraphRenderer:true;edgeInset:1;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose}
        }
        GohuText{width:parent.width;height:26;text:root.notice||(root.extraMode?"Live color · tone · pigment edge":root.softMode?"Blur support · 1–32 document pixels":"Outline radius · 1–32 document pixels");color:root.notice?Colors.yellow:Colors.white;font.pixelSize:9;wrapMode:Text.Wrap;elide:Text.ElideRight}
        Row{
            width:parent.width;height:25;spacing:3
            ModeButton{objectName:"soulLayerStyleApply";width:(parent.width-3)/2;height:parent.height;textOnly:true;bordered:true;labelText:"APPLY";onTriggered:root.apply()}
            SoulCancelButton{objectName:"soulLayerStyleCancel";width:(parent.width-3)/2;height:parent.height;label:"CANCEL";onTriggered:root.close()}
        }
    }
}
