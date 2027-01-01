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
    signal geometryPreview(var value)
    onPendingChanged:geometryPreview(pending&&mark&&selected?{layerId:objectLayer.id,sha256:mark.sha256,geometry:pending}:null)
    onEditableChanged:if(!editable&&pending)pending=null
    function applyAffine(kind,value=0){
        if(!editable||!mark)return false;
        const from=doc.copy(mark),next=FileObject.affine(from.object,kind,value);
        return !!next&&doc.setFileObjectGeometry(board.id,objectLayer.id,from,next);
    }
    function pointerAngle(p,geometry){
        const x=(geometry.x+geometry.width/2)*zoom-offsetX,y=(geometry.y+geometry.height/2)*zoom-offsetY;
        return Math.atan2(p.y-y,p.x-x)*180/Math.PI;
    }
    readonly property var rect:pending??mark?.object
    visible:operation&&selected&&FileObject.validObject(rect)&&Folders.visible(board,objectLayer)&&objectLayer.opacity>0
    Item{
        id:bounds;objectName:"soulFileObjectBounds_"+root.objectLayer?.id
        x:(root.rect?.x??0)*root.zoom-root.offsetX;y:(root.rect?.y??0)*root.zoom-root.offsetY
        width:Math.max(1,(root.rect?.width??0)*root.zoom);height:Math.max(1,(root.rect?.height??0)*root.zoom)
        transformOrigin:Item.Center;rotation:root.rect?.angle??0
        Rectangle{anchors.fill:parent;color:"transparent";border.width:1;border.color:Colors.white;enabled:false}
        MouseArea{
            objectName:"soulFileObjectMove_"+root.objectLayer?.id
            anchors.fill:parent;enabled:root.editable;acceptedButtons:Qt.LeftButton;preventStealing:true;cursorShape:Qt.SizeAllCursor
            property point start;property var from:null
            onPressed:m=>{from=root.doc.copy(root.mark);start=mapToItem(root,m.x,m.y);root.pending=from.object;}
            onPositionChanged:m=>{if(!from)return;const p=mapToItem(root,m.x,m.y);root.pending=FileObject.drag(from,"move",(p.x-start.x)/root.zoom,(p.y-start.y)/root.zoom,root.doc.boardWidth(root.board),root.doc.boardHeight(root.board));}
            onReleased:{const value=root.pending,source=from;from=null;if(value&&source)root.doc.setFileObjectGeometry(root.board.id,root.objectLayer.id,source,value);root.pending=null;}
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
                onReleased:{const value=root.pending,source=from;from=null;if(value&&source)root.doc.setFileObjectGeometry(root.board.id,root.objectLayer.id,source,value);root.pending=null;}
                onCanceled:{from=null;root.pending=null;}
            }
        }
        Rectangle{width:1;height:19;anchors.horizontalCenter:parent.horizontalCenter;anchors.bottom:parent.top;color:Colors.white;enabled:false}
        Rectangle{
            x:(parent.width-width)/2;y:-26;width:12;height:12;radius:6;color:Colors.dark;border.width:1;border.color:Colors.cyan
            MouseArea{
                objectName:"soulFileObjectRotate_"+root.objectLayer?.id;anchors.fill:parent;anchors.margins:-4;enabled:root.editable;acceptedButtons:Qt.LeftButton;preventStealing:true;cursorShape:Qt.CrossCursor
                property var from:null;property real angleStart:0
                onPressed:m=>{from=root.doc.copy(root.mark);angleStart=root.pointerAngle(mapToItem(root,m.x,m.y),from.object);root.pending=from.object;}
                onPositionChanged:m=>{if(!from)return;const a=root.pointerAngle(mapToItem(root,m.x,m.y),from.object)-angleStart;root.pending=FileObject.affine(from.object,"rotate",(from.object.angle??0)+a);}
                onReleased:{const value=root.pending,f=from;from=null;if(value&&f)root.doc.setFileObjectGeometry(root.board.id,root.objectLayer.id,f,value);root.pending=null;}
                onCanceled:{from=null;root.pending=null;}
            }
        }
    }
    Row{
        visible:root.editable;width:110;height:22;spacing:2
        // Upright controls below the transformed selection, never baked into artwork.
        x:Math.max(0,Math.min(root.width-width,bounds.x+bounds.width/2-width/2))
        y:Math.max(0,Math.min(root.height-height,bounds.y+bounds.height/2+Math.abs(Math.sin(bounds.rotation*Math.PI/180))*bounds.width/2+Math.abs(Math.cos(bounds.rotation*Math.PI/180))*bounds.height/2+12))
        ModeButton{objectName:"soulFileObjectFlipX_"+root.objectLayer?.id;width:44;height:22;textOnly:true;labelText:"Flip X";selected:root.rect?.flipX===true;Accessible.name:"Flip File Object horizontally";onTriggered:root.applyAffine("flip-x")}
        ModeButton{objectName:"soulFileObjectFlipY_"+root.objectLayer?.id;width:44;height:22;textOnly:true;labelText:"Flip Y";selected:root.rect?.flipY===true;Accessible.name:"Flip File Object vertically";onTriggered:root.applyAffine("flip-y")}
        GohuText{width:20;height:22;color:Colors.cyan;text:(root.rect?.angle??0)+"°";font.pixelSize:9;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight}
    }
}
