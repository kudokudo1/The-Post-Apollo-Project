import QtQuick
import "../components"

Item {
    id:pane
    objectName:"creationStationInputPane"
    required property var draft
    required property var paletteDraft
    property string magickFontFamily:""
    readonly property var cfg:draft.spec
    readonly property bool compact:draft.selectedFamily==="search"||draft.selectedFamily==="message"
    readonly property bool cherry:draft.selectedFamily==="cherry"
    readonly property var source:draft.families.find(f=>f.id===draft.selectedFamily)
    readonly property var editor:sampleLoader.item?.editor??null
    property string selectedColorPlane:"fill"
    onCherryChanged:if(!cherry&&selectedColorPlane.startsWith("bay"))selectedColorPlane="fill"
    function accepted(){if(cfg.enterSubmits)draft.submit()}
    function selectAll(){if(editor){editor.forceActiveFocus();editor.selectAll();}}
    function clear(){draft.clearText();if(editor)editor.forceActiveFocus()}
    function chooseColor(role){
        if(!paletteDraft||!paletteDraft.swatchNames.includes(role))return false;
        return draft.edit(selectedColorPlane,String(paletteDraft.colorFor(role)));
    }
    Flickable {
        id:familyRail
        objectName:"creationStationInputFamilyRail"
        anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
        height:28;contentWidth:Math.max(width,4*92+15);contentHeight:height
        clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.HorizontalFlick
        interactive:contentWidth>width
        Row {
            width:familyRail.contentWidth;height:familyRail.height;spacing:5
            Repeater {
                model:pane.draft.families
                ModeButton {
                    required property var modelData
                    objectName:"creationStationInputFamily_"+modelData.id
                    width:(familyRail.contentWidth-15)/4;height:28;textOnly:true;labelText:modelData.label;labelFontSize:10
                    selected:pane.draft.selectedFamily===modelData.id
                    activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                    Accessible.name:"Input family "+modelData.label
                    onActiveFocusChanged:if(activeFocus){
                        if(x<familyRail.contentX)familyRail.contentX=x;
                        else if(x+width>familyRail.contentX+familyRail.width)familyRail.contentX=x+width-familyRail.width;
                    }
                    onTriggered:pane.draft.choose(modelData.id)
                    Keys.onReturnPressed:pane.draft.choose(modelData.id)
                    Keys.onSpacePressed:pane.draft.choose(modelData.id)
                }
            }
        }
    }
    Flickable {
        id:workspace
        objectName:"creationStationInputWorkspace"
        anchors.top:familyRail.bottom;anchors.topMargin:6
        anchors.left:parent.left;anchors.right:parent.right;anchors.rightMargin:workRail.reservedExtent+3
        anchors.bottom:parent.bottom
        contentWidth:Math.max(width,Math.max(250,pane.cfg.width+20)+270)
        contentHeight:Math.max(height,controlColumn.implicitHeight+12,previewColumn.implicitHeight+12)
        clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.AutoFlickDirection
        interactive:contentWidth>width||contentHeight>height
        Row {
            width:workspace.contentWidth;height:workspace.contentHeight;spacing:6
            SectionFrame {
                id:preview
                objectName:"creationStationInputSpecimenBox"
                width:parent.width-controls.width-6;height:parent.height
                inset:6;fillColor:Colors.black;fillOpacity:.4;borderColor:Colors.white;borderOpacity:.35
                Column {
                    id:previewColumn
                    width:parent.width;spacing:8
                    GohuText {width:parent.width;text:"INPUT // LOCAL SPECIMEN";color:Colors.white;font.pixelSize:10}
                    GohuText {width:parent.width;text:pane.source.reference;wrapMode:Text.Wrap;color:Colors.cyan;font.pixelSize:10}
                    GohuText {width:parent.width;text:pane.source.detail;wrapMode:Text.Wrap;color:Colors.white;font.pixelSize:10}
                    Item {
                        width:parent.width;height:Math.max(pane.cfg.height,pane.cherry&&pane.cfg.mechanical?108:28)+4
                        Loader {
                            id:sampleLoader
                            objectName:"creationStationInputSpecimen"
                            width:pane.cfg.width;height:Math.max(pane.cfg.height,pane.cherry&&pane.cfg.mechanical?108:28)
                            anchors.horizontalCenter:parent.horizontalCenter
                            sourceComponent:pane.cherry?forestSpecimen:pane.compact?compactSpecimen:promptSpecimen
                            // No authority objects, providers or device handles
                            // are passed to any specimen.
                        }
                    }
                    Flow {
                        width:parent.width;spacing:4
                        ActionButton {
                            objectName:"creationStationInputSelectText"
                            width:75;height:24;label:"Select All";accentColor:Colors.cyan
                            visible:pane.cfg.select;enabled:!!pane.editor&&pane.draft.text.length>0
                            acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                            onLeftClicked:pane.selectAll()
                        }
                        ActionButton {
                            objectName:"creationStationInputClearText"
                            width:60;height:24;label:"Clear";accentColor:Colors.orange
                            visible:pane.cfg.clear;enabled:pane.draft.text.length>0
                            acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                            onLeftClicked:pane.clear()
                        }
                    }
                    GohuText {
                        objectName:"creationStationInputLocalReceipt"
                        width:parent.width;wrapMode:Text.Wrap
                        text:"LOCAL ONLY // "+pane.draft.receipt.count+" submissions · last "+pane.draft.receipt.length+" chars"
                            +"\nNo search, chat, AI, microphone or external send."
                        color:Colors.cyan;font.pixelSize:10
                    }
                    GohuText {width:parent.width;wrapMode:Text.Wrap;color:Colors.white;font.pixelSize:9
                        text:pane.cherry?"Cherry source deck includes its two-slot media bay. Slots are artwork only here; no picker, attachment, microphone or model execution."
                            :"Type, select, clear and submit a local specimen. Style is session-only and never changes mounted applications."}
                }
            }
            SectionFrame {
                id:controls
                objectName:"creationStationInputControls"
                width:264;height:parent.height
                inset:6;fillColor:Colors.black;fillOpacity:.4;borderColor:Colors.white;borderOpacity:.35
                Column {
                    id:controlColumn;width:parent.width;spacing:3
                    GohuText {text:"GEOMETRY / TEXT";color:Colors.white;font.pixelSize:10}
                    Repeater {
                        model:[{key:"width",label:"Width",min:160,max:620},{key:"height",label:"Height",min:28,max:190},
                            {key:"radius",label:"Radius",min:0,max:40},{key:"borderWidth",label:"Border",min:0,max:6},
                            {key:"focusWidth",label:"Focus",min:0,max:6},{key:"padding",label:"Inset",min:2,max:24},
                            {key:"fontSize",label:"Text size",min:8,max:28}]
                        Item {
                            id:parameter
                            required property var modelData
                            width:controlColumn.width;height:24
                            GohuText {width:60;height:parent.height;text:parameter.modelData.label;color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
                            SelectorSlider {
                                objectName:"creationStationInputSlider_"+parameter.modelData.key
                                x:60;width:Math.max(1,parent.width-96);height:parent.height
                                selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1
                                minimumValue:pane.cherry&&pane.cfg.mechanical&&parameter.modelData.key==="width"?390:pane.cherry&&pane.cfg.mechanical&&parameter.modelData.key==="height"?108:parameter.modelData.min;maximumValue:parameter.modelData.max;valueStep:1
                                currentValue:pane.cfg[parameter.modelData.key]
                                showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9;accentColor:Colors.cyan
                                Accessible.name:parameter.modelData.label+" in pixels"
                                onValueRequested:value=>pane.draft.edit(parameter.modelData.key,value)
                            }
                            GohuText {anchors.right:parent.right;width:32;height:parent.height;text:pane.cfg[parameter.modelData.key]+"px";color:Colors.cyan;font.pixelSize:10;horizontalAlignment:Text.AlignRight;verticalAlignment:Text.AlignVCenter}
                        }
                    }
                    GohuText {text:"PLACEHOLDER";font.pixelSize:10;color:Colors.white}
                    SurfaceFrame {
                        width:parent.width;height:26;fillColor:Colors.black;borderColor:Colors.cyan;borderWidth:1
                        PromptCompactInput {
                            objectName:"creationStationInputPlaceholder"
                            anchors.fill:parent;anchors.margins:4
                            text:pane.cfg.placeholder;color:Colors.white;font.pixelSize:11;useNativeCaret:true
                            verticalAlignment:TextInput.AlignVCenter;maximumLength:96;accessibleName:"Input placeholder"
                            onTextEdited:pane.draft.edit("placeholder",text)
                        }
                    }
                    GohuText {width:parent.width;text:"FONT // "+(pane.cfg.fontFamily||"System");color:Colors.cyan;font.pixelSize:9;elide:Text.ElideRight}
                    Row {
                        width:parent.width;height:24;spacing:3
                        ModeButton {
                            objectName:"creationStationInputDefaultFont"
                            width:(parent.width-3)/2;height:24;textOnly:true;labelText:"Source Font";labelFontSize:9
                            selected:pane.cfg.fontFamily==="GohuFont 11 Nerd Font Mono"
                            onTriggered:pane.draft.edit("fontFamily","GohuFont 11 Nerd Font Mono")
                        }
                        ModeButton {
                            objectName:"creationStationInputMagickFont"
                            width:(parent.width-3)/2;height:24;textOnly:true;labelText:pane.magickFontFamily?"Magick Font":"System Font";labelFontSize:9
                            selected:pane.cfg.fontFamily===pane.magickFontFamily
                            onTriggered:pane.draft.edit("fontFamily",pane.magickFontFamily)
                        }
                    }
                    GohuText {text:"COLORS // "+pane.selectedColorPlane.toUpperCase();color:Colors.white;font.pixelSize:10}
                    Flow {
                        width:parent.width;spacing:3
                        Repeater {
                            model:[{id:"fill",label:"Fill"},{id:"ink",label:"Ink"},{id:"idle",label:"Idle"},{id:"hover",label:"Hover"},
                                {id:"focus",label:"Focus"},{id:"selection",label:"Select"},{id:"selectedInk",label:"Selected ink"},{id:"placeholderInk",label:"Hint"}].concat(pane.cherry?[{id:"bayRecess",label:"Bay recess"},{id:"bayRim",label:"Bay rim"},{id:"bayUpper",label:"Upper slot"},{id:"bayLower",label:"Lower slot"}]:[])
                            ModeButton {
                                required property var modelData
                                objectName:"creationStationInputPlane_"+modelData.id
                                width:(controlColumn.width-9)/4;height:22;textOnly:true;labelText:modelData.label;labelFontSize:8
                                selected:pane.selectedColorPlane===modelData.id
                                onTriggered:pane.selectedColorPlane=modelData.id
                            }
                        }
                    }
                    Flow {
                        width:parent.width;spacing:3
                        Repeater {
                            model:pane.paletteDraft?.swatchNames??[]
                            CreationStationSwatchButton {
                                swatchInk:swatchButton.swatch
                                id:swatchButton
                                required property string modelData
                                objectName:"creationStationInputSwatch_"+modelData
                                readonly property color swatch:pane.paletteDraft.colorFor(modelData)
                                width:23;height:23;label:"";contentPadding:1
                                accentColor:swatch;idleForegroundColor:swatch;idleFillColor:art.faceFill
                                contentGlowSource:art.glyphItem;trackCustomGlowLocally:true
                                CreationStationColorSwatch {id:art;anchors.fill:parent;anchors.margins:1;ink:swatchButton.swatch}
                                selected:String(swatch).toUpperCase()===String(pane.cfg[pane.selectedColorPlane]).toUpperCase()
                                acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                                Accessible.name:modelData+" "+pane.selectedColorPlane
                                onLeftClicked:pane.chooseColor(modelData)
                            }
                        }
                    }
                    GohuText {text:"CONTROLS";color:Colors.white;font.pixelSize:10}
                    Flow {
                        width:parent.width;spacing:3
                        Repeater {
                            model:[{key:"singleLine",label:"Single line"},{key:"primary",label:"Submit button"},{key:"clear",label:"Clear button"},
                                {key:"select",label:"Select All"},{key:"enterSubmits",label:"Enter submits"},
                                {key:"microscope",label:"Search icon"},{key:"mechanical",label:"Cherry deck"},{key:"mediaBay",label:"Media bay"}]
                            ModeButton {
                                required property var modelData
                                objectName:"creationStationInputToggle_"+modelData.key
                                width:(controlColumn.width-3)/2;height:24;textOnly:true;labelText:modelData.label;labelFontSize:9
                                visible:(modelData.key!=="singleLine"||!pane.compact)&&(modelData.key!=="microscope"||pane.draft.selectedFamily==="search")
                                    &&(!["mechanical","mediaBay"].includes(modelData.key)||pane.cherry)&&(modelData.key!=="enterSubmits"||pane.cfg.singleLine)
                                selected:pane.cfg[modelData.key]
                                activeFocusOnTab:visible&&enabled;keyboardActive:activeFocus;keyboardSelected:activeFocus
                                onTriggered:pane.draft.edit(modelData.key,!selected)
                                Keys.onReturnPressed:pane.draft.edit(modelData.key,!selected)
                                Keys.onSpacePressed:pane.draft.edit(modelData.key,!selected)
                            }
                        }
                    }
                    ModeButton {
                        objectName:"creationStationInputResetStyle"
                        width:parent.width;height:24;textOnly:true;labelText:"Reset Style";labelFontSize:10
                        onTriggered:pane.draft.resetStyle()
                    }
                }
            }
        }
    }
    NeonScrollBar {
        id:workRail;objectName:"creationStationInputWorkspaceScrollbar";flickable:workspace;orientation:Qt.Vertical
        x:workspace.x+workspace.width+3;y:workspace.y;height:workspace.height;preserveDragOffset:true
    }
    component PreviewSubmit: ActionButton {
        objectName:"creationStationInputSubmit"
        label:pane.draft.selectedFamily==="search"?"Find":pane.draft.selectedFamily==="message"||pane.cherry?"Send":"Submit"
        accentColor:Colors.cyan;labelPixelSize:10;enabled:pane.draft.text.trim().length>0
        acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
        onLeftClicked:pane.draft.submit()
    }
    Component {
        id:promptSpecimen
        PromptComposerField {
            id:field
            objectName:"creationStationInputPromptSpecimen"
            text:pane.draft.text
            editorObjectName:"creationStationInputEditor";accessibleName:"Local prompt specimen"
            singleLine:pane.cfg.singleLine;maximumLength:4096;localTextMenu:false
            fontPixelSize:pane.cfg.fontSize;fontFamily:pane.cfg.fontFamily
            textColor:pane.cfg.ink;selectionColor:pane.cfg.selection;selectedTextColor:pane.cfg.selectedInk
            placeholder:pane.cfg.placeholder;placeholderColor:pane.cfg.placeholderInk;placeholderPixelSize:pane.cfg.fontSize
            promptSurfaceColor:pane.cfg.fill;radius:Math.min(pane.cfg.radius,height/2)
            idleBorderColor:pane.cfg.idle;hoverBorderColor:pane.cfg.hover;focusBorderColor:pane.cfg.focus
            idleBorderWidth:pane.cfg.borderWidth;focusBorderWidth:pane.cfg.focusWidth
            leftInset:pane.cfg.padding;rightInset:pane.cfg.padding
            trailingControl:pane.cfg.primary?submit:null
            onTextChanged:if(text!==pane.draft.text&&!pane.draft.editText(text))text=pane.draft.text
            onAccepted:pane.accepted()
            PreviewSubmit {id:submit;visible:pane.cfg.primary;anchors.right:parent.right;anchors.rightMargin:4;anchors.verticalCenter:parent.verticalCenter;width:76;height:Math.min(28,parent.height-6)}
        }
    }
    Component {
        id:compactSpecimen
        Rectangle {
            id:field
            objectName:"creationStationInputCompactSpecimen"
            property alias editor:entry
            color:pane.cfg.fill;radius:Math.min(pane.cfg.radius,height/2)
            border.color:entry.activeFocus?pane.cfg.focus:hover.hovered?pane.cfg.hover:pane.cfg.idle
            border.width:entry.activeFocus?pane.cfg.focusWidth:pane.cfg.borderWidth
            HoverHandler {id:hover}
            Image {
                id:microscope
                visible:pane.cfg.microscope&&pane.draft.selectedFamily==="search"
                anchors.left:parent.left;anchors.leftMargin:pane.cfg.padding;anchors.verticalCenter:parent.verticalCenter
                width:visible?18:0;height:visible?18:0;source:"../assets/icons/local-search-microscope.svg";fillMode:Image.PreserveAspectFit
            }
            PromptCompactInput {
                id:entry
                objectName:"creationStationInputEditor"
                anchors.left:microscope.visible?microscope.right:parent.left;anchors.leftMargin:pane.cfg.padding
                anchors.right:submit.visible?submit.left:parent.right;anchors.rightMargin:pane.cfg.padding
                anchors.verticalCenter:parent.verticalCenter;height:Math.max(1,parent.height-8)
                text:pane.draft.text;verticalAlignment:TextInput.AlignVCenter
                font.family:pane.cfg.fontFamily;font.pixelSize:pane.cfg.fontSize
                color:pane.cfg.ink;selectionColor:pane.cfg.selection;selectedTextColor:pane.cfg.selectedInk
                maximumLength:4096;localTextMenu:false;useNativeCaret:true
                accessibleName:pane.draft.selectedFamily==="search"?"Local search specimen":"Local message specimen"
                onTextEdited:if(!pane.draft.editText(text))text=pane.draft.text
                onAccepted:pane.accepted()
            }
            GohuText {
                anchors.left:entry.left;anchors.right:entry.right;anchors.verticalCenter:entry.verticalCenter
                text:pane.cfg.placeholder;color:pane.cfg.placeholderInk;font.family:pane.cfg.fontFamily;font.pixelSize:pane.cfg.fontSize
                opacity:.55;elide:Text.ElideRight
                visible:entry.text.length===0&&!entry.activeFocus
            }
            PreviewSubmit {id:submit;visible:pane.cfg.primary;anchors.right:parent.right;anchors.rightMargin:3;anchors.verticalCenter:parent.verticalCenter;width:76;height:Math.min(28,parent.height-6)}
        }
    }
    Component {
        id:forestSpecimen
        PromptComposerRow {
            id:row
            objectName:"creationStationInputCherrySpecimen"
            readonly property Item editor:field.editor
            primaryVisible:pane.cfg.primary;speechModeDial:field.speechDial;speechModeField:field
            speechModeLampPrefix:"creationStationInputCherryLamp"
            ForestPromptComposerField {
                id:field
                anchors.fill:row.fieldGuide
                mechanicalDeck:pane.cfg.mechanical&&row.width-row.primaryWidth>=300
                deckRightInset:row.primaryWidth
                chatMode:true;attachmentShown:pane.cfg.mediaBay;attachmentAvailable:false;attachmentDropEnabled:false
                attachmentIngress.bayRecessColor:pane.cfg.bayRecess
                attachmentIngress.bayRimColor:pane.cfg.bayRim
                attachmentIngress.bayUpperInk:pane.cfg.bayUpper
                attachmentIngress.bayLowerInk:pane.cfg.bayLower
                speechInteractive:false;speechActivationEnabled:false;modelPicker.enabled:false
                text:pane.draft.text;editorObjectName:"creationStationInputEditor";accessibleName:"Local Cherry prompt specimen"
                singleLine:pane.cfg.singleLine;maximumLength:4096;localTextMenu:false
                fontPixelSize:pane.cfg.fontSize;fontFamily:pane.cfg.fontFamily
                textColor:pane.cfg.ink;selectionColor:pane.cfg.selection;selectedTextColor:pane.cfg.selectedInk
                placeholder:pane.cfg.placeholder;placeholderColor:pane.cfg.placeholderInk;placeholderPixelSize:pane.cfg.fontSize
                promptSurfaceColor:pane.cfg.fill;radius:Math.min(pane.cfg.radius,height/2)
                idleBorderColor:pane.cfg.idle;hoverBorderColor:pane.cfg.hover;focusBorderColor:pane.cfg.focus
                idleBorderWidth:pane.cfg.borderWidth;focusBorderWidth:pane.cfg.focusWidth
                leftInset:!mechanicalDeck&&attachmentShown?Math.max(pane.cfg.padding,VisualLanguage.forestAttachmentInset):pane.cfg.padding;rightInset:pane.cfg.padding
                onTextChanged:if(text!==pane.draft.text&&!pane.draft.editText(text))text=pane.draft.text
                onAccepted:pane.accepted()
            }
            PreviewSubmit {
                parent:row.primaryGuide;anchors.fill:parent;anchors.margins:3;visible:pane.cfg.primary
            }
        }
    }
}
