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
        W.SoulColorProofSession{id:proof;boardId:doc.selectedId;document:doc;supported:true}
        W.SoulColorProofSession{id:proof2;boardId:doc2.selectedId;document:doc2;supported:true}
        QtObject{
            id:fixturePicker
            property var owner:null
            function ownsGeneralPicker(who){return owner===who}
            function beginGeneralPick(who,spec,accepted,canceled){
                if(owner||spec.extensions.join(",")!=="icc,icm")return false;
                owner=who;Qt.callLater(()=>{owner=null;accepted([encodeURI("file://"+(Quickshell.env("PA_TEST_CMYK_ICC")||"/usr/share/ghostscript/iccprofiles/default_cmyk.icc"))])});return true;
            }
            function cancelGeneralPick(who,notify){if(owner!==who)return false;owner=null;return true}
        }
        property int phase:0
        property string rawMarks:""
        property var durable:null
        property var correction:({C:{version:2,kind:"curves",points:[0,32,64,96,128]},K:{version:2,kind:"levels",inputBlack:0,inputWhite:255,gamma:100,outputBlack:10,outputWhite:210}})
        property string rawLut:""
        function canonical(value){
            if(value===null||typeof value!=="object")return JSON.stringify(value);
            if(Array.isArray(value))return "["+value.map(canonical).join(",")+"]";
            return "{"+Object.keys(value).sort().map(k=>JSON.stringify(k)+":"+canonical(value[k])).join(",")+"}";
        }
        function fail(message){console.warn("ICC_PERSIST_FAIL",message,proof.notice,proof2.notice,archive.notice,archive2.notice);Qt.exit(7)}
        Component.onCompleted:{
            CredenzaFilePicker.endpoint=fixturePicker;
            if(!doc.beginStroke(25,25,"#00ff00",10,100,"pencil")||!doc.appendStroke(40,25)||!doc.commitStroke()){fail("stroke");return;}
            rawMarks=w.canonical(doc.exportSnapshot(doc.selectedId).layers)
            if(!doc.setPaperColor("#eeeeee")){fail("paper edit");return;}
            if(!proof.choose())fail("choose")
        }
        Timer{running:true;repeat:true;interval:50;onTriggered:{
            if(w.phase===0&&proof.active){
                if(doc.selectedBoard.proofProfile||w.canonical(doc.exportSnapshot(doc.selectedId).layers)!==w.rawMarks){w.fail("window before save");return;}
                w.rawLut=proof.result.lut;w.phase=10;if(!proof.changeTone(w.correction))w.fail("tone gesture");
            }else if(w.phase===10&&proof.active&&!proof.busy&&proof.result.tone){
                if(proof.result.lut===w.rawLut||doc.selectedBoard.proofProfile||w.canonical(proof.result.tone)!==w.canonical(w.correction)){w.fail("actual tone or transient");return;}
                w.phase=1;if(!proof.saveOnCanvas())w.fail("save gesture");
            }else if(w.phase===1&&proof.savedMatch&&!proof.busy){
                if(!doc.selectedBoard.proofProfile||proof.windowOverride||w.canonical(doc.exportSnapshot(doc.selectedId).layers)!==w.rawMarks){w.fail("saved proof/source");return;}
                w.durable=doc.selectedBoard.proofProfile;
                if(!doc.undoEdit()||doc.selectedBoard.metadata?.paperColor||w.canonical(doc.selectedBoard.proofProfile)!==w.canonical(w.durable)){w.fail("independent paper undo");return;}
                w.phase++;if(!archive.saveSelected(true))w.fail("archive save");
            }else if(w.phase===2&&!archive.busy&&doc.selectedBoard.archiveRef){
                w.phase++;if(!proof.changeTone(null))w.fail("window tone");
            }else if(w.phase===3&&proof.active&&!proof.busy&&!proof.result.tone){
                if(!proof.windowOverride||w.canonical(doc.selectedBoard.proofProfile)!==w.canonical(w.durable)){w.fail("window override leaked");return;}
                w.phase++;if(!archive2.open(doc.selectedBoard.archiveRef))w.fail("cold open");
            }else if(w.phase===4&&proof2.active&&!proof2.busy&&proof2.savedMatch){
                if(proof2.intent!=="relative"||w.canonical(doc2.selectedBoard.proofProfile)!==w.canonical(w.durable)||w.canonical(doc2.exportSnapshot(doc2.selectedId).layers)!==w.rawMarks){w.fail("cold proof/marks");return;}
                console.warn("ICC_TONE_NATIVE_PASS",proof2.intent,proof2.result.digest,JSON.stringify(proof2.result.tone));Qt.exit(0);
            }
        }}
        Timer{running:true;interval:12000;onTriggered:w.fail("timeout phase "+w.phase)}
    }
}
