import QtQuick
import QtQuick.Window
import "../../components" as C

// Real shared header owner and its canonical three buttons. The two physical
// materials differ only in the opt-in: same colors, bounds, cap and hitbox.
Window {
    id: lab
    width: 740; height: 430; visible: true; color: C.Colors.shelfPlastic.base
    property bool seamEnabled: true
    property int closeRequests: 0
    property int sizeRequests: 0
    property string requestedSize: ""
    C.WidgetChrome {
        id: chrome
        objectName: "seamChrome"
        x: 60; y: 50; width: 620; height: 320
        widgetName: "CREDENZA"; headerTop: 15
        headerPlasticMaterial: Object.assign({},C.Colors.shelfPlastic,{seamIllumination:lab.seamEnabled})
        onCloseRequested:lab.closeRequests++
        onSizeRequested:level=>{lab.sizeRequests++;lab.requestedSize=level;currentSize=level}
    }
}
