import QtQuick
import QtQuick.Window
import "../../components" as C

// Real shared header owner and its canonical three buttons. The two physical
// materials differ only in the opt-in: same colors, bounds, cap and hitbox.
Window {
    id: lab
    width: 740; height: 430; visible: true; color: C.Colors.shelfPlastic.base
    property bool seamEnabled: true
    property bool carvedContextEnabled:false
    property int closeRequests: 0
    property int sizeRequests: 0
    property int trayResizeRequests: 0
    property bool castMoved:false
    property bool trayPrismOpen:false
    property string requestedSize: ""
    // Same round molded components/geometry as Hi-Fi's tray and body Soul.
    C.SoulButton {
        objectName:"hifiRoundSoul"
        x:100;y:380;width:33;height:33
        mediaRoundHardware:true;moldedInkStates:true
        plasticMaterial:Object.assign({},C.Colors.shelfPlastic,{seamIllumination: lab.seamEnabled})
    }
    C.ResizeCubeButton {
        objectName:"hifiRoundCube"
        x:153;y:380;width:33;height:33
        mediaRoundHardware:true;moldedStateRimOnly:true;managementEnabled:true
        plasticMaterial:Object.assign({},C.Colors.shelfPlastic,{seamIllumination: lab.seamEnabled})
        onResizeStepRequested:delta=>lab.trayResizeRequests+=delta
    }
    C.PrismButton {
        objectName:"hifiRoundPrism"
        x:200;y:380;width:33;height:33
        mediaRoundHardware:true;moldedStateRimOnly:true
        plasticMaterial:Object.assign({},C.Colors.shelfPlastic,{seamIllumination: lab.seamEnabled})
        selected:lab.trayPrismOpen
        onLeftClicked:lab.trayPrismOpen=!lab.trayPrismOpen
    }
    // Same fixed top-cast slot as the real Hi-Fi close opener; the cap
    // travel exposes the left gap and never paints a halo over its face.
    Rectangle {
        objectName:"hifiCastSlot"
        x:260;y:365;width:14;height:38;radius:3;color:C.Colors.shelfPlastic.recess
        C.RecessedLightSpill {
            objectName:"hifiCastEmitter"
            anchors.fill:parent;socketRadius:Math.max(0,parent.radius-1);capRadius:3
            socketRect:Qt.rect(1,1,width-2,height-2);housingSpill:true
            capRect:Qt.rect(lab.castMoved?4:0,0,parent.width,parent.height)
            strength:1.5
        }
        Rectangle {
            x:lab.castMoved?4:0;width:parent.width;height:parent.height;radius:3
            color:C.Colors.shelfPlastic.base;border.color:C.Colors.shelfPlastic.edge
        }
    }
    C.WidgetChrome {
        id: chrome
        objectName: "seamChrome"
        x: 60; y: 50; width: 620; height: 320
        widgetName: "CREDENZA"; headerTop: 15
        headerPlasticMaterial: Object.assign({},C.Colors.shelfPlastic,{seamIllumination:lab.seamEnabled,carvedContextArtwork:lab.carvedContextEnabled})
        onCloseRequested:lab.closeRequests++
        onSizeRequested:level=>{lab.sizeRequests++;lab.requestedSize=level;currentSize=level}
    }
}
