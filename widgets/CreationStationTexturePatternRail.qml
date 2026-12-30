import QtQuick
import "../components"

// Bounded horizontal pattern selector. New patterns do not push the core
// sliders or selected specimen out of the compact working height.
Item {
    id:rail
    required property var draft
    implicitHeight:51+scrollBar.reservedExtent+2
    Flickable {
        id:scroll
        objectName:"creationStationTexturePatternScroll"
        anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
        height:Math.max(0,rail.height-scrollBar.reservedExtent-2)
        readonly property real itemWidth:Math.max(72,(width-6)/3)
        contentWidth:Math.ceil(rail.draft.patterns.length/2)*(itemWidth+3)-3
        contentHeight:height
        boundsBehavior:Flickable.StopAtBounds
        flickableDirection:Flickable.HorizontalFlick
        interactive:contentWidth>width
        clip:true
        function reveal(index) {
            const x=Math.floor(index/2)*(itemWidth+3);
            if(x<contentX)contentX=x;
            else if(x+itemWidth>contentX+width)contentX=x+itemWidth-width;
        }
        Grid {
            rows:2;columns:Math.ceil(rail.draft.patterns.length/2);flow:Grid.TopToBottom;spacing:3
            Repeater {
                model:rail.draft.patterns
                ModeButton {
                    required property int index
                    required property string modelData
                    objectName:"creationStationTexturePatternMode_"+modelData
                    width:scroll.itemWidth;height:24;textOnly:true;bordered:false;labelFontSize:10
                    labelText:modelData==="plastic-purple"?"Purple Plastic":modelData==="plastic-black"?"Black Plastic":modelData.charAt(0).toUpperCase()+modelData.slice(1)
                    selected:rail.draft.pattern===modelData
                    Accessible.name:labelText+" pattern"
                    activeFocusOnTab:visible&&enabled
                    keyboardActive:activeFocus;keyboardSelected:activeFocus
                    onActiveFocusChanged:if(activeFocus)scroll.reveal(index)
                    Keys.onReturnPressed:rail.draft.setPattern(modelData)
                    Keys.onSpacePressed:rail.draft.setPattern(modelData)
                    onTriggered:{forceActiveFocus();rail.draft.setPattern(modelData)}
                    onWheel:wheel=>scrollBar.handleWheel(wheel)
                }
            }
        }
        MouseArea {
            x:scroll.contentX;y:0;width:scroll.width;height:scroll.height;z:10
            acceptedButtons:Qt.NoButton;scrollGestureEnabled:true
            enabled:scroll.interactive
            onWheel:wheel=>scrollBar.handleWheel(wheel)
        }
        Connections {
            target:rail.draft
            function onPatternChanged(){Qt.callLater(()=>scroll.reveal(rail.draft.patterns.indexOf(rail.draft.pattern)))}
        }
    }
    NeonScrollBar {
        id:scrollBar
        objectName:"creationStationTexturePatternScrollbar"
        flickable:scroll;orientation:Qt.Horizontal;horizontalWheelMode:"convert"
        geometryMode:"box";geometryHost:rail;handleStyle:"bar";barAreaWidth:6;barHandleWidth:5;railWidth:2
        railColor:Colors.cyan;handleColor:Colors.magenta;visible:scrollable
    }
}
