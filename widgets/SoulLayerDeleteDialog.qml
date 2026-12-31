import QtQuick
import QtQuick.Controls as Controls
import "../components"

// Same exact reviewed layer/folder removal route for P6 and the L menu.
// No second mutation owner or automatic deletion of nonempty content.
Controls.Popup{
    id:dialog
    required property var owner
    property var candidate:null
    signal committed()
    width:220;height:candidate?.kind==="folder"?126:100
    readonly property var board:owner?.selectedBoard??null
    readonly property var selectedLayer:owner?.selectedLayer(board)??null
    readonly property var selectedFolder:owner?.selectedFolder(board)??null
    function requestSelected(){
        const l=selectedLayer,f=selectedFolder,b=board;
        if(!b||!owner)return false;
        if(f){
            const p=owner.folderDeletePlan(f.id);
            if(!p.ok){owner.notice=p.reason;return false;}
            if(!p.nonempty){const ok=owner.deleteFolder(f.id,false);if(ok)committed();return ok;}
            candidate={kind:"folder",boardId:b.id,id:f.id,name:f.name,signature:owner.folderDeleteSignature(p),layerCount:p.layerRows.length,folderCount:p.folderRows.length-1};
        }else{
            if(!l||owner.layerLocked(b,l)){owner.notice="LAYER LOCKED OR UNAVAILABLE";return false;}
            if(!l.content.length){const ok=owner.deleteLayer(l.id,false);if(ok)committed();return ok;}
            candidate={kind:"layer",boardId:b.id,id:l.id,name:l.name,signature:JSON.stringify(l)};
        }
        open();return true;
    }
    function confirm(){
        const q=candidate;if(!q||board?.id!==q.boardId)return false;
        const ok=q.kind==="folder"?selectedFolder?.id===q.id&&owner.deleteFolder(q.id,true,q.signature)
            :selectedLayer?.id===q.id&&JSON.stringify(selectedLayer)===q.signature&&owner.deleteLayer(q.id,true);
        if(ok){close();candidate=null;committed();}
        else owner.notice=owner.notice||"LAYER CHANGED // NO DELETION";
        return ok;
    }
    onClosed:candidate=null
    background:Rectangle{color:Colors.dark;border.width:1;border.color:Colors.rose}
    Column{anchors.fill:parent;spacing:4
        SoulMenuHashText{text:"DELETE "+(dialog.candidate?.name??"");color:Colors.yellow;font.pixelSize:10;width:parent.width;height:20;elide:Text.ElideRight}
        SoulMenuHashText{text:dialog.candidate?.kind==="folder"?"Delete folder and "+dialog.candidate.layerCount+" layers, "+dialog.candidate.folderCount+" nested folders?\nUndo available this session":"Undo available this session";color:Colors.white;font.pixelSize:9;width:parent.width;height:dialog.candidate?.kind==="folder"?44:18;wrapMode:Text.Wrap}
        Row{width:parent.width;spacing:3
            ModeButton{objectName:"soulConfirmDeleteLayer";width:(parent.width-3)/2;height:22;textOnly:true;labelText:"DELETE";onTriggered:dialog.confirm()}
            SoulCancelButton{objectName:"soulCancelDeleteLayer";width:(parent.width-3)/2;height:22;label:"CANCEL";onTriggered:dialog.close()}
        }
    }
}
