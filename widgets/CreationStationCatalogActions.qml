import QtQuick
import "../components"

// Shared catalog action presentation. Each editor explicitly provides the
// actions it actually supports; this component owns no catalog or draft data.
Grid {
    id:rail
    required property string actionPrefix
    property bool newAvailable:false
    property bool addAvailable:false
    property bool discardAvailable:false
    property bool loadAvailable:false
    signal newRequested()
    signal addRequested()
    signal discardRequested()
    signal loadRequested()
    // Forms keeps its established precise action labels and pointer identities.
    property string newCaption:"New"
    property string addCaption:"Add"
    property string discardCaption:"Discard"
    property string loadCaption:"Load"
    property string newObjectName:actionPrefix+"New"
    property string addObjectName:actionPrefix+"Add"
    property string discardObjectName:actionPrefix+"Discard"
    property string loadObjectName:actionPrefix+"Load"
    property bool fitLongCaptions:false
    property bool compact:false
    columns:compact?4:2;spacing:3;height:compact?20:43
    Repeater {
        model:[{id:"New",caption:rail.newCaption,name:rail.newObjectName,accent:Colors.cyan,enabled:rail.newAvailable},
               {id:"Add",caption:rail.addCaption,name:rail.addObjectName,accent:Colors.blue,enabled:rail.addAvailable},
               {id:"Discard",caption:rail.discardCaption,name:rail.discardObjectName,accent:Colors.orange,enabled:rail.discardAvailable},
               {id:"Load",caption:rail.loadCaption,name:rail.loadObjectName,accent:Colors.cyan,enabled:rail.loadAvailable}]
        ActionButton {
            id:button
            required property var modelData
            objectName:modelData.name
            width:rail.compact?(modelData.id==="Discard"?42:(rail.width-42-3*rail.spacing)/3):(rail.width-rail.spacing)/2
            height:20
            label:modelData.caption
            labelPixelSize:rail.compact?8:rail.fitLongCaptions
                ?Math.max(8,Math.min(10,Math.floor(10*Math.max(0,width-contentPadding)/Math.max(1,captionMetrics.advanceWidth)))):10
            accentColor:modelData.accent
            TextMetrics {
                id:captionMetrics
                font:Qt.font({family:button.labelItem.font.family,pixelSize:10})
                text:button.label
            }
            available:modelData.enabled;enabled:available
            acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
            activeFocusOnTab:visible&&enabled
            Accessible.name:modelData.caption+" catalog draft"
            onLeftClicked:{
                switch(modelData.id){
                    case "New":rail.newRequested();break;
                    case "Add":rail.addRequested();break;
                    case "Discard":rail.discardRequested();break;
                    case "Load":rail.loadRequested();break;
                }
            }
        }
    }
}
