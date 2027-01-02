import QtQuick
import "../components"

Item {
    id:pane
    objectName:"creationStationLoadoutPane"
    required property var owner
    required property var captureCurrent
    required property var session
    property bool editRequested:false
    property bool consumerOpen:false
    Connections {
        target:pane.session
        function onLoadoutActiveChanged() { if(pane.session.loadoutActive)pane.consumerOpen=false; }
    }
    readonly property var entries:(owner?.snapshot?.factoryLoadouts??[]).concat(owner?.snapshot?.loadouts??[])
    readonly property bool ready:!!owner&&!owner?.busy&&!!owner.snapshot&&["ready","empty"].includes(owner.snapshot.userStatus)
    property string selectedId:""
    property string title:session.loadoutEntry?.bundled?session.loadoutEntry.name+" Copy":session.loadoutEntry?.name??""
    property var opened:null
    property string notice:"PARTIAL LIVE APPEARANCE // NO APPLY"
    readonly property var selectedEntry:entries.find(entry=>entry.id===selectedId)??null
    readonly property bool validName:title.trim().length>0&&title.length<=96&&!/[\x00-\x1f\x7f-\x9f\u2028\u2029]/.test(title)
    readonly property bool maySave:ready&&validName&&(session.factoryLoadout?!!session.currentLookDocument&&!session.lookSaveBlock&&(!session.loadoutEntry?.bundled||title.trim().toLowerCase()!=="original post apollo"):session.loadoutActive?!!session.currentLoadoutEdit&&(!session.loadoutEntry?.bundled||pane.title.trim().toLowerCase()!==session.loadoutEntry?.name.toLowerCase()):!selectedEntry?.bundled&&typeof captureCurrent==="function")
    function select(entry){if(session.loadoutActive)return;selectedId=entry.id;title=entry.name;opened=null;notice="SELECTED // INSPECT, EDIT OR CAPTURE NEW REVISION"}
    function save(){
        if(!maySave)return false;
        if(session.factoryLoadout)return owner.save({operation:"save-loadout-starter",displayName:title,
            sharedLook:session.currentLookDocument,sourceRef:session.loadoutEntry.ref,expected:owner.snapshot.archiveReceipt});
        if(session.loadoutActive)return owner.save({operation:"save-loadout-edit",displayName:title,
            edit:session.currentLoadoutEdit,sourceRef:session.loadoutEntry.ref,expected:owner.snapshot.archiveReceipt});
        // This exact user click is the sole live capture trigger.
        let draft=null;
        try { draft=captureCurrent(); } catch(error) { notice="LIVE CAPTURE UNAVAILABLE";return false; }
        if(!draft){notice="LIVE REGISTRY UNAVAILABLE";return false;}
        return owner.save({operation:"save-loadout",displayName:title,draft:draft,
            sourceRef:selectedEntry?.name===title?selectedEntry.ref:null,expected:owner.snapshot.archiveReceipt});
    }
    Connections {
        target:pane.owner;ignoreUnknownSignals:true
        function onLoadoutOpened(entry){
            if(pane.editRequested){pane.editRequested=false;pane.session.beginLoadout(entry);return;}
            pane.opened=entry;pane.notice="INSPECTING EXACT SAVED RECEIPT // NOT ACTIVE";
        }
        function onPublished(result,submitted){
            if(!["save-loadout","save-loadout-edit","save-loadout-starter"].includes(submitted.operation))return;
            pane.selectedId=result.published.id;
            pane.opened={kind:"loadout",ref:result.published,document:result.document,name:result.displayName};
            pane.notice="CAPTURE SAVED // NOT ACTIVE";
        }
    }
    Item {
        id:left
        width:Math.floor(parent.width*.45);height:parent.height
        GohuText {id:catalogTitle;text:"LOADOUTS // "+pane.entries.length+(owner?.snapshot?.factoryStatus==="unavailable"?" // FACTORY UNAVAILABLE":"");font.pixelSize:10;color:Colors.white}
        ModeButton {
            id:newCapture;objectName:"creationStationLoadoutNewCapture"
            anchors.top:parent.top;anchors.right:refresh.left;anchors.rightMargin:3;width:44;height:21
            textOnly:true;labelText:"New";labelFontSize:10
            enabled:pane.ready&&!session.loadoutActive
            onTriggered:{pane.consumerOpen=false;pane.selectedId="";pane.title="";pane.opened=null;pane.notice="NAME A NEW LIVE CAPTURE";}
        }
        ModeButton {
            id:refresh;objectName:"creationStationLoadoutRefresh"
            anchors.top:parent.top;anchors.right:parent.right;width:64;height:21
            textOnly:true;bordered:false;resetArtwork: true; repeatLifecycle: pane.owner?.readLifecycle ?? null; labelText:"Refresh";labelFontSize:10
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
                    width:list.width;height:24;contentPadding:6;label:modelData.name+(modelData.bundled?(modelData.default?" // FACTORY DEFAULT":" // FACTORY"):" // R"+modelData.ref.revision)
                    labelTextFormatter:value=>String(value).replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;")
                    labelPixelSize:10;labelHorizontalAlignment:Text.AlignLeft
                    selected:pane.selectedId===modelData.id;accentColor:Colors.blue
                    enabled:!session.loadoutActive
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
            text:session.factoryLoadout?"FACTORY-DERIVED SHARED DEFAULT // NOT ALL WIDGETS":session.loadoutActive?"EDIT LOADOUT // SHARED PALETTE + SELECTED TARGET":"CAPTURE CURRENT LOADOUT // PARTIAL";color:Colors.white;font.pixelSize:10;elide:Text.ElideRight
        }
        Row {
            id:actions;anchors.top:heading.bottom;anchors.topMargin:5;anchors.left:parent.left;anchors.right:parent.right
            height:29;spacing:4
            SurfaceFrame {
                width:Math.max(1,parent.width-162);height:parent.height;fillColor:Colors.black;borderColor:Colors.cyan
                PromptCompactInput {
                    objectName:"creationStationLoadoutName"
                    anchors.fill:parent;anchors.margins:4;text:pane.title;onTextEdited:pane.title=text
                    color:Colors.white;font.pixelSize:12;useNativeCaret:false;maximumLength:96
                    verticalAlignment:TextInput.AlignVCenter;accessibleName:"Loadout name"
                }
            }
            SaveButton {
                objectName:"creationStationLoadoutSave";width:46;height:parent.height;available:pane.maySave;enabled:available
                saved:verifiedArchive(pane.owner,pane.session.loadoutEntry?.ref,pane.entries,pane.ready&&pane.session.loadoutActive&&!pane.session.loadoutEntry?.bundled&&!pane.session.loadoutDirty&&pane.title===pane.session.loadoutEntry?.name)
                onSaveRequested:pane.save()
            }
            ModeButton {
                objectName:"creationStationLoadoutOpen";width:58;height:parent.height;textOnly:true;labelText:"Inspect";labelFontSize:10
                enabled:pane.ready&&!!pane.selectedEntry&&!session.loadoutActive
                onTriggered:pane.owner.openLoadout(pane.selectedEntry.ref)
            }
            ModeButton {
                objectName:"creationStationLoadoutEdit";width:46;height:parent.height;textOnly:true
                labelText:session.loadoutActive?"Close":"Edit";labelFontSize:10
                enabled:pane.ready&&(session.loadoutActive?!session.loadoutDirty:!!pane.selectedEntry)
                onTriggered:{
                    if(session.loadoutActive){session.endLoadout();return;}
                    pane.editRequested=true;
                    if(!pane.owner.openLoadout(pane.selectedEntry.ref))pane.editRequested=false;
                }
            }
        }
        GohuText {
            id:status
            objectName:"creationStationLoadoutStatus"
            anchors.top:actions.bottom;anchors.topMargin:4;anchors.left:parent.left;anchors.right:parent.right
            text:owner?.busy?"CAPTURING / READING":!pane.ready?"ARCHIVE UNAVAILABLE // "+(owner?.snapshot?.archiveReason??"READ NOT READY"):
                session.loadoutActive?(owner?.notice||session.loadoutNotice):(session.loadoutNotice||owner?.notice||pane.notice)
            color:Colors.cyan;font.pixelSize:10;elide:Text.ElideRight;textFormat:Text.PlainText
        }
        Item {
            id:consumerToggle
            anchors.top:status.bottom;anchors.topMargin:visible?4:0
            anchors.left:parent.left;anchors.right:parent.right
            visible:!session.loadoutActive&&!!pane.selectedEntry;height:visible?24:0
            readonly property bool previewAvailable:!!pane.selectedEntry&&(pane.owner?.snapshot?.consumerTargets?.length??0)>0
                &&typeof pane.owner?.previewConsumer==="function"
            ModeButton {
                objectName:!pane.consumerOpen?"creationStationLoadoutConsumers":""
                anchors.fill:parent;visible:!pane.consumerOpen
                textOnly:true;labelText:"CONSUMER PREVIEWS";labelFontSize:10
                enabled:consumerToggle.previewAvailable
                onTriggered:pane.consumerOpen=true
            }
            BackDaggerButton {
                objectName:pane.consumerOpen?"creationStationLoadoutConsumers":""
                anchors.fill:parent;visible:pane.consumerOpen
                Accessible.name:"Back to loadout"
                keyboardActivationSignal:"leftClicked"
                onBackRequested:pane.consumerOpen=false
            }
        }

        Row {
            id:targetTools;anchors.top:consumerToggle.bottom;anchors.topMargin:consumerToggle.visible?0:4
            anchors.left:parent.left;anchors.right:parent.right
            visible:session.loadoutActive;height:visible?24:0;spacing:4
            ModeButton {
                objectName:"creationStationLoadoutTarget"
                width:Math.max(1,parent.width-118);height:parent.height
                textOnly:true;labelFontSize:9
                labelText:session.factoryLoadout?"SHARED DEFAULT":session.loadoutTarget?.label??"NO EDITABLE HEADING"
                enabled:session.loadoutTargets.length>1&&!owner?.busy
                onTriggered:{
                    const targets=session.loadoutTargets, current=targets.findIndex(t=>t.widgetId===session.loadoutTarget?.widgetId&&t.frameIndex===session.loadoutTarget?.frameIndex);
                    session.selectLoadoutTarget(targets[(current+1)%targets.length]);
                }
            }
            ModeButton {
                objectName:"creationStationLoadoutFonts";width:54;height:parent.height
                textOnly:true;labelText:"Fonts";labelFontSize:10;enabled:session.factoryLoadout||!!session.loadoutTarget?.fontEditable
                onTriggered:{session.selectedMagickModeId="fonts";session.selectWorkshopMode("textures")}
            }
            ModeButton {
                objectName:"creationStationLoadoutDiscard";width:56;height:parent.height
                textOnly:true;labelText:"Discard";labelFontSize:10;enabled:session.loadoutDirty&&!owner?.busy
                onTriggered:session.endLoadout()
            }
        }
        Loader {
            objectName:"creationStationConsumerPreviewLoader"
            anchors.top:targetTools.bottom;anchors.topMargin:5;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
            active:pane.consumerOpen&&!session.loadoutActive&&!!pane.selectedEntry
            visible:active
            sourceComponent:CreationStationConsumerPreviewPane {
                owner:pane.owner
                sourceRef:pane.selectedEntry?.ref??null
            }
        }
        Flickable {
            id:manifest
            visible:!pane.consumerOpen||session.loadoutActive||!pane.selectedEntry
            anchors.top:targetTools.bottom;anchors.topMargin:5;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
            anchors.rightMargin:manifestRail.reservedExtent+2
            contentWidth:width;contentHeight:receipt.implicitHeight;clip:true
            boundsBehavior:Flickable.StopAtBounds
            GohuText {
                id:receipt;objectName:"creationStationLoadoutReceipt"
                width:manifest.width;wrapMode:Text.Wrap;font.pixelSize:10;color:Colors.white;textFormat:Text.PlainText
                text:{
                    const d=session.factoryLoadout?session.loadoutEntry.document:session.loadoutActive?session.currentLoadoutDocument:pane.opened?.document;
                    if(d?.version===3){
                        const l=session.factoryLoadout?session.currentLookDocument:d.sharedLook;
                        if(!l)return "SHARED DEFAULT // FINISH EDIT";
                        return "BUNDLED SHARED DEFAULT SOURCE // "+l.scope.reference+"\nPALETTE "+Object.keys(l.sections.color.document.palette).map(k=>k+" "+l.sections.color.document.palette[k]).join(" · ")
                            +"\nTYPE "+l.sections.fonts.family+" "+l.sections.fonts.pixelSize+"px / "+l.sections.fonts.colorRole
                            +"\nCANVAS radius "+l.sections.canvas.radius+" / chamfer "+l.sections.canvas.chamferCut
                            +"\nTEXTURE "+(l.sections.textures.recipe?"editor recipe":"none")
                            +"\nCOVERAGE // SHARED DEFAULT ONLY, NO INDIVIDUAL WIDGET OR MODULE INVENTORY. Exclusions: "+l.scope.exclusions.join(" · ")
                            +(session.lookSaveBlock?"\nSAVE BLOCK // "+session.lookSaveBlock:"");
                    }
                    if(!d)return "SAVE reads the current mounted shared palette, material/effect tokens, registered widget chassis and Projector-family module recipes.\n\nNot a complete desktop backup. No widget content, geometry, icons, external apps or activation. Nothing is captured until Save.";
                    const entry=session.loadoutActive?session.loadoutEntry:pane.opened;
                    let lines=[(session.loadoutActive?"DRAFT FROM // ":"SAVED // ")+entry.name+" R"+entry.ref.revision,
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
                    if(session.loadoutActive)lines.push("EDITABLE // SHARED PALETTE, SELECTED MANAGED HEADING. FRAME PAINT AND GLOW VIA CANVAS/FX. UNMAPPED RECORDS READ ONLY.");
                    lines.push("OMISSIONS // "+d.omissions.join(" · "));
                    return lines.join("\n");
                }
            }
        }
        NeonScrollBar {
            id:manifestRail;flickable:manifest;geometryMode:"box";geometryHost:right
            visible:manifest.visible&&scrollable
        }
    }
}
