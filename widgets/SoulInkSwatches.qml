import QtQuick
import "../components"
Item{
    id:root
    required property var draft
    property string prefix:"soulPaneOne"
    property int sideLimit:22
    readonly property bool verticalPair:width<26
    readonly property real side:Math.min(sideLimit,Math.floor(verticalPair?width:width/1.60))
    readonly property real shift:Math.round(side*.60)
    readonly property real pairWidth:verticalPair?side:side+shift
    readonly property real pairHeight:verticalPair?side+shift:side
    readonly property real barHeight:Math.max(8,Math.floor(side*.42))
    implicitWidth:36;implicitHeight:pairHeight+2+barHeight
    Item{
        id:pair
        width:root.pairWidth;height:root.pairHeight
        anchors.horizontalCenter:parent.horizontalCenter
        Repeater{
            model:["primary","secondary"]
            ActionButton{
                id:chip
                required property string modelData
                required property int index
                objectName:root.prefix+"SquareButton_"+(index+1)
                x:root.verticalPair?0:index*root.shift;y:root.verticalPair?index*root.shift:0;width:root.side;height:root.side
                z:root.draft.frontSlot===modelData?2:1
                readonly property color sample:root.draft.slotHex(modelData)
                idleFillColor:sample;hoverFillColor:sample;pressedFillColor:sample;selectedFillColor:sample
                idleBorderColor:Colors.white;idleBorderWidth:1
                label:"";showLabel:false;accentColor:Colors.white
                selected:root.draft.activeSlot===modelData
                acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                Accessible.name:modelData+" ink color"
                onLeftClicked:root.draft.selectSlot(modelData)
            }
        }
    }
    ActionButton{
        id:clear
        objectName:root.prefix+"TransparentInk"
        anchors.top:pair.bottom;anchors.topMargin:2;anchors.horizontalCenter:pair.horizontalCenter
        width:pair.width;height:root.barHeight
        contentPadding:1;label:"";showLabel:false
        accentColor:Colors.white;selected:root.draft.activeSlot==="transparent"
        acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
        Accessible.name:"Transparent ink"
        onLeftClicked:root.draft.selectSlot("transparent")
        Canvas{
            anchors.fill:parent
            onWidthChanged:requestPaint();onHeightChanged:requestPaint()
            onPaint:{const ctx=getContext("2d");ctx.clearRect(0,0,width,height);for(let y=0;y<height;y+=3)for(let x=0;x<width;x+=3){ctx.fillStyle=((x/3+y/3)%2===0)?"#a0a0a0":"#37313f";ctx.fillRect(x,y,3,3);}}
        }
    }
}