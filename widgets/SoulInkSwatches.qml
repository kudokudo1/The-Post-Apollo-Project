import QtQuick
import "../components"
import "SoulTransparencyPaint.js" as Guide
Item{
    id:root
    required property var draft
    // The same live board/receipt owner used by Navigation, never a sampler.
    property var guideViewport:null
    property string prefix:"soulPaneOne"
    property int sideLimit:22
    // P3 can place the same transparent ink next to the diagonal chips
    // when its footer is constrained. P1 keeps its original vertical form.
    property bool inlineClear:false
    readonly property real inlineClearWidth:Math.max(8,Math.floor(width*.23))
    // Both swatches use one diagonal footprint; leave space for the
    // existing ActionButton perimeter halo, including narrow rails.
    readonly property bool compactPair:width<26||sideLimit<=16
    readonly property real overlapOffset:compactPair ? .25 : .40
    readonly property real side:Math.max(0,Math.min(sideLimit,Math.floor((width-(inlineClear?inlineClearWidth+2:0)-(compactPair?2:4))/(1+overlapOffset))))
    readonly property real shift:Math.max(1,Math.round(side*overlapOffset))
    readonly property real pairWidth:side+shift
    readonly property real pairHeight:side+shift
    readonly property real barHeight:Math.max(8,Math.floor(side*.42))
    implicitWidth:36;implicitHeight:inlineClear?Math.max(pairHeight,barHeight)+(compactPair?2:4):pairHeight+2+barHeight+(compactPair?2:4)
    Item{
        id:pair
        y:root.compactPair?1:2;width:root.pairWidth;height:root.pairHeight
        x:root.inlineClear?Math.max(0,(parent.width-root.pairWidth-root.inlineClearWidth-2)/2):(parent.width-width)/2
        Repeater{
            model:["primary","secondary"]
            ActionButton{
                id:chip
                required property string modelData
                required property int index
                objectName:root.prefix+"SquareButton_"+(index+1)
                x:index*root.shift;y:index*root.shift;width:root.side;height:root.side
                z:root.draft.frontSlot===modelData?2:1
                readonly property color sample:root.guideViewport?.paletteProof?.color(root.draft.slotHex(modelData))??root.draft.slotHex(modelData)
                idleFillColor:sample;hoverFillColor:sample;pressedFillColor:sample;selectedFillColor:sample
                idleBorderColor:Colors.white;idleBorderWidth:1
                selectedBorderColor:Colors.magenta;selectedBorderWidth:1
                keyboardSelectedBorderColor:Colors.magenta;keyboardSelectedBorderWidth:1
                selectedSoftGlowColor:Colors.magenta
                keyboardSelectedSoftGlowColor:Colors.magenta
                softGlowEnabled:true;perimeterGlowEnabled:true
                washSafePerimeter:true;wideGlowEnabled:false
                softGlowIdleOpacity:0;softGlowSpread:2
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
        x:root.inlineClear?pair.x+pair.width+2:pair.x
        y:root.inlineClear?pair.y+(pair.height-height)/2:pair.y+pair.height+2
        width:root.inlineClear?root.inlineClearWidth:pair.width;height:root.inlineClear?Math.max(root.barHeight,root.side):root.barHeight
        contentPadding:1;label:"";showLabel:false
        accentColor:Colors.white;selected:root.draft.activeSlot==="transparent"
        acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
        Accessible.name:"Transparent ink"
        onLeftClicked:root.draft.selectSlot("transparent")
        Canvas{
            objectName:root.prefix+"TransparentGuide"
            anchors.fill:parent
            renderTarget:Canvas.Image
            readonly property var board:root.guideViewport?.doc?.selectedBoard??null
            readonly property var guideMode:board?.skyGuide??null
            readonly property int seed:board?.skySeed??0
            readonly property var stars:root.guideViewport?.guideStars??[]
            onWidthChanged:requestPaint();onHeightChanged:requestPaint()
            onGuideModeChanged:requestPaint()
            onSeedChanged:requestPaint()
            onStarsChanged:requestPaint()
            // A zero-alpha ink swatch is a legend of the active guide, not a
            // second coverage knob. Match the readable reference on its fader.
            onPaint:if(width>0&&height>0)Guide.paint(getContext("2d"),width,height,.4,seed,guideMode,stars,0,0,width,height,4,0,true)
        }
    }
}