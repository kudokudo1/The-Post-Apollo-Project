import QtQuick
import Quickshell
import "widgets" as W
import "components"
ShellRoot{
    Window{
        id:w;width:300;height:150;visible:true
        W.SoulArtboardDraft{id:doc}
        W.SoulArtboardDraft{id:doc2}
        W.SoulCanvasArchiveReader{id:archive;doc:doc}
        W.SoulCanvasArchiveReader{id:archive2;doc:doc2}
        W.SoulWorkingProfileSession{id:working;document:doc;rendererAvailable:true}
        W.SoulWorkingProfileSession{id:working2;document:doc2;rendererAvailable:true}
        W.SoulColorProofSession{id:proof;boardId:doc.selectedId;document:doc;supported:!working.profile||working.ready;workingUri:working.uri;workingDigest:working.profile?.digest??""}
        Item{id:composed;anchors.fill:parent
            Item{id:art;anchors.fill:parent
                layer.enabled:proof.active||working.active;layer.effect:W.SoulColorProofEffect{lut:proof.active?proof.proofTexture:working.displayTexture}
                Rectangle{anchors.fill:parent;color:"#50a078"}
            }
        }
        QtObject{
            id:picker
            property var owner:null
            function ownsGeneralPicker(who){return owner===who}
            function beginGeneralPick(who,spec,accepted,canceled){
                if(owner)return false;owner=who;
                const uri=who===working?(Quickshell.env("PA_TEST_WORKING_ICC")||"/usr/share/color/icc/colord/AdobeRGB1998.icc"):(Quickshell.env("PA_TEST_CMYK_ICC")||"/usr/share/ghostscript/iccprofiles/default_cmyk.icc");
                Qt.callLater(()=>{owner=null;accepted([encodeURI("file://"+uri)])});return true;
            }
            function cancelGeneralPick(who,notify){if(owner!==who)return false;owner=null;return true}
        }
        property int phase:0
        property string rawMarks:""
        function canonical(value){if(value===null||typeof value!=="object")return JSON.stringify(value);if(Array.isArray(value))return "["+value.map(canonical).join(",")+"]";return "{"+Object.keys(value).sort().map(k=>JSON.stringify(k)+":"+canonical(value[k])).join(",")+"}";}
        function fail(message){console.warn("ICC_WORKING_FAIL",message,working.notice,working2.notice,proof.notice,archive.notice,archive2.notice);Qt.exit(7)}
        Component.onCompleted:{
            CredenzaFilePicker.endpoint=picker;
            if(!doc.beginStroke(25,25,"#50a078",10,100,"pencil")||!doc.appendStroke(40,25)||!doc.commitStroke()){fail("stroke");return;}
            rawMarks=canonical(doc.exportSnapshot(doc.selectedId).layers);
            if(!working.chooseAssignment())fail("assign");
        }
        Timer{running:true;repeat:true;interval:70;onTriggered:{
            if(w.phase===0&&working.ready){
                if(!doc.selectedBoard.workingProfile||doc.selectedBoard.workingProfile.space!=="RGB"||w.canonical(doc.exportSnapshot(doc.selectedId).layers)!==w.rawMarks){w.fail("source receipt/marks");return;}
                w.phase++;composed.grabToImage(result=>{if(!result.saveToFile(Quickshell.env("PA_SOUL_WORKING_NATIVE_DIR")+"/working-display.png"))w.fail("source pixels");else if(!proof.choose())w.fail("choose target");});
            }else if(w.phase===1&&proof.active){
                w.phase++;composed.grabToImage(result=>{if(!result.saveToFile(Quickshell.env("PA_SOUL_WORKING_NATIVE_DIR")+"/working-proof.png"))w.fail("proof pixels");else if(!proof.toggle())w.fail("toggle");});
            }else if(w.phase===2&&!proof.active&&working.active){
                w.phase++;if(!archive.saveSelected(true))w.fail("archive save");
            }else if(w.phase===3&&!archive.busy&&doc.selectedBoard.archiveRef){
                w.phase++;if(!archive2.open(doc.selectedBoard.archiveRef))w.fail("cold open");
            }else if(w.phase===4&&working2.ready){
                if(w.canonical(doc2.selectedBoard.workingProfile)!==w.canonical(doc.selectedBoard.workingProfile)||w.canonical(doc2.exportSnapshot(doc2.selectedId).layers)!==w.rawMarks||doc2.selectedBoard.proofProfile){w.fail("source cold restore or window proof leak");return;}
                console.warn("ICC_WORKING_NATIVE_PASS",working2.profile.name,working2.profile.digest);Qt.exit(0);
            }
        }}
        Timer{running:true;interval:12000;onTriggered:w.fail("timeout "+w.phase)}
    }
}
