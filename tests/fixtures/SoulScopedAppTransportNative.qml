import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import "widgets"
ShellRoot{
    id:h
    property int stage:0
    property int tries:0
    property string firstId:""
    property string secondId:""
    property string mode:"pages"
    TestEvent{id:pointer}
    PanelWindow{
        screen:Quickshell.screens[0];anchors{top:true;left:true};implicitWidth:430;implicitHeight:480
        SoulArtboardDraft{id:doc}
        SoulCanvasArchiveReader{id:archive;doc:doc}
        SoulCanvasScopedExportDialog{id:dialog;anchors.fill:parent;doc:doc;exporter:archive.exporter;mode:h.mode}
    }
    function find(i,name){if(i.objectName===name)return i;for(const child of i.children??[]){const hit=find(child,name);if(hit)return hit;}return null;}
    function fail(s){console.error("SOUL_SCOPED_APP_TRANSPORT_FAIL",s);Qt.exit(1)}
    function paint(c){return doc.beginStroke(15,15,c,6,100,"pen")&&doc.appendStroke(30,15)&&doc.commitStroke();}
    Timer{interval:220;repeat:true;running:true;onTriggered:{
        if(++h.tries>400){h.fail("timeout "+archive.exporter.notice);return;}
        if(h.stage===0){
            const m={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};
            if(!doc.spawnCanvas(0,0,64,64,m,"Page Red")||!h.paint("#ff0000")){h.fail("first page");return;}h.firstId=doc.selectedId;
            if(!doc.spawnCanvas(0,0,80,48,m,"Page Blue")||!h.paint("#0000ff")){h.fail("second page");return;}h.secondId=doc.selectedId;
            dialog.chosenIds=[h.firstId,h.secondId];h.stage++;return;
        }
        if(h.stage===1){const b=h.find(dialog,"soulScopedExportOpenApp");if(!b||!pointer.mouseClick(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0)){h.fail("actual pages app button");return;}h.stage++;return;}
        if(h.stage===2){if(archive.exporter.busy)return;if(!archive.exporter.notice.startsWith("APP OPEN REQUESTED //")||!archive.exporter.notice.endsWith("2 PAGES")||doc.selectedId!==h.secondId){h.fail(archive.exporter.notice);return;}h.mode="layer";h.stage++;return;}
        if(h.stage===3){const b=h.find(dialog,"soulScopedExportOpenApp");if(!b||!pointer.mouseClick(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0)){h.fail("actual single app button");return;}h.stage++;return;}
        if(h.stage===4){if(archive.exporter.busy)return;if(!archive.exporter.notice.startsWith("APP OPEN REQUESTED //")||!archive.exporter.notice.endsWith("80 × 48")||archive.exporter.fileTarget()){h.fail(archive.exporter.notice);return;}console.info("SOUL_SCOPED_APP_TRANSPORT_PASS actual sequential capture and selected app handoff");Qt.quit();}
    }}
}
