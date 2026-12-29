import QtQuick
import "../components"

Item {
    id:pane
    objectName:"creationStationLoadoutPane"
    required property var owner
    required property var captureCurrent
    readonly property var entries:owner?.snapshot?.loadouts??[]
    readonly property bool ready:!!owner&&!owner.busy&&!!owner.snapshot&&["ready","empty"].includes(owner.snapshot.userStatus)
    property string selectedId:""
    property string title:""
    property var opened:null
    property string notice:"PARTIAL LIVE APPEARANCE // NO APPLY"
    readonly property var selectedEntry:entries.find(entry=>entry.id===selectedId)??null
    readonly property bool validName:title.trim().length>0&&title.length<=96&&!/[\x00-\x1f\x7f-\x9f\u2028\u2029]/.test(title)
    readonly property bool maySave:ready&&validName&&typeof captureCurrent==="function"
    function select(entry){selectedId=entry.id;title=entry.name;opened=null;notice="SELECTED // INSPECT OR CAPTURE NEW REVISION"}
    function save(){
        if(!maySave)return false;
        // This exact user click is the sole live capture trigger.
        let draft=null;
        try { draft=captureCurrent(); } catch(error) { notice="LIVE CAPTURE UNAVAILABLE";return false; }
        if(!draft){notice="LIVE REGISTRY UNAVAILABLE";return false;}
        return owner.save({operation:"save-loadout",displayName:title,draft:draft,
            sourceRef:selectedEntry?.name===title?selectedEntry.ref:null,expected:owner.snapshot.archiveReceipt});
    }
    Connections {
        target:pane.owner;ignoreUnknownSignals:true
        function onLoadoutOpened(entry){pane.opened=entry;pane.notice="INSPECTING EXACT SAVED RECEIPT // NOT ACTIVE";}
        function onPublished(result,submitted){
            if(submitted.operation!=="save-loadout")return;
            pane.selectedId=result.published.id;
            pane.opened={kind:"loadout",ref:result.published,document:result.document,name:result.displayName};
            pane.notice="CAPTURE SAVED // NOT ACTIVE";
        }
    }
    Item {
        id:left
        width:Math.floor(parent.width*.45);height:parent.height
        GohuText {id:catalogTitle;text:"LOADOUTS // "+pane.entries.length;font.pixelSize:10;color:Colors.white}
        ModeButton {
            id:refresh;objectName:"creationStationLoadoutRefresh"
            anchors.top:parent.top;anchors.right:parent.right;width:64;height:21
            textOnly:true;bordered:false;labelText:"Refresh";labelFontSize:10
            enabled:!!pane.owner&&!pane.owner.busy;onTriggered:pane.owner.read()
        }
        Item {
            id:listHost
            anchors.top:refresh.bottom;anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.right:parent.right;anchors.topMargin:4
            ListView {
                id:list
                objectName:"creationStationLoadoutCatalog"
                anchors.fill:parent;anchors.rightMargin:listRail.reservedExtent+2
                model:pane.entries;clip:true;spacing:3;boundsBehavior:Flickable.StopAtBounds
                delegate:ActionButton {
                    required property var modelData
                    objectName:"creationStationLoadoutEntry_"+modelData.id
                    width:list.width;height:24;contentPadding:6;label:modelData.name+" // R"+modelData.ref.revision
                    labelTextFormatter:value=>String(value).replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;")
                    labelPixelSize:10;labelHorizontalAlignment:Text.AlignLeft
                    selected:pane.selectedId===modelData.id;accentColor:Colors.blue
                    acceptedButtons:Qt.LeftButton;keyboardActivationSignal:"leftClicked"
                    activeFocusOnTab:visible&&enabled
                    onLeftClicked:pane.select(modelData);Keys.onReturnPressed:pane.select(modelData)
                    onWheel:wheel=>listRail.handleWheel(wheel)
                }
            }
            NeonScrollBar {id:listRail;flickable:list;geometryMode:"box";geometryHost:listHost;visible:scrollable}
        }
    }
    Rectangle {
        id:divider
        x:left.width+6;width:1
        anchors.top:parent.top;anchors.bottom:parent.bottom
        color:Colors.white
        PrismBorderGlow {anchors.centerIn:parent;width:divider.height;height:1;rotation:90;divider:true;compact:true}
    }
    Item {
        id:right
        anchors.left:left.right;anchors.leftMargin:12;anchors.right:parent.right;anchors.top:parent.top;anchors.bottom:parent.bottom
        GohuText {
            id:heading
            anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
            text:"CAPTURE CURRENT LOADOUT // PARTIAL";color:Colors.white;font.pixelSize:10;elide:Text.ElideRight
        }
        Row {
            id:actions;anchors.top:heading.bottom;anchors.topMargin:5;anchors.left:parent.left;anchors.right:parent.right
            height:29;spacing:4
            SurfaceFrame {
                width:Math.max(1,parent.width-112);height:parent.height;fillColor:Colors.black;borderColor:Colors.cyan
                PromptCompactInput {
                    objectName:"creationStationLoadoutName"
                    anchors.fill:parent;anchors.margins:4;text:pane.title;onTextEdited:pane.title=text
                    color:Colors.white;font.pixelSize:12;useNativeCaret:true;maximumLength:96
                    verticalAlignment:TextInput.AlignVCenter;accessibleName:"Loadout name"
                }
            }
            SaveButton {
                objectName:"creationStationLoadoutSave";width:46;height:parent.height;available:pane.maySave;enabled:available
                onSaveRequested:pane.save()
            }
            ModeButton {
                objectName:"creationStationLoadoutOpen";width:58;height:parent.height;textOnly:true;labelText:"Inspect";labelFontSize:10
                enabled:pane.ready&&!!pane.selectedEntry
                onTriggered:pane.owner.openLoadout(pane.selectedEntry.ref)
            }
        }
        GohuText {
            id:status
            objectName:"creationStationLoadoutStatus"
            anchors.top:actions.bottom;anchors.topMargin:4;anchors.left:parent.left;anchors.right:parent.right
            text:owner?.busy?"CAPTURING / READING":!pane.ready?"ARCHIVE UNAVAILABLE // "+(owner?.snapshot?.archiveReason??"READ NOT READY"):
                owner?.notice||pane.notice
            color:Colors.cyan;font.pixelSize:10;elide:Text.ElideRight;textFormat:Text.PlainText
        }
        Flickable {
            id:manifest
            anchors.top:status.bottom;anchors.topMargin:5;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
            anchors.rightMargin:manifestRail.reservedExtent+2
            contentWidth:width;contentHeight:receipt.implicitHeight;clip:true
            boundsBehavior:Flickable.StopAtBounds
            GohuText {
                id:receipt;objectName:"creationStationLoadoutReceipt"
                width:manifest.width;wrapMode:Text.Wrap;font.pixelSize:10;color:Colors.white;textFormat:Text.PlainText
                text:{
                    const d=pane.opened?.document;
                    if(!d)return "SAVE reads the current mounted shared palette, material/effect tokens, registered widget chassis and Projector-family module recipes.\n\nNot a complete desktop backup. No widget content, geometry, icons, external apps or activation. Nothing is captured until Save.";
                    let lines=["SAVED // "+pane.opened.name+" R"+pane.opened.ref.revision,
                        "COVERAGE // "+d.widgets.filter(w=>w.status==="captured").length+"/"+d.widgets.length+" registered widget frames; "+d.modules.filter(m=>m.status==="captured").length+"/"+d.modules.length+" supported modules",
                        "PALETTE // "+Object.keys(d.palette).map(k=>k+" "+d.palette[k]).join(" · "),
                        "SHARED // "+Object.keys(d.shared.tokens).length+" resolved effect values; four named material recipes"];
                    for(const key of Object.keys(d.shared.materials)){
                        const m=d.shared.materials[key];lines.push("MATERIAL "+key+" "+m.base+" / "+m.edge+" / "+m.highlight+" / "+m.recess);
                    }
                    lines.push("EFFECTS // "+Object.keys(d.shared.tokens).map(k=>k+" "+d.shared.tokens[k]).join(" · "));
                    for(const w of d.widgets){
                        lines.push(w.id+" // "+w.status.toUpperCase());
                        for(const f of w.frames)lines.push("  "+f.variant+" fill "+f.fill.color+" / border "+f.border.color+" "+f.border.width+"px"
                            +(f.heading?.font?" / "+f.heading.font.resolvedFamily+" "+f.heading.font.pixelSize+"px":" / heading omitted"));
                    }
                    for(const m of d.modules)lines.push(m.id+" module // "+m.status.toUpperCase()
                        +(m.recipe?" / idle fill "+m.recipe.paint[0].fill+" border "+m.recipe.paint[0].border+" / spectral "+m.recipe.rearStrength+" / "+m.recipe.frontStrength:""));
                    lines.push("OMISSIONS // "+d.omissions.join(" · "));
                    return lines.join("\n");
                }
            }
        }
        NeonScrollBar {
            id:manifestRail;flickable:manifest;geometryMode:"box";geometryHost:right
            visible:scrollable
        }
    }
}
