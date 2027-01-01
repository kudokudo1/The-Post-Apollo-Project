import QtQuick
import QtQuick.Window
import "../../components" as C
import "../../widgets" as W
Window {
    id: root
    width: 520; height: 320; visible: true; color: "#181020"
    property int actions: 0
    property int clockActions: 0
    property int selectedTimeMode: 0
    property bool timeRailKeyboardPrimary: false
    property point railPointerScene:Qt.point(-10000,-10000)
    function observeRailPointer(position){
        if(position.x!==railPointerScene.x||position.y!==railPointerScene.y)timeRailKeyboardPrimary=false;
        railPointerScene=position;
    }
    function focusTimeRail(){timeRail.forceActiveFocus()}
    function cycleTimeMode(direction){
        timeRailKeyboardPrimary=true;
        selectedTimeMode=(selectedTimeMode+direction+3)%3;
    }
    property bool contextualGearOpen: false
    property int sampleSeconds: 0
    readonly property var sharedAngles: ({hour:61.5+sampleSeconds/120,minute:18+sampleSeconds/10,second:sampleSeconds*6})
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
        C.SettingsButton { objectName:"settingsIconOnly"; width:28; height:28; onLeftClicked:{root.actions++;selected=!selected} }
        C.SettingsButton { objectName:"settingsCaption"; width:140; height:36; label:"USER // SETTINGS"; onLeftClicked:{root.actions++;selected=!selected} }
        C.ModeButton { objectName:"settingsMode"; width:70; height:55; settingsArtwork:true; textOnly:true; labelText:"SETTINGS"; onTriggered:{root.modes++;selected=!selected} }
        C.ModeButton { objectName:"settingsCompact"; width:28; height:28; settingsArtwork:true; textOnly:true; labelText:""; onTriggered:{root.modes++;selected=!selected} }
        C.ModeButton { objectName:"ordinaryMode"; width:60; height:40; textOnly:true; labelText:"TOOLS"; onTriggered:root.modes++ }
    }
    // Exact Console mode's custom icon state and independent rim.
    C.ModeButton {
        objectName:"consoleSettings";x:175;y:177;width:70;height:55
        settingsArtwork:true;customArtwork:true;bordered:true
        persistentArtworkRim:!settingsArtwork;settingsIdleRimGlow:settingsArtwork
        C.SettingsControlArtwork{anchors.centerIn:parent;width:28;height:width;activeInk:false;hoverInk:false}
        onTriggered:selected=!selected
    }
    C.ModeButton { objectName:"contextualGear";x:110;y:184;width:28;height:28;selected:true;settingsArtwork:true;settingsInkActive:root.contextualGearOpen;labelText:"";onTriggered:root.contextualGearOpen=!root.contextualGearOpen }
    C.ModeButton { objectName:"clockMode";x:380;y:177;width:70;height:55;textOnly:true;clockArtwork:true;clockAngles:root.sharedAngles;labelText:"CLOCK";onTriggered:{root.clockActions++;selected=!selected} }
    C.DockAnalogClockFace { objectName:"clockPeer";x:465;y:177;width:48;height:48;angles:root.sharedAngles;open:false }
    // Exact TimeW ModeButton state bindings, isolated from system time I/O.
    Row {
        id:timeRail;objectName:"timeRail"
        Keys.onShortcutOverride:event=>{if(event.key===Qt.Key_Tab||event.key===Qt.Key_Backtab)event.accepted=true}
        Keys.onPressed:event=>{if(event.key===Qt.Key_Tab||event.key===Qt.Key_Backtab){root.cycleTimeMode(event.key===Qt.Key_Backtab?-1:1);event.accepted=true}}
        x:4;y:258;spacing:6
        HoverHandler{target:null;onPointChanged:if(hovered)root.observeRailPointer(point.scenePosition)}
        Repeater {
            model: ["clock","calc","settings"]
            C.ModeButton {
                required property int index
                required property string modelData
                objectName:"timeMainMode_"+modelData
                width:70;height:55;textOnly:true;bordered:false
                idlePrimaryColor:C.Colors.white
                hoverPrimaryColor:importantArtwork?C.Colors.orange:C.Colors.white
                selectedPrimaryColor:C.Colors.magenta
                persistentArtworkRim:false
                ordinaryArtworkInteraction:true
                perimeterGlowColor:selected?C.Colors.magenta:importantArtwork?C.Colors.orange:C.Colors.white
                selected:root.selectedTimeMode===index
                keyboardActive:root.timeRailKeyboardPrimary
                keyboardSelected:keyboardActive&&selected
                settingsArtwork:modelData==="settings"
                clockArtwork:modelData==="clock"
                clockAngles:root.sharedAngles
                labelText:modelData.toUpperCase()
                onTriggered:{root.timeRailKeyboardPrimary=false;root.selectedTimeMode=index}
            }
        }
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
