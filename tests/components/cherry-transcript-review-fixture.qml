import QtQuick
import QtQuick.Window
import Quickshell
import "widgets/forest/ui2" as UI
ShellRoot {
    id:root
    property bool failed:false
    property var lease:Object.freeze({id:"fixture"})
    property var reviewed:Object.freeze({text:"exact reviewed text"})
    property int revision:1
    property string surface:"VOICE"
    property bool allow:true
    property int inserts:0
    property int changes:0
    function check(ok,reason){if(!ok){failed=true;console.error("CHERRY_REVIEW_FAIL "+reason);}}
    function capture(){return Object.freeze({lease:lease,surface:surface,surfaceEpoch:1,revision:revision,source:"draft",from:0,to:0});}
    function current(c){return allow&&c&&c.lease===lease&&c.surface===surface&&c.revision===revision;}
    Window {
        visible:true;width:440;height:240
        UI.CherryTranscriptReview {
            id:panel
            width:parent.width
            height:implicitHeight
            captureProvider:()=>root.capture()
            captureVerifier:c=>root.current(c)
            reviewer:c=>root.current(c)?root.reviewed:null
            changer:(c,ref,a,text)=>{
                if(!root.current(c)||ref!==root.reviewed)return false;
                root.changes++;
                root.reviewed=a==="CLEAR_TRANSCRIPT"?null:Object.freeze({text:text});
                return true;
            }
            inserter:(c,ref)=>{
                if(!root.current(c)||ref!==root.reviewed)return false;
                root.inserts++;root.reviewed=null;return true;
            }
        }
    }
    Timer {
        interval:200;running:true;repeat:false
        onTriggered:{
            panel.allowedActions=["REVIEW_TRANSCRIPT","EDIT_TRANSCRIPT","CLEAR_TRANSCRIPT","INSERT_TRANSCRIPT"];
            root.check(!panel.ready&&!panel.reviewedText,"default held");
            panel.granted=true;panel.reviewGeneration=1;
            root.check(panel.ready&&panel.reviewedText==="exact reviewed text","exact reviewed reference displayed");
            const c=root.capture(),old=root.reviewed;
            root.check(!panel.perform("CLEAR_TRANSCRIPT",c,{text:old.text},""),"copied reference refused");
            root.check(panel.perform("EDIT_TRANSCRIPT",c,old,"edited text")&&panel.reviewedText==="edited text","edit acknowledged and refreshed");
            root.check(!panel.perform("INSERT_TRANSCRIPT",c,old,old.text),"stale reviewed reference refused");
            root.revision++;
            root.check(!panel.perform("CLEAR_TRANSCRIPT",c,root.reviewed,""),"stale draft refused");
            panel.reviewGeneration=2;
            root.check(panel.perform("INSERT_TRANSCRIPT",root.capture(),root.reviewed,"edited text")&&root.inserts===1&&!panel.ready,"exact insert acknowledged once");
            root.reviewed=Object.freeze({text:"second"});
            panel.reviewGeneration=3;
            root.check(panel.perform("CLEAR_TRANSCRIPT",root.capture(),root.reviewed,"")&&root.changes===2&&!panel.ready,"clear reviewed text only");
            const large="\u00e9".repeat(2049);
            root.reviewed=Object.freeze({text:large});
            panel.reviewGeneration=30;
            const largeRef=root.reviewed;
            root.check(panel.ready&&panel.reviewedText===large&&panel.reviewOverBudget,"full Unicode capture retained above byte cap");
            root.check(!panel.perform("INSERT_TRANSCRIPT",root.capture(),largeRef,large)
                &&root.inserts===1&&root.reviewed===largeRef&&panel.reviewedText===large,"oversized insert retains exact original");
            root.check(!panel.perform("EDIT_TRANSCRIPT",root.capture(),largeRef,"\ud800"),"lone surrogate refused");
            root.check(panel.perform("EDIT_TRANSCRIPT",root.capture(),largeRef,"\ud83d\ude00"+"\u00e9".repeat(2043))
                &&panel.ready&&!panel.reviewOverBudget,"explicit valid supplementary-plane edit down");
            root.check(panel.perform("INSERT_TRANSCRIPT",root.capture(),root.reviewed,root.reviewed.text)
                &&root.inserts===2&&!panel.ready,"edited combined draft fits");
            const tight="a".repeat(4096);
            root.reviewed=Object.freeze({text:tight});
            panel.reviewGeneration=31;
            root.check(panel.ready&&!panel.reviewOverBudget&&!panel.perform("INSERT_TRANSCRIPT",root.capture(),root.reviewed,tight)
                &&root.inserts===2&&panel.reviewedText===tight
                &&panel.notice==="DRAFT BYTE LIMIT // EDIT DOWN OR SELECT TEXT TO REPLACE",
                "combined existing draft limit retained with actionable notice");
            root.check(panel.perform("CLEAR_TRANSCRIPT",root.capture(),root.reviewed,"")&&!panel.ready,"oversize clear explicit");
            root.reviewed=Object.freeze({text:"\ud800"});
            panel.reviewGeneration=32;
            root.check(!panel.ready&&!panel.reviewedText,"invalid Unicode capture hidden");
            root.reviewed=Object.freeze({text:"private"});
            panel.reviewGeneration=4;
            panel.granted=false;
            root.check(!panel.ready&&!panel.reviewedText&&!panel.reference,"authority loss removes preview");
            if(!root.failed)console.info("CHERRY_REVIEW_PASS");
            Qt.quit();
        }
    }
}
