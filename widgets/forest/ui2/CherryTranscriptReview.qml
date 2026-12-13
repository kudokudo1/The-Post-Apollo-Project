import QtQuick
import QtQuick.Layouts
import "../../../components" as Shared
import "CherryInputDraft.js" as Draft

// Transient presentation of HyperVoice's exact reviewed reference.
// The mount supplies the existing binding's callbacks and a fresh capture.
// No persistent copy, microphone, conversation submit or transcript owner.
Item {
    id:root
    property bool granted:false
    property var captureProvider:null
    property var captureVerifier:null
    property var reviewer:null
    property var changer:null
    property var inserter:null
    property var allowedActions:[]
    // Mount changes this when its reviewed audio state or identity changes.
    property var reviewGeneration:null
    property var scope:null
    property var reference:null
    property string notice:""
    property bool checking:false
    readonly property bool ready:visible&&granted&&!!scope&&!!reference
    readonly property string reviewedText:ready?reference.text:""
    readonly property bool reviewOverBudget:ready&&!Draft.bounded(reviewedText,4096)
    function fitsDraft(c,text){
        return !!c&&Draft.insert(c.source,c.source,c.from,c.to,text,4096)!==null;
    }
    implicitHeight:ready?content.implicitHeight:0
    function clearPreview(){
        reference=null;scope=null;notice="";editor.text="";
    }
    function current(c){
        if(!visible||!granted||!c||typeof captureVerifier!=="function")return false;
        try{return captureVerifier(c)===true;}catch(_){return false;}
    }
    function refresh(){
        if(checking)return false;
        clearPreview();
        if(!visible||!granted||allowedActions.indexOf("REVIEW_TRANSCRIPT")<0
            ||typeof captureProvider!=="function"||typeof reviewer!=="function")return false;
        checking=true;
        try{
            const c=captureProvider();
            if(!current(c))return false;
            const ref=reviewer(c);
            if(!current(c)||!ref||typeof ref!=="object"||!Draft.reviewBounded(ref.text,4096)||!ref.text.trim())return false;
            scope=c;reference=ref;editor.text=ref.text;return true;
        }catch(_){clearPreview();return false;}
        finally{checking=false;}
    }
    function sameCapture(a,b){
        return !!a&&!!b&&a.lease===b.lease&&a.surface===b.surface
            &&a.surfaceEpoch===b.surfaceEpoch&&a.revision===b.revision
            &&a.source===b.source;
    }
    function perform(action,c,ref,text){
        if(checking||!ready||!current(c)||!sameCapture(c,scope)||ref!==reference
            ||allowedActions.indexOf(action)<0||typeof reviewer!=="function")return false;
        let accepted=false;
        let refusalNotice="TRANSCRIPT ACTION REFUSED";
        checking=true;
        try{
            // Re-observe exact custody at the gesture, not just equal text.
            if(reviewer(c)!==ref||!current(c))return false;
            if(action==="EDIT_TRANSCRIPT"){
                if(typeof changer!=="function"||!Draft.reviewBounded(text,4096)||!text.trim())return false;
                accepted=changer(c,ref,action,text)===true;
            }else if(action==="CLEAR_TRANSCRIPT"){
                if(typeof changer!=="function"||text!=="")return false;
                accepted=changer(c,ref,action,"")===true;
            }else if(action==="INSERT_TRANSCRIPT"){
                if(typeof inserter!=="function"||text!==ref.text)return false;
                if(!fitsDraft(c,text)){
                    refusalNotice="DRAFT BYTE LIMIT // EDIT DOWN OR SELECT TEXT TO REPLACE";
                }else{
                    // Mount must revalidate this exact ref and synchronously
                    // acknowledge the existing owner's insertion, never SEND.
                    accepted=inserter(c,ref)===true;
                }
            }else return false;
        }catch(_){accepted=false;}
        finally{checking=false;refresh();}
        if(!accepted&&ready)notice=refusalNotice;
        return accepted;
    }
    onReviewGenerationChanged:refresh()
    onGrantedChanged:if(granted)refresh();else clearPreview()
    onVisibleChanged:if(visible)refresh();else clearPreview()
    onAllowedActionsChanged:refresh()
    onCaptureProviderChanged:clearPreview()
    onCaptureVerifierChanged:clearPreview()
    onReviewerChanged:clearPreview()
    ColumnLayout {
        id:content
        width:parent.width
        visible:root.ready
        spacing:3
        Shared.GohuText {
            Layout.fillWidth:true
            text:"REVIEW TRANSCRIPT // NOT SENT"
            color:Shared.Colors.magenta
        }
        Shared.GohuText {
            Layout.fillWidth:true
            visible:root.reviewOverBudget
            text:"OVER DRAFT BYTE LIMIT // EDIT DOWN OR CLEAR"
            color:Shared.Colors.orange
            wrapMode:Text.WordWrap
        }
        Rectangle {
            Layout.fillWidth:true
            Layout.preferredHeight:80
            color:Shared.Colors.black
            border.color:Shared.Colors.cyan
            Flickable {
                anchors.fill:parent
                anchors.margins:5
                contentWidth:width
                contentHeight:editor.contentHeight
                clip:true
                TextEdit {
                    id:editor
                    width:parent.width
                    color:Shared.Colors.white
                    wrapMode:TextEdit.Wrap
                    textFormat:TextEdit.PlainText
                    readOnly:root.allowedActions.indexOf("EDIT_TRANSCRIPT")<0
                }
            }
        }
        Shared.GohuText {
            Layout.fillWidth:true
            visible:root.notice!==""
            text:root.notice
            color:Shared.Colors.orange
        }
        Flow {
            Layout.fillWidth:true
            spacing:4
            Repeater {
                model:["EDIT_TRANSCRIPT","INSERT_TRANSCRIPT","CLEAR_TRANSCRIPT"]
                Shared.ActionButton {
                    required property string modelData
                    property var captured:null
                    property var reviewed:null
                    width:86;height:30
                    label:modelData==="EDIT_TRANSCRIPT"?"APPLY EDIT":modelData==="CLEAR_TRANSCRIPT"?"CLEAR":"INSERT"
                    accentColor:modelData==="CLEAR_TRANSCRIPT"?Shared.Colors.red:Shared.Colors.cyan
                    available:root.ready&&root.allowedActions.indexOf(modelData)>=0
                        &&(modelData!=="INSERT_TRANSCRIPT"||(editor.text===root.reviewedText&&!root.reviewOverBudget))
                    onPressStateChanged:p=>{
                        if(p){captured=typeof root.captureProvider==="function"?root.captureProvider():null;reviewed=root.reference;}
                    }
                    onLeftClicked:{
                        root.perform(modelData,captured,reviewed,modelData==="CLEAR_TRANSCRIPT"?"":editor.text);
                        captured=null;reviewed=null;
                    }
                }
            }
        }
    }
}
