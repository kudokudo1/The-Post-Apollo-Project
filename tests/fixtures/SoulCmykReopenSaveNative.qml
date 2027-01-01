import QtQuick
import Quickshell
import "widgets" as W
ShellRoot {
    Window {
        id:w;width:430;height:650;visible:true
        W.SoulArtboardDraft{id:doc}
        W.SoulCanvasArchiveReader{id:archive;doc:doc}
        property var rows:JSON.parse(Quickshell.env("PA_CMYK_SAVE_ROWS"))
        property int phase:0
        property int index:0
        property var original:null
        function fail(s){console.warn("CMYK_SAVE_FAIL",s,archive.notice,archive.exporter.notice);Qt.exit(7)}
        function open(){if(!archive.openLocalImage(rows[index],Qt.point(10,10)))fail("open")}
        Component.onCompleted:Qt.callLater(open)
        Timer{running:true;repeat:true;interval:60;onTriggered:{
            const ex=archive.exporter;
            if(w.phase===0&&!archive.busy&&ex.fileTarget()){
                w.original=JSON.stringify(ex.fileTarget())
                if(!ex.fileTargetColors[doc.selectedId].flattenedCmyk||!ex.saveKnown(w)||ex.busy||ex.pendingReseparation||!ex.notice.includes("NOT REWRITTEN")||JSON.stringify(ex.fileTarget())!==w.original){w.fail("clean save");return;}
                if(!doc.beginStroke(3,3,"#ff0000",2,100,"pencil")||!doc.appendStroke(9,3)||!doc.commitStroke()){w.fail("edit");return;}
                if(!ex.saveKnown(w)||!ex.pendingReseparation||ex.busy){w.fail("edited save review");return;}
                ex.cancelReseparation()
                if(ex.pendingReseparation||ex.busy||JSON.stringify(ex.fileTarget())!==w.original){w.fail("cancel");return;}
                if(!ex.saveKnown(w)||!ex.pendingReseparation){w.fail("review again");return;}
                // Deliberately leave first two files untouched. A third exact
                // duplicate verifies actual reviewed same-file replacement.
                if(w.index<2){
                    ex.cancelReseparation();w.index++;w.phase=1;w.open()
                }else{
                    w.phase=2;if(!ex.confirmReseparation(w))w.fail("confirm")
                }
            }else if(w.phase===1&&!archive.busy&&ex.fileTarget()?.path===w.rows[w.index].path){
                w.phase=0
            }else if(w.phase===2&&!ex.busy){
                if(JSON.stringify(ex.fileTarget())===w.original||!ex.notice.startsWith("SAVED FILE")){w.fail("edited result");return;}
                if(!ex.saveKnown(w)||ex.busy||ex.pendingReseparation||!ex.notice.includes("NOT REWRITTEN")){w.fail("edited clean no-op");return;}
                console.warn("CMYK_REOPEN_SAVE_NATIVE_PASS",w.rows.length);Qt.exit(0)
            }
        }}
        Timer{running:true;interval:25000;onTriggered:w.fail("timeout "+w.phase)}
    }
}
