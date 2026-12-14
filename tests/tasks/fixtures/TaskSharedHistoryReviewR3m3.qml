import QtQuick
import "../../../components"

// Unmounted review control: no IO or persistence. The host must submit the
// exact reviewed token and independently confirm the resulting write.
Column {
    id: review
    spacing: 6
    property int currentRevision: -1
    property string currentDigest: ""
    property bool available: false
    property var reviewed: null
    property bool submitted: false
    signal reviewRequested(string method)
    signal confirmRequested(var request)
    readonly property bool canConfirm: available && !submitted && reviewed!==null
        && reviewed.revision===currentRevision && reviewed.digest===currentDigest
    function reset() { reviewed=null;submitted=false }
    onCurrentRevisionChanged: reset()
    onCurrentDigestChanged: reset()
    onAvailableChanged: if(!available)reset()
    function request(method) {
        if(!available || submitted || !["undoShared","redoShared"].includes(method))return false
        reset()
        reviewRequested(method)
        return true
    }
    function accept(data) {
        if(!available || submitted || !data || data.scope!=="ALL_LOCAL_TASKS"
                || data.writeReady!==false || data.revision!==currentRevision
                || data.digest!==currentDigest || !/^[0-9a-f]{64}$/.test(data.targetDigest)
                || !["undoShared","redoShared"].includes(data.method)
                || !Array.isArray(data.changes) || data.changes.length>1000)return false
        const kinds=["project","task","folder","placement","origin"]
        for(const row of data.changes) {
            if(!row || !kinds.includes(row.kind) || !/^[ptb][1-9][0-9]*$/.test(row.id)
                    || !["add","remove","change"].includes(row.action)
                    || !Array.isArray(row.fields) || row.fields.some(x=>typeof x!=="string" || x.length>64)
                    || typeof row.beforeLabel!=="string" || typeof row.afterLabel!=="string"
                    || row.beforeLabel.length>160 || row.afterLabel.length>160)return false
        }
        for(const counts of [data.before,data.after]) {
            if(!counts || ["projects","tasks","folders","origins"].some(k=>!Number.isInteger(counts[k])
                || counts[k]<0 || counts[k]>200))return false
        }
        reviewed=JSON.parse(JSON.stringify(data))
        return true
    }
    function confirm() {
        if(!canConfirm)return false
        const p=reviewed
        submitted=true
        confirmRequested({surface:"RECOVERY",method:p.method,revision:p.revision,digest:p.digest,
                          args:{confirmed:true,targetDigest:p.targetDigest}})
        return true
    }
    Text {
        width:parent.width
        text:"GLOBAL HISTORY // TEST DATABASE"
        color:Colors.magenta;font.pixelSize:12
        textFormat:Text.PlainText
    }
    Row {
        spacing:4
        ActionButton {
            width:110;height:28;label:"REVIEW UNDO";accentColor:Colors.red
            available:review.available && !review.submitted
            onLeftClicked:review.request("undoShared")
        }
        ActionButton {
            width:110;height:28;label:"REVIEW REDO";accentColor:Colors.green
            available:review.available && !review.submitted
            onLeftClicked:review.request("redoShared")
        }
    }
    Text {
        width:parent.width
        text:review.reviewed ? "ALL LOCAL TASKS // REV "+review.reviewed.revision
             : "SELECT HISTORY ACTION TO REVIEW"
        color:Colors.yellow;textFormat:Text.PlainText;wrapMode:Text.Wrap
    }
    Text {
        width:parent.width
        visible:review.reviewed!==null
        text:review.reviewed ? ["projects","tasks","folders","origins"].map(k=>
             k.toUpperCase()+" "+review.reviewed.before[k]+" → "+review.reviewed.after[k]).join("  |  ") : ""
        color:Colors.white;textFormat:Text.PlainText;wrapMode:Text.Wrap
    }
    Flickable {
        width:parent.width;height:review.reviewed?220:0;clip:true
        contentWidth:width;contentHeight:rows.height
        Column {
            id:rows;width:parent.width;spacing:3
            Repeater {
                model:review.reviewed?review.reviewed.changes:[]
                delegate:Text {
                    required property var modelData
                    width:rows.width
                    text:modelData.action.toUpperCase()+" "+modelData.kind.toUpperCase()+" "+modelData.id
                        +(modelData.beforeLabel || modelData.afterLabel ? " // "+modelData.beforeLabel+" → "+modelData.afterLabel : "")
                        +(modelData.fields.length ? " // "+modelData.fields.join(", ") : "")
                    color:modelData.action==="remove"?Colors.red:modelData.action==="add"?Colors.green:Colors.yellow
                    textFormat:Text.PlainText;wrapMode:Text.Wrap;font.pixelSize:10
                }
            }
        }
    }
    Row {
        spacing:4
        ActionButton {
            width:135;height:28;label:"CONFIRM RESTORE";accentColor:Colors.green
            available:review.canConfirm
            onLeftClicked:review.confirm()
        }
        ActionButton {
            width:85;height:28;label:"CANCEL";accentColor:Colors.red
            available:review.reviewed!==null && !review.submitted
            onLeftClicked:review.reset()
        }
    }
}
