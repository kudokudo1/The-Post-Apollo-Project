import QtQuick
import QtQuick.Window
import "../../widgets" as Soul
import "../../widgets/SoulCanvasNewPreferencePolicy.js" as Policy
Window {
    id:root
    width:620;height:820;visible:true
    property bool opened:true
    readonly property int boardCount:documentOwner.boardIds.length
    readonly property var confirmed:memory.lastConfirmed
    readonly property var selectedBoard:documentOwner.selectedBoard
    Soul.SoulArtboardDraft{id:documentOwner}
    Soul.SoulLayoutDraft{id:layout}
    function chooseShape(shape){return layout.colorDraft.selectShape(shape);}
    function inkSnapshot(){return JSON.stringify([layout.colorDraft.slots,layout.colorDraft.colorHistory,layout.colorDraft.activeSlot]);}
    Soul.SoulArtboardViewport{id:view;width:180;height:120;doc:documentOwner;drawingTools:layout;visible:false}
    // Only a memory test adapter; actual FileView cold persistence has its
    // own real Quickshell workflow. Both use the exact same strict policy.
    QtObject{
        id:memory
        property var lastConfirmed:Policy.defaults()
        property string status:""
        function confirm(value){const v=Policy.normalize(value,g=>documentOwner.validSkyGuide(g));if(!v)return false;lastConfirmed=v;status="SAVED";return true;}
    }
    Loader{
        id:loader;anchors.fill:parent;active:root.opened
        sourceComponent:Soul.SoulCanvasNewDialog{doc:documentOwner;canvas:view;preferences:memory;onCreated:root.opened=false;onCanceled:root.opened=false}
    }
}
