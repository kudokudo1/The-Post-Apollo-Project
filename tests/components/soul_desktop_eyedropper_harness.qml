import QtQuick
import QtQuick.Window
import "../../widgets" as Soul
Window{
    id:root;width:420;height:240;visible:true;color:"#14101f"
    Soul.SoulArtboardDraft{id:doc}
    Soul.SoulLayoutDraft{id:layout}
    Soul.SoulScreenInkPickSession{id:session;draft:layout;doc:doc}
    Soul.SoulDesktopEyedropper{x:8;y:8;width:220;draft:layout;doc:doc}
    readonly property bool picking:session.picking
    readonly property string notice:session.notice
    readonly property string hex:layout.colorDraft.selectedHex
    readonly property string slot:layout.colorDraft.activeSlot
    readonly property string tool:layout.paneOneActiveButton
    readonly property var history:layout.colorDraft.colorHistory
    function prepare(){layout.togglePaneButton(3,7);return layout.colorDraft.selectHex("#112233");}
    function startPick(){return session.start();}
    function settlePick(code,value){return session.finish(code,value);}
    function slotPick(value){return layout.colorDraft.selectSlot(value);}
    function slotHex(value){return layout.colorDraft.slotHex(value);}
    function tempPick(){layout.selectOpeningPencil();return layout.beginTemporaryEyedropper();}
    function newBoard(){return doc.spawnCanvas(80,80,120,120,{dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null},"Scope");}
    function toolChange(){return layout.togglePaneButton(1,1);}
}
