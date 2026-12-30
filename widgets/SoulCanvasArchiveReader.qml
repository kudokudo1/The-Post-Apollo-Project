import QtQuick
import Quickshell
import Quickshell.Io

// One local Canvas transport. Explicit writes only; no retry or guessed success.
Item{
    id:archive
    required property var doc
    readonly property alias exporter:exporter
    readonly property alias timelapseVideo:video
    SoulCanvasExport{id:exporter;doc:archive.doc}
    SoulTimelapseVideo{id:video;doc:archive.doc}
    property var entries:[]
    property var pending:null
    readonly property bool busy:pending!==null
    property string notice:""
    property var importPoint:null
    function submit(request,id="",renameFrom="",renameTo=""){
        if(busy||worker.running)return false;
        pending={request:JSON.parse(JSON.stringify(request)),boardId:id,renameFrom:renameFrom,renameTo:renameTo};
        notice="";worker.running=true;return true;
    }
    function refresh(){return submit({operation:"list"});}
    function saveSelected(asNew,overrideName=""){
        const id=doc.selectedId,board=doc.selectedBoard,value=doc.exportSnapshot(id),original=doc.label(id);
        if(!board||!value)return false;
        if(overrideName){if(!doc.validName(overrideName))return false;value.name=overrideName.trim();}
        return submit({operation:"save",source:asNew?null:board.archiveRef??null,document:value},id,asNew&&overrideName?original:"",asNew&&overrideName?value.name:"");
    }
    function importPicture(kind,point){if(!["clipboard","photo"].includes(kind)||!point||busy)return false;importPoint=Qt.point(point.x,point.y);if(submit({operation:"import-"+kind}))return true;importPoint=null;return false;}
    function open(ref){return !!ref&&submit({operation:"open",ref:ref});}
    Process{
        id:worker
        command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/soul/canvas_archive.py")]
        stdinEnabled:true
        onStarted:worker.write(JSON.stringify(archive.pending.request)+"\n")
        stdout:StdioCollector{id:reply}
        onExited:code=>{
            const submitted=archive.pending;archive.pending=null;
            let result=null;try{result=JSON.parse(reply.text);}catch(error){}
            if(code!==0||!result?.ok){archive.importPoint=null;archive.notice=result?.reason??"ARCHIVE OUTCOME UNKNOWN";return;}
            if(Array.isArray(result.entries))archive.entries=result.entries;
            if(submitted.request.operation==="save"){
                if(!archive.doc.acceptArchived(submitted.boardId,result.entry.ref)){archive.notice="SAVED TO LIBRARY // BOARD CLOSED";return;}
                if(submitted.renameTo&&archive.doc.label(submitted.boardId)===submitted.renameFrom)archive.doc.rename(submitted.boardId,submitted.renameTo);
                archive.notice="SAVED // "+result.entry.document.name+" R"+result.entry.ref.revision;
            }else if(submitted.request.operation==="open"){
                archive.notice=archive.doc.openArchived(result.entry,result.assetSources??{})?"OPENED // "+result.entry.document.name:"OPEN REFUSED";
            }else if(["import-clipboard","import-photo"].includes(submitted.request.operation)){
                const point=archive.importPoint;archive.importPoint=null;
                archive.notice=point&&archive.doc.importImage(result.image,result.source,point.x,point.y,submitted.request.operation==="import-clipboard"?"Clipboard":"Photo")?"IMAGE IMPORTED":"IMPORT REFUSED";
            }else archive.notice="LOCAL CANVAS LIBRARY";
        }
    }
}
