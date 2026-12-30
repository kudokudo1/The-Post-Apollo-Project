import QtQuick
import "../components"
import "CreationStationCanvasFormatPolicy.js" as Format

// Adapter for actual, already-rendered decoration objects. The selected
// shape owns every accepted change through the existing Format policy.
Item {
    id: editor
    objectName:"creationStationFormatTransform"
    required property var draft
    required property var formatPane
    required property var camera
    required property Item preview
    signal beginCamera()
    signal endCamera()
    property var gesture:null
    readonly property bool interacting:!!gesture
    property string selection:""
    readonly property var shape:draft.selectedShape
    readonly property var record:Format.normalize(shape?.format)
    readonly property var descriptors: {
        const out=[];if(!record)return out;
        if(record.headerPlacement!=="off")out.push({kind:"header",id:"header",name:"creationStationFormatHeading_"+shape.id});
        if(record.dividerVisible)out.push({kind:"horizontal",id:"horizontal",name:"creationStationFormatDivider_"+shape.id});
        for(const row of record.subheaders||[])out.push({kind:"subheader",id:row.id,name:"creationStationFormatSubheader_"+shape.id+"_"+row.id});
        for(const row of record.verticalDividers||[])out.push({kind:"vertical",id:row.id,name:"creationStationFormatVertical_"+shape.id+"_"+row.id});
        return out;
    }
    function find(o,n){
        if(!o)return null;
        if(o.objectName===n)return o;
        for(const c of o.children||[]){const t=find(c,n);if(t)return t;}
        return null;
    }
    function nativeRect(name) {
        // Observe actual existing geometry, including contour-safe renderer
        // inset, not a separately recomputed substitute.
        const scale=camera.scale,revision=record;
        const t=find(preview,name);
        if(!t||t.width<=0||t.height<=0)return null;
        const tx=t.x,ty=t.y;const p=t.mapToItem(editor,0,0);
        const specimen=shape.id==="base"?find(preview,"creationStationCanvasSpecimen"):find(preview,"creationStationCanvasSpecimen_"+shape.id);
        return {x:p.x-(specimen?.artworkPreviewOffsetX??0),y:p.y,w:t.width,h:t.height,node:t};
    }
    function clamp(v,lo,hi){return Math.max(lo,Math.min(hi,Math.round(v)));}
    function begin(desc,b,handle,p) {
        if(!desc||!b||!formatPane||gesture)return false;
        const r=record,sh=shape,sp=sh.id==="base"?find(preview,"creationStationCanvasSpecimen"):find(preview,"creationStationCanvasSpecimen_"+sh.id);
        if(!sp||!camera.scale)return false;
        const origin=sp.mapToItem(editor,0,0);
        selection=desc.id;formatPane.selectDirect(desc.kind,desc.id);
        draft.beginHistoryGesture?.();beginCamera();
        gesture={desc:desc,handle:handle,box:b,record:r,shapeId:sh.id,
            origin:origin,sw:sp.width,sh:sp.height,scale:camera.scale,x:p.x,y:p.y,
            verticalInset:desc.kind==="vertical"?b.node.inset:0,
            verticalAvailable:desc.kind==="vertical"?b.node.available:0};
        return true;
    }
    function editRow(rows,id,patch){return rows.map(row=>row.id===id?Object.assign({},row,patch):row);}
    function move(p,mods){
        const g=gesture;
        if(!g||!formatPane||draft.selectedShapeId!==g.shapeId)return;
        const d=g.desc,k=d.kind,r=g.record,b=g.box,dx=p.x-g.x,dy=p.y-g.y,alt=!!(mods&Qt.AltModifier),shift=!!(mods&Qt.ShiftModifier);
        const changes={};
        if(k==="vertical"){
            const row=r.verticalDividers.find(row=>row.id===d.id);
            if(!row||g.verticalAvailable<=0)return;
            const available=g.verticalAvailable,relative=b.y-g.origin.y-g.verticalInset;
            let length=row.dividerLength,offset=row.offset,position=row.position;
            if(g.handle==="move"){
                position=clamp(row.position+dx/g.sw*100,0,100);
                if(available>b.h)offset=clamp((relative+dy)/(available-b.h)*100,0,100);
            }else{
                const sign=g.handle==="top"?-1:1;
                const lengthPx=Math.max(available*.1,Math.min(available,b.h+sign*dy*(alt?2:1)));
                const top=alt?relative+(b.h-lengthPx)/2:sign<0?relative+b.h-lengthPx:relative;
                length=clamp(lengthPx/available*100,10,100);
                const exact=available*length/100;
                if(available>exact)offset=clamp(top/(available-exact)*100,0,100);
                if(shift)position=row.position;
            }
            changes.verticalDividers=editRow(r.verticalDividers,d.id,{position:position,offset:offset,dividerLength:length});
        }else if(k==="horizontal"){
            if(g.handle==="move"){
                if(r.headerPlacement==="off")return; // actual centered divider has no offset parameter
                changes.headerGap=clamp(r.headerGap+dy/g.scale*(r.headerPlacement==="bottom"?-1:1),0,36);
            }else{
                const sign=g.handle==="left"?-1:1;
                const available=b.w*100/r.dividerLength;
                changes.dividerLength=clamp((b.w+2*sign*dx)/available*100,10,100);
            }
        }else if(k==="header"){
            if(g.handle==="move"){
                changes.headerPlacement=b.y+b.h/2+dy<g.origin.y+g.sh/2?"top":"bottom";
                changes.headerInset=clamp(r.headerInset+dx/g.scale,0,36);
            }else{
                const sign=g.handle==="top"?-1:1;
                changes.headerSize=clamp(r.headerSize+sign*dy/g.scale,8,36);
            }
        }else if(k==="subheader"){
            const row=r.subheaders.find(row=>row.id===d.id);
            if(!row)return;
            const patch=g.handle==="move"?{placement:b.y+b.h/2+dy<g.origin.y+g.sh/2?"top":"bottom",gap:clamp(row.gap+dy/g.scale*(row.placement==="bottom"?-1:1),0,24)}
                :{size:clamp(row.size+(g.handle==="top"?-1:1)*dy/g.scale,8,28)};
            changes.subheaders=editRow(r.subheaders,d.id,patch);
        }
        formatPane.updateFormat(changes);
    }
    function finish(){if(!gesture)return;gesture=null;draft.endHistoryGesture?.();endCamera();}
    onShapeChanged:if(gesture&&shape?.id!==gesture.shapeId){finish();selection="";}
    onVisibleChanged:if(!visible)finish()
    Repeater {
        model:editor.descriptors.length
        delegate:Item {
            id:target
            required property int index
            readonly property var descriptor:editor.descriptors[index]||null
            readonly property var box:descriptor?editor.nativeRect(descriptor.name):null
            x:box?box.x:0;y:box?box.y:0;width:box?box.w:0;height:box?box.h:0
            visible:!!box
            z:descriptor?.id===editor.selection?2:1
            HoverHandler{id:hover}
            MouseArea {
                objectName:target.descriptor?"canvasFormatTransformMove_"+target.descriptor.id:""
                anchors.centerIn:parent;width:Math.max(14,parent.width);height:Math.max(14,parent.height)
                cursorShape:Qt.SizeAllCursor;acceptedButtons:Qt.LeftButton;preventStealing:true
                onPressed:m=>m.accepted=editor.begin(target.descriptor,target.box,"move",mapToItem(editor,m.x,m.y))
                onPositionChanged:m=>{if(pressed)editor.move(mapToItem(editor,m.x,m.y),m.modifiers);}
                onReleased:editor.finish()
                onCanceled:editor.finish()
            }
            Rectangle {anchors.fill:parent;color:"transparent";border.width:1;border.color:Colors.magenta;visible:hover.hovered||editor.selection===target.descriptor?.id&&editor.interacting}
            Repeater {
                model:target.descriptor?.kind==="horizontal"?["left","right"]:["top","bottom"]
                delegate:Rectangle {
                    required property string modelData
                    objectName:target.descriptor?"canvasFormatTransformHandle_"+target.descriptor.id+"_"+modelData:""
                    width:8;height:8
                    x:modelData==="left"?-width/2:modelData==="right"?target.width-width/2:target.width/2-width/2
                    y:modelData==="top"?-height/2:modelData==="bottom"?target.height-height/2:target.height/2-height/2
                    visible:hover.hovered||editor.selection===target.descriptor?.id
                    color:Colors.dark;border.width:1;border.color:Colors.cyan
                    MouseArea {
                        anchors.centerIn:parent;width:14;height:14
                        cursorShape:parent.modelData==="left"||parent.modelData==="right"?Qt.SizeHorCursor:Qt.SizeVerCursor
                        acceptedButtons:Qt.LeftButton;preventStealing:true
                        onPressed:m=>m.accepted=editor.begin(target.descriptor,target.box,parent.modelData,mapToItem(editor,m.x,m.y))
                        onPositionChanged:m=>{if(pressed)editor.move(mapToItem(editor,m.x,m.y),m.modifiers);}
                        onReleased:editor.finish()
                        onCanceled:editor.finish()
                    }
                }
            }
        }
    }
}
