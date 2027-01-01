import QtQuick
import QtQuick.Window
import "../../widgets" as W
Window{
    id:root;width:430;height:360;visible:true
    property string requested:""
    property int closed:0
    property bool staleRejected:false
    property bool accepted:false
    W.SoulArtboardDraft{id:doc}
    QtObject{id:archive;property bool busy:false;property string notice:""
        function importFileObject(mode,source){root.requested=mode+":"+source;return true;}
    }
    W.SoulCanvasImportDialog{anchors.fill:parent;doc:doc;archive:archive;onShelfRequested:root.requested="shelf";onCloseRequested:root.closed++}
    function proveOwner(){
        const before=doc.selectedId,receipt=doc.fileObjectReceipt("new"),record={kind:"image",sha256:"a".repeat(64),width:16,height:16},source="file:///fixture/"+record.sha256+".png";
        if(!receipt||!doc.addLayer())return;
        root.staleRejected=!doc.acceptFileObject(receipt,record,source);
        const current=doc.fileObjectReceipt("new");
        root.accepted=doc.acceptFileObject(current,record,source)&&doc.selectedId===before&&doc.selectedLayer(doc.selectedBoard).storageType==="file-object"&&doc.selectedLayer(doc.selectedBoard).content[0].sha256===record.sha256;
    }
}
