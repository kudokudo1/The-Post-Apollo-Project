import QtQuick
import QtQuick.Window
import "../../components" as C
import "../../widgets/appcontrol" as A
Window {
    id: lab
    width:420;height:210;visible:true;color:C.Colors.black
    property bool glowActive:true
    property bool unavailable:false
    Column {
        x:20;y:20;spacing:12
        Repeater {
            model:["APOLLO","FLATPAK","NORMAL","HIDDEN"]
            Item {
                required property string modelData
                width:370;height:34
                C.GohuText {
                    objectName:"title_"+parent.modelData
                    text:"UNCHANGED APP TITLE";font.pixelSize:15;color:C.Colors.white
                    y:0
                }
                A.AppControlSourceBadge {
                    objectName:"badge_"+parent.modelData
                    sourceLabel:parent.modelData;unavailable:lab.unavailable
                    idleGlowActive:lab.glowActive
                    x:0;y:19;width:200
                }
            }
        }
    }
}
