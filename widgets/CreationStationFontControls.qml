import QtQuick
import "../components"

// Shared controls only; lifetime-owned draft and actual Qt font resolution
// remain in the caller. Horizontal navigation preserves narrow layouts.
Flickable {
    id: controls
    objectName: "creationStationFontControls"
    required property var draft
    property var authoringSession:null
    function edit(operation,key,value){
        if(authoringSession)return authoringSession.editControl(operation,key,value);
        if(operation==="number")return draft.setNumber(key,value);
        if(operation==="style")return draft.toggleStyle(key);
        if(operation==="color")return draft.setColor(key);
        if(operation==="glow")return draft.setGlowColor(key);
        return false;
    }
    contentWidth: Math.max(width, tools.implicitWidth)
    contentHeight: height
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.HorizontalFlick
    interactive: contentWidth > width
    clip: true
    Row {
        id: tools
        height: controls.height
        spacing: 2
        Repeater {
            model: controls.draft.headingOnly?[{id:"size",label:"Size",min:8,max:48}]:[{id:"size",label:"Size",min:8,max:48},{id:"glow",label:"Glow",min:0,max:200}]
            Item {
                id: sliderGroup
                required property var modelData
                readonly property int value: controls.draft[modelData.id]
                width: 125; height: tools.height
                GohuText {
                    width: 27; height: parent.height
                    text: sliderGroup.modelData.label
                    color: Colors.white; font.pixelSize: 10
                    verticalAlignment: Text.AlignVCenter
                }
                SelectorSlider {
                    objectName: "creationStationFontControl_"+sliderGroup.modelData.id
                    x: 29; width: parent.width-64; height: parent.height
                    selectorProfile: "step"; horizontalLayout: true
                    horizontalTrackInset: 1
                    minimumValue: sliderGroup.modelData.min
                    maximumValue: sliderGroup.modelData.max
                    valueStep: 1; currentValue: sliderGroup.value
                    showIndexReadout: false
                    responsiveHardware: true; responsiveThumbMinLength: 9
                    accentColor: Colors.cyan
                    Accessible.name: sliderGroup.modelData.label+" font preview"
                    onValueRequested: value => controls.edit("number",sliderGroup.modelData.id,value)
                    onActiveFocusChanged: if (activeFocus)
                        controls.reveal(sliderGroup)
                }
                GohuText {
                    anchors.right: parent.right; width: 32; height: parent.height
                    text: sliderGroup.value+(sliderGroup.modelData.id==="size"?"px":"%")
                    color: Colors.cyan; font.pixelSize: 10
                    horizontalAlignment: Text.AlignRight; verticalAlignment: Text.AlignVCenter
                }
            }
        }
        GohuText {
            width: 32; height: tools.height
            text: "Color"; font.pixelSize: 10; color: Colors.white
            verticalAlignment: Text.AlignVCenter
        }
        Repeater {
            model: controls.draft.colorChoices
            CreationStationSwatchButton {
                swatchInk:modelData.color;swatchStyled:modelData.id!=="default"
                required property var modelData
                objectName: "creationStationFontColor_"+modelData.id
                width: modelData.id==="default"?42:18; height: tools.height
                label: modelData.id==="default"?(controls.draft.headingOnly?"Captured":"Default"):""
                labelPixelSize: 9; contentPadding: 2
                accentColor: modelData.color
                idleForegroundColor: modelData.color
                idleFillColor:modelData.id==="default"?Colors.black:swatchArt.faceFill
                contentGlowSource:modelData.id==="default"?labelItem:swatchArt.glyphItem
                trackCustomGlowLocally:modelData.id!=="default"
                CreationStationColorSwatch {
                    id:swatchArt
                    objectName:"creationStationFontColorArt_"+modelData.id
                    anchors.fill:parent;anchors.margins:1
                    visible:modelData.id!=="default"
                    ink:modelData.color
                }
                selected: controls.draft.colorRole===modelData.id && controls.draft.colorScope===modelData.scope
                acceptedButtons: Qt.LeftButton
                keyboardActivationSignal: "leftClicked"
                activeFocusOnTab: visible&&enabled
                keyboardSelected: activeFocus
                Accessible.name: modelData.label+" font color"
                onActiveFocusChanged: if (activeFocus) controls.reveal(this)
                onLeftClicked:{forceActiveFocus();controls.edit("color",modelData.id)}
                onWheel: wheel => rail.handleWheel(wheel)
                Keys.onReturnPressed: controls.edit("color",modelData.id)
                Keys.onSpacePressed: controls.edit("color",modelData.id)
            }
        }
        GohuText {
            visible:!controls.draft.headingOnly;width:visible?58:0; height: tools.height
            text: "Glow Color"; font.pixelSize: 10; color: Colors.white
            verticalAlignment: Text.AlignVCenter
        }
        Repeater {
            model: controls.draft.headingOnly?[]:controls.draft.colorChoices
            CreationStationSwatchButton {
                swatchInk:modelData.color;swatchStyled:modelData.id!=="default"
                required property var modelData
                objectName: "creationStationFontGlowColor_"+modelData.id
                width: modelData.id==="default"?42:18; height: tools.height
                label: modelData.id==="default"?"Prism":""
                labelPixelSize: 9; contentPadding: 2
                accentColor: modelData.color
                idleForegroundColor: modelData.color
                idleFillColor:modelData.id==="default"?Colors.black:swatchArt.faceFill
                contentGlowSource:modelData.id==="default"?labelItem:swatchArt.glyphItem
                trackCustomGlowLocally:modelData.id!=="default"
                CreationStationColorSwatch {
                    id:swatchArt
                    objectName:"creationStationFontGlowColorArt_"+modelData.id
                    anchors.fill:parent;anchors.margins:1
                    visible:modelData.id!=="default"
                    ink:modelData.color
                }
                selected: controls.draft.glowColorRole===modelData.id && controls.draft.glowColorScope===modelData.scope
                acceptedButtons: Qt.LeftButton
                keyboardActivationSignal: "leftClicked"
                activeFocusOnTab: visible&&enabled
                keyboardSelected: activeFocus
                Accessible.name: (modelData.id==="default"?"Prism spectrum":modelData.label)+" glow color"
                onActiveFocusChanged: if (activeFocus) controls.reveal(this)
                onLeftClicked:{forceActiveFocus();controls.edit("glow",modelData.id)}
                onWheel: wheel => rail.handleWheel(wheel)
                Keys.onReturnPressed: controls.edit("glow",modelData.id)
                Keys.onSpacePressed: controls.edit("glow",modelData.id)
            }
        }
        Repeater {
            model: [{id:"bold",label:"Bold"},{id:"italic",label:"Italic"}]
            ModeButton {
                required property var modelData
                objectName: "creationStationFontControl_"+modelData.id
                width: 48; height: tools.height
                textOnly: true; bordered: false; labelFontSize: 10
                labelText: modelData.label
                selected: controls.draft[modelData.id]
                activeFocusOnTab: visible&&enabled
                keyboardActive: activeFocus; keyboardSelected: activeFocus
                Accessible.name: modelData.label+" font preview"
                onActiveFocusChanged: if (activeFocus) controls.reveal(this)
                onTriggered:{forceActiveFocus();controls.edit("style",modelData.id)}
                Keys.onReturnPressed: controls.edit("style",modelData.id)
                Keys.onSpacePressed: controls.edit("style",modelData.id)
            }
        }
    }
    NeonScrollBar {
        id: rail
        flickable: controls
        orientation: Qt.Horizontal
        horizontalWheelMode: "convert"
        geometryMode: "viewport"
        visible: false
    }
    function reveal(item) {
        if (item.x < contentX) contentX=item.x;
        else if (item.x+item.width > contentX+width)
            contentX=item.x+item.width-width;
    }
}
