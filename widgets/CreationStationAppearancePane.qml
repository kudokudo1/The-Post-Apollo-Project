import QtQuick
import "../components"
Item {
    id:pane
    objectName:"creationStationAppearancePane"
    required property var look
    required property string notice
    signal loadRequested()
    Flickable {
        anchors.fill:parent
        contentWidth:width;contentHeight:body.implicitHeight
        clip:interactive;interactive:contentHeight>height
        boundsBehavior:Flickable.StopAtBounds
    Column {
        id:body
        width:parent.width
        spacing:5
        GohuText { width:parent.width;text:"ORIGINAL POST APOLLO // SHARED WIDGET LOOK";font.pixelSize:13;color:Colors.white;wrapMode:Text.Wrap }
        ActionButton {
            objectName:"creationStationLoadOriginalLook"
            width:Math.min(240,parent.width);height:30
            label:"Load Original Look";accentColor:Colors.cyan
            acceptedButtons:Qt.LeftButton
            activeFocusOnTab:visible&&enabled
            keyboardActivationSignal:"leftClicked"
            onLeftClicked:pane.loadRequested()
            Keys.onReturnPressed:pane.loadRequested()
            Keys.onSpacePressed:pane.loadRequested()
        }
        GohuText {
            objectName:"creationStationLookStatus"
            width:parent.width
            text:pane.notice
            font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap
        }
        GohuText {
            width:parent.width
            text:"Palette + Canvas Shape + Fonts: editable. Textures: no applied texture in this chassis. FX: steady halo and title hash captured, read-only."
            font.pixelSize:10;color:Colors.white;wrapMode:Text.Wrap
        }
        GohuText {
            width:parent.width
            text:"Positive / Negative / Format, Machine, Icons and event FX are not captured yet. Widget-specific overrides are outside this baseline. Archive → Widget Looks saves a composed draft. No global Apply."
            font.pixelSize:10;color:Colors.orange;wrapMode:Text.Wrap
        }
    }
    }
}
