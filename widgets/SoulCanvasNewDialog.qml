import QtQuick
import QtQuick.Controls as Controls
import "../components"
import "SoulCanvasNewPreferencePolicy.js" as Presets

Item{
    id:root
    objectName:"soulCanvasNewDialog"
    required property var doc
    required property var canvas
    property var preferences:null
    property var archive:null
    readonly property bool profilePrint:!!archive&&colorExpression==="CMYK"
    property bool printPending:false
    property var workingDraft:null
    property string workingCatalogId:""
    property bool catalogRequested:false
    property bool workingSelectionRequested:false
    property var printCatalog:null
    readonly property bool catalogSupported:typeof canvas?.workingProfile?.chooseNewCatalog==="function"||!!archive
    readonly property var profileRows:catalogLoader.item?.profiles??[]
    readonly property var rgbChoices:[{id:"srgb",caption:"sRGB (default)",available:true},{id:"custom",caption:"Choose local ICC…",available:true}].concat(profileRows.filter(p=>p.space==="RGB"))
    readonly property var printChoices:[{id:"custom",caption:"Choose local CMYK ICC…",available:true}].concat(profileRows.filter(p=>p.space==="CMYK"))
    readonly property int rgbChoiceIndex:Math.max(0,rgbChoices.findIndex(p=>p.id===(workingDraft?(workingCatalogId||"custom"):"srgb")))
    readonly property int printChoiceIndex:Math.max(0,printChoices.findIndex(p=>p.id===(printCatalog?.id??"custom")))
    Loader{id:catalogLoader;active:root.catalogSupported&&root.catalogRequested;sourceComponent:SoulNewProfileCatalog{}}
    function chooseWorkingCatalog(choice){
        if(!choice?.available){notice="ICC PROFILE NOT INSTALLED";return false;}
        if(choice.id==="srgb"){workingDraft=null;workingCatalogId="";workingSelectionRequested=false;notice="";return true;}
        const owner=canvas?.workingProfile;if(!owner||owner.busy||!owner.rendererAvailable)return false;
        workingSelectionRequested=true;
        if(choice.id==="custom")return owner.chooseNew(root,value=>{root.workingDraft=value;root.workingCatalogId="";});
        return owner.chooseNewCatalog(root,choice,value=>{root.workingDraft=value;root.workingCatalogId=choice.id;});
    }
    function choosePrintCatalog(choice){
        if(!choice?.available){notice="ICC PROFILE NOT INSTALLED";return false;}
        printCatalog=choice.id==="custom"?null:choice;notice="";return true;
    }

    property bool printTransparent:false
    property bool preferTiled:false
    readonly property bool printTiled:profilePrint&&(preferTiled||pixelWidth*pixelHeight>4194304)
    property var printPreference:null
    Component.onDestruction:{if(printPending&&archive)archive.cancelPrintSelection(false);canvas?.workingProfile?.cancelNew(root)}
    Connections{
        target:root.archive
        ignoreUnknownSignals:true
        function onPrintCreated(ok){
            if(!root.printPending)return;
            root.printPending=false;
            if(ok){if(root.preferences&&root.printPreference)root.preferences.confirm(root.printPreference);root.created();}
            else root.notice=root.archive.notice;
            root.printPreference=null;
        }
    }
    property string initialName:""
    property int project:1
    property int pixelWidth:120
    property int pixelHeight:120
    property int dpi:96
    readonly property var dpiPresets:[72,96,150,300,600]
    property bool dpiCustom:false
    property var lastCustomDpi:null
    property int paperPreset:0
    property string unit:"px"
    property string colorExpression:"RGB"
    property bool paperEnabled:false
    property string paperColor:"#ffffff"
    property var paperHistory:[]
    // A private draft reuses the actual wheel/ink math, never the drawing
    // ink owner, its history, selected slot or document.
    SoulColorDraft{
        id:paperDraft
        pickerShape:root.canvas?.drawingTools?.colorDraft?.pickerShape??"star"
    }
    function commitPaperChoice(value){
        if(typeof value!=="string"||!/^#[0-9a-fA-F]{6}$/.test(value))return false;
        const hex=value.toLowerCase();
        paperColor=hex;paperHistory=[hex].concat(paperHistory.filter(c=>c!==hex)).slice(0,7);return true;
    }
    property int guideOpacity:40
    property bool recordTimelapse:false
    property bool animatedIllustration:false
    property int celCount:doc?.defaultAnimationCels??24
    readonly property bool animationAvailable:colorExpression!=="CMYK"&&typeof doc?.validAnimationCelCount==="function"
    function setCelCount(value){
        const n=Number(value);
        if(!doc.validAnimationCelCount(n)){notice="CEL COUNT MUST BE 1–"+doc.maxAnimationCels;return false;}
        celCount=n;notice="";return true;
    }
    readonly property int previewSeed:doc?.newSkySeed()??1
    property var previewGuide:null
    readonly property bool sideBySide:width>=360
    readonly property real formWidth:sideBySide?Math.min(330,Math.max(210,Math.floor((width-18)*.60))):Math.max(0,width-10)
    Timer{id:previewDebounce;interval:180;onTriggered:root.previewGuide=skyGuide.draftGuide()}
    property string notice:""
    readonly property alias paperPopup:colorPopup
    signal canceled()
    signal created()
    readonly property var paperNames:Presets.presets.map(p=>p.label)
    readonly property var paperShortNames:Presets.presets.map(p=>p.short)
    function factor(){return unit==="in"?dpi:unit==="cm"?dpi/2.54:1;}
    function display(value){return unit==="px"?String(value):String(Math.round(value/factor()*1000)/1000);}
    function setDimension(axis,text){
        const amount=Number(text),px=Math.round(amount*factor());if(!Number.isFinite(amount)||!doc.validSize(px)){notice="INVALID DIMENSION";return false;}
        if(axis==="width")pixelWidth=px;else pixelHeight=px;paperPreset=0;notice="";return true;
    }
    function applyPreset(index){
        if(index===0){paperPreset=0;notice="";return true;}
        const size=Presets.presetDimensions(index,dpi);
        if(!size){notice="PRESET SIZE OUT OF RANGE";return false;}
        pixelWidth=size.width;pixelHeight=size.height;paperPreset=index;notice="";return true;
    }
    function setDpi(value){return applyDpi(value,dpiPresets.indexOf(Number(value))<0);}
    function applyDpi(value,customChoice){
        const n=Number(value);
        if(!Number.isInteger(n)||n<1||n>2400){notice="INVALID DPI";return false;}
        const size=paperPreset?Presets.presetDimensions(paperPreset,n):null;
        if(paperPreset&&!size){notice="PRESET SIZE OUT OF RANGE";return false;}
        dpi=n;if(size){pixelWidth=size.width;pixelHeight=size.height;}
        dpiCustom=customChoice;if(dpiCustom)lastCustomDpi=n;
        notice="";return true;
    }
    function selectDpiPreset(index){
        if(!Number.isInteger(index)||index<0||index>dpiPresets.length)return false;
        if(index===dpiPresets.length){
            return applyDpi(lastCustomDpi??dpi,true);
        }
        return setDpi(dpiPresets[index]);
    }
    function editCustomDpi(value){
        return dpiCustom&&applyDpi(value,true);
    }
    function settingsRecord(guide){
        return {version:1,width:pixelWidth,height:pixelHeight,dpi:dpi,unit:unit,colorExpression:colorExpression,project:project,paperPreset:paperPreset,paperEnabled:paperEnabled,paperColor:paperColor,guideOpacity:guideOpacity,guide:guide,paperHistory:paperHistory.slice(),animationSettings:{enabled:animatedIllustration&&animationAvailable,count:celCount}};
    }
    function restoreLast(){
        const prior=preferences?.lastConfirmed;if(!prior)return;
        pixelWidth=prior.width;pixelHeight=prior.height;dpi=prior.dpi;dpiCustom=dpiPresets.indexOf(dpi)<0;lastCustomDpi=dpiCustom?dpi:null;unit=prior.unit;colorExpression=prior.colorExpression;
        project=prior.project;paperPreset=prior.paperPreset;paperEnabled=profilePrint?false:prior.paperEnabled;paperColor=prior.paperColor;paperHistory=(prior.paperHistory??[]).slice();guideOpacity=prior.guideOpacity;
        skyGuide.restoreDraftGuide(prior.guide);
        celCount=prior.animationSettings?.count??doc.defaultAnimationCels??24;
        animatedIllustration=prior.animationSettings?.enabled===true&&animationAvailable;
        celCountInput.text=String(celCount);
        dpiInput.text=String(dpi);
    }
    // FileView can finish after an already-open New dialog has mounted.
    // Hydrate exactly once, before accepting any user edit; later saves
    // or changes in the owner must not replace this active draft.
    property bool formMounted:false
    property bool settingsHydrated:false
    enabled:settingsHydrated
    function hydrateSettings(){
        if(!formMounted||settingsHydrated||preferences&&!preferences.loaded)return;
        restoreLast();settingsHydrated=true;previewDebounce.restart();
    }
    Component.onCompleted:{formMounted=true;hydrateSettings();}
    Connections{
        target:root.preferences
        ignoreUnknownSignals:true
        function onLoadedChanged(){root.hydrateSettings();}
    }
    function submit(){
        if(printPending||canvas?.workingProfile?.busy)return false;
        if(recordTimelapse&&!recordSwitch.available){notice="TIMELAPSE RECORDER NOT AVAILABLE";return false;}
        if(animatedIllustration&&(!animationAvailable||!setCelCount(celCountInput.text))){notice="INVALID ANIMATION CEL SETTINGS";return false;}
        const name=fileName.text;
        if(name.trim()&&!doc.validName(name)){notice="INVALID FILE NAME";return false;}
        const metadata={dpi:dpi,colorExpression:colorExpression,unit:unit,project:project,paperColor:paperEnabled?paperColor.toLowerCase():null};
        if(profilePrint){
            if(recordTimelapse||paperEnabled){notice="PRINT CMYK // UNINKED PAPER, TIMELAPSE NOT YET SUPPORTED";return false;}
            const point=canvas.logicalAt(canvas.width/2,canvas.height/2);
            printPreference=settingsRecord(null);
            if(!archive.createPrint(pixelWidth,pixelHeight,metadata,name,point,printTransparent,printTiled,printCatalog)){notice=archive.notice||"PRINT LIMIT // 16M TILED PIXELS, 8192px SIDE";printPreference=null;return false;}
            printPending=true;notice=printCatalog?"VERIFYING SELECTED CMYK PROFILE":"CHOOSE LOCAL CMYK ICC PROFILE";return true;
        }
        const guide=skyGuide.draftGuide();if(guide===false){notice="INVALID SKY OBSERVER OR UTC";return false;}
        if(canvas.createCanvas(pixelWidth,pixelHeight,metadata,name,guide,guideOpacity===40?null:guideOpacity,recordTimelapse,previewSeed,animatedIllustration?celCount:0,colorExpression==="RGB"?workingDraft:null)){if(preferences)preferences.confirm(settingsRecord(skyGuide.draftObserverPreference()));created();return true;}
        notice=doc.notice;return false;
    }
    clip:true
    Rectangle{anchors.fill:parent;color:Colors.black;opacity:.99}
    PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true;strength:1}
    component Label:SoulMenuHashText{
        color:Colors.white
        modelInk:true
    }
    component Combo:SoulCanvasCombo{semanticMenuInk:true; colorModelInk:true; unitInk:true}
    Label{
        id:heading;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:5
        height:15;text:"PROJECTS";color:Colors.yellow;font.pixelSize:12
    }
    Flow{
        id:header
        anchors.top:heading.bottom;anchors.left:parent.left;anchors.right:parent.right;anchors.margins:5
        height:implicitHeight;spacing:2
        readonly property real projectWidth:Math.max(18,Math.min(26,(width-118)/7))
        Repeater{
            model:6
            ModeButton{
                required property int index
                objectName:"soulNewProject_"+(index+1)
                width:header.projectWidth;height:26;textOnly:true;bordered:true;labelFontSize:10;labelText:String(index+1)
                selected:root.project===index+1;onTriggered:root.project=index+1
            }
        }
        ModeButton{
            objectName:"soulNewProjectMore";width:header.projectWidth;height:26
            textOnly:true;bordered:true;labelText:"⮟";interactive:false;opacity:.4
            Accessible.description:"No additional project types connected"
        }
        Item{width:Math.max(0,header.width-7*header.projectWidth-9*header.spacing-100);height:26;visible:width>0}
        ConfirmModeButton{objectName:"soulNewOkay";confirmationCaption:"Confirm new canvas";width:45;height:26;textOnly:true;bordered:true;labelText:"OK";enabled:!root.printPending;onTriggered:root.submit()}
        SoulCancelButton{objectName:"soulNewCancel";width:55;height:26;label:"CANCEL";labelPixelSize:9;available:!root.printPending;enabled:available;onTriggered:root.canceled()}
    }
    Item{
        id:formHost
        objectName:"soulNewCanvasFormHost"
        anchors.top:header.bottom;anchors.left:parent.left;anchors.bottom:parent.bottom;anchors.margins:5
        width:root.formWidth
    Flickable{
        id:view;objectName:"soulNewCanvasViewport"
        anchors.fill:parent;anchors.rightMargin:scroll.reservedExtent
        contentWidth:width;contentHeight:body.implicitHeight;clip:true;boundsBehavior:Flickable.StopAtBounds
        flickableDirection:Flickable.VerticalFlick
        Column{
            id:body;width:view.width;spacing:5
            Row{
                width:parent.width;height:25;spacing:4
                Label{width:75;height:parent.height;text:"FILE NAME";color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
                Item{
                    width:Math.max(0,parent.width-79);height:parent.height
                    SoulMenuOutline{anchors.fill:parent;color:Colors.dark;border.color:fileName.activeFocus?Colors.yellow:Colors.rose;border.width:1}
                    ApolloTextInput{id:fileName;objectName:"soulNewFileName";anchors.fill:parent;anchors.margins:3;color:Colors.white;font.pixelSize:11;maximumLength:48;selectByMouse:true;clip:true;text:root.initialName;verticalAlignment:TextInput.AlignVCenter
                        Keys.onEscapePressed:event=>{if(!root.printPending)root.canceled();event.accepted=true;}
                    }
                    Label{anchors.fill:fileName;surfaceSelectable:false;surfaceRole:"control";visible:!fileName.text&&!fileName.activeFocus;text:root.doc.nextCanvasLabel;color:Colors.cyan;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
                }
            }
            Flow{
                width:parent.width;height:implicitHeight;spacing:3
                Label{width:50;height:25;text:"PRESET";color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
                Combo{objectName:"soulNewPreset";width:Math.min(110,Math.max(68,parent.width-90));height:25;model:root.paperNames;minimumPopupWidth:255;displayText:root.paperShortNames[root.paperPreset];currentIndex:root.paperPreset;onActivated:index=>root.applyPreset(index)}
                SaveButton{objectName:"soulNewPresetSave";width:26;height:25;available:false;opacity:.45;Accessible.description:"Preset storage not connected"}
                ActionButton{objectName:"soulNewPresetTrash";width:26;height:25;label:"♻︎";labelPixelSize:15;available:false;opacity:.45;Accessible.description:"No saved preset to delete"}
                Combo{
                    objectName:"soulNewUnit";width:52;height:25
                    model:["Pixels","Inches","Centimeters"];currentIndex:["px","in","cm"].indexOf(root.unit)
                    displayText:root.unit;Accessible.name:"Canvas dimension unit"
                    onActivated:index=>root.unit=["px","in","cm"][index]
                }
            }
            Item{width:parent.width;height:6;PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true;divider:true;strength:.65}}
            Label{width:parent.width;height:17;text:"CANVAS";color:Colors.yellow;font.pixelSize:12}
            Row{
                width:parent.width;spacing:4
                Column{
                    width:34;spacing:3
                    ModeButton{objectName:"soulNewSwap";width:parent.width;height:25;textOnly:true;bordered:true;labelText:"↕";onTriggered:{const x=root.pixelWidth;root.pixelWidth=root.pixelHeight;root.pixelHeight=x;root.paperPreset=0;}}
                    ModeButton{objectName:"soulNewEqual";width:parent.width;height:25;textOnly:true;bordered:true;labelText:"=";onTriggered:{root.pixelHeight=root.pixelWidth;root.paperPreset=0;}}
                }
                Column{
                    width:parent.width-38;spacing:3
                    Repeater{
                        model:["width","height"]
                        Flow{
                            id:dim
                            required property string modelData
                            width:parent.width;height:implicitHeight;spacing:3
                            Label{width:53;height:25;text:dim.modelData.toUpperCase();color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
                            Item{
                                width:Math.max(45,Math.min(72,parent.width*.27));height:25
                                SoulMenuOutline{anchors.fill:parent;color:Colors.dark;border.color:dimInput.activeFocus?Colors.yellow:Colors.rose;border.width:1}
                                ApolloTextInput{
                                    id:dimInput
                                    objectName:"soulNewDimension_"+dim.modelData
                                    anchors.fill:parent;anchors.margins:3;color:Colors.white;font.pixelSize:10;selectByMouse:true;clip:true
                                    verticalAlignment:TextInput.AlignVCenter
                                    text:root.display(dim.modelData==="width"?root.pixelWidth:root.pixelHeight)
                                    validator:DoubleValidator{bottom:0;top:1000000;decimals:3}
                                    onEditingFinished:{root.setDimension(dim.modelData,text);text=root.display(dim.modelData==="width"?root.pixelWidth:root.pixelHeight);}
                                    Connections{target:root;function onPixelWidthChanged(){if(dim.modelData==="width"&&!dimInput.activeFocus)dimInput.text=root.display(root.pixelWidth);}function onPixelHeightChanged(){if(dim.modelData==="height"&&!dimInput.activeFocus)dimInput.text=root.display(root.pixelHeight);}function onDpiChanged(){dimInput.text=root.display(dim.modelData==="width"?root.pixelWidth:root.pixelHeight);}function onUnitChanged(){dimInput.text=root.display(dim.modelData==="width"?root.pixelWidth:root.pixelHeight);}}
                                }
                            }
                            Combo{objectName:"soulNewPaper_"+dim.modelData;width:Math.min(96,Math.max(58,parent.width-59-Math.max(45,Math.min(72,parent.width*.27))));height:25;model:root.paperNames;minimumPopupWidth:255;displayText:root.paperShortNames[root.paperPreset];currentIndex:root.paperPreset;onActivated:index=>root.applyPreset(index)}
                        }
                    }
                }
            }
            Flow{
                width:parent.width;height:implicitHeight;spacing:3
                Label{objectName:"soulNewResolutionLabel";width:Math.min(parent.width,Math.max(76,implicitWidth+2));height:25;text:"RESOLUTION (DPI)";color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
                Combo{
                    id:dpiCombo;objectName:"soulNewDpiPreset";width:74;height:25
                    model:root.dpiPresets.map(String).concat(["Custom"])
                    currentIndex:root.dpiCustom?root.dpiPresets.length:root.dpiPresets.indexOf(root.dpi)
                    Accessible.name:"Resolution (DPI)"
                    onActivated:index=>{
                        if(!root.selectDpiPreset(index))currentIndex=Qt.binding(()=>root.dpiCustom?root.dpiPresets.length:root.dpiPresets.indexOf(root.dpi));
                        dpiInput.text=String(root.dpi);
                    }
                }
                Item{
                    visible:root.dpiCustom;width:visible?50:0;height:visible?25:0
                    SoulMenuOutline{anchors.fill:parent;color:Colors.dark;border.color:Colors.rose;border.width:1}
                    ApolloTextInput{
                        id:dpiInput;objectName:"soulNewDpi";anchors.fill:parent;anchors.margins:3
                        color:Colors.white;font.pixelSize:10;text:String(root.dpi);selectByMouse:true;validator:IntValidator{bottom:1;top:2400}
                        activeFocusOnTab:root.dpiCustom;Accessible.name:"Custom resolution (DPI)"
                        onEditingFinished:{if(root.dpiCustom)root.editCustomDpi(text);text=String(root.dpi);}
                        Connections{target:root;function onDpiChanged(){if(!dpiInput.activeFocus)dpiInput.text=String(root.dpi);}}
                    }
                }
            }
            Flow{
                width:parent.width;height:implicitHeight;spacing:3
                Label{objectName:"soulNewBasicColorLabel";width:Math.min(132,parent.width);height:25;text:"BASIC COLOR EXPRESSION";colorWordInk:true;color:Colors.white;font.pixelSize:9;verticalAlignment:Text.AlignVCenter}
                Combo{objectName:"soulNewColorExpression";width:Math.min(100,parent.width);height:25;model:["RGB",root.archive?"CMYK (ICC print)":"CMYK (intent only)","Grayscale (intent only)"];starGroups:[[Colors.red,Colors.green,Colors.blue],[Colors.cyan,Colors.magenta,Colors.yellow],[Colors.white,"#808080",Colors.black]];currentIndex:["RGB","CMYK","Grayscale"].indexOf(root.colorExpression);onActivated:index=>{root.colorExpression=["RGB","CMYK","Grayscale"][index];if(root.colorExpression==="CMYK")root.animatedIllustration=false;if(root.profilePrint){root.paperEnabled=false;root.recordTimelapse=false;}}}
            }
            Label{objectName:"soulNewWorkingRgbLabel";width:parent.width;visible:root.colorExpression==="RGB";height:visible?implicitHeight:0;text:"WORKING RGB // "+(root.workingDraft?.profile?.name??"sRGB (default)");color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap}
            Combo{
                id:workingCatalogCombo;objectName:"soulNewWorkingRgbCatalog";implicitWidth:150;width:parent.width;height:visible?25:0
                visible:root.colorExpression==="RGB"&&root.catalogSupported
                model:root.rgbChoices;textRole:"caption";optionIdRole:"id";minimumPopupWidth:Math.max(width,240)
                optionEnabled:(row)=>row.available
                currentIndex:root.rgbChoiceIndex
                enabled:!!root.canvas?.workingProfile?.rendererAvailable&&!root.canvas.workingProfile.busy
                onActivated:index=>{root.chooseWorkingCatalog(root.rgbChoices[index]);currentIndex=Qt.binding(()=>root.rgbChoiceIndex);}
            }
            Combo{
                id:printCatalogCombo;objectName:"soulNewPrintCmykCatalog";implicitWidth:150;width:parent.width;height:visible?25:0
                visible:root.profilePrint&&root.catalogSupported;enabled:!root.printPending
                model:root.printChoices;textRole:"caption";optionIdRole:"id";minimumPopupWidth:Math.max(width,240)
                optionEnabled:(row)=>row.available;currentIndex:root.printChoiceIndex
                onActivated:index=>{root.choosePrintCatalog(root.printChoices[index]);currentIndex=Qt.binding(()=>root.printChoiceIndex);}
            }
            Connections{target:workingCatalogCombo.popup;function onAboutToShow(){root.catalogRequested=true;}}
            Connections{target:printCatalogCombo.popup;function onAboutToShow(){root.catalogRequested=true;}}
            Label{width:parent.width;visible:root.catalogSupported&&(root.colorExpression==="RGB"||root.profilePrint);height:visible?implicitHeight:0;text:root.colorExpression==="RGB"&&root.workingSelectionRequested&&root.canvas?.workingProfile?.notice?root.canvas.workingProfile.notice:catalogLoader.item?.notice??"OPEN PROFILE MENU TO LOAD INSTALLED ICC";color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap}
            SoulSettingsModeButton{
                objectName:"soulNewChooseWorkingRgb";width:parent.width;height:visible?25:0;visible:root.colorExpression==="RGB"&&!!root.canvas?.workingProfile
                textOnly:true;labelText:"CHOOSE WORKING RGB ICC";enabled:root.canvas?.workingProfile?.rendererAvailable&&!root.canvas.workingProfile.busy
                onTriggered:root.chooseWorkingCatalog(root.rgbChoices[1])
            }
            SoulSettingsModeButton{objectName:"soulNewDefaultWorkingRgb";width:parent.width;height:visible?25:0;visible:root.colorExpression==="RGB"&&!!root.workingDraft;textOnly:true;labelText:"USE DEFAULT sRGB";onTriggered:{root.workingDraft=null;root.workingCatalogId="";root.workingSelectionRequested=false;}}
            Label{objectName:"soulNewColorModelSummary";width:parent.width;text:root.profilePrint?(root.pixelWidth>8192||root.pixelHeight>8192||root.pixelWidth*root.pixelHeight>16000000?"PRINT LIMIT: 16M pixels, 8192px per side":"Actual CMYK separations • local ICC • "+(root.printTiled?"256px tiled Normal layers / 16M px":"Normal layers / 4M px")):root.colorExpression==="RGB"?"RGB display rendering":root.colorExpression+" metadata only • RGB preview";color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap}
            ModeButton{objectName:"soulNewPrintAlpha";width:parent.width;height:26;visible:root.profilePrint;textOnly:true;bordered:true;selected:root.printTransparent;labelText:root.printTransparent?"CMYK + ALPHA":"OPAQUE CMYK";onTriggered:root.printTransparent=!root.printTransparent}
            ModeButton{objectName:"soulNewPrintTiled";width:parent.width;height:visible?26:0;visible:root.profilePrint&&root.pixelWidth*root.pixelHeight<=4194304;textOnly:true;bordered:true;selected:root.preferTiled;labelText:root.preferTiled?"TILED NORMAL LAYERS":"NORMAL LAYERS";onTriggered:root.preferTiled=!root.preferTiled}
            Item{width:parent.width;height:7}
            Flow{
                width:parent.width;height:implicitHeight;spacing:4
                ApolloCheckBox{
                    id:paperCheck;objectName:"soulNewPaperEnabled";width:Math.min(Math.max(105,implicitWidth),parent.width);height:25
                    text:"Paper Color";enabled:!root.profilePrint;checked:root.paperEnabled;onToggled:root.paperEnabled=checked
                    contentItem:Label{objectName:"soulNewPaperColorLabel";text:paperCheck.text;surfaceSelectable:false;colorWordInk:true;color:Colors.white;font.pixelSize:11;verticalAlignment:Text.AlignVCenter;leftPadding:paperCheck.indicator.width+paperCheck.spacing;elide:Text.ElideRight}
                    MouseArea{anchors.fill:parent;z:100;acceptedButtons:Qt.LeftButton;preventStealing:true;cursorShape:Qt.PointingHandCursor;onClicked:{paperCheck.forceActiveFocus();root.paperEnabled=!root.paperEnabled;}}
                }
                Row{
                    width:Math.min(94,body.width);height:25;spacing:3
                    ModeButton{
                        objectName:"soulNewPaperColorChip";width:20;height:parent.height;customArtwork:true
                        labelText:"";labelGlowEnabled:false;bordered:true;interactive:true
                        Accessible.name:"Choose paper color "+root.paperColor
                        onTriggered:colorPopup.open()
                        Rectangle{
                            objectName:"soulNewPaperColorPreview"
                            anchors.centerIn:parent;width:16;height:16;color:root.paperColor
                        }
                    }
                    ModeButton{
                        objectName:"soulNewPaperSwatch";width:Math.max(0,parent.width-23);height:parent.height
                        textOnly:true;bordered:true;labelFontSize:10;labelText:root.paperColor;interactive:true
                        onTriggered:colorPopup.open()
                    }
                }
            }
            SoulSkyGuideSettings{id:skyGuide;objectName:"soulNewSkyGuide";width:parent.width;doc:root.doc;draftOnly:true;objectPrefix:"soulNewSkyGuide";onPreviewInputChanged:previewDebounce.restart()}
            Label{objectName:"soulNewGuideCoverageLabel";width:parent.width;text:"GUIDE COVERAGE "+root.guideOpacity+"%";color:Colors.white;font.pixelSize:10}
            SelectorSlider{
                objectName:"soulNewGuideOpacity";width:parent.width;height:22;selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1
                horizontalHandlePaintWidthScale:.45;showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan
                minimumValue:0;maximumValue:100;valueStep:1;currentValue:root.guideOpacity;onValueRequested:value=>root.guideOpacity=Math.round(value)
            }
            Label{width:parent.width;visible:root.paperEnabled;text:"Paper color hides the transparency guide.";color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap}
            ApolloCheckBox{id:templateCheck;objectName:"soulNewTemplate";text:"Template (not connected)";enabled:false;contentItem:Label{text:templateCheck.text;surfaceSelectable:false;color:Colors.white;font.pixelSize:11;verticalAlignment:Text.AlignVCenter;leftPadding:templateCheck.indicator.width+templateCheck.spacing;elide:Text.ElideRight;opacity:.45}}
            Flow {
                width:parent.width;height:implicitHeight;spacing:3
                ApolloCheckBox {
                    id:animationCheck;objectName:"soulNewAnimatedIllustration"
                    width:parent.width>=188?Math.max(0,parent.width-28):parent.width;height:parent.width<188?32:25
                    text:"Create Animated Illustration"
                    checked:root.animatedIllustration;enabled:root.animationAvailable
                    onToggled:root.animatedIllustration=checked
                    Accessible.name:text
                    contentItem:Label{
                        text:animationCheck.text;surfaceSelectable:false;color:Colors.white;font.pixelSize:10
                        verticalAlignment:Text.AlignVCenter;leftPadding:animationCheck.indicator.width+animationCheck.spacing
                        wrapMode:Text.Wrap;opacity:animationCheck.enabled?1:.45
                    }
                }
                SoulButton {
                    id:animationInfo;objectName:"soulNewAnimationInfo"
                    width:24;height:24;contextId:"new-animated-illustration"
                    Accessible.name:"Animated illustration information"
                }
            }
            Label {
                objectName:"soulNewAnimationExplanation"
                width:parent.width;visible:animationInfo.informationOpen
                height:visible?implicitHeight:0
                text:"Each cel is a separate editable drawing. Switch cels below the canvas tabs. Playback and animation export are not yet connected; timelapse records edits separately."
                color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap
            }
            Row {
                width:parent.width;height:visible?25:0;visible:root.animatedIllustration
                spacing:4
                Label{width:Math.max(0,parent.width-59);height:parent.height;text:"Number of cels";font.pixelSize:10;color:Colors.white;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight}
                Item {
                    width:55;height:25
                    SoulMenuOutline{anchors.fill:parent;color:Colors.dark;border.color:celCountInput.activeFocus?Colors.yellow:Colors.rose;border.width:1}
                    ApolloTextInput{
                        id:celCountInput;objectName:"soulNewCelCount";anchors.fill:parent;anchors.margins:3
                        color:Colors.white;font.pixelSize:11;text:String(root.celCount);selectByMouse:true
                        validator:IntValidator{bottom:1;top:root.doc?.maxAnimationCels??64}
                        verticalAlignment:TextInput.AlignVCenter;Accessible.name:"Number of animation cels"
                        onEditingFinished:{root.setCelCount(text);text=String(root.celCount)}
                    }
                }
            }
            Row{
                width:parent.width;height:recordSwitch.height;spacing:5
                Label{width:Math.max(0,parent.width-recordSwitch.width-54);height:parent.height;text:"Record Timelapse";font.pixelSize:10;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight}
                VerticalRockerSwitch{
                    id:recordSwitch;objectName:"soulNewRecordTimelapse";uiScale:.55
                    width:implicitWidth;height:implicitHeight;topActive:root.recordTimelapse
                    available:!root.profilePrint&&typeof root.doc.timelapseState==="function"
                    accessibleLabel:"Record this new canvas timelapse";topText:"ON";bottomText:"OFF"
                    onSelectionRequested:on=>root.recordTimelapse=on
                }
                Label{objectName:"soulNewTimelapseState";width:44;height:parent.height;text:!recordSwitch.available?"N/A":root.recordTimelapse?"ON":"OFF";color:!recordSwitch.available?Colors.white:root.recordTimelapse?Colors.green:Colors.red;contextColor:!recordSwitch.available?Colors.cyan:root.recordTimelapse?Colors.green:Colors.red;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
            }
            Label{width:parent.width;visible:!!root.preferences?.status&&(root.preferences.status.includes("NOT ")||root.preferences.status.includes("INVALID"));text:root.preferences?.status??"";color:Colors.orange;font.pixelSize:9;wrapMode:Text.Wrap}
            Label{width:parent.width;text:root.notice;color:Colors.orange;font.pixelSize:10;wrapMode:Text.Wrap}
            Item{id:compactPreview;objectName:"soulNewCanvasCompactPreviewHost";width:parent.width;height:root.sideBySide?0:preview.implicitHeight;visible:!root.sideBySide}
        }
    }
    NeonScrollBar{id:scroll;flickable:view;geometryHost:formHost;handleStyle:"star";starSceneGraphRenderer:true;edgeInset:1;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose}
    }
    SoulCanvasDraftPreview{
        id:preview
        parent:root.sideBySide?root:compactPreview
        x:root.sideBySide?formHost.x+formHost.width+8:0
        y:root.sideBySide?formHost.y:0
        width:root.sideBySide?Math.max(0,Math.min(root.width-x-5,root.height-y-42)):Math.min(parent.width,220)
        height:implicitHeight
        pixelWidth:root.pixelWidth;pixelHeight:root.pixelHeight;seed:root.previewSeed
        paperEnabled:(root.profilePrint&&!root.printTransparent)||root.paperEnabled;paperColor:root.profilePrint?"#ffffff":root.paperColor;coverage:root.guideOpacity
        guide:root.previewGuide;guidePending:previewDebounce.running
        samplingAllowed:root.sideBySide||(compactPreview.y+height>view.contentY&&compactPreview.y<view.contentY+view.height)
    }
    Controls.Popup{
        id:colorPopup;objectName:"soulNewPaperPopup"
        parent:root;x:Math.max(0,(root.width-width)/2);y:Math.max(0,(root.height-height)/2)
        width:Math.min(236,root.width-8);height:Math.min(root.height-8,paperForm.implicitHeight+2*padding)
        background:SoulMenuOutline{color:Colors.black;border.color:Colors.rose;border.width:1}
        contentItem:Flickable{
            id:paperScroll;clip:true;contentWidth:width;contentHeight:paperForm.implicitHeight
            boundsBehavior:Flickable.StopAtBounds;interactive:contentHeight>height
            Column{
                id:paperForm;width:paperScroll.width;spacing:5
                Label{width:parent.width;text:"PAPER COLOR";colorWordInk:true;color:Colors.yellow;font.pixelSize:11}
                CreationStationColorWheel{
                    objectName:"soulNewPaperWheel";draft:paperDraft
                    anchors.horizontalCenter:parent.horizontalCenter
                    width:Math.min(parent.width,150,Math.max(60,root.height-235));height:width
                }
                Row{
                    width:parent.width;height:24;spacing:2
                    Repeater{model:["r","g","b"];SoulWheelRgbInput{
                        required property string modelData;channel:modelData;draft:paperDraft
                        namePrefixOverride:"soulNewPaperRgb";width:(parent.width-4)/3;height:parent.height
                    }}
                }
                Row{
                    width:parent.width;height:24;spacing:5
                    Rectangle{
                        objectName:"soulNewPaperDraftColorPreview"
                        width:18;height:18;anchors.verticalCenter:parent.verticalCenter
                        color:paperDraft.selectedHex
                        border.color:hex.acceptableInput?Colors.white:Colors.orange;border.width:1
                    }
                    ApolloTextInput{
                        id:hex;objectName:"soulNewPaperHex";width:Math.max(0,parent.width-23);height:24
                        text:paperDraft.selectedHex;color:Colors.white;selectByMouse:true;maximumLength:7
                        validator:RegularExpressionValidator{regularExpression:/^#[0-9a-fA-F]{6}$/}
                        onTextChanged:if(acceptableInput&&text.toUpperCase()!==paperDraft.selectedHex)paperDraft.selectHex(text)
                        Connections{target:paperDraft;function onSelectedHexChanged(){if(hex.text.toUpperCase()!==paperDraft.selectedHex)hex.text=paperDraft.selectedHex;}}
                    }
                }
                Row{
                    width:parent.width;spacing:3
                    Repeater{model:["#ffffff","#000000","#f5e8d0","#4676a7","#a64d79"];Rectangle{
                        required property string modelData;objectName:"soulNewPaperPreset_"+modelData.slice(1)
                        width:Math.min(24,(parent.width-12)/5);height:width;color:modelData;border.color:Colors.white;border.width:1
                        MouseArea{anchors.fill:parent;onClicked:paperDraft.selectHex(parent.modelData)}
                    }}
                }
                Label{width:parent.width;visible:root.paperHistory.length>0;text:"RECENT PAPER COLORS";colorWordInk:true;color:Colors.white;font.pixelSize:9}
                Row{
                    width:parent.width;spacing:3;visible:root.paperHistory.length>0
                    Repeater{model:root.paperHistory;Rectangle{
                        required property string modelData;required property int index
                        objectName:"soulNewPaperRecent_"+index;width:Math.min(25,(parent.width-18)/7);height:width
                        color:modelData;border.color:Colors.white;border.width:1
                        Accessible.name:"Recent paper color "+modelData
                        MouseArea{anchors.fill:parent;onClicked:paperDraft.selectHex(parent.modelData)}
                    }}
                }
                Row{
                    width:parent.width;spacing:3
                    ConfirmModeButton{objectName:"soulNewPaperApply";confirmationCaption:"Confirm paper color";width:(parent.width-3)/2;height:22;textOnly:true;bordered:true;labelText:"OK";interactive:hex.acceptableInput;onTriggered:if(hex.acceptableInput&&root.commitPaperChoice(paperDraft.selectedHex))colorPopup.close();}
                    SoulCancelButton{objectName:"soulNewPaperCancel";width:(parent.width-3)/2;height:22;label:"CANCEL";onTriggered:colorPopup.close()}
                }
            }
        }
        onOpened:{paperDraft.selectHex(root.paperColor);paperDraft.colorHistory=[];hex.text=paperDraft.selectedHex;paperScroll.contentY=0;}
    }
}
