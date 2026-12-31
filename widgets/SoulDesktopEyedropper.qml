import QtQuick
import "../components"

// Reuse the actual established Wayland one-pixel transport; it is only
// instantiated after the operator explicitly requests a desktop pick.
Column{
    id:root
    objectName:"soulDesktopEyedropper"
    required property var draft
    required property var doc
    readonly property alias picking:session.picking
    readonly property alias notice:session.notice
    spacing:2;height:implicitHeight
    SoulScreenInkPickSession{id:session;draft:root.draft;doc:root.doc}
    property var pendingResult:null
    Timer{
        id:settle;interval:0;repeat:false
        onTriggered:{const result=root.pendingResult;root.pendingResult=null;if(result&&session.picking)session.finish(result.code,result.payload);}
    }
    function queueResult(code,payload){if(session.picking){pendingResult={code:code,payload:payload};settle.restart();}}
    Loader{
        id:reader
        active:session.picking;source:"CreationStationScreenColorReader.qml"
        onStatusChanged:if(status===Loader.Error&&session.picking)root.queueResult(69,"")
    }
    Connections{
        target:reader.item;ignoreUnknownSignals:true
        function onCompleted(code,payload){root.queueResult(code,payload);}
    }
    Connections{
        target:session
        function onPickingChanged(){if(!session.picking){settle.stop();root.pendingResult=null;}}
    }
    GohuText{width:parent.width;height:16;font.pixelSize:9;color:Colors.white;elide:Text.ElideRight;text:"Canvas click · artwork RGBA"}
    ModeButton{
        objectName:"soulDesktopEyedropperPick";width:parent.width;height:24;textOnly:true;bordered:true
        labelText:session.picking?(width<100?"STOP":"CANCEL PICK"):(width<100?"PICK":"PICK DESKTOP COLOR");labelFontSize:9
        interactive:session.picking||session.available;opacity:interactive?1:.45;selected:session.picking
        Accessible.name:session.picking?"Cancel desktop color pick":"Pick one desktop RGB pixel"
        activeFocusOnTab:interactive&&visible;keyboardActive:activeFocus;keyboardSelected:activeFocus
        function activate(){if(session.picking)session.cancel();else session.start();}
        onTriggered:activate()
        Keys.onReturnPressed:activate();Keys.onSpacePressed:activate()
    }
    GohuText{objectName:"soulDesktopEyedropperNotice";width:parent.width;height:24;text:session.notice;color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap}
}
