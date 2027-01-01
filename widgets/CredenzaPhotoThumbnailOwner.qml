import QtQuick
import Quickshell
import Quickshell.Io
import "../components/PhysicalPhotoPrintPolicy.js" as Photo
// One bounded asynchronous process for the current visible gallery; never
// decode a listing during a scan or create a decoder per delegate.
Item {
    id:owner
    objectName:"credenzaPhotoThumbnailOwner"
    property bool active:false
    property string folder:""
    property var rows:[]
    property int first:0
    property int count:0
    property var results:({})
    property var order:[]
    property var pending:null
    visible:false
    function preview(row) {
        const r=Photo.receipt(row,folder);
        return r?(results[r.key]??null):null;
    }
    function refresh() { if(active) debounce.restart(); }
    function clear() { results={};order=[];refresh(); }
    Component.onCompleted: refresh()
    onActiveChanged: if(active) refresh();else clear()
    onFolderChanged: clear()
    onRowsChanged: refresh()
    onFirstChanged: refresh()
    onCountChanged: refresh()
    Timer {id:debounce;interval:60;onTriggered:owner.next()}
    function next() {
        if(!active||pending||worker.running)return;
        const end=Math.min(rows.length,first+Math.min(48,count));
        for(let i=Math.max(0,first);i<end;i++){
            const r=Photo.receipt(rows[i],folder);
            if(!r||Object.prototype.hasOwnProperty.call(results,r.key))continue;
            pending=r;
            worker.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/credenza_disc_source.py"),"photo-disc",...r.args]);
            return;
        }
    }
    Process {
        id:worker
        objectName:"credenzaPhotoThumbnailWorker"
        stdout:StdioCollector{id:receipt}
        onExited:code=>{
            const request=owner.pending;owner.pending=null;
            let response=null;try{if(code===0)response=JSON.parse(receipt.text)}catch(_){}
            if(request&&owner.active&&owner.folder===request.folder&&owner.rows.some(row=>Photo.receipt(row,owner.folder)?.key===request.key)){
                const next=Object.assign({},owner.results),keys=owner.order.slice();
                next[request.key]=response?.kind==="shelf-file"&&response.path===request.path&&response.folder===request.folder
                    &&response.name===request.name&&response.identity===request.exact&&Photo.valid(response.photo,request.name)?response.photo:null;
                keys.push(request.key);
                while(keys.length>96)delete next[keys.shift()];
                owner.results=next;owner.order=keys;
            }
            owner.refresh();
        }
    }
}
