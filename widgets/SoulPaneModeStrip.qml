import QtQuick
import "../components"

Item{
    id:strip
    required property int paneId
    required property var draft
    property real availableHeight:20
    property real firstRowInset:0
    readonly property int spacing:2
    readonly property int count:draft.paneModeCount(paneId)
    readonly property real minCell:[2,3,4,5,6].includes(paneId)?44:16
    readonly property real firstWidth:Math.max(0,width-firstRowInset)
    readonly property int firstColumns:Math.max(1,Math.min(count,Math.floor((firstWidth+spacing)/minCell)))
    readonly property int columns:Math.max(1,Math.min(count,Math.floor((width+spacing)/minCell)))
    readonly property int rows:count?1+Math.ceil(Math.max(0,count-firstColumns)/columns):0
    readonly property real rowHeight:Math.max(16,Math.min(20,availableHeight))
    height:rows?rows*rowHeight+(rows-1)*spacing:0
    function label(i){if(paneId===2&&i===1)return "Tool Group";if(paneId===2&&i===2)return "Sliders";if(paneId===3)return i===1?"Wheel":"Slider";if(paneId===4)return i===1?"Color Set":"Color History";if(paneId===5&&i===1)return "Navigation";if(paneId===6&&i===1)return "Layer";if(paneId===6&&i===2)return "Memory";if(paneId===6&&i===3)return "Magick";return String(i);}
    objectName:"soulPaneModeStrip_"+paneId
    Repeater{
        model:draft.paneModeCount(strip.paneId)
        ModeButton{
            required property int index
            objectName:"soulPane"+strip.paneId+"Mode_"+(index+1)
            readonly property bool first:index<strip.firstColumns
            readonly property int cellColumn:first?index:(index-strip.firstColumns)%strip.columns
            readonly property int cellRow:first?0:1+Math.floor((index-strip.firstColumns)/strip.columns)
            width:Math.max(0,((first?strip.firstWidth:strip.width)-((first?strip.firstColumns:strip.columns)-1)*strip.spacing)/(first?strip.firstColumns:strip.columns))
            x:(first?strip.firstRowInset:0)+cellColumn*(width+strip.spacing)
            y:cellRow*(strip.rowHeight+strip.spacing)
            height:strip.rowHeight;textOnly:true;bordered:false
            magickArtwork:strip.paneId===6&&index===2
            magickCompactArtwork:magickArtwork
            horizontalContent:magickArtwork
            magickArtworkSize:Math.max(1,Math.min(14,height-3,width*.25))
            labelText:strip.label(index+1);labelFontSize:Math.min(10,Math.max(7,Math.floor((width-4-(magickArtwork?magickArtworkSize+2:0))/Math.max(1,labelText.length)*1.65)));labelMaximumWidth:Math.max(1,width-4)
            selected:strip.draft.paneMode(strip.paneId)===index+1
            Accessible.name:"Pane "+strip.paneId+" "+strip.label(index+1)
            activeFocusOnTab:visible&&enabled
            onTriggered:strip.draft.setPaneMode(strip.paneId,index+1)
            Keys.onReturnPressed:strip.draft.setPaneMode(strip.paneId,index+1)
            Keys.onSpacePressed:strip.draft.setPaneMode(strip.paneId,index+1)
        }
    }
}
