import QtQuick
import "../components"
import "SoulFileObjectPolicy.js" as FileObject
import "SoulFolderPolicy.js" as Folders

Item{
    id:root
    required property var doc
    required property var board
    required property var objectLayer
    required property real zoom
    required property real offsetX
    required property real offsetY
    required property bool operation
    readonly property var mark:objectLayer?.content?.[0]
    readonly property bool selected:doc.selectedId===board?.id&&board.selectedLayerId===objectLayer?.id&&!board.selectedFolderId
    readonly property bool editable:operation&&selected&&!objectLayer?.positionLocked&&!Folders.locked(board,objectLayer)&&!doc.transformActive
    property var pending:null
    readonly property var rect:pending??mark?.object
    visible:operation&&selected&&FileObject.validObject(rect)&&Folders.visible(board,objectLayer)&&objectLayer.opacity>0
    Item{
        id:bounds;objectName:"soulFileObjectBounds_"+root.objectLayer?.id
        x:(root.rect?.x??0)*root.zoom-root.offsetX;y:(root.rect?.y??0)*root.zoom-root.offsetY
        width:Math.max(1,(root.rect?.width??0)*root.zoom);height:Math.max(1,(root.rect?.height??0)*root.zoom)
        Rectangle{anchors.fill:parent;color:"transparent";border.width:1;border.color:Colors.white;enabled:false}
        MouseArea{
            objectName:"soulFileObjectMove_"+root.objectLayer?.id
            anchors.fill:parent;enabled:root.editable;acceptedButtons:Qt.LeftButton;preventStealing:true;cursorShape:Qt.SizeAllCursor
            property point start;property var from:null
            onPressed:m=>{from=root.doc.copy(root.mark);start=mapToItem(root,m.x,m.y);root.pending=from.object;}
            onPositionChanged:m=>{if(!from)return;const p=mapToItem(root,m.x,m.y);root.pending=FileObject.drag(from,"move",(p.x-start.x)/root.zoom,(p.y-start.y)/root.zoom,root.doc.boardWidth(root.board),root.doc.boardHeight(root.board));}
            onReleased:{const value=root.pending,source=from;from=null;root.pending=null;if(value&&source)root.doc.setFileObjectGeometry(root.board.id,root.objectLayer.id,source,value);}
            onCanceled:{from=null;root.pending=null;}
        }
        Rectangle{
            width:10;height:10;x:parent.width+(parent.width<28?4:-width/2);y:parent.height+(parent.height<28?4:-height/2);color:Colors.dark;border.width:1;border.color:Colors.white
            MouseArea{
                objectName:"soulFileObjectResize_"+root.objectLayer?.id
                anchors.fill:parent;anchors.margins:-3;enabled:root.editable;acceptedButtons:Qt.LeftButton;preventStealing:true;cursorShape:Qt.SizeFDiagCursor
                property point start;property var from:null
                onPressed:m=>{from=root.doc.copy(root.mark);start=mapToItem(root,m.x,m.y);root.pending=from.object;}
                onPositionChanged:m=>{if(!from)return;const p=mapToItem(root,m.x,m.y);root.pending=FileObject.drag(from,"size",(p.x-start.x)/root.zoom,(p.y-start.y)/root.zoom,root.doc.boardWidth(root.board),root.doc.boardHeight(root.board));}
                onReleased:{const value=root.pending,source=from;from=null;root.pending=null;if(value&&source)root.doc.setFileObjectGeometry(root.board.id,root.objectLayer.id,source,value);}
                onCanceled:{from=null;root.pending=null;}
            }
        }
    }
}
