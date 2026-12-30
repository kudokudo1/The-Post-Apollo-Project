import QtQuick

// Session-owned logical document. Never allocate a bitmap proportional to
// document size. The camera is separate from the exact board geometry.
QtObject{
    id:doc
    readonly property int maxWorld:1000000
    readonly property int maxBoards:128
    readonly property real minZoom:1/4096
    readonly property real maxZoom:16
    property int documentWidth:960
    property int documentHeight:720
    property var boardIds:["square-1"]
    property var boards:({"square-1":{id:"square-1",x:420,y:300,size:120}})
    property string selectedId:"square-1"
    property int nextId:2
    property var deleted:null
    property string notice:""
    property real zoom:1
    property real cameraX:0
    property real cameraY:0
    property bool cameraReady:false
    readonly property var selectedBoard:board(selectedId)
    function copy(value){return JSON.parse(JSON.stringify(value));}
    function board(id){return boards[id]??null;}
    function validSize(value){return Number.isInteger(value)&&value>=8&&value<=maxWorld;}
    function validExtent(value){return Number.isInteger(value)&&value>=64&&value<=maxWorld;}
    function select(id){if(id!==""&&!board(id))return false;selectedId=id;return true;}
    function setDocumentExtent(axis,value){
        if(!["width","height"].includes(axis)||!validExtent(value)){notice="INVALID DOCUMENT EXTENT";return false;}
        if(boardIds.some(id=>{const b=board(id);return (axis==="width"?b.x:b.y)+b.size>value;})){
            notice="EXTENT WOULD CLIP AN ARTBOARD";return false;
        }
        if(axis==="width")documentWidth=value;else documentHeight=value;notice="";return true;
    }
    function growFor(x,y,size){
        if(x<0||y<0||x+size>maxWorld||y+size>maxWorld)return false;
        documentWidth=Math.max(documentWidth,x+size);documentHeight=Math.max(documentHeight,y+size);return true;
    }
    function spawn(cx,cy,size){
        if(boardIds.length>=maxBoards||!validSize(size)||!Number.isFinite(cx)||!Number.isFinite(cy)){notice="ARTBOARD CREATE REFUSED";return false;}
        const x=Math.min(maxWorld-size,Math.max(0,Math.round(cx-size/2))),y=Math.min(maxWorld-size,Math.max(0,Math.round(cy-size/2)));
        if(!growFor(x,y,size))return false;
        const id="square-"+nextId++,next=copy(boards);next[id]={id:id,x:x,y:y,size:size};
        boards=next;boardIds=boardIds.concat([id]);selectedId=id;notice="";return true;
    }
    function resizeSelected(size){
        const b=selectedBoard;if(!b||!validSize(size)){notice="INVALID SQUARE SIZE";return false;}
        const x=Math.min(maxWorld-size,Math.max(0,Math.round(b.x+(b.size-size)/2))),y=Math.min(maxWorld-size,Math.max(0,Math.round(b.y+(b.size-size)/2)));
        if(!growFor(x,y,size))return false;
        const next=copy(boards);next[b.id]={id:b.id,x:x,y:y,size:size};boards=next;notice="";return true;
    }
    function move(id,x,y){
        const b=board(id);if(!b||!Number.isFinite(x)||!Number.isFinite(y))return false;
        x=Math.round(Math.max(0,Math.min(documentWidth-b.size,x)));y=Math.round(Math.max(0,Math.min(documentHeight-b.size,y)));
        if(x===b.x&&y===b.y)return true;
        const next=copy(boards);next[id]={id:id,x:x,y:y,size:b.size};boards=next;return true;
    }
    function deleteSelected(){
        const b=selectedBoard;if(!b)return false;
        deleted={board:copy(b),index:boardIds.indexOf(b.id)};
        const next=copy(boards);delete next[b.id];boardIds=boardIds.filter(id=>id!==b.id);boards=next;selectedId="";notice="EMPTY ARTBOARD REMOVED // RESTORE AVAILABLE";return true;
    }
    function restoreDeleted(){
        const receipt=deleted,b=receipt?.board;
        if(!b||board(b.id)||boardIds.length>=maxBoards||!growFor(b.x,b.y,b.size))return false;
        const next=copy(boards),ids=boardIds.slice();next[b.id]=copy(b);ids.splice(Math.min(receipt.index,ids.length),0,b.id);
        boards=next;boardIds=ids;selectedId=b.id;deleted=null;notice="";return true;
    }
}
