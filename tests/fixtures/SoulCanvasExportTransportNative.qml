import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
ShellRoot{
    id:h
    property int phase:0
    property int tries:0
    property string before:""
    property var initialTarget:null
    property string originalId:""
    property bool cancelled:false
    TestEvent{id:pointer}
    PanelWindow{
        screen:Quickshell.screens[0];anchors{top:true;left:true};implicitWidth:430;implicitHeight:474
        SoulArtboardDraft{id:doc}
        SoulCanvasArchiveReader{id:archive;doc:doc}
        SoulCanvasExportDialog{id:dialog;anchors.fill:parent;doc:doc;canvas:null;exporter:archive.exporter}
    }
    CredenzaW{id:shelf;screen:Quickshell.screens[0];sizeTick:33}
    function find(i,name){if(i.objectName===name)return i;for(const child of i.children??[]){const hit=find(child,name);if(hit)return hit;}return null;}
    function fail(s){console.error("SOUL_EXPORT_TRANSPORT_FAIL",s);Qt.exit(1);}
    Timer{interval:200;repeat:true;running:true;onTriggered:{
        if(++h.tries>350){h.fail("timeout "+archive.exporter.notice);return;}
        if(h.phase===0){
            const m={dpi:300,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ccbbaa"};
            if(!doc.spawnCanvas(0,0,600,540,m,"Native export")||!doc.beginStroke(480,510,"#ff0000",12,50,"pen")||!doc.appendStroke(560,510)||!doc.commitStroke()){h.fail("synthetic mark");return;}
            h.before=JSON.stringify(doc.exportSnapshot(doc.selectedId));h.phase++;return;
        }
        if(h.phase===1){
            const b=h.find(dialog,"soulExportTrueAlpha");
            if(!b||!pointer.mouseClick(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0)){h.fail("actual alpha button");return;}
            h.phase++;return;
        }
        if(h.phase===2){
            if(archive.exporter.busy)return;
            if(!archive.exporter.notice.startsWith("SAVED FILE //")||JSON.stringify(doc.exportSnapshot(doc.selectedId))!==h.before||doc.selectedBoard.archiveRef){h.fail(archive.exporter.notice);return;}
            h.initialTarget=archive.exporter.fileTarget();h.originalId=doc.selectedId;
            if(!h.initialTarget||h.initialTarget.format!=="png"||!doc.beginStroke(500,500,"#00ff00",8,100,"pen")||!doc.appendStroke(520,500)||!doc.commitStroke()||!archive.exporter.saveKnown(null)){h.fail("same file Save start");return;}
            h.phase++;return;
        }
        if(h.phase===3){
            if(archive.exporter.busy)return;const target=archive.exporter.fileTarget();
            if(!archive.exporter.notice.startsWith("SAVED FILE //")||target.path!==h.initialTarget.path||target.sha256===h.initialTarget.sha256){h.fail("same file Save receipt");return;}
            if(!doc.closeTab(h.originalId)||!shelf.beginSoulImagePick(h,row=>{h.fail("cancel dispatched")},()=>h.cancelled=true)){h.fail("Shelf cancel setup");return;}
            h.phase++;return;
        }
        if(h.phase===4){
            const key=h.find(shelf.contentItem,"shelfSoulImageCancel");if(!key||!key.visible)return;
            if(!pointer.mouseClick(key,key.width/2,key.height/2,Qt.LeftButton,Qt.NoModifier,0)){h.fail("Shelf cancel pointer");return;}
            h.phase++;return;
        }
        if(h.phase===5){
            if(!h.cancelled||shelf.soulImagePick){h.fail("Shelf cancel not retired");return;}
            if(!shelf.beginSoulImagePick(h,row=>archive.openLocalImage(row,Qt.point(100,100)),()=>h.fail("unexpected cancel"))){h.fail("Shelf reopen setup");return;}
            h.phase++;return;
        }
        if(h.phase===6){
            const body=h.find(shelf.contentItem,"shelfOrdinaryFiles");if(!body||body.scanning)return;
            const index=body.rows.findIndex(row=>row.path===h.initialTarget.path);if(index<0)return;
            const row=h.find(body,"shelfFile_"+index);if(!row||!row.visible)return;
            if(!pointer.mouseClick(row,row.width/2,row.height/2,Qt.LeftButton,Qt.NoModifier,0)){h.fail("Shelf file pointer");return;}h.phase++;return;
        }
        if(h.phase===7){
            const key=h.find(shelf.contentItem,"shelfOpenFile");if(!key||!key.available)return;
            if(!pointer.mouseClick(key,key.width/2,key.height/2,Qt.LeftButton,Qt.NoModifier,0)){h.fail("Shelf Open in Soul");return;}h.phase++;return;
        }
        if(h.phase===8){
            if(archive.busy)return;
            const target=archive.exporter.fileTarget();
            if(!target||target.path!==h.initialTarget.path||doc.selectedId===h.originalId||doc.selectedBoard.layers[0].content[0]?.kind!=="image"){h.fail(archive.notice);return;}
            console.info("SOUL_EXPORT_TRANSPORT_PASS actual pointer, GTK Save As, exact repeat Save, Shelf cancellation and reopened artwork receipt");Qt.quit();
        }
    }}
}
