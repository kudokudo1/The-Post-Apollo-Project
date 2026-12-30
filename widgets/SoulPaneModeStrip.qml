import QtQuick
import "../components"

Grid{
    id:strip
    required property int paneId
    required property var draft
    property real availableHeight:20
    columns:Math.max(1,Math.min(draft.paneModeCount(paneId),Math.floor((width+2)/([2,3,4,5,6].includes(paneId)?44:16))))
    function label(i){if(paneId===2&&i===1)return "Tool Group";if(paneId===2&&i===2)return "Sliders";if(paneId===3)return i===1?"Wheel":"Slider";if(paneId===4)return i===1?"Color Set":"Color History";if(paneId===5&&i===1)return "Navigation";if(paneId===6&&i===1)return "Layer";if(paneId===6&&i===2)return "History";if(paneId===6&&i===3)return "Magick";return String(i);}
    spacing:2
    objectName:"soulPaneModeStrip_"+paneId
    Repeater{
        model:draft.paneModeCount(strip.paneId)
        ModeButton{
            required property int index
            objectName:"soulPane"+strip.paneId+"Mode_"+(index+1)
            width:Math.max(0,(strip.width-(strip.columns-1)*strip.spacing)/strip.columns)
            height:Math.max(16,Math.min(20,strip.availableHeight));textOnly:true;bordered:false;labelFontSize:10;labelText:strip.label(index+1);labelMaximumWidth:Math.max(1,width-4)
            selected:strip.draft.paneMode(strip.paneId)===index+1
            Accessible.name:"Pane "+strip.paneId+" "+strip.label(index+1)
            activeFocusOnTab:visible&&enabled
            onTriggered:strip.draft.setPaneMode(strip.paneId,index+1)
            Keys.onReturnPressed:strip.draft.setPaneMode(strip.paneId,index+1)
            Keys.onSpacePressed:strip.draft.setPaneMode(strip.paneId,index+1)
        }
    }
}
