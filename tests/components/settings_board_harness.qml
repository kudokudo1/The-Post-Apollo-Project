import QtQuick
import QtQuick.Window
import "../../components" as C
import "../../widgets" as W
Window {
    id: root
    width: 520; height: 250; visible: true; color: "#181020"
    property int actions: 0
    property int modes: 0
    property string railAction: ""
    property int cherrySettingsSelection: -1
    Row {
        x: 4; y: 4; spacing: 8
        Repeater {
            model: [16,24,25,32,36,37,48]
            C.SettingsArtwork {
                required property int modelData
                objectName: "board_"+modelData
                width: modelData; height: modelData
            }
        }
    }
    Row {
        x: 4; y: 64; spacing: 8
        C.SettingsButton { objectName:"settingsIconOnly"; width:28; height:28; onLeftClicked:root.actions++ }
        C.SettingsButton { objectName:"settingsCaption"; width:140; height:36; label:"USER // SETTINGS"; onLeftClicked:root.actions++ }
        C.ModeButton { objectName:"settingsMode"; width:70; height:55; settingsArtwork:true; textOnly:true; labelText:"SETTINGS"; onTriggered:root.modes++ }
        C.ModeButton { objectName:"settingsCompact"; width:28; height:28; settingsArtwork:true; textOnly:true; labelText:""; onTriggered:root.modes++ }
        C.ModeButton { objectName:"ordinaryMode"; width:60; height:40; textOnly:true; labelText:"TOOLS"; onTriggered:root.modes++ }
    }
    W.ForestNavigationRail {
        objectName:"actualCherrySettingsRail";x:4;y:177;width:96
        compact:true;compactModeHeight:34;menuOpen:true
        entries:[{name:"SETTINGS",role:"",settingsArtwork:true,
            identityColor:C.Colors.white,iconIdleGlowColor:C.Colors.magenta,
            spiritualIdleGlowColor:C.Colors.magenta,gradientAccentColor:"#EE76B2",gradientTopRight:false}]
        onSelectionRequested:index=>root.cherrySettingsSelection=index
    }
    W.SoulLayoutDraft { id: layoutDraft }
    W.SoulLayoutRail {
        objectName:"actualSoulRail"; railId:"upper-1"; draft:layoutDraft
        x:4; y:130; width:510; height:36
        onToolRequested: id => root.railAction=id
    }
}
