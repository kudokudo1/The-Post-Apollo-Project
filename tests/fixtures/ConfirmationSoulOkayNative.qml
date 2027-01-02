import QtQuick
import QtTest
import Quickshell
import "components" as C
import "widgets" as W
ShellRoot {
    id: root
    property int newCreated:0
    property int textCommits:0
    property int ticks:0
    property int phase:0
    TestEvent {id:pointer}
    W.SoulArtboardDraft {id:documentOwner}
    W.SoulLayoutDraft {id:layout}
    // Same actual document transaction used by the viewport, with its
    // input point pinned only for this disposable fixture.
    QtObject {
        id:canvasOwner
        function createCanvas(width,height,metadata,name,guide,opacity,timelapse,seed,cels,working) {
            return documentOwner.spawnCanvas(200,200,width,height,metadata,name,guide,opacity,timelapse,seed,cels,working)
        }
    }
    PanelWindow {
        id:win
        screen:Quickshell.screens[0]
        implicitWidth:760;implicitHeight:760
        color:C.Colors.dark
        W.SoulCanvasNewDialog {
            id:dialog;x:10;y:10;width:430;height:720
            doc:documentOwner;canvas:canvasOwner
            onCreated:root.newCreated++
        }
        W.SoulInlineTextEditor {
            id:editor;x:480;y:20;width:200;height:80
            draft:layout.textDraft;layoutDraft:layout;zoom:1
            onCommitRequested:root.textCommits++
        }
    }
    function find(item,name) {
        if(!item)return null;
        if(item.objectName===name)return item;
        for(const child of item.children??[]){const hit=find(child,name);if(hit)return hit;}
        return null;
    }
    function click(item) { return item?.visible && pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0); }
    function need(ok,message) {if(!ok)throw Error(message);}
    property int before:0
    Timer {
        id: timer;running:true;repeat:true;interval:200
        onTriggered:try {
            if(++root.ticks>75)throw Error("timeout "+root.phase);
            const ok=root.find(dialog,"soulNewOkay"), chip=root.find(dialog,"soulNewPaperColorChip");
            if(!ok?.visible)return;
            switch(root.phase) {
            case 0:
                root.need(root.find(ok,"confirmationStarCuffArtwork") && ok.confirmationCaption==="Confirm new canvas","actual new-canvas confirmation icon");
                root.before=documentOwner.boardIds.length;dialog.printPending=true;
                root.click(ok);break;
            case 1:
                root.need(documentOwner.boardIds.length===root.before && root.newCreated===0,"disabled print-pending action");
                dialog.printPending=false;root.click(chip);break;
            case 2:
                if(!dialog.paperPopup.visible)return;
                const hex=root.find(dialog.paperPopup.contentItem,"soulNewPaperHex");
                const paper=root.find(dialog.paperPopup.contentItem,"soulNewPaperApply");
                root.need(root.find(paper,"confirmationStarCuffArtwork"),"actual paper color confirmation icon");
                hex.remove(0,hex.length);hex.insert(0,"#12");break;
            case 3: {
                const paper=root.find(dialog.paperPopup.contentItem,"soulNewPaperApply");
                root.need(!paper.interactive,"invalid hex remains guarded");
                root.click(paper);break;
            }
            case 4: {
                root.need(dialog.paperPopup.visible && dialog.paperColor==="#ffffff","invalid hex does not commit");
                const hex=root.find(dialog.paperPopup.contentItem,"soulNewPaperHex");
                hex.remove(0,hex.length);hex.insert(0,"#123456");break;
            }
            case 5: {
                const paper=root.find(dialog.paperPopup.contentItem,"soulNewPaperApply");
                root.need(paper.interactive,"valid hex activates");root.click(paper);break;
            }
            case 6:
                root.need(!dialog.paperPopup.visible && dialog.paperColor==="#123456","actual color confirmation commits exact valid value");
                root.click(root.find(dialog,"soulNewPaperEnabled"));root.click(ok);break;
            case 7: {
                root.need(root.newCreated===1 && documentOwner.boardIds.length===root.before+1
                    && documentOwner.selectedBoard.metadata.paperColor==="#123456","actual new canvas action creates exact document with color");
                const textOk=root.find(editor,"soulInlineTextApply");
                root.need(root.find(textOk,"confirmationStarCuffArtwork")&&!textOk.interactive,"empty inline text guarded and icon present");
                root.click(textOk);break;
            }
            case 8:
                root.need(root.textCommits===0,"empty text does not emit commit");
                root.need(layout.textDraft.setField("text","text","test glyph"),"synthetic text accepted by actual draft");break;
            case 9: {
                const textOk=root.find(editor,"soulInlineTextApply");
                root.need(textOk.interactive,"nonempty inline text enables");root.click(textOk);break;
            }
            case 10:
                root.need(root.textCommits===1,"actual nonempty text confirmation emits exact original commit signal");
                console.info("CONFIRMATION_SOUL_NATIVE_PASS");timer.stop();Qt.callLater(()=>Qt.exit(0));return;
            }
            root.phase++;
        } catch(e) {console.error("CONFIRMATION_SOUL_NATIVE_FAIL",root.phase,String(e));timer.stop();Qt.callLater(()=>Qt.exit(1));}
    }
}
