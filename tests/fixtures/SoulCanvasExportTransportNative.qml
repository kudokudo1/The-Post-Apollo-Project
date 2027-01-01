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
    readonly property var doc:soul.artboardDraft
    readonly property var archive:soul.canvasArchive
    TestEvent{id:pointer}
    SoulW{id:soul;screen:Quickshell.screens[0];menuOpen:true;shelfPicker:shelf;sizeTick:0}
    CredenzaW{id:shelf;screen:Quickshell.screens[0];sizeTick:0}
    // Mount the actual Save As control in the real Soul surface. The
    // production route is the same exporter/first-party destination owner.
    SoulCanvasExportDialog{
        id:dialog;parent:soul.contentItem;anchors.centerIn:parent;width:350;height:500;z:300
        doc:h.doc;canvas:null;exporter:h.archive.exporter
        visible:!soul.credenzaPickerActive
    }
    function find(i,name){if(i.objectName===name)return i;for(const child of i.children??[]){const hit=find(child,name);if(hit)return hit;}return null;}
    function fail(s){console.error("SOUL_EXPORT_TRANSPORT_FAIL",s);Qt.exit(1);}
    function click(i){return i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function foreground(){
        return soul.credenzaPickerActive&&shelf.soulPickerActive&&shelf.centeredSoulPicker
            &&shelf.WlrLayershell.layer===WlrLayer.Overlay&&soul.WlrLayershell.layer===WlrLayer.Top
            &&shelf.WlrLayershell.keyboardFocus===WlrKeyboardFocus.Exclusive
            &&soul.WlrLayershell.keyboardFocus===WlrKeyboardFocus.None
            &&!soul.focusable&&shelf.sizeTick===0
            &&Math.abs(shelf.margins.right-(shelf.viewportWidth-shelf.width)/2)<2
            &&Math.abs(shelf.margins.bottom-(shelf.viewportHeight-shelf.height)/2)<2;
    }
    function retired(){return !soul.credenzaPickerActive&&!shelf.soulPickerActive&&!shelf.menuOpen
        &&soul.WlrLayershell.layer===WlrLayer.Overlay&&shelf.WlrLayershell.layer===WlrLayer.Top&&shelf.sizeTick===0
        &&soul.focusable;}
    function compositorClick(i,tag){
        const local=i.mapToItem(shelf.contentItem,i.width/2,i.height/2);
        const x=Math.round(shelf.viewportWidth-shelf.margins.right-shelf.width+local.x);
        const y=Math.round(shelf.viewportHeight-shelf.margins.bottom-shelf.height+local.y);
        console.info("SOUL_CREDENZA_COMPOSITOR_CLICK",tag,x,y);
    }
    Timer{interval:200;repeat:true;running:true;onTriggered:{
        if(++h.tries>350){h.fail("timeout "+h.phase+" "+h.archive.exporter.notice);return;}
        const doc=h.doc,archive=h.archive;
        if(h.phase===0){
            if(!soul.workspaceBody)return;
            const m={dpi:300,colorExpression:"RGB",unit:"px",project:1,paperColor:"#ccbbaa"};
            if(!doc.spawnCanvas(0,0,600,540,m,"export")||!doc.beginStroke(480,510,"#ff0000",12,50,"pen")||!doc.appendStroke(560,510)||!doc.commitStroke()){h.fail("synthetic mark");return;}
            h.before=JSON.stringify(doc.exportSnapshot(doc.selectedId));h.phase++;return;
        }
        if(h.phase===1){
            if(!h.click(h.find(dialog,"soulExportTrueAlpha"))){h.fail("actual alpha button");return;}
            h.phase++;return;
        }
        if(h.phase===2){
            const key=h.find(shelf.contentItem,"shelfSoulSaveNew"),body=h.find(shelf.contentItem,"shelfOrdinaryFiles");
            if(!key||!key.available||!body||body.scanning)return;
            if(!h.foreground()||!archive.exporter.choosing){h.fail("picker overlay, centered bounds, focus and Soul yield");return;}
            if(h.find(body,"shelfSoulSaveName").text!=="export.png"){h.fail("format-bound filename");return;}
            // A real nested-Sway pointer command, not a QML signal call,
            // must reach this centered Credenza key above Soul.
            h.compositorClick(key,"SAVE");h.phase++;return;
        }
        if(h.phase===3){
            if(archive.exporter.busy)return;
            if(!h.retired()||!archive.exporter.notice.startsWith("SAVED FILE //")||JSON.stringify(doc.exportSnapshot(doc.selectedId))!==h.before||doc.selectedBoard.archiveRef){h.fail(archive.exporter.notice);return;}
            h.initialTarget=archive.exporter.fileTarget();h.originalId=doc.selectedId;
            if(!h.initialTarget||h.initialTarget.format!=="png"||!doc.beginStroke(500,500,"#00ff00",8,100,"pen")||!doc.appendStroke(520,500)||!doc.commitStroke()||!archive.exporter.saveKnown(null)||shelf.soulPickerActive){h.fail("same file Save start");return;}
            h.phase++;return;
        }
        if(h.phase===4){
            if(archive.exporter.busy)return;const target=archive.exporter.fileTarget();
            if(!archive.exporter.notice.startsWith("SAVED FILE //")||target.path!==h.initialTarget.path||target.sha256===h.initialTarget.sha256){h.fail("same file Save receipt");return;}
            if(!h.click(h.find(dialog,"soulExportWithBackground"))){h.fail("background route");return;}
            h.phase++;return;
        }
        if(h.phase===5){
            const key=h.find(shelf.contentItem,"shelfSoulImageCancel");
            if(!key||!key.visible||!key.available)return;
            if(!h.foreground()||!archive.exporter.choosing||!h.click(key)){h.fail("background Save opens same picker, Cancel pointer");return;}
            h.phase++;return;
        }
        if(h.phase===6){
            if(!h.retired()||archive.exporter.busy||archive.exporter.notice!=="SAVE CANCELLED"){h.fail("Save cancel lease retired");return;}
            if(!doc.closeTab(h.originalId)||!soul.openThroughCredenza(Qt.point(100,100))){h.fail("actual Open route");return;}
            h.phase++;return;
        }
        if(h.phase===7){
            const key=h.find(shelf.contentItem,"shelfSoulImageCancel");if(!key||!key.visible||!key.available)return;
            if(!h.foreground()||!h.click(key)){h.fail("Open foreground and Cancel");return;}
            h.phase++;return;
        }
        if(h.phase===8){
            if(!h.retired()||archive.notice!=="OPEN CANCELLED"||!soul.openThroughCredenza(Qt.point(100,100))){h.fail("reopen actual Soul picker");return;}
            h.phase++;return;
        }
        if(h.phase===9){
            const body=h.find(shelf.contentItem,"shelfOrdinaryFiles");if(!body||body.scanning)return;
            const index=body.rows.findIndex(row=>row.path===h.initialTarget.path);if(index<0)return;
            const row=h.find(body,"shelfFile_"+index);if(!row||!row.visible)return;
            if(!h.foreground()){h.fail("Open foreground not restored");return;}
            h.compositorClick(row,"SELECT");h.phase++;return;
        }
        if(h.phase===10){
            const key=h.find(shelf.contentItem,"shelfOpenFile");if(!key||!key.available)return;
            h.compositorClick(key,"OPEN");h.phase++;return;
        }
        if(h.phase===11){
            if(archive.busy)return;
            const target=archive.exporter.fileTarget();
            if(!h.retired()||!target||target.path!==h.initialTarget.path||doc.selectedId===h.originalId||doc.selectedBoard.layers[0].content[0]?.kind!=="image"){h.fail(archive.notice);return;}
            console.info("SOUL_EXPORT_TRANSPORT_PASS actual compositor pointer over Soul, Credenza Save As, exact repeat Save, both picker cancels and reopened artwork receipt");Qt.quit();
        }
    }}
}
