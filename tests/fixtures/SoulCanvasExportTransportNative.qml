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
    TestEvent{id:pointer}
    PanelWindow{
        screen:Quickshell.screens[0];anchors{top:true;left:true};implicitWidth:430;implicitHeight:474
        SoulArtboardDraft{id:doc}
        SoulCanvasArchiveReader{id:archive;doc:doc}
        SoulCanvasExportDialog{id:dialog;anchors.fill:parent;doc:doc;canvas:null;exporter:archive.exporter}
    }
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
            if(!archive.exporter.notice.startsWith("EXPORTED //")||JSON.stringify(doc.exportSnapshot(doc.selectedId))!==h.before||doc.selectedBoard.archiveRef){h.fail(archive.exporter.notice);return;}
            console.info("SOUL_EXPORT_TRANSPORT_PASS actual pointer, tile stream, GTK save, immutable project");Qt.quit();
        }
    }}
}
