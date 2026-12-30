import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window{
    id:root;width:180;height:240;visible:true
    W.SoulLayoutDraft{id:draft}
    W.SoulPaneFourModeOne{anchors.fill:parent;draft:draft}
    property int writes:0
    Connections{target:draft.colorSetDraft;function onSaveRequested(candidate){root.writes++;draft.colorSetDraft.acceptSaved(candidate);}}
    Component.onCompleted:draft.colorSetDraft.ready=true
    function ink(h,s,v){return draft.colorDraft.editHsv(h,s,v);}
    function clearInk(){draft.colorDraft.selectSlot("transparent");}
    function state(){const s=draft.colorSetDraft,i=draft.colorDraft;return JSON.stringify({id:s.selectedId,name:s.name,colors:s.colors,dirty:s.dirty,record:s.record,working:s.working,selectedColor:s.selectedColorId,ink:i.selectedHex,alpha:i.selectedAlpha,notice:s.notice});}
}
