import QtQuick
import QtQuick.Window
import "../../widgets" as Soul
import "../../widgets/SoulShortcutPolicy.js" as Shortcuts
Window{
    id:window;width:640;height:430;visible:true;color:"#14101f"
    Soul.SoulColorDraft{id:ink}
    Soul.SoulArtboardDraft{id:artboard}
    QtObject{id:viewport;property var doc:artboard;property var guideStars:[]}
    readonly property bool shortcutGuard:Shortcuts.protectedEditorFocus(window.activeFocusItem)
    readonly property string selectedHex:ink.selectedHex
    readonly property int alpha:ink.selectedAlpha
    readonly property string activeSlot:ink.activeSlot
    readonly property string frontSlot:ink.frontSlot
    readonly property var channels:ink.cmykValues(artboard.selectedId)
    readonly property var history:ink.colorHistory
    function choose(hex){return ink.selectHex(hex);}
    function selectSlot(slot){return ink.selectSlot(slot);}
    function slotHex(slot){return ink.slotHex(slot);}
    function createBoard(expression){return artboard.spawnCanvas(120,120,120,120,{dpi:96,colorExpression:expression,unit:"px",project:1,paperColor:null},expression);}
    function changeBoard(id){return artboard.select(id);}
    readonly property string boardId:artboard.selectedId
    function resizeWheel(w,h){wheel.width=w;wheel.height=h;}
    Soul.SoulPaneThreeColorWheel{id:wheel;x:0;y:0;width:240;height:300;draft:ink;guideViewport:viewport}
    Soul.SoulPaneThreeColorSliders{x:250;y:0;width:230;height:370;draft:ink}
}
