import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window{
    id:root;width:220;height:420;visible:true
    W.SoulLayoutDraft{id:draft}
    W.SoulPaneStack{anchors.fill:parent;railId:"right-outer";horizontal:false;draft:draft}
    property int writes:0
    Connections{target:draft.colorSetDraft;function onSaveRequested(candidate){root.writes++;draft.colorSetDraft.acceptSaved(candidate);}}
    Component.onCompleted:{
        draft.movePane(4,"right-outer",0);draft.colorSetDraft.ready=true;
        draft.colorDraft.selectHex("#FF0000");draft.colorDraft.selectHex("#0000FF");
    }
    function state(){const s=draft.colorSetDraft,i=draft.colorDraft;return JSON.stringify({mode:draft.paneMode(4),id:s.selectedId,colors:s.colors,dirty:s.dirty,record:s.record,ink:i.selectedHex,alpha:i.selectedAlpha,history:i.colorHistory});}
}
