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
    property bool compact:false
    columns:compact?4:2;spacing:3;height:compact?20:43
    Repeater {
        model:[{id:"New",caption:"New",accent:Colors.cyan,enabled:rail.newAvailable},
               {id:"Add",caption:"Add",accent:Colors.blue,enabled:rail.addAvailable},
               {id:"Discard",caption:"Discard",accent:Colors.orange,enabled:rail.discardAvailable},
               {id:"Load",caption:"Load",accent:Colors.cyan,enabled:rail.loadAvailable}]
        ActionButton {
            required property var modelData
            objectName:rail.actionPrefix+modelData.id
            width:rail.compact?(modelData.id==="Discard"?42:(rail.width-42-3*rail.spacing)/3):(rail.width-rail.spacing)/2
            height:20
            label:modelData.caption;labelPixelSize:rail.compact?8:10;accentColor:modelData.accent
            available:modelData.enabled;enabled:available
            acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
            activeFocusOnTab:visible&&enabled
            Accessible.name:modelData.id+" catalog draft"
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
