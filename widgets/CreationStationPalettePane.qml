import QtQuick
import "../components"

Item {
    id: pane
    objectName: "creationStationPalettePane"
    required property var draft
    readonly property var shapes: [
        {id:"square",label:"Square"},{id:"circle",label:"Circle"},{id:"triangle",label:"Triangle"},{id:"star",label:"Star"}
    ]
    readonly property var channels: ["Hue","Saturation","Brightness"]
    function channelValue(index) {
        return index===0?Math.min(359,Math.round(draft.hue*360))
             : index===1?Math.round(draft.saturation*100):Math.round(draft.brightness*100);
    }
    function channelInk(index, t) {
        return index===0 ? Qt.hsva(t%1,1,1,1)
             : index===1 ? Qt.hsva(draft.hue,t,draft.brightness,1)
             : Qt.hsva(draft.hue,draft.saturation,t,1);
    }
    function setChannel(index, value) {
        return draft.editHsv(index===0?value/360:draft.hue,
                             index===1?value/100:draft.saturation,
                             index===2?value/100:draft.brightness);
    }
    Flickable {
        id: scroll
        anchors.fill: parent
        contentWidth: Math.max(width,720)
        contentHeight: Math.max(height,118)
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.AutoFlickDirection
        interactive: contentWidth>width || contentHeight>height
        clip: interactive
        Row {
            id: layout
            width: scroll.contentWidth;height: scroll.contentHeight
            spacing: 12
            Column {
                id: swatchSection
                width: 280
                spacing: 2
                GohuText {
                    text:"POST APOLLO // DRAFT"
                    color:Colors.white;font.pixelSize:10
                }
                Grid {
                    id: swatches
                    objectName:"creationStationPaletteSwatches"
                    columns:5;spacing:4
                    Repeater {
                        model: draft.roleNames
                        Item {
                            required property string modelData
                            width:(swatchSection.width-(swatches.columns-1)*swatches.spacing)/swatches.columns
                            height:30
                            ActionButton {
                                objectName:"creationStationSwatch_"+modelData
                                width:parent.width;height:19
                                label:"";showLabel:false
                                accentColor: Colors.white
                                selected: draft.selectedRole===modelData
                                acceptedButtons: Qt.LeftButton
                                keyboardActivationSignal:"leftClicked"
                                Accessible.name: modelData+" "+draft.document.palette[modelData]
                                activeFocusOnTab: visible&&enabled
                                keyboardSelected: activeFocus
                                Keys.onReturnPressed: draft.selectRole(modelData)
                                Keys.onSpacePressed: draft.selectRole(modelData)
                                onLeftClicked: draft.selectRole(modelData)
                                contentGlowEnabled:false
                                Rectangle {
                                    anchors.fill: parent;anchors.margins: 3
                                    color:draft.document.palette[modelData]
                                }
                            }
                            GohuText {
                                anchors.bottom:parent.bottom;anchors.horizontalCenter:parent.horizontalCenter
                                text:modelData.toUpperCase()
                                color:draft.selectedRole===modelData?Colors.magenta:Colors.white
                                font.pixelSize:8
                            }
                        }
                    }
                }
            }
            Item {
                id: pickerSection
                width: 204;height:layout.height
                CreationStationColorWheel {
                    id: picker
                    width:Math.min(118,pickerSection.height);height:width
                    anchors.left:parent.left;anchors.verticalCenter:parent.verticalCenter
                    draft:pane.draft
                }
                Column {
                    anchors.left:picker.right;anchors.leftMargin:4
                    anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter
                    spacing:4
                    Repeater {
                        model:pane.shapes
                        ModeButton {
                            required property var modelData
                            objectName:"creationStationPickerShape_"+modelData.id
                            width:parent.width;height:24
                            textOnly:true;bordered:false;labelFontSize:10
                            labelText:modelData.label
                            selected:draft.pickerShape===modelData.id
                            activeFocusOnTab:visible&&enabled
                            keyboardActive:activeFocus;keyboardSelected:activeFocus
                            Accessible.name:modelData.label+" HSV field"
                            Keys.onReturnPressed:draft.selectShape(modelData.id)
                            Keys.onSpacePressed:draft.selectShape(modelData.id)
                            onTriggered:draft.selectShape(modelData.id)
                        }
                    }
                }
            }
            Column {
                id: hsvSection
                width:layout.width-swatchSection.width-pickerSection.width-2*layout.spacing
                spacing:3
                Row {
                    width:parent.width;height:15;spacing:6
                    Rectangle {
                        width:25;height:15
                        color:draft.selectedColor;border.width:1;border.color:Colors.white
                    }
                    GohuText {
                        objectName:"creationStationPaletteHex"
                        width:parent.width-31;height:parent.height
                        text:draft.selectedRole.toUpperCase()+" // "+draft.selectedHex
                        color:Colors.white;font.pixelSize:10
                        verticalAlignment:Text.AlignVCenter
                    }
                }
                Repeater {
                    model:pane.channels
                    Item {
                        required property int index
                        required property string modelData
                        width:hsvSection.width;height:29
                        GohuText {
                            width:60;height:parent.height
                            text:modelData
                            color:Colors.white;font.pixelSize:9
                            verticalAlignment:Text.AlignVCenter
                        }
                        SelectorSlider {
                            objectName:"creationStationHsvSlider_"+index
                            x:64;width:parent.width-64-31;height:parent.height
                            selectorProfile:"step";horizontalLayout:true
                            horizontalTrackInset:1
                            minimumValue:0;maximumValue:index===0?359:100
                            valueStep:1;currentValue:pane.channelValue(index)
                            showIndexReadout:false
                            responsiveHardware:true;responsiveThumbMinLength:9
                            accentColor:Colors.cyan
                            horizontalTrackGradientFill:false
                            horizontalTrackGradient: Gradient {
                                orientation:Gradient.Horizontal
                                GradientStop { position:0;color:pane.channelInk(index,0) }
                                GradientStop { position:1/6;color:pane.channelInk(index,1/6) }
                                GradientStop { position:2/6;color:pane.channelInk(index,2/6) }
                                GradientStop { position:.5;color:pane.channelInk(index,.5) }
                                GradientStop { position:4/6;color:pane.channelInk(index,4/6) }
                                GradientStop { position:5/6;color:pane.channelInk(index,5/6) }
                                GradientStop { position:1;color:pane.channelInk(index,1) }
                            }
                            Accessible.name:modelData+" draft color"
                            onValueRequested:value=>pane.setChannel(index,value)
                        }
                        GohuText {
                            anchors.right:parent.right;width:29;height:parent.height
                            text:pane.channelValue(index)+(index===0?"°":"%")
                            color:Colors.cyan;font.pixelSize:9
                            horizontalAlignment:Text.AlignRight;verticalAlignment:Text.AlignVCenter
                        }
                    }
                }
            }
        }
    }
}
