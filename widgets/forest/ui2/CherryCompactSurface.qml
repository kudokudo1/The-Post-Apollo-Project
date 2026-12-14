import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../../components" as Shared
import "../.." as ForestWidgets
import "CherryInputDraft.js" as Draft
import "../../ForestChatSessionPolicy.js" as ChatSessions

// Held presentation candidate. The mounting owner must authenticate each
// gesture, resolve attachments and provide actual audio/transport custody.
// Changing surface never sends, plays, captures or ends a conversation.
Item {
    id: root
    property alias editor: draftField.editor
    readonly property var surfaces: ["CHAT","VOICE","HISTORY","SETTINGS"]
    property string surface: "CHAT"
    property string chatDraft: ""
    property string voiceDraft: ""
    property double chatRevision: 0
    property double voiceRevision: 0
    property alias conversationClient: conversation
    property alias historyPanel: history
    property var historyRecords: []
    property var historyObservation: null
    property var verifyHistoryObservation: null
    property bool historyObservationCurrent: false
    signal historyConversationRequested(var observation, string sessionId, double revision)
    function retireHistoryObservation() {
        historyObservationCurrent=false;historyObservation=null;historyRecords=[];
    }
    // One mounting preference owner; all values are observation-only.
    property alias settingsPanel: settings
    property var statusObservation:null
    // Tree identity and conversation identity are distinct. No generic
    // CHAT selector and no inferred clone, session or provider authority.
    readonly property string activeTreeKey:"CHERRY"
    readonly property var nonChatModes:surfaces.filter(mode=>mode!=="CHAT")
    readonly property var upperModes:nonChatModes.filter(mode=>mode!=="SETTINGS")
    // Forest uses a 30px footer, a 13px bottom clearance, a 46px
    // Coffee rail with 4px composer and 7px outside gaps.
    readonly property int chatBottomGap:Shared.VisualLanguage.forestComposerBottomGap
    readonly property int coffeeLeftGap:Shared.VisualLanguage.forestCoffeeComposerGap
    // The compact chassis adds its own inset; bring the rail face to the edge.
    readonly property int coffeeRightGap:Math.max(0,Shared.VisualLanguage.forestCoffeeOuterGap-6)
    readonly property bool statusRailVisible:visible&&surface==="CHAT"
    // Mounting canonical owner must supply a current Tree-scoped catalog
    // and exact verifier/dispatcher. The local reader never creates one.
    property var activeChatObservation:null
    property var verifyActiveChatObservation:null
    property var activeChatRequest:null
    property double activeChatGeneration:0
    onActiveChatObservationChanged:activeChatGeneration++
    onVerifyActiveChatObservationChanged:activeChatGeneration++
    onActiveChatRequestChanged:activeChatGeneration++
    function captureActiveChat(action,id,revision) {
        const o=activeChatObservation;
        const verifier=verifyActiveChatObservation,request=activeChatRequest;
        if(!statusRailVisible||!o||o.treeKey!==activeTreeKey||!Array.isArray(o.records)
            ||!Array.isArray(o.actions)||o.actions.indexOf(action)<0
            ||typeof verifier!=="function"||(action!=="LIST"&&typeof request!=="function"))return null;
        const rows=ChatSessions.openSessions(o.records,activeTreeKey);
        if(action==="SELECT"&&!rows.some(row=>row.session_id===id&&row.revision===revision))return null;
        if(["LIST","NEW","SELECT"].indexOf(action)<0)return null;
        const c=Object.freeze({observation:o,records:o.records,actions:o.actions,
            tree:activeTreeKey,generation:activeChatGeneration,epoch:surfaceEpoch,
            verifier:verifier,request:request,action:action,id:id,revision:revision});
        return verifyActiveChatCapture(c)?c:null;
    }
    function activeChatCaptureCurrent(c) {
        return !!c&&statusRailVisible&&c.tree===activeTreeKey&&c.generation===activeChatGeneration
            &&c.epoch===surfaceEpoch&&c.observation===activeChatObservation
            &&c.records===activeChatObservation.records&&c.actions===activeChatObservation.actions
            &&c.verifier===verifyActiveChatObservation&&c.request===activeChatRequest
            &&c.actions.indexOf(c.action)>=0;
    }
    function verifyActiveChatCapture(c) {
        if(!activeChatCaptureCurrent(c))return false;
        try{return c.verifier(c.observation,c.tree,c.action,c.id,c.revision)===true
            &&activeChatCaptureCurrent(c);}catch(_){return false;}
    }
    function performActiveChat(c) {
        if(!c||["NEW","SELECT"].indexOf(c.action)<0||!verifyActiveChatCapture(c))return false;
        if(c.action==="SELECT"&&!ChatSessions.openSessions(c.records,c.tree)
            .some(row=>row.session_id===c.id&&row.revision===c.revision))return false;
        try{return c.request(c.observation,c.tree,c.action,c.id,c.revision,
            ()=>root.activeChatCaptureCurrent(c))===true;}catch(_){return false;}
    }
    readonly property bool activeChatListCurrent:!!captureActiveChat("LIST","",-1)
    readonly property bool newChatAvailable:activeChatListCurrent&&!!captureActiveChat("NEW","",-1)
    readonly property bool activeChatSelectionAvailable:activeChatListCurrent
        &&!!activeChatObservation&&activeChatObservation.actions.indexOf("SELECT")>=0
        &&typeof activeChatRequest==="function"
    readonly property bool statusInventoryKnown:!!statusObservation
        && ["NOT_CHECKED","CHECKING","REACHABLE","UNAVAILABLE","STALE"].includes(statusObservation.inventoryStatus)
        && Number.isSafeInteger(statusObservation.discoveredModels)
        && statusObservation.discoveredModels>=0 && typeof statusObservation.selectedModel==="string"
    property bool modelPopupOpen: false
    property bool voicePopupOpen: false
    signal modelInventoryRefreshRequested()
    signal modelScanRequested(string name)
    property var settingsModelEvidence: null
    property bool settingsModelScanAvailable: false
    property bool coffeeExpanded:false
    readonly property string preferenceScope: (surface==="CHAT"||surface==="VOICE")&&voicePopupOpen ? "VOICE"
        : surface==="CHAT"&&modelPopupOpen ? "MODELS"
        : surface==="CHAT"&&coffeeExpanded ? "COFFEE" : ""
    function setCoffeeExpanded(open) {
        if(typeof open!=="boolean"||surface!=="CHAT"||!visible||open===coffeeExpanded)return false;
        if(open&&voicePopupOpen)setVoicePopup(false);
        if(open&&modelPopupOpen)setModelPopup(false);
        retireSettingsObservation();
        coffeeExpanded=open;
        return true;
    }
    function setModelPopup(open) {
        if(typeof open!=="boolean"||surface!=="CHAT"||!visible||open===modelPopupOpen)return false;
        if(open&&voicePopupOpen)setVoicePopup(false);
        if(open&&coffeeExpanded)setCoffeeExpanded(false);
        retireSettingsObservation();
        modelPopupOpen=open;
        if(open)modelInventoryRefreshRequested();
        return true;
    }
    function setVoicePopup(open) {
        if(typeof open!=="boolean"||!visible||["CHAT","VOICE"].indexOf(surface)<0||open===voicePopupOpen)return false;
        if(open&&modelPopupOpen)setModelPopup(false);
        if(open&&coffeeExpanded)setCoffeeExpanded(false);
        retireSettingsObservation();
        voicePopupOpen=open;
        return true;
    }
    // Mounted audio owner supplies these independently from Forest preferences.
    property var voiceEngineObservation: null
    property var voiceEngineSelector: null
    property var settingsObservation: null
    property bool settingsObservationCurrent: false
    property var verifySettingsObservation: null
    property var settingsTrees: null
    property double settingsRevision: -1
    property string settingsInventoryStatus: "NOT_CHECKED"
    property var settingsModels: []
    property bool settingsSpokenReplies: false
    property var settingsAllowedActions: []
    property double settingsGeneration: 0
    signal settingsPreferenceRequested(var observation, double revision, string action, var value)
    function retireSettingsObservation() {
        settingsGeneration++;
        settingsObservationCurrent=false;settingsObservation=null;
        settingsTrees=null;settingsRevision=-1;settingsInventoryStatus="NOT_CHECKED";
        settingsModels=[];settingsSpokenReplies=false;settingsAllowedActions=[];
    }
    property bool inputReady: false
    property var viewLease: null
    property var allowedActions: []
    // Separate local editor playback capability. No canonical input lease,
    // SEND, TALK, microphone, file access or reply settlement is granted.
    property Component localTransportComponent: null
    property string localReaderStatus: ""
    property var localReaderClear: null
    property var localReaderClearCapture: null
    // These are local editor actions, not file attachment or provider grants.
    function captureLocalEdit(action) {
        if (!localTransportVisible || !visible || surface!=="VOICE") return null;
        return Object.freeze({mount:localReaderObservation,revision:currentRevision(),action:action,
            clear:action==="CLEAR" && typeof localReaderClearCapture==="function"?localReaderClearCapture():null});
    }
    function performLocalEdit(c,action) {
        if (!c || !localTransportVisible || !visible || surface!=="VOICE"
                || c.mount!==localReaderObservation || c.revision!==currentRevision() || c.action!==action) return false;
        if (action==="CLEAR") return !!c.clear && typeof localReaderClear==="function" && localReaderClear(c.clear)===true;
        if (action==="PASTE" && editor.canPaste) { editor.paste(); return true; }
        if (action==="COPY" && currentText().length>0) {
            const from=editor.selectionStart, to=editor.selectionEnd;
            if (from===to) editor.selectAll();
            editor.copy();
            editor.select(from,to);
            return true;
        }
        return false;
    }
    readonly property bool localTransportVisible: surface==="VOICE" && !!localTransportComponent && !!localReaderObservation
    readonly property bool localTransportMounted: localTransport.status===Loader.Ready && localTransportVisible
    readonly property bool localTransportFits: localTransportMounted
        && localTransport.y+localTransport.height<=height && actionFlow.y+actionFlow.height<=height
    property var localReaderObservation: null
    property bool localReaderReadAvailable: false
    property bool localReaderStopAvailable: false
    property var localReaderRequest: null
    function captureLocalReader(action) {
        if (surface!=="VOICE" || !visible || !localReaderObservation
                || (action==="READ" ? !localReaderReadAvailable
                    : action==="STOP_AUDIO" ? !localReaderStopAvailable : true)) return null;
        return Object.freeze({mount:localReaderObservation,revision:currentRevision(),text:currentText()});
    }
    function requestLocalReader(capture,action) {
        if (!capture || capture.mount!==localReaderObservation || surface!=="VOICE" || !visible
                || typeof localReaderRequest!=="function") return false;
        return localReaderRequest(capture,action)===true;
    }
    // Supplied by the mounting owner only; never inferred from displayed rows.
    property var committedReplyRef: null
    property var chatAudioObservation: null
    property var chatPlaybackRun: null
    property double surfaceEpoch: 0
    // Retain the old signal for the existing binding's Connections; no
    // bare insertion emitter remains. Only the exact review panel inserts.
    signal transcriptInsertRequested(var capture)
    property alias transcriptReviewPanel: reviewPanel
    property bool transcriptReviewGranted: false
    property var transcriptReviewGeneration: null
    property var transcriptCaptureVerifier: null
    property var transcriptReviewer: null
    property var transcriptChanger: null
    property var transcriptInserter: null
    function captureEditorSelection() {
        return captureInput(editor.selectionStart,editor.selectionEnd);
    }
    signal replySpeakRequested(var lease, var replyRef, double revision)
    function currentCapture(capture) {
        return !!capture&&visible&&inputReady&&!!viewLease&&capture.lease===viewLease
            &&capture.surface===surface&&capture.surfaceEpoch===surfaceEpoch
            &&capture.revision===currentRevision()&&capture.source===currentText()
            &&Number.isSafeInteger(capture.from)&&Number.isSafeInteger(capture.to)
            &&capture.from>=0&&capture.to>=capture.from&&capture.to<=capture.source.length
            &&["CHAT","VOICE"].indexOf(surface)>=0;
    }
    function requestTranscript(capture) {
        // Legacy bare request cannot carry reviewed custody.
        return false;
    }
    function requestReply(capture,ref) {
        if(!currentCapture(capture)||surface!=="CHAT"||!ref||ref!==committedReplyRef
            ||allowedActions.indexOf("SPEAK_REPLY")<0)return false;
        replySpeakRequested(capture.lease,ref,capture.revision);return true;
    }
    signal gestureRequested(var lease, string surface, string action, string text, double revision)
    signal surfaceRequested(string surface)
    signal surfaceLeaving(var lease, string surface)
    readonly property int draftLimit: 4096
    property string inputNotice: ""
    signal filesRequested(var lease, string surface, var urls, double revision)
    property var pickerCapture: null
    // Unresolved selection metadata only, never file bytes or transport grants.
    property var chatAttachments: []
    property var voiceAttachments: []
    property double attachmentSerial: 0
    readonly property var visibleAttachments: surface==="CHAT"?chatAttachments:
        surface==="VOICE"?voiceAttachments:[]
    signal attachmentRemoved(var lease, string surface, double id)
    // The mount supplies independently authorized reader custody. Never
    // launch a filesystem operation from this presentation component.
    property var verifyImport: null
    property var pendingImport: null
    signal textImportRequested(var request)
    function importAuthorized(capture) {
        if(typeof verifyImport!=="function")return false;
        try{return verifyImport(capture)===true;}catch(_){return false;}
    }
    function beginTextImport(id,capturedLease,capturedSurface,from,to) {
        if(pendingImport||capturedLease!==viewLease||capturedSurface!==surface||
            allowedActions.indexOf("IMPORT_TEXT")<0)return false;
        const capture=captureInput(from,to);
        const row=visibleAttachments.find(r=>r.id===id);
        if(!capture||!row||!/[.](txt|md|markdown)$/i.test(row.label)||!importAuthorized(capture))return false;
        const req=Object.freeze({capture:capture,id:id,url:row.url});
        pendingImport=req;inputNotice="READ REQUESTED";
        textImportRequested(req);return true;
    }
    function finishTextImport(req,result) {
        if(!req||req!==pendingImport)return false;
        pendingImport=null;
        const c=req.capture;
        if(!visibleAttachments.some(r=>r.id===req.id&&r.url===req.url)||
            !importAuthorized(c)||!result||result.ok!==true||typeof result.text!=="string"||
            !applyInput(c,result.text)){
            inputNotice="IMPORT NOT APPLIED";return false;
        }
        removeAttachment(req.id,c.lease,c.surface);
        inputNotice="TEXT INSERTED";return true;
    }
    function cancelImport(){pendingImport=null;}
    function clearAttachmentSelections() {
        cancelImport();chatAttachments=[];voiceAttachments=[];
    }
    function removeAttachment(id,capturedLease,capturedSurface) {
        if(!inputReady||!viewLease||capturedLease!==viewLease||
            capturedSurface!==surface||["CHAT","VOICE"].indexOf(surface)<0)return false;
        const current=visibleAttachments;
        if(!current.some(row=>row.id===id))return false;
        if(pendingImport&&pendingImport.id===id)cancelImport();
        const next=current.filter(row=>row.id!==id);
        if(surface==="CHAT")chatAttachments=next;else voiceAttachments=next;
        attachmentRemoved(viewLease,surface,id);return true;
    }
    function cancelPicker() {
        pickerCapture=null;
        attachmentIngress.closePicker();
    }
    onViewLeaseChanged: {cancelPicker();clearAttachmentSelections();}
    onInputReadyChanged: if(!inputReady){cancelPicker();clearAttachmentSelections();}
    onSurfaceChanged: {surfaceEpoch++;if(voicePopupOpen){voicePopupOpen=false;retireSettingsObservation();}cancelPicker();cancelImport();if(draftField)draftField.viewport.contentY=0;if(surface!=="HISTORY")retireHistoryObservation();if(surface!=="CHAT"){retireSettingsObservation();modelPopupOpen=false;coffeeExpanded=false;}}
    onVisibleChanged: {activeChatGeneration++;if(!visible){voicePopupOpen=false;cancelPicker();clearAttachmentSelections();retireHistoryObservation();retireSettingsObservation();modelPopupOpen=false;coffeeExpanded=false;}}
    function chooseFiles(capturedLease,capturedSurface) {
        if(!inputReady||capturedLease!==viewLease||capturedSurface!==surface||
            allowedActions.indexOf("ATTACH")<0||pickerCapture!==null)return false;
        const capture=captureInput(editor.selectionStart,editor.selectionEnd);
        if(!capture)return false;
        pickerCapture=capture;
        attachmentIngress.openPicker();return true;
    }
    function acceptFileSelection(capture,urls) {
        if(!capture||capture!==pickerCapture)return false;
        pickerCapture=null;
        return requestFiles(urls,capture);
    }
    function selectSurface(next) {
        if(surfaces.indexOf(next)<0 || next===surface)return false;
        surfaceLeaving(viewLease,surface);
        surface=next;surfaceRequested(next);return true;
    }
    function edit(text) {
        if(!Draft.bounded(text,draftLimit)){inputNotice="TEXT LIMIT // INPUT NOT APPLIED";return false;}
        if(surface==="CHAT"){if(chatDraft!==text){chatDraft=text;chatRevision++;}}
        else if(surface==="VOICE"){if(voiceDraft!==text){voiceDraft=text;voiceRevision++;}}
        else return false;
        inputNotice="";return true;
    }
    function currentRevision(){return surface==="CHAT"?chatRevision:voiceRevision;}
    function currentText(){return surface==="CHAT"?chatDraft:voiceDraft;}
    function captureInput(from,to) {
        if(!inputReady||!viewLease||["CHAT","VOICE"].indexOf(surface)<0)return null;
        return Object.freeze({lease:viewLease,surface:surface,surfaceEpoch:surfaceEpoch,revision:currentRevision(),
            source:currentText(),from:from,to:to});
    }
    function applyInput(capture,text) {
        if(!currentCapture(capture))return false;
        const result=Draft.insert(currentText(),capture.source,capture.from,capture.to,text,draftLimit);
        if(result===null){inputNotice="TEXT INPUT REFUSED";return false;}
        return edit(result);
    }
    function requestFiles(urls,capture) {
        if(!capture||!inputReady||!viewLease||capture.lease!==viewLease||
            capture.surface!==surface||capture.revision!==currentRevision()||
            capture.source!==currentText()||allowedActions.indexOf("ATTACH")<0||
            !Array.isArray(urls)||!urls.length||urls.length>8)return false;
        const exact=urls.map(u=>String(u));
        if(!exact.every(u=>u.indexOf("file:///")===0&&Draft.bounded(u,4096)))return false;
        const next=visibleAttachments.slice();
        if(new Set(exact).size!==exact.length||exact.some(u=>next.some(row=>row.url===u))||
            next.length+exact.length>8||!Number.isSafeInteger(attachmentSerial+exact.length))return false;
        for(const url of exact) {
            let label=url.slice(url.lastIndexOf("/")+1);
            try{label=decodeURIComponent(label);}catch(_){return false;}
            if(!label||!Draft.bounded(label,1024)||/[\x00-\x1f\x7f]/.test(label))return false;
            next.push(Object.freeze({id:attachmentSerial+next.length-visibleAttachments.length+1,
                url:url,label:label}));
        }
        attachmentSerial+=exact.length;
        if(surface==="CHAT")chatAttachments=next;else voiceAttachments=next;
        // Selection metadata remains unresolved. The host must independently
        // authenticate file identity, content authority and any future dispatch.
        filesRequested(viewLease,surface,exact,currentRevision());return true;
    }
    // The attached shared conversation owner is the sole SEND/STOP route.
    // Audio remains on gestureRequested. Never send the same gesture twice.
    function conversationAction(action,capture) {
        if(!currentCapture(capture)||surface!=="CHAT"||allowedActions.indexOf(action)<0
                ||["SEND","STOP_REPLY"].indexOf(action)<0)return false;
        const client=conversation.ownerClient, sub=conversation.subscription, lease=conversation.inputLease;
        function current() {
            return root.currentCapture(capture)&&root.surface==="CHAT"
                &&root.allowedActions.indexOf(action)>=0&&!!client&&!!sub
                &&conversation.ownerClient===client&&conversation.subscription===sub
                &&conversation.inputLease===lease&&capture.lease===lease;
        }
        if(!current())return false;
        try {
            if(typeof client.verifyDraft!=="function"||client.verifyDraft(sub,lease,capture.revision)!==true
                    ||!current())return false;
            conversation.refresh();
            const state=conversation.rendered;
            if(!current()||!state||(action==="SEND"?state.canSubmit!==true:state.canStop!==true))return false;
            const result=action==="SEND"?conversation.send(capture.source,capture.revision):conversation.stop();
            // An asynchronous SEND may return false while SUBMITTING; show
            // actual owner state, never claim acceptance or clear the draft.
            conversation.refresh();
            return result===true;
        }catch(_){return false;}
    }
    function request(action, capturedLease, capturedSurface, capturedInput) {
        if(!inputReady || !viewLease || capturedLease!==viewLease || capturedSurface!==surface
                || allowedActions.indexOf(action)<0)return false;
        const common=["MIC","STOP_AUDIO","ATTACH"];
        const permitted=surface==="CHAT"?common.concat(["SEND","TALK","STOP_REPLY","SPEAK_REPLY"])
            :surface==="VOICE"?common.concat(["READ","COPY"]):[];
        if(permitted.indexOf(action)<0||action==="SPEAK_REPLY")return false;
        if(action==="ATTACH")return chooseFiles(capturedLease,capturedSurface);
        if(conversation.ownerClient&&["SEND","STOP_REPLY"].indexOf(action)>=0)
            return conversationAction(action,capturedInput);
        gestureRequested(capturedLease,surface,action,surface==="CHAT"?chatDraft:voiceDraft,
            surface==="CHAT"?chatRevision:voiceRevision);
        return true;
    }
    RowLayout {
        anchors.fill:parent
        spacing:root.surface==="CHAT"?0:8
        ColumnLayout {
            id: identityAndModes
            objectName:"cherryIdentityAndModes"
            readonly property int navigationButtonHeight:Math.max(32,Math.min(34,Math.floor((root.height-21)/4)))
            Layout.preferredWidth:96
            Layout.minimumWidth:96
            Layout.maximumWidth:96
            Layout.fillHeight:true
            Layout.rightMargin:root.surface==="CHAT"?8:0
            Layout.bottomMargin:root.chatBottomGap
            spacing:7
            Shared.GohuText {
                objectName:"cherryTreesHeading"
                Layout.fillWidth:true
                Layout.leftMargin:4
                Layout.topMargin:13
                Layout.bottomMargin:7
                text:"TREES // "+String(identityRail.entries.length).padStart(2,"0")
                font.pixelSize:12
                color:Shared.Colors.cyan
            }
            ForestWidgets.ForestNavigationRail {
                id:identityRail
                objectName:"cherryIdentityRail"
                Layout.fillWidth:true
                Layout.preferredHeight:implicitHeight
                narrowIdentity:true
                compactModeHeight:identityAndModes.navigationButtonHeight
                menuOpen:root.visible
                // Same approved Tree artwork and idle identity as ForestW.
                entries:[{name:"CHERRY",role:"GENERAL // ASSISTANT",
                    iconPath:"../assets/forest/cherry-outline.svg",
                    hoverIconPath:"../assets/forest/cherry-hover-orange.svg",
                    openIconPath:"../assets/forest/cherry-open-magenta.svg",
                    identityColor:Shared.Colors.white,iconIdleGlowColor:Shared.Colors.magenta,
                    spiritualIdleGlowColor:Shared.Colors.magenta,
                    gradientAccentColor:"#EE76B2",gradientTopRight:false}]
                selectedIndex:root.surface==="CHAT"?0:-1
                // Cherry is the CHAT selector. The canonical session owner
                // retains the selected conversation across surface changes.
                onSelectionRequested:index=>{if(index===0)root.selectSurface("CHAT");}
            }
            ForestWidgets.ForestNavigationRail {
                objectName:"cherryNavigationRail"
                Layout.fillWidth:true
                Layout.preferredHeight:implicitHeight
                compactModeHeight:identityAndModes.navigationButtonHeight
                compact:true
                menuOpen:root.visible
                entries:root.upperModes.map(mode=>({name:mode,role:"",
                    identityColor:Shared.Colors.white,iconIdleGlowColor:Shared.Colors.magenta,
                    spiritualIdleGlowColor:Shared.Colors.magenta,
                    gradientAccentColor:"#EE76B2",gradientTopRight:false}))
                selectedIndex:root.upperModes.indexOf(root.surface)
                onSelectionRequested:index=>root.selectSurface(root.upperModes[index])
            }
            Item { Layout.fillHeight:true }
            ForestWidgets.ForestNavigationRail {
                objectName:"cherryBottomSettingsRail"
                Layout.fillWidth:true
                Layout.preferredHeight:implicitHeight
                compactModeHeight:identityAndModes.navigationButtonHeight
                compact:true
                menuOpen:root.visible
                entries:[{name:"SETTINGS",role:"",
                    identityColor:Shared.Colors.white,iconIdleGlowColor:Shared.Colors.magenta,
                    spiritualIdleGlowColor:Shared.Colors.magenta,
                    gradientAccentColor:"#EE76B2",gradientTopRight:false}]
                selectedIndex:root.surface==="SETTINGS"?0:-1
                onSelectionRequested:index=>{if(index===0)root.selectSurface("SETTINGS");}
            }
        }
        Item {
            id:middleRail
            objectName:"cherryActiveChatRail"
            visible:root.statusRailVisible
            Layout.preferredWidth:root.width>=700?164:Math.max(100,Math.min(124,Math.floor(root.width*0.26)))
            Layout.minimumWidth:Layout.preferredWidth
            Layout.maximumWidth:Layout.preferredWidth
            Layout.fillHeight:true
            ForestWidgets.ForestChatList {
                id:middleStatus
                objectName:"cherryMiddleStatus"
                anchors.fill:parent
                leftDivider:true
                footerComponent: Component {
                    Shared.ActionButton {
                        objectName:"cherryNewChat"
                        implicitHeight:26
                        label:"NEW CHAT"
                        accentColor:Shared.Colors.green
                        available:root.newChatAvailable
                        property var captured:null
                        onPressStateChanged:p=>{if(p)captured=root.captureActiveChat("NEW","",-1);}
                        onLeftClicked:{if(captured)root.performActiveChat(captured);captured=null;}
                    }
                }
                treeKey:root.activeTreeKey
                treeName:"CHERRY"
                sessions:root.activeChatListCurrent?root.activeChatObservation.records:[]
                hostConnected:root.activeChatListCurrent
                selectionEnabled:root.activeChatSelectionAvailable
                selectedSessionId:root.activeChatListCurrent
                    &&typeof root.activeChatObservation.selectedSessionId==="string"
                    ?root.activeChatObservation.selectedSessionId:""
                inventoryObserved:root.statusInventoryKnown
                inventoryStatus:root.statusInventoryKnown?root.statusObservation.inventoryStatus:"NOT_CHECKED"
                discoveredModels:root.statusInventoryKnown?root.statusObservation.discoveredModels:0
                selectedModel:root.statusInventoryKnown?root.statusObservation.selectedModel:""
                onSessionRequested:(id,revision)=>root.performActiveChat(root.captureActiveChat("SELECT",id,revision))
            }
        }
        ColumnLayout {
            id:contentColumn
            Layout.leftMargin:root.surface==="CHAT"?12:0
            Layout.bottomMargin:root.surface==="CHAT"?root.chatBottomGap:0
            Layout.fillWidth:true
            Layout.fillHeight:true
            spacing:root.localTransportVisible?4:6
            Item {
                id:chatHeadingHost
                Layout.fillWidth:true
                Layout.topMargin:root.surface==="CHAT"?9:0
                Layout.preferredHeight:27
                ForestWidgets.ForestConversationHeading {
                    id:conversationHeading
                    objectName:"cherryConversationHeading"
                    anchors.left:parent.left
                    anchors.leftMargin:root.surface==="CHAT"?2:0
                    anchors.top:parent.top
                    anchors.bottom:parent.bottom
                    width:root.surface==="CHAT"?Math.max(1,replySpeaker.x-anchors.leftMargin-4):parent.width
                    menuOpen:root.visible
                    surfaceLabel:root.surface
                    iconInteractive:root.surface==="CHAT"||root.surface==="VOICE"
                    iconSelected:root.voicePopupOpen
                    iconHoverPath:"../assets/forest/cherry-hover-orange.svg"
                    iconOpenPath:"../assets/forest/cherry-open-magenta.svg"
                    iconAccessibleName:root.voicePopupOpen?"Close voice settings":"Open voice settings"
                    onIconRequested:root.setVoicePopup(!root.voicePopupOpen)
                }
                Shared.ActionButton {
                    id:replySpeaker
                    objectName:"cherrySpeakReply"
                    visible:root.surface==="CHAT"
                    anchors.right:previewButton.left
                    anchors.rightMargin:4
                    anchors.verticalCenter:parent.verticalCenter
                    width:28
                    height:24
                    radius:0
                    readonly property bool stopping:!!root.chatAudioObservation
                    accentColor:stopping?Shared.Colors.red:Shared.Colors.cyan
                    acceptedButtons:Qt.LeftButton
                    showLabel:false
                    available:visible&&!publicPreviewGate.active&&root.inputReady&&!!root.viewLease
                        &&(stopping?root.chatAudioObservation.canStop===true&&root.allowedActions.indexOf("STOP_AUDIO")>=0
                            :root.allowedActions.indexOf("SPEAK_REPLY")>=0&&!!root.committedReplyRef)
                    Accessible.name:stopping?"Stop conversational audio":"Speak current committed reply"
                    Accessible.description:stopping?"Stop audio capture or playback, not model generation":"Read the current owner-confirmed assistant reply; not arbitrary history or draft text"
                    property var capturedInput:null
                    property var capturedReply:null
                    property var capturedAudio:null
                    property bool capturedStop:false
                    contentGlowEnabled:true
                    contentGlowSource:speakerArtwork
                    trackCustomGlowLocally:true
                    Item {
                        id:speakerArtwork
                        width:18;height:18
                        anchors.centerIn:parent
                        Rectangle {
                            anchors.centerIn:parent
                            width:10;height:10
                            visible:replySpeaker.stopping
                            color:replySpeaker.foregroundColor
                        }
                        Canvas {
                            anchors.fill:parent
                            visible:!replySpeaker.stopping
                            property color ink:replySpeaker.foregroundColor
                            onInkChanged:requestPaint()
                            onPaint:{
                                const ctx=getContext("2d");ctx.reset();
                                ctx.strokeStyle=ink;ctx.fillStyle=ink;ctx.lineWidth=1.5;ctx.lineCap="round";
                                ctx.beginPath();ctx.moveTo(1,6);ctx.lineTo(5,6);ctx.lineTo(9,2);
                                ctx.lineTo(9,16);ctx.lineTo(5,12);ctx.lineTo(1,12);ctx.closePath();ctx.fill();
                                ctx.beginPath();ctx.arc(8,9,5,-0.8,0.8);ctx.stroke();
                                ctx.beginPath();ctx.arc(8,9,8,-0.8,0.8);ctx.stroke();
                            }
                        }
                    }
                    onPressStateChanged:p=>{
                        if(p){
                            capturedInput=available?root.captureEditorSelection():null;
                            capturedReply=available?root.committedReplyRef:null;
                            capturedAudio=available?root.chatAudioObservation:null;
                            capturedStop=stopping;
                        }
                    }
                    onLeftClicked:{
                        const c=capturedInput,ref=capturedReply,audio=capturedAudio,stop=capturedStop;
                        capturedInput=null;capturedReply=null;capturedAudio=null;capturedStop=false;
                        if(!available||stop!==stopping||!root.currentCapture(c))return;
                        if(stop){
                            if(audio&&audio===root.chatAudioObservation)
                                root.request("STOP_AUDIO",c.lease,c.surface,c);
                        }else root.requestReply(c,ref);
                    }
                }
                Shared.ActionButton {
                    id:previewButton
                    objectName:"cherryPublicPreviewButton"
                    visible:root.surface==="CHAT"
                    x:parent.width+root.coffeeLeftGap+coffeeRailHost.width+root.coffeeRightGap-13-width
                    y:1
                    width:66
                    height:24
                    radius:0
                    label:"PREVIEW"
                    labelPixelSize:10
                    accentColor:Shared.Colors.orange
                    selected:publicPreviewGate.active
                    available:publicPreviewGate.eligible
                    interactive:available
                    acceptedButtons:Qt.LeftButton
                    Accessible.name:publicPreviewGate.active?"Close public conversation preview":"Open public conversation preview"
                    Accessible.description:"Fixed public CHERRY example; no model or session execution."
                    onLeftClicked:publicPreviewGate.togglePreview()
                }
            }
            Item {
                id:chatHeaderDividerHost
                Layout.fillWidth:true
                Layout.preferredHeight:1
                visible:root.surface==="CHAT"
                Rectangle {
                    objectName:"cherryChatHeaderDivider"
                    x:-12
                    width:parent.width+12+root.coffeeLeftGap+coffeeRailHost.width+root.coffeeRightGap
                    height:1
                    color:Shared.Colors.green
                }
            }
            Loader {
                id:chatTransport
                objectName:"cherryChatTransportMount"
                Layout.fillWidth:true
                Layout.preferredHeight:item?item.implicitHeight:0
                visible:root.surface==="CHAT"&&!!root.chatPlaybackRun&&!!root.localTransportComponent
                active:visible
                sourceComponent:root.localTransportComponent
                onLoaded:{item.compactView=root;item.chatTransport=true;}
            }
            PublicPreviewGate {
                id:publicPreviewGate
                menuOpen:root.visible&&root.surface==="CHAT"
                treeKey:root.activeTreeKey
                chatHostTrusted:root.activeChatListCurrent||!!conversation.ownerClient||!!conversation.subscription
                activeSessionCount:root.activeChatListCurrent?middleStatus.visibleSessions.length:0
                viewportUsable:conversation.width>=300&&conversation.height>=160
            }
            SharedConversationClient {
                id:conversation
                objectName:"cherryFlatConversation"
                Layout.fillWidth:true
                Layout.fillHeight:true
                visible:root.surface==="CHAT"
                flatPresentation:true
                emptyConversationLabel:root.activeChatListCurrent
                    ?"SELECT A CONVERSATION":"CHAT HOST OFFLINE"
                Loader {
                    objectName:"cherryPublicPreviewLoader"
                    anchors.fill:parent
                    z:30
                    active:publicPreviewGate.active
                    visible:active&&status===Loader.Ready
                    // Same fixed public transcript as full Forest, no draft,
                    // owner, model or real session connection.
                    source:active?Qt.resolvedUrl("PublicConversationFixture.qml"):""
                    onStatusChanged:if(status===Loader.Error)publicPreviewGate.dismissPreview()
                }
            }
            CherryHistoryPanel {
                id:history
                Layout.fillWidth:true
                Layout.fillHeight:true
                visible:root.surface==="HISTORY"
                treeKey:"CHERRY"
                records:root.historyRecords
                observation:root.historyObservation
                observationCurrent:root.historyObservationCurrent
                verifyObservation:root.verifyHistoryObservation
                onConversationRequested:(o,id,revision)=>root.historyConversationRequested(o,id,revision)
            }
            Item {
                id:settingsHost
                Layout.fillWidth:true
                Layout.fillHeight:true
                visible:root.surface==="SETTINGS"
            }
            Shared.GohuText {
                Layout.fillWidth:true
                Layout.fillHeight:!root.localTransportVisible
                Layout.preferredHeight:root.localTransportVisible?14:implicitHeight
                visible:root.surface==="VOICE"
                text:root.localTransportVisible && root.localReaderStatus ? root.localReaderStatus : "SUPPLIED TEXT // NO CONVERSATIONAL INFERENCE"
                color:root.localReaderStatus.indexOf("UNKNOWN")>=0||root.localReaderStatus.indexOf("FAILED")>=0
                    ?Shared.Colors.red:Shared.Colors.cyan
                elide:Text.ElideRight
                wrapMode:root.localTransportVisible?Text.NoWrap:Text.WordWrap
            }
            Shared.PromptComposerRow {
                id:composerRow
                objectName:"cherryComposerRow"
                Layout.fillWidth:true
                Layout.topMargin:root.surface==="CHAT"?9:0
                Layout.preferredHeight:root.surface==="VOICE"?120:Shared.VisualLanguage.forestComposerHeight(editor.implicitHeight)
                Layout.fillHeight:root.localTransportVisible
                Layout.minimumHeight:root.localTransportVisible?54:0
                visible:root.surface==="CHAT"||root.surface==="VOICE"
                primaryVisible:root.surface==="CHAT"
                Shared.PromptComposerField {
                    id:draftField
                    objectName:"cherryComposerField"
                    anchors.fill:composerRow.fieldGuide
                    flatPresentation:false
                    clip:true
                    leftInset:38
                    rightInset:6
                    verticalInset:root.surface==="CHAT"?4:6
                    trailingControl:root.surface==="CHAT"?cherryModelPicker:cherryComposerMic
                    viewportObjectName:"cherryDraftScroll"
                    editorObjectName:"cherryDraftEditor"
                    text:root.surface==="CHAT"?root.chatDraft:root.voiceDraft
                    accessibleName:root.surface==="VOICE"?"Text to read or transcribe":"Message to Cherry"
                    onTextChanged: {
                        if((root.surface==="CHAT"||root.surface==="VOICE")&&text!==root.currentText()){
                            if(!root.edit(text))text=root.currentText();
                        }
                    }
                    Shared.ForestModelPickerButton {
                        id:cherryModelPicker
                        objectName:"cherryModelPickerButton"
                        anchors.right:speechDial.left
                        anchors.rightMargin:8
                        anchors.bottom:parent.bottom
                        anchors.bottomMargin:4
                        visible:root.surface==="CHAT"
                        open:root.modelPopupOpen
                        Accessible.name:open?"Close Cherry model menu":"Open Cherry model menu"
                        onLeftClicked:root.setModelPopup(!open)
                    }
                    Shared.SelectorDial {
                        id:speechDial
                        objectName:"cherrySpeechModeDial"
                        visible:root.surface==="CHAT"
                        anchors.right:parent.right
                        anchors.rightMargin:0
                        anchors.bottom:parent.bottom
                        width:40
                        height:40
                        z:2
                        clip:true
                        compactFace:true
                        boundedDetents:true
                        showInstrumentChassis:true
                        showChassisScrews:true
                        chassisClearance:4.5
                        arcStartAngle:-150
                        arcSweepAngle:120
                        options:["TALK","NEUTRAL","MIC"]
                        currentIndex:1
                        readonly property bool talkAllowed:root.surface==="CHAT"&&root.allowedActions.indexOf("TALK")>=0
                        readonly property bool dictateAllowed:root.allowedActions.indexOf("MIC")>=0
                        readonly property bool ready:visible&&root.inputReady&&!!root.viewLease
                        readonly property bool audioActive:!!root.chatAudioObservation
                        readonly property string selectedAction:currentIndex===0?"TALK":currentIndex===2?"MIC":""
                        interactive:visible&&!audioActive
                        activationEnabled:ready&&((currentIndex===0&&talkAllowed)||(currentIndex===2&&dictateAllowed))
                            &&(!audioActive||root.chatAudioObservation.mode===(currentIndex===0?"TALK":"TRANSCRIBE"))
                        accentColor:currentIndex===0?Shared.Colors.cyan:currentIndex===2?Shared.Colors.omnitrix:Shared.Colors.white
                        markerColor:accentColor
                        idleRingGlowStrength:audioActive?0.85:0.22
                        Accessible.role:Accessible.Button
                        Accessible.name:"Speech mode: "+(currentIndex===0?"Talk":currentIndex===2?"Dictate":"Neutral")
                        Accessible.description:"Rotate or scroll to select. Click or press Space to start or finish selected speech mode."
                        property var captured:null
                        property int capturedIndex:-1
                        property var capturedAudio:null
                        property bool observedCapture:false
                        function clearCapture(){captured=null;capturedIndex=-1;capturedAudio=null;}
                        function resetSelection(){clearCapture();stopMotion();dragging=false;currentIndex=1;snapToCurrent();}
                        onSelectionRequested:(index,value)=>{
                            clearCapture();
                            if(interactive&&index>=0&&index<=2)currentIndex=index;
                            snapToCurrent();
                        }
                        onActivationPressed:{
                            clearCapture();
                            if(activationEnabled){
                                captured=root.captureEditorSelection();capturedIndex=currentIndex;
                                capturedAudio=root.chatAudioObservation;
                            }
                        }
                        onActivationCanceled:clearCapture()
                        onActivationRequested:{
                            const c=captured, i=capturedIndex, audio=capturedAudio;
                            clearCapture();
                            if(activationEnabled&&i===currentIndex&&audio===root.chatAudioObservation&&root.currentCapture(c))
                                root.request(selectedAction,c.lease,c.surface,c);
                        }
                        onReadyChanged:if(!ready)resetSelection()
                        onTalkAllowedChanged:clearCapture()
                        onDictateAllowedChanged:clearCapture()
                        Connections {
                            target:root
                            function onSurfaceEpochChanged(){speechDial.resetSelection();}
                            function onViewLeaseChanged(){speechDial.resetSelection();}
                            function onChatAudioObservationChanged(){
                                const a=root.chatAudioObservation;
                                if(a&&(a.mode==="TALK"||a.mode==="TRANSCRIBE")){
                                    speechDial.clearCapture();speechDial.stopMotion();speechDial.dragging=false;
                                    speechDial.observedCapture=true;speechDial.currentIndex=a.mode==="TALK"?0:2;speechDial.snapToCurrent();
                                }else if(speechDial.observedCapture){
                                    speechDial.observedCapture=false;speechDial.resetSelection();
                                }
                            }
                        }
                        centerArtwork:Component {
                            Item {
                                Row {
                                    visible:speechDial.currentIndex===0
                                    anchors.centerIn:parent
                                    height:44;spacing:4
                                    Repeater {
                                        model:[15,32,44,27,15]
                                        Rectangle {
                                            required property int modelData
                                            width:6;height:modelData
                                            y:(44-height)/2;radius:3
                                            color:Shared.Colors.cyan
                                        }
                                    }
                                }
                                Shared.GohuText {
                                    visible:speechDial.currentIndex===2
                                    anchors.centerIn:parent
                                    text:"🗣︎"
                                    textFormat:Text.PlainText
                                    font.pixelSize:54
                                    color:Shared.Colors.omnitrix
                                }
                                Rectangle {
                                    visible:speechDial.currentIndex===1
                                    anchors.centerIn:parent
                                    width:26;height:26;radius:13
                                    color:"transparent";border.color:Shared.Colors.white;border.width:5
                                }
                            }
                        }
                    }
                    Shared.VoiceToTextButton {
                        id:cherryComposerMic
                        objectName:"cherryComposerMic"
                        visible:root.surface==="VOICE"
                        anchors.right:root.surface==="CHAT"?cherryModelPicker.left:parent.right
                        anchors.rightMargin:4
                        anchors.bottom:parent.bottom
                        anchors.bottomMargin:4
                        property var capturedLease:null
                        property string capturedSurface:""
                        property var capturedInput:null
                        width:34
                        height:32
                        backendReady:visible&&root.inputReady&&!!root.viewLease&&root.allowedActions.indexOf("MIC")>=0
                        available:backendReady&&!processing
                        glyphGlowEnabled:true
                        contentGlowSource:contentItem
                        onPressStateChanged:pressed=>{
                            if(pressed){
                                capturedLease=root.viewLease;capturedSurface=root.surface;
                                capturedInput=root.captureInput(editor.selectionStart,editor.selectionEnd);
                            }
                        }
                        onToggleRequested:{
                            root.request("MIC",capturedLease,capturedSurface,capturedInput);
                            capturedInput=null;capturedLease=null;capturedSurface="";
                        }
                    }
                    Shared.PromptAttachmentIngress {
                        id:attachmentIngress
                        anchors.fill:draftField.viewport
                        pickerTitle:"CHERRY // SELECT LOCAL FILES"
                        buttonHost:draftField
                        buttonAvailable:root.inputReady&&!!root.viewLease&&root.allowedActions.indexOf("ATTACH")>=0
                            &&root.pickerCapture===null
                        property var buttonCapture:null
                        onButtonPressed:buttonCapture=root.captureInput(editor.selectionStart,editor.selectionEnd)
                        onButtonRequested:{
                            const capture=buttonCapture;
                            buttonCapture=null;
                            if(root.currentCapture(capture))root.request("ATTACH",capture.lease,capture.surface,capture);
                        }
                        dropEnabled:root.inputReady&&!!root.viewLease
                        onFilesSelected:urls=>{
                            const capture=root.pickerCapture;
                            if(!root.acceptFileSelection(capture,urls))
                                root.inputNotice="FILE SELECTION REFUSED";
                        }
                        onSelectionRejected:root.pickerCapture=null
                        handleDrop:function(urls,text) {
                            const capture=root.captureInput(editor.selectionStart,editor.selectionEnd);
                            let accepted=false;
                            if(urls!==null)accepted=root.requestFiles(urls,capture);
                            else if(text!==null)accepted=root.applyInput(capture,text);
                            if(!accepted)root.inputNotice="DROP REFUSED";
                            return accepted;
                        }
                    }
                }
                // The same primary composer control used by Forest. Keep
                // the existing separate action identities and press captures;
                // sharing artwork does not transfer owner or lease authority.
                // Actual-pixel status lamps above the plate, outside the clipped
                // prompt field. They report the committed selector position only.
                Row {
                    id:speechModeLamps
                    objectName:"cherrySpeechModeLamps"
                    visible:speechDial.visible
                    x:draftField.x+speechDial.x+(speechDial.width-width)/2
                    y:draftField.y+speechDial.y-height-3
                    height:6
                    spacing:6
                    z:3
                    Repeater {
                        model:[Shared.Colors.cyan,Shared.Colors.white,Shared.Colors.omnitrix]
                        Rectangle {
                            required property int index
                            required property color modelData
                            objectName:"cherrySpeechModeLamp"+index
                            readonly property bool selected:speechDial.currentIndex===index
                            width:6;height:6;radius:3
                            color:selected?modelData:Qt.darker(modelData,4)
                            layer.enabled:selected
                            layer.effect:MultiEffect {
                                shadowEnabled:true
                                shadowColor:modelData
                                shadowOpacity:0.9
                                shadowBlur:0.65
                            }
                        }
                    }
                }
                Shared.AskSendButton {
                    id:primaryAction
                    objectName:"cherryComposerSend"
                    anchors.right:composerRow.primaryGuide.right
                    anchors.bottom:composerRow.primaryGuide.bottom
                    width:composerRow.primaryWidth
                    height:Shared.VisualLanguage.forestPrimaryActionHeight
                    visible:composerRow.primaryVisible
                    readonly property string action:conversation.rendered&&conversation.rendered.canStop===true?"STOP_REPLY":"SEND"
                    property var capturedInput:null
                    property string capturedAction:""
                    askLabel:action==="STOP_REPLY"?"STOP":"SEND"
                    idleAccent:Shared.Colors.green
                    allowSecondaryAction:false
                    enabledAction:visible&&root.inputReady&&!!root.viewLease&&root.allowedActions.indexOf(action)>=0
                        &&(!conversation.ownerClient||!!conversation.rendered&&(action==="SEND"
                            ?conversation.rendered.canSubmit===true:conversation.rendered.canStop===true))
                    onPressStateChanged:pressed=>{
                        if(pressed){
                            capturedInput=enabledAction?root.captureEditorSelection():null;
                            capturedAction=action;
                        }
                    }
                    onPrimaryRequested:{
                        const c=capturedInput,a=capturedAction;
                        capturedInput=null;capturedAction="";
                        if(enabledAction&&a===action&&root.currentCapture(c))
                            root.request(a,c.lease,c.surface,c);
                    }
                }
            }
            Loader {
                id:localTransport
                objectName:"cherryLocalTransportMount"
                Layout.fillWidth:true
                Layout.preferredHeight:item?item.implicitHeight:0
                visible:root.localTransportVisible
                active:visible
                sourceComponent:root.localTransportComponent
                onLoaded:item.compactView=root
            }
            CherryTranscriptReview {
                id:reviewPanel
                Layout.fillWidth:true
                Layout.preferredHeight:implicitHeight
                visible:root.surface==="CHAT"||root.surface==="VOICE"
                granted:root.transcriptReviewGranted&&root.inputReady&&!!root.viewLease
                allowedActions:root.allowedActions
                reviewGeneration:root.transcriptReviewGeneration
                captureProvider:()=>root.captureEditorSelection()
                captureVerifier:root.transcriptCaptureVerifier
                reviewer:root.transcriptReviewer
                changer:root.transcriptChanger
                inserter:root.transcriptInserter
            }
            Shared.GohuText {
                Layout.fillWidth:true
                visible:root.inputNotice!==""
                text:root.inputNotice
                color:Shared.Colors.orange
                wrapMode:Text.WordWrap
            }
            Shared.PromptAttachmentList {
                objectName:"cherryComposerAttachments"
                Layout.fillWidth:true
                rows:root.visibleAttachments
                pendingImport:root.pendingImport
                lease:root.viewLease
                surface:root.surface
                inputReady:root.inputReady
                importAllowed:root.allowedActions.indexOf("IMPORT_TEXT")>=0
                onInsertRequested:(rowId,lease,surface)=>root.beginTextImport(rowId,lease,surface,editor.selectionStart,editor.selectionEnd)
                onRemoveRequested:(rowId,lease,surface)=>root.removeAttachment(rowId,lease,surface)
            }
            Flow {
                id:actionFlow
                objectName:"cherryReaderActionFlow"
                Layout.fillWidth:true
                visible:root.surface==="VOICE"
                spacing:4
                // Same voice-to-text presentation as Forest. The mounting
                // audio owner still controls capture, stopping and admission.
                Repeater {
                    model:root.surface==="VOICE"?(root.localTransportVisible?["PASTE","CLEAR","COPY"]:["READ","STOP_AUDIO","COPY"]):[]
                    Shared.ActionButton {
                        required property string modelData
                        property var capturedLease:null
                        property string capturedSurface:""
                        property var capturedInput:null
                        property var capturedLocalRead:null
                        property var capturedLocalEdit:null
                        width:root.localTransportVisible?Math.max(44,(actionFlow.width-8)/3):90
                        height:root.localTransportVisible?24:32
                        label:modelData
                        accentColor:Shared.Colors.cyan
                        available:(root.localTransportVisible && (modelData==="PASTE"?editor.canPaste
                            :modelData==="CLEAR"?!!root.voiceDraft.trim()||root.localReaderStopAvailable
                            :modelData==="COPY"?root.voiceDraft.length>0:false))
                            || (root.inputReady&&!!root.viewLease&&root.allowedActions.indexOf(modelData)>=0)
                            || (root.surface==="VOICE" && !!root.localReaderObservation
                                && (modelData==="READ"?root.localReaderReadAvailable&&!!root.voiceDraft.trim()
                                    :modelData==="STOP_AUDIO"&&root.localReaderStopAvailable))
                        onPressStateChanged:pressed=>{
                            if(pressed){
                                capturedLease=root.viewLease;capturedSurface=root.surface;
                                capturedInput=root.captureInput(editor.selectionStart,editor.selectionEnd);
                                capturedLocalRead=root.captureLocalReader(modelData);
                                capturedLocalEdit=root.captureLocalEdit(modelData);
                            }
                        }
                        onLeftClicked:{
                            if(capturedLocalEdit && ["PASTE","CLEAR","COPY"].indexOf(modelData)>=0)
                                root.performLocalEdit(capturedLocalEdit,modelData);
                            else if(capturedLocalRead)root.requestLocalReader(capturedLocalRead,modelData);
                            else root.request(modelData,capturedLease,capturedSurface,capturedInput);
                            capturedInput=null;capturedLocalRead=null;capturedLocalEdit=null;
                        }
                    }
                }

            }
        }
        Item {
            id:coffeeRailColumn
            objectName:"cherryRightCoffeeRailColumn"
            Layout.preferredWidth:Shared.VisualLanguage.forestCoffeeWidth
            Layout.minimumWidth:Shared.VisualLanguage.forestCoffeeWidth
            Layout.maximumWidth:Shared.VisualLanguage.forestCoffeeWidth
            Layout.leftMargin:root.coffeeLeftGap
            Layout.rightMargin:root.coffeeRightGap
            Layout.fillHeight:true
            visible:root.surface==="CHAT"
            Item {
                id:coffeeRailHost
                objectName:"cherryRightCoffeeRailHost"
                anchors.left:parent.left
                anchors.right:parent.right
                y:Math.max(0,contentColumn.y+chatHeaderDividerHost.y+chatHeaderDividerHost.height+Shared.VisualLanguage.forestCoffeeTopGap-parent.y)
                height:Math.max(0,contentColumn.y+composerRow.y+composerRow.height-parent.y-y)
            }
        }
    }
    // Overlay stays in the existing CHAT workspace, above the composer.
    // It neither switches mode nor changes conversation/audio custody.
    MouseArea {
        visible:root.preferenceScope==="MODELS"
        z:20
        x:contentColumn.x
        y:contentColumn.y
        width:contentColumn.width
        height:composerRow.y
        onClicked:root.setModelPopup(false)
    }
    Item {
        id:modelOverlay
        objectName:"cherryModelPopupHost"
        visible:root.preferenceScope==="MODELS"
        z:21
        width:Math.min(390,Math.max(0,contentColumn.width))
        height:Math.max(0,composerRow.y-conversation.y-6)
        x:contentColumn.x+contentColumn.width-width
        y:contentColumn.y+composerRow.y-height-6
        clip:true
        MouseArea {
            anchors.fill:parent
            acceptedButtons:Qt.AllButtons
            onPressed:mouse=>mouse.accepted=true
            onWheel:wheel=>wheel.accepted=true
        }
    }
    MouseArea {
        visible:root.voicePopupOpen
        z:23
        anchors.fill:parent
        onClicked:root.setVoicePopup(false)
    }
    CherryVoiceMenu {
        id:voiceMenu
        objectName:"cherryVoiceMenu"
        visible:root.voicePopupOpen
        z:24
        width:Math.min(300,Math.max(0,contentColumn.width))
        readonly property real headingBottom:contentColumn.y+chatHeadingHost.y+chatHeadingHost.height
        height:Math.min(220,Math.max(0,root.height-headingBottom-6))
        x:contentColumn.x+conversationHeading.x
        y:headingBottom+4
        controller:settings
        onCloseRequested:root.setVoicePopup(false)
    }
    // Stable recipient; the visual menu is independently shown inside its own
    // viewport. Coffee and voice preferences retain their existing owner.
    CherrySettingsPanel {
        id:settings
        anchors.fill:modelOverlay
        z:22
        visible:root.visible&&(root.surface==="CHAT"||root.surface==="VOICE")
        modelMenuVisible:root.preferenceScope==="MODELS"
        generalSettingsVisible:false
        coffeeExpanded:root.coffeeExpanded
        reasoningScopeActive:root.preferenceScope==="COFFEE"
        engineSurface:root.surface
        observation:root.settingsObservation
        observationCurrent:root.settingsObservationCurrent
        verifyObservation:root.verifySettingsObservation
        trees:root.settingsTrees
        revision:root.settingsRevision
        inventoryStatus:root.settingsInventoryStatus
        models:root.settingsModels
        modelEvidence:root.settingsModelEvidence
        modelScanAvailable:root.settingsModelScanAvailable
        onModelScanRequested:name=>root.modelScanRequested(name)
        spokenReplies:root.settingsSpokenReplies
        allowedActions:root.settingsAllowedActions
        presentationEpoch:root.settingsGeneration
        reasoningRailHost:coffeeRailHost
        modelMenuCloseEnabled:root.preferenceScope==="MODELS"
        onModelMenuCloseRequested:root.setModelPopup(false)
        onReasoningExpansionRequested:expanded=>root.setCoffeeExpanded(expanded)
        voiceEngineObservation:root.visible&&(root.surface==="CHAT"||root.surface==="VOICE")?root.voiceEngineObservation:null
        voiceEngineSelector:root.visible&&(root.surface==="CHAT"||root.surface==="VOICE")?root.voiceEngineSelector:null
        onPreferenceRequested:(o,r,a,v)=>root.settingsPreferenceRequested(o,r,a,v)
    }
}
