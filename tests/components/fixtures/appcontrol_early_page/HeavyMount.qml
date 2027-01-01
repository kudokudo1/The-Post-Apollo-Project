import QtQuick
Item {
    required property var shellBindings
    property bool menuOpen:false
    function acceptEarlyApplicationIntent(intent){shellBindings.applied=Object.assign({},intent);shellBindings.applies++}
    // Synthetic deliberately expensive construction to keep actual cold
    // host incubation in flight; no real app/network IO.
    Repeater { model:12000;delegate:Item {property string label:"synthetic "+index;Rectangle{width:10;height:10;color:"#181818"} Text{text:parent.label}} }
    Component.onCompleted:shellBindings.mountedAt=Date.now()
}
