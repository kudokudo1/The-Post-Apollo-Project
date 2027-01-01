import QtQuick
import "../components"

// Initial authored cel navigation, deliberately not a faux timeline or transport.
Item {
    id:root
    objectName:"soulAnimationCelStrip"
    required property var doc
    property bool editingBusy:false
    readonly property var ids:doc?.animationCelIds??[]
    readonly property int current:doc?.animationCelIndex??-1
    readonly property bool available:ids.length>0&&!editingBusy&&doc.canSelectAnimationCel()
    readonly property real buttonWidth:Math.min(25,Math.max(0,(width-4)*.2))
    signal celSelected()
    function select(index){
        if(!available||index<0||index>=ids.length||!doc.selectAnimationCel(index))return false
        celSelected();return true
    }
    Rectangle{anchors.fill:parent;color:Colors.black;opacity:.97}
    PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true;strength:.6}
    Row {
        anchors.fill:parent;anchors.margins:2;spacing:2
        SoulSettingsModeButton {
            objectName:"soulCelPrevious";width:root.buttonWidth;height:parent.height
            textOnly:true;labelText:"◀";labelFontSize:10
            enabled:root.available&&root.current>0
            Accessible.name:"Previous animation cel"
            onTriggered:root.select(root.current-1)
        }
        SoulCanvasCombo {
            id:selector;objectName:"soulCelSelector"
            width:Math.max(0,parent.width-2*root.buttonWidth-4);height:parent.height
            model:root.ids.map((id,i)=>"Cel "+(i+1))
            currentIndex:Math.max(0,root.current)
            displayText:"CEL "+(root.current+1)+" / "+root.ids.length
            minimumPopupWidth:110;font.pixelSize:10;semanticMenuInk:true
            enabled:root.available;Accessible.name:"Select editable animation cel"
            onActivated:index=>{if(!root.select(index))currentIndex=Qt.binding(()=>Math.max(0,root.current))}
        }
        SoulSettingsModeButton {
            objectName:"soulCelNext";width:root.buttonWidth;height:parent.height
            textOnly:true;labelText:"▶";labelFontSize:10
            enabled:root.available&&root.current+1<root.ids.length
            Accessible.name:"Next animation cel"
            onTriggered:root.select(root.current+1)
        }
    }
}
