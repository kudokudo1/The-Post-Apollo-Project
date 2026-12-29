import QtQuick
import "../components"

QtObject {
    objectName: "creationStationFontDraft"
    property int size: 14
    property int glow: 100
    property bool bold: false
    property bool italic: false
    property string colorRole: "default"
    readonly property var colorChoices: [
        {id:"default",label:"Original",color:Colors.white},
        {id:"white",label:"White",color:Colors.white},
        {id:"red",label:"Red",color:Colors.red},
        {id:"orange",label:"Orange",color:Colors.orange},
        {id:"yellow",label:"Yellow",color:Colors.yellow},
        {id:"green",label:"Green",color:Colors.green},
        {id:"cyan",label:"Cyan",color:Colors.cyan},
        {id:"blue",label:"Blue",color:Colors.blue},
        {id:"purple",label:"Purple",color:Colors.purple},
        {id:"magenta",label:"Magenta",color:Colors.magenta}
    ]
    readonly property color chosenColor: colorChoices.find(choice => choice.id===colorRole)?.color ?? Colors.white
    readonly property color plainColor: colorRole==="default"?Colors.white:chosenColor
    readonly property color effectsColor: colorRole==="default"?Colors.cyan:chosenColor
    function setColor(role) {
        if (!colorChoices.some(choice => choice.id===role)) return false;
        colorRole=role; return true;
    }
    function setNumber(key,value) {
        if (!Number.isInteger(value)) return false;
        if (key==="size" && value>=8 && value<=48) size=value;
        else if (key==="glow" && value>=0 && value<=200) glow=value;
        else return false;
        return true;
    }
    function toggleStyle(key) {
        if (key==="bold") bold=!bold;
        else if (key==="italic") italic=!italic;
        else return false;
        return true;
    }
}
