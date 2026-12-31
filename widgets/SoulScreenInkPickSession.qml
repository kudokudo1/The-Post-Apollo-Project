import QtQuick

// One explicit composite desktop sample. This owner never captures itself;
// it accepts only the existing point-picker receipt for the retained ink.
Item{
    id:root
    visible:false
    required property var draft
    required property var doc
    readonly property var ink:draft?.colorDraft
    property bool picking:false
    property string notice:"DESKTOP PICK · ONE RGB PIXEL"
    property string target:""
    readonly property bool available:draft?.paneOneActiveButton==="3:7"&&!!ink&&ink.gestureBefore===null
        &&!doc?.pendingStroke&&!doc?.pendingRaster&&!doc?.pendingGradient&&!doc?.pendingPrint&&!doc?.pendingPrintStack&&!doc?.transformActive
    onAvailableChanged:if(picking&&!available)cancel()
    function signature(){return JSON.stringify([doc?.selectedId,draft.paneOneActiveButton,ink.slots,ink.activeSlot,ink.frontSlot]);}
    function start(){
        if(picking||!available)return false;
        target=signature();notice="CLICK ONE DESKTOP PIXEL · ESC CANCEL";picking=true;return true;
    }
    function finish(code,payload){
        if(!picking)return false;
        const expected=target;target="";picking=false;
        if(code!==0){notice=code===1?"SAMPLE CANCELLED":code===70?"PICK TIMEOUT":code===65?"INVALID SAMPLE":"DESKTOP PICKER UNAVAILABLE";return false;}
        if(!available||signature()!==expected){notice="INK OR TOOL CHANGED · SAMPLE REFUSED";return false;}
        if(typeof payload!=="string"||!/^#[0-9a-fA-F]{6}$/.test(payload)||!ink.selectHex(payload)){
            notice="INVALID SAMPLE";return false;
        }
        notice="SAMPLED "+ink.selectedHex;
        draft.finishTemporaryEyedropper();return true;
    }
    function cancel(){return finish(1,"");}
    Connections{
        target:root.ink
        function onSlotsChanged(){if(root.picking)root.cancel();}
        function onFrontSlotChanged(){if(root.picking)root.cancel();}
        function onActiveSlotChanged(){if(root.picking)root.cancel();}
        function onGestureBeforeChanged(){if(root.picking&&root.ink.gestureBefore!==null)root.cancel();}
    }
    Connections{target:root.draft;function onPaneOneActiveButtonChanged(){if(root.picking)root.cancel();}}
    Connections{target:root.doc;function onSelectedIdChanged(){if(root.picking)root.cancel();}}
}
