import QtQuick
import QtQuick.Window
import "../../components" as Shared
Window {
    id: root
    visible:true; width:420; height:180; color:"#211323"
    property int clicks:0
    property bool applied:false
    property bool rejected:false
    function activate() {
        applied=fx.apply({version:1,target:{scope:"action-button",id:"fixture-a"},effects:[
            {event:"hover",effect:"glow",recipe:{color:"#20ff50",opacity:.92}},
            {event:"press",effect:"glow",recipe:{color:"#ff2020",opacity:.27}}
        ]});
    }
    function clearFx() { fx.clear(); }
    function wrongTarget() { rejected=!fx.apply({version:1,target:{scope:"action-button",id:"fixture-b"},effects:[]}); }
    Shared.ActionButton {
        id:a; objectName:"a"; x:15;y:20;width:175;height:70;label:"FIRST"
        eventFx:fx
        onLeftClicked: root.clicks++
    }
    Shared.ActionButtonEventFx { id:fx; target:a; targetId:"fixture-a" }
    Shared.ActionButton {
        objectName:"b";x:230;y:20;width:175;height:70;label:"SECOND"
    }
}
