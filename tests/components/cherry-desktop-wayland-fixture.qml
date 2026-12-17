import QtQuick
import Quickshell
import "modules" as Modules
import "widgets" as Widgets
import "widgets/forest/ui2/SharedConversationOwner.js" as SharedOwner

ShellRoot {
    id: fixture
    property var recipient: null
    property var owner: null
    property var observer: Object.freeze({id:"forest-observer"})
    property var observerSub: null
    property var observerLease: null
    property int submits: 0
    property int stops: 0
    property int withdrawals: 0
    property int detachAttempts: 0
    property var localReadCapture: null
    property int localReadTicks: 0
    property bool allowRecipient: true
    property int preferenceEdits: 0
    property int preferenceSaves: 0
    property int preferenceLoads: 0
    property bool revokeSpokenObservation: false
    property var preferenceTrees: ({
        CHERRY:{small:"",big:"",form:"AUTO",reasoning:0},
        MAPLE:{small:"",big:"",form:"AUTO",reasoning:3},
        BRISTLECONE_PINE:{small:"",big:"",form:"AUTO",reasoning:0},
        CEDAR:{small:"",big:"",form:"AUTO",reasoning:0},
        MACINTOSH:{small:"",big:"",form:"AUTO",reasoning:0}
    })
    function preferenceSnapshot(revision,actions) {
        return Object.freeze({revision:revision,trees:JSON.parse(JSON.stringify(preferenceTrees)),
            inventoryStatus:"REACHABLE",models:[{name:"fixture:model"}],actions:actions});
    }
    // Existing adapter and desktop presentation, held preference endpoint.
    // Actual ForestW persistence has its own independent native witness.
    QtObject {
        id: preferenceEndpoint
        property var cherryPreferenceObservation: null
        function verifyCherrySpokenReplyPreference(obs,revision,verify) {
            if (obs!==cherryPreferenceObservation || revision!==obs.revision
                    || obs.trees.CHERRY.spokenReplies!==true) return false;
            if (fixture.revokeSpokenObservation) cherryPreferenceObservation=null;
            return verify(obs,revision,"CHERRY")===true;
        }
        function verifyCherryPreference(obs,revision,tree,action,verify) {
            return !!obs && obs===cherryPreferenceObservation && obs.revision===revision
                && tree==="CHERRY" && obs.actions.includes(action)
                && verify(obs,revision,tree,action)===true;
        }
        function requestCherryPreference(obs,revision,action,value,verify) {
            if (!verifyCherryPreference(obs,revision,"CHERRY",action,verify)) return false;
            if (action==="LOAD" && value===null) {
                fixture.preferenceLoads++;
                cherryPreferenceObservation=fixture.preferenceSnapshot(2,["FORM"]);
                return true;
            }
            if (action==="FORM" && value==="BIG") {
                const next=JSON.parse(JSON.stringify(fixture.preferenceTrees));
                next.CHERRY.form=value;
                fixture.preferenceTrees=next;
                fixture.preferenceEdits++;
                cherryPreferenceObservation=fixture.preferenceSnapshot(2,["SAVE"]);
                return true;
            }
            if (action==="SAVE" && value===null) {
                fixture.preferenceSaves++;
                cherryPreferenceObservation=null;
                return true;
            }
            return false;
        }
    }
    function prepareOwner() {
        const host={observe:function(e){return e===1;},submit:function(){fixture.submits++;return null;},
            attach:function(){return false;},stop:function(){fixture.stops++;return false;},
            withdraw:function(){fixture.withdrawals++;return true;}};
        owner=SharedOwner.createOwner(host,{ownerId:"desktop-held",sessionId:"desktop-session",treeKey:"cherry",revision:1,model:"fixture:local"},
            function(v){return (v===fixture.recipient && fixture.allowRecipient)||v===fixture.observer;},
            function(v){return v===fixture.recipient?v.currentRevision():0;});
        observerSub=owner.client.subscribe(observer);
        observerLease=owner.client.acquire(observerSub);
        return !!observerLease&&owner.start();
    }
    function authorize(o,v,s) {
        if(o!==owner||s!=="desktop-session")return false;
        recipient=v;return true;
    }
    Widgets.ForestW { id: actualForest; screen: Quickshell.screens[0] || null; menuOpen:false }
    Modules.HyperVoice { id: cherry; screen: Quickshell.screens[0] || null }
    Timer {
        interval: 200; repeat: true; running: true
        property int phase: 0
        property int ticks: 0
        function check(ok,msg) { if(!ok) throw Error(msg); }
        onTriggered: {
            try {
                if(++ticks>175) throw Error("bounded desktop deadline");
                if(!cherry.screen) return;
                switch(phase) {
                case 0:
                    check(!cherry.menuOpen && !cherry.heldCompactPreview && !cherry.heldPreviewMounted,"legacy default");
                    check(cherry.toggle(),"open original reader");
                    break;
                case 1:
                    check(cherry.legacyReaderPresented && !cherry.heldPreviewMounted
                        && cherry.legacyTransportMounted && cherry.legacyTransportFits,"original reader and CRT transport mounted");
                    check(!cherry.selectHeldCompactPreview(true),"no closed-selector swap while open");
                    cherry.reviewedTranscript="held pending review";
                    check(!cherry.requestVisiblePreviewMode(true)&&!cherry.heldCompactPreview,"pending review cannot be discarded by preview");
                    cherry.reviewedTranscript="";
                    check(cherry.requestVisiblePreviewMode(true)&&cherry.menuOpen,"explicit MINI FOREST action");
                    break;
                case 2:
                    check(cherry.heldPreviewMounted&&!cherry.heldPreviewInteractive&&!cherry.legacyReaderPresented
                        &&!cherry.talkAvailable&&!cherry.tomographVoiceBusy,"visible preview with no grant");
                    check(cherry.requestVisiblePreviewMode(false)&&cherry.menuOpen,"explicit EXIT PREVIEW action");
                    break;
                case 3:
                    check(cherry.legacyReaderPresented&&!cherry.heldPreviewMounted,"original reader restored in place");
                    check(cherry.requestClose(true),"close original");
                    check(!cherry.requestVisiblePreviewMode(true),"visible action unavailable while closed");
                    break;
                case 4:
                    check(cherry.selectHeldCompactPreview(true) && cherry.toggle(),"select held preview while closed");
                    break;
                case 5:
                    if(!actualForest.cherryPreferenceObservation || actualForest.cherryPreferenceObservation.revision!==1) return;
                    check(cherry.heldPreviewMounted && !cherry.heldPreviewInteractive
                        && !cherry.legacyReaderPresented && !cherry.talkAvailable,"compact held surface");
                    check(!cherry.selectHeldCompactPreview(false),"no swap while preview open");
                    check(fixture.prepareOwner(),"actual shared owner with existing observer lease");
                    check(!cherry.attachHeldPreviewOwner(fixture.owner,"desktop-session",fixture.authorize,false),"held auth refusal");
                    check(!cherry.attachHeldPreviewOwner(fixture.owner,"desktop-session",fixture.authorize,true)
                        && fixture.owner.client.verifyLease(fixture.observerSub,fixture.observerLease),"never steal Forest lease");
                    check(fixture.owner.client.detach(fixture.observerSub),"release original observer lease explicitly");
                    check(cherry.attachHeldPreviewOwner(fixture.owner,"desktop-session",fixture.authorize,true)
                        && cherry.heldPreviewBound && cherry.heldPreviewInteractive,"owner-verified desktop attachment");
                    check(!cherry.requestVisiblePreviewMode(false)&&cherry.heldPreviewBound,"attached owner prevents view switch");
                    check(fixture.recipient.allowedActions.length===0 && !fixture.recipient.request("MIC",fixture.recipient.viewLease,"CHAT")
                        && !cherry.tomographVoiceBusy && fixture.submits===0,"no physical audio grant");
                    const liveLease=fixture.recipient.viewLease;
                    const currentPreference=()=>cherry.verifyHeldSpokenReplyPreference(
                        fixture.owner,liveLease,"desktop-session",fixture.recipient,1);
                    check(!currentPreference(),"missing preference owner is silent");
                    cherry.preferenceOwner=preferenceEndpoint;
                    fixture.recipient.allowedActions=["TALK"];
                    preferenceEndpoint.cherryPreferenceObservation=fixture.preferenceSnapshot(3,["FORM"]);
                    check(!currentPreference(),"v1 missing preference is silent");
                    const spokenTrees=JSON.parse(JSON.stringify(fixture.preferenceTrees));
                    spokenTrees.CHERRY.spokenReplies=true;
                    preferenceEndpoint.cherryPreferenceObservation=Object.freeze({revision:3,trees:spokenTrees,
                        inventoryStatus:"NOT_CHECKED",models:[],actions:[]});
                    check(currentPreference(),"read-only preference verified independently of settings actions");
                    check(!cherry.verifyHeldSpokenReplyPreference(fixture.observer,liveLease,"desktop-session",fixture.recipient,1)
                        && !cherry.verifyHeldSpokenReplyPreference(fixture.owner,liveLease,"foreign",fixture.recipient,1),
                        "foreign owner or session cannot read preference");
                    fixture.revokeSpokenObservation=true;
                    check(!currentPreference(),"changed observation during verification is silent");
                    fixture.revokeSpokenObservation=false;
                    // Actual ForestW and actual desktop mount, using a
                    // preseeded disposable v2 preference record. This is a
                    // read-only preference witness, not an audio grant.
                    cherry.preferenceOwner=actualForest;
                    check(actualForest.cherryPreferenceObservation.trees.CHERRY.spokenReplies===true
                        && currentPreference(),"actual loaded ForestW preference reaches desktop");
                    actualForest.cherrySpokenReplies=false;
                    check(!currentPreference(),"actual current choice OFF suppresses speech");
                    actualForest.cherrySpokenReplies=true;
                    check(currentPreference(),"actual restored current choice verifies");
                    fixture.allowRecipient=false;
                    check(!currentPreference(),"real owner cannot override revoked conversation recipient");
                    fixture.allowRecipient=true;
                    check(currentPreference() && !cherry.tomographVoiceBusy && fixture.submits===0,
                        "preference verification is not playback or dispatch");
                    console.info("CHERRY_DESKTOP_REAL_PREFERENCE_PASS");
                    cherry.preferenceOwner=null;
                    fixture.recipient.allowedActions=[];
                    const reviewCapture=fixture.recipient.captureEditorSelection();
                    const reviewPanel=fixture.recipient.transcriptReviewPanel;
                    check(!!reviewCapture && !!reviewPanel
                        && typeof fixture.recipient.transcriptCaptureVerifier==="function"
                        && typeof fixture.recipient.transcriptReviewer==="function"
                        && typeof fixture.recipient.transcriptChanger==="function"
                        && typeof fixture.recipient.transcriptInserter==="function",
                        "actual desktop supplies all review callbacks");
                    check(!fixture.recipient.transcriptReviewGranted && !reviewPanel.ready
                        && !fixture.recipient.transcriptCaptureVerifier(reviewCapture)
                        && fixture.recipient.transcriptReviewer(reviewCapture)===null,
                        "attachment alone grants no review");
                    // Held read-only review permission for this fixture, never
                    // microphone, speech, submit or provider admission.
                    fixture.recipient.allowedActions=["REVIEW_TRANSCRIPT"];
                    check(fixture.recipient.transcriptReviewGranted
                        && fixture.recipient.transcriptCaptureVerifier(reviewCapture)
                        && fixture.recipient.transcriptReviewer(reviewCapture)===null
                        && !reviewPanel.ready,"verified desktop review callback without audio");
                    check(!fixture.recipient.transcriptChanger(reviewCapture,Object.freeze({text:"fake"}),"CLEAR_TRANSCRIPT","")
                        && !fixture.recipient.transcriptInserter(reviewCapture,Object.freeze({text:"fake"})),
                        "review-only permission cannot mutate or insert");
                    const previousGeneration=fixture.recipient.transcriptReviewGeneration;
                    check(cherry.notifyHeldPreviewAuthorityChanged(fixture.owner)
                        && fixture.recipient.transcriptReviewGeneration!==previousGeneration,"owner invalidation reaches actual panel");
                    fixture.recipient.allowedActions=[];
                    const oldSub=fixture.recipient.conversationClient.subscription;
                    const oldLease=fixture.recipient.viewLease;
                    fixture.observerSub=fixture.owner.client.subscribe(fixture.observer);
                    fixture.observerLease=fixture.owner.client.transfer(oldLease,fixture.observerSub);
                    check(!!fixture.observerLease && fixture.recipient.viewLease===oldLease,
                        "canonical transfer precedes visual update");
                    check(!cherry.notifyHeldPreviewAuthorityChanged(fixture.observer)
                        && cherry.heldPreviewBound,"foreign notification refused");
                    check(!cherry.notifyHeldPreviewAuthorityChanged(fixture.owner)
                        && !cherry.heldPreviewBound && !cherry.heldPreviewInteractive
                        && fixture.recipient.conversationClient.feed.messages.length===0
                        && fixture.owner.client.verifyLease(fixture.observerSub,fixture.observerLease),
                        "canonical transfer fences desktop without touching successor");
                    check(!fixture.recipient.transcriptReviewGranted && !reviewPanel.ready
                        && !fixture.recipient.transcriptCaptureVerifier(reviewCapture)
                        && fixture.recipient.transcriptReviewer(reviewCapture)===null
                        && !fixture.recipient.transcriptInserter(reviewCapture,Object.freeze({text:"fake"})),
                        "old desktop callbacks fenced on transfer");
                    // Settings remain separate from the transferred chat lease.
                    check(!cherry.preferenceOwner && fixture.recipient.selectSurface("VOICE")
                        && !fixture.recipient.settingsPanel.ready,"voice without preference owner");
                    const enginePanel=fixture.recipient.settingsPanel;
                    const initialEngine=enginePanel.captureVoiceEngine();
                    check(!!initialEngine && initialEngine.engine==="espeak"
                        && fixture.recipient.voiceEngineObservation===cherry.compactEngineObservation,
                        "actual desktop selector displays single existing service");
                    check(!cherry.selectCompactEngine(fixture.recipient,Object.freeze({engine:"espeak",selectable:true}),"piper")
                        && !enginePanel.requestVoiceEngine(initialEngine,"unknown"),"copied observation and unknown engine refused");
                    check(enginePanel.requestVoiceEngine(initialEngine,"piper")
                        && cherry.compactEngineObservation.engine==="piper"
                        && !enginePanel.requestVoiceEngine(initialEngine,"espeak"),"explicit selection retires old observation");
                    const beforeBusy=enginePanel.captureVoiceEngine();
                    cherry.reviewedTranscript="pending review";
                    check(!enginePanel.captureVoiceEngine() && !enginePanel.requestVoiceEngine(beforeBusy,"espeak")
                        && !cherry.compactEngineObservation.selectable,"review custody fences engine change");
                    cherry.reviewedTranscript="";
                    const afterBusy=enginePanel.captureVoiceEngine();
                    check(!!afterBusy && afterBusy.observation!==beforeBusy.observation
                        && enginePanel.requestVoiceEngine(afterBusy,"espeak"),"fresh idle selection restores original engine");
                    const beforeLeave=enginePanel.captureVoiceEngine();
                    check(fixture.recipient.selectSurface("SETTINGS") && !cherry.compactEngineObservation
                        && !enginePanel.requestVoiceEngine(beforeLeave,"piper"),"empty settings retires engine observation");
                    check(fixture.recipient.selectSurface("VOICE")
                        && !!enginePanel.captureVoiceEngine()
                        && enginePanel.captureVoiceEngine().observation!==beforeLeave.observation
                        && !cherry.tomographVoiceBusy && fixture.submits===0,"fresh settings scope; no speech or inference");
                    console.info("CHERRY_DESKTOP_ENGINE_SELECTION_PASS");
                    preferenceEndpoint.cherryPreferenceObservation=fixture.preferenceSnapshot(0,["LOAD"]);
                    cherry.preferenceOwner=preferenceEndpoint;
                    check(fixture.recipient.selectSurface("CHAT") && fixture.recipient.setModelPopup(true)
                        && fixture.recipient.surface==="CHAT" && fixture.recipient.preferenceScope==="MODELS",
                        "model popup independently mounted through actual HyperVoice owner");
                    check(fixture.recipient.settingsPanel.ready && !fixture.recipient.inputReady
                        && fixture.recipient.allowedActions.length===0,"settings observed without audio or chat grant");
                    const unloaded=fixture.recipient.settingsPanel.capture();
                    check(fixture.recipient.settingsPanel.request(unloaded,"LOAD",null)
                        && fixture.preferenceLoads===1,"explicit load through desktop");
                    const before=fixture.recipient.settingsPanel.capture();
                    cherry.preferenceOwner=null;
                    check(!fixture.recipient.settingsPanel.ready && !fixture.recipient.settingsObservation
                        && !fixture.recipient.settingsPanel.request(before,"FORM","BIG"),"owner removal retires settings ticket");
                    cherry.preferenceOwner=preferenceEndpoint;
                    const fresh=fixture.recipient.settingsPanel.capture();
                    check(!!fresh && fresh.observation!==before.observation
                        && fixture.recipient.settingsPanel.request(fresh,"FORM","BIG")
                        && fixture.preferenceEdits===1 && fixture.preferenceSaves===0
                        && fixture.preferenceTrees.MAPLE.reasoning===3,"exact shared edit, no automatic save");
                    const dirty=fixture.recipient.settingsPanel.capture();
                    check(fixture.recipient.settingsPanel.request(dirty,"SAVE",null)
                        && fixture.preferenceSaves===1 && !fixture.recipient.settingsPanel.ready,
                        "explicit save retires busy observation");
                    preferenceEndpoint.cherryPreferenceObservation=fixture.preferenceSnapshot(3,["SPOKEN_REPLIES","FORM"]);
                    check(fixture.recipient.settingsPanel.ready
                        && !fixture.recipient.settingsPanel.request(fixture.recipient.settingsPanel.capture(),"SPOKEN_REPLIES",true),
                        "spoken reply persistence remains held");
                    const popupTicket=fixture.recipient.settingsPanel.capture();
                    check(fixture.recipient.setModelPopup(false) && fixture.recipient.surface==="CHAT"
                        && !fixture.recipient.settingsObservation
                        && !fixture.recipient.settingsPanel.request(popupTicket,"FORM","BIG")
                        && !cherry.heldPreviewBound && fixture.owner.client.verifyLease(fixture.observerSub,fixture.observerLease),
                        "leaving settings retires ticket without touching conversation");
                    cherry.preferenceOwner=null;
                    check(!cherry.attachHeldPreviewOwner(fixture.owner,"desktop-session",fixture.authorize,true)
                        && fixture.owner.client.verifyLease(fixture.observerSub,fixture.observerLease),
                        "no automatic or stolen rebind");
                    check(fixture.owner.client.detach(fixture.observerSub),"explicit release of successor");
                    check(cherry.attachHeldPreviewOwner(fixture.owner,"desktop-session",fixture.authorize,true)
                        && cherry.notifyHeldPreviewAuthorityChanged(fixture.owner),"explicit fresh desktop bind");
                    fixture.observerSub=fixture.recipient.conversationClient.subscription;
                    fixture.observerLease=fixture.recipient.viewLease;
                    check(fixture.observerLease!==oldLease && !fixture.owner.client.verifyLease(oldSub,oldLease),
                        "old lease retired");
                    fixture.allowRecipient=false;
                    check(!cherry.notifyHeldPreviewAuthorityChanged(fixture.owner)
                        && !cherry.heldPreviewBound && !cherry.heldPreviewInteractive,"recipient revocation fences desktop");
                    fixture.allowRecipient=true;
                    check(cherry.attachHeldPreviewOwner(fixture.owner,"desktop-session",fixture.authorize,true),
                        "fresh verified recipient attachment");
                    fixture.observerSub=fixture.recipient.conversationClient.subscription;
                    fixture.observerLease=fixture.recipient.viewLease;
                    check(cherry.requestClose(true),"close held preview");
                    break;
                case 6:
                    check(!cherry.heldPreviewMounted && !cherry.heldPreviewBound
                        && !fixture.owner.client.verifyLease(fixture.observerSub,fixture.observerLease)
                        && fixture.submits===0 && fixture.stops===0 && fixture.withdrawals===0
                        && cherry.selectHeldCompactPreview(false),"preview detached without canonical END");
                    check(cherry.toggle(),"reopen original reader");
                    break;
                case 7:
                    check(cherry.legacyReaderPresented && !cherry.heldPreviewMounted
                        && !cherry.heldPreviewInteractive && !cherry.tomographVoiceBusy,"legacy restored, audio idle");
                    check(cherry.requestClose(true),"close restored original");
                    break;
                case 8:
                    check(cherry.selectHeldCompactPreview(true) && cherry.toggle(),"fresh held mount");
                    break;
                case 9:
                    // Obtain the real mounted view through the existing owner
                    // seam, then detach before using independent local audio.
                    check(cherry.attachHeldPreviewOwner(fixture.owner,"desktop-session",fixture.authorize,true)
                        && cherry.releaseHeldPreviewOwner(),"local reader mount without conversation owner");
                    check(fixture.recipient.selectSurface("VOICE")
                        && fixture.recipient.edit("Local reader first phrase.")
                        && !fixture.recipient.inputReady && !fixture.recipient.viewLease
                        && fixture.recipient.allowedActions.length===0,"standalone VOICE draft");
                    phase=11; return;
                case 11:
                    if (!fixture.recipient.localReaderReadAvailable) return;
                    check(!fixture.recipient.captureLocalReader("TALK")
                        && !fixture.recipient.captureLocalReader("MIC"),"no additional local grants");
                    fixture.localReadCapture=fixture.recipient.captureLocalReader("READ");
                    check(!!fixture.localReadCapture,"capture current reader");
                    check(fixture.recipient.edit("Local reader first phrase. ")
                        && !fixture.recipient.requestLocalReader(fixture.localReadCapture,"READ"),"stale draft refused");
                    check(fixture.recipient.edit("Local reader first phrase.")
                        && fixture.recipient.requestLocalReader(fixture.recipient.captureLocalReader("READ"),"READ")
                        && !!cherry.localReaderCustody && cherry.tomographVoiceBusy,"real reader process launched");
                    break;
                case 12:
                    if (cherry.tomographVoiceBusy || cherry.localReaderCustody) return;
                    check(cherry.tomographVoiceState==="IDLE" && fixture.recipient.localReaderReadAvailable,
                        "clean playback returns custody");
                    check(fixture.recipient.edit("Local reader stop phrase.")
                        && fixture.recipient.requestLocalReader(fixture.recipient.captureLocalReader("READ"),"READ"),
                        "second reader process launched");
                    fixture.localReadTicks=0;
                    break;
                case 13:
                    if (cherry.tomographVoiceState!=="SPEAKING" || ++fixture.localReadTicks<3) return;
                    check(fixture.recipient.requestLocalReader(fixture.recipient.captureLocalReader("STOP_AUDIO"),"STOP_AUDIO"),
                        "explicit local stop");
                    break;
                case 14:
                    if (cherry.tomographVoiceBusy || cherry.localReaderCustody) return;
                    check(cherry.tomographVoiceState==="IDLE"
                        && fixture.recipient.selectSurface("CHAT")
                        && !fixture.recipient.requestLocalReader(fixture.localReadCapture,"READ")
                        && fixture.submits===0 && fixture.stops===0,"stop retired and stale surface refused");
                    console.info("CHERRY_LOCAL_READER_PASS");
                    phase=17; return;
                case 17:
                    check(fixture.recipient.selectSurface("VOICE")
                        && fixture.recipient.edit("Cherry reads the local audio passage. ".repeat(20)),"seekable preview draft");
                    break;
                case 18:
                    if (!fixture.recipient.localTransportMounted) return;
                    check(fixture.recipient.localTransportFits,"compact CRT deck fits the existing chassis");
                    function playbackItem(item, name) {
                        if (item?.objectName === name) return item;
                        for (const child of item?.children || []) {
                            const found = playbackItem(child, name);
                            if (found) return found;
                        }
                        return null;
                    }
                    const miniPlay = playbackItem(fixture.recipient,"cherryTransportPLAY");
                    const miniPause = playbackItem(fixture.recipient,"cherryTransportPAUSE");
                    check(miniPlay && miniPause && !miniPlay.compactTransport && !miniPause.compactTransport
                        && miniPlay.symbol==="play" && miniPause.symbol==="pause"
                        && miniPlay.accessibleLabel==="Play or resume"
                        && !Qt.colorEqual(miniPlay.symbolInk, miniPause.symbolInk)
                        && miniPlay.width===84*miniPlay.uiScale && miniPlay.height===62*miniPlay.uiScale,
                        "shared playback key preserves Mini Forest's shape, symbols, palette and accessible names");
                    console.info("CHERRY_SHARED_PLAYBACK_KEY_PASS");
                    fixture.localReadCapture=cherry.captureDeck(fixture.recipient,"START");
                    check(fixture.recipient.edit("A new local passage. ".repeat(30))
                        && !cherry.requestDeck(fixture.recipient,fixture.localReadCapture),"stale deck draft refused");
                    check(cherry.requestDeck(fixture.recipient,cherry.captureDeck(fixture.recipient,"START")),
                        "seekable preview playback through original owner");
                    break;
                case 19:
                    if (cherry.tomographVoiceState==="FAILED") throw Error("preview speech failed");
                    if (cherry.tomographVoiceState!=="SPEAKING") return;
                    if (!cherry.requestDeck(fixture.recipient,cherry.captureDeck(fixture.recipient,"PAUSE"))) return;
                    break;
                case 20:
                    if (cherry.tomographVoiceState!=="PAUSED") return;
                    check(cherry.tomographVoiceBusy && !cherry.requestVisiblePreviewMode(false),
                        "pause retains custody");
                    if (!cherry.requestDeck(fixture.recipient,cherry.captureDeck(fixture.recipient,"FORWARD"))) return;
                    break;
                case 21:
                    if (!cherry.requestDeck(fixture.recipient,cherry.captureDeck(fixture.recipient,"PLAY"))) return;
                    break;
                case 22:
                    check(fixture.recipient.performLocalEdit(fixture.recipient.captureLocalEdit("CLEAR"),"CLEAR")
                        && fixture.recipient.currentText()==="","CLEAR retires original reader and clears draft");
                    check(fixture.recipient.edit("Replacement local text. ".repeat(15)),"replacement draft during retirement");
                    break;
                case 23:
                    if (cherry.tomographVoiceBusy || cherry.localReaderCustody) return;
                    check(cherry.tomographVoiceState==="IDLE"
                        && !cherry.requestDeck(fixture.recipient,fixture.localReadCapture)
                        && fixture.recipient.localReaderReadAvailable
                        && cherry.requestDeck(fixture.recipient,cherry.captureDeck(fixture.recipient,"START")),
                        "replacement plays after CLEAR without reopening");
                    phase=29; return;
                case 29:
                    if (cherry.tomographVoiceState==="FAILED") throw Error("replacement playback failed");
                    if (cherry.tomographVoiceState!=="SPEAKING") return;
                    check(fixture.recipient.selectSurface("CHAT"),"leave VOICE while replacement playback is owned");
                    break;
                case 30:
                    if (cherry.tomographVoiceBusy || cherry.localReaderCustody) return;
                    check(cherry.tomographVoiceState==="IDLE" && cherry.requestVisiblePreviewMode(false),
                        "replacement retired before switching");
                    console.info("CHERRY_CLEAR_REPLAY_PASS");
                    phase=24; return;
                case 24:
                    if (!cherry.legacyTransportMounted) return;
                    check(cherry.legacyTransportFits,"normal deck fits existing chassis");
                    cherry.legacyDraftEditor.text="Cherry reads the original local audio passage. ".repeat(20);
                    check(cherry.requestDeck(null,cherry.captureDeck(null,"START")),"normal deck playback");
                    break;
                case 25:
                    if (cherry.tomographVoiceState==="FAILED") throw Error("normal speech failed");
                    if (cherry.tomographVoiceState!=="SPEAKING") return;
                    if (!cherry.requestDeck(null,cherry.captureDeck(null,"PAUSE"))) return;
                    break;
                case 26:
                    if (cherry.tomographVoiceState!=="PAUSED") return;
                    check(cherry.requestDeck(null,cherry.captureDeck(null,"STOP")),"normal deck stop");
                    break;
                case 27:
                    if (cherry.tomographVoiceBusy) return;
                    check(cherry.tomographVoiceState==="IDLE" && cherry.requestVisiblePreviewMode(true),
                        "normal deck retired before switching");
                    console.info("CHERRY_CRT_TRANSPORT_PASS");
                    break;
                case 28:
                    if (!cherry.heldPreviewMounted) return;
                    phase=15; return;
                case 15:
                    check(cherry.attachHeldPreviewOwner(fixture.owner,"desktop-session",fixture.authorize,true),"fresh owner mount");
                    // Deliberate refusal at the original client boundary,
                    // not a positive retirement or provider-settlement mock.
                    fixture.owner.client.detach=function(sub){fixture.detachAttempts++;return false;};
                    check(!cherry.releaseHeldPreviewOwner() && cherry.heldPreviewDetachUnknown
                        && !!cherry.heldPreviewOwner && !cherry.heldPreviewBound
                        && !cherry.heldPreviewInteractive,"uncertain detach retains original custody");
                    check(!cherry.releaseHeldPreviewOwner() && fixture.detachAttempts===1,
                        "no retry after uncertainty");
                    check(!cherry.requestVisiblePreviewMode(false)&&cherry.heldCompactPreview&&cherry.heldPreviewDetachUnknown,
                        "visible exit cannot bypass uncertain retirement");
                    check(cherry.requestClose(true),"close fenced preview");
                    break;
                case 16:
                    check(!cherry.heldPreviewMounted && fixture.detachAttempts===1
                        && !cherry.selectHeldCompactPreview(false) && fixture.stops===0
                        && fixture.withdrawals===0 && fixture.submits===0,
                        "held retirement prevents alternate mount without canonical cancellation");
                    console.info("CHERRY_DESKTOP_WAYLAND_PASS"); stop(); Qt.quit(); return;
                }
                phase++;
            } catch(e) { console.error("CHERRY_DESKTOP_WAYLAND_FAIL "+e.message); stop(); Qt.exit(1); }
        }
    }
}
