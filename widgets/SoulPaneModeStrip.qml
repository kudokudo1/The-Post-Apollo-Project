import QtQuick
import "../components"

Grid{
    id:strip
    required property int paneId
    required property var draft
    property real availableHeight:20
    columns:Math.max(1,Math.min(draft.paneModeCount(paneId),Math.floor((width+2)/16)))
    spacing:2
    objectName:"soulPaneModeStrip_"+paneId
    Repeater{
        model:draft.paneModeCount(strip.paneId)
        ModeButton{
            required property int index
            objectName:"soulPane"+strip.paneId+"Mode_"+(index+1)
            width:Math.max(0,(strip.width-(strip.columns-1)*strip.spacing)/strip.columns)
            height:Math.max(16,Math.min(20,strip.availableHeight));textOnly:true;bordered:false;labelFontSize:10;labelText:String(index+1)
            selected:strip.draft.paneMode(strip.paneId)===index+1
            Accessible.name:"Pane "+strip.paneId+" mode "+(index+1)
            activeFocusOnTab:visible&&enabled
            onTriggered:strip.draft.setPaneMode(strip.paneId,index+1)
            Keys.onReturnPressed:strip.draft.setPaneMode(strip.paneId,index+1)
            Keys.onSpacePressed:strip.draft.setPaneMode(strip.paneId,index+1)
        }
    }
}
