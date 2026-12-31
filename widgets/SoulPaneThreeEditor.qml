import QtQuick
Item{
    id:root
    required property var draft
    property var guideViewport:null
    property int mode:1
    readonly property var backdropHole:controls.item?.backdropHole??null
    Loader{
        id:controls;anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:footer.top
        sourceComponent:root.mode===1?wheelComponent:sliderComponent
    }
    Component{id:wheelComponent;SoulPaneThreeColorWheel{draft:root.draft;guideViewport:root.guideViewport;standaloneFooter:false}}
    Component{id:sliderComponent;SoulPaneThreeColorSliders{draft:root.draft;guideViewport:root.guideViewport;standaloneFooter:false}}
    SoulPaneThreeInkFooter{
        id:footer;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
        availableHeight:root.height;height:implicitHeight
        draft:root.draft;guideViewport:root.guideViewport
    }
}
