import QtQuick
import QtQuick.Controls
import "../../widgets" as W
import "../../components" as C
ApplicationWindow {
    id:root
    width:300;height:260;visible:true;color:C.Colors.black
    property int activationCount:0
    W.SoulCanvasCombo {
        objectName:"combo";x:20;y:40;width:100;height:25
        model:["RGB","CMYK (intent only)","Grayscale (intent only)"]
        starGroups:[[C.Colors.red,C.Colors.green,C.Colors.blue],[C.Colors.cyan,C.Colors.magenta,C.Colors.yellow],[C.Colors.white,"#808080",C.Colors.black]]
        onActivated:root.activationCount++
    }
    W.SoulCanvasCombo {
        objectName:"overflow";x:220;y:200;width:75;height:25
        model:["1","2","3","4","5","6","7","8","9","10"]
    }
}
