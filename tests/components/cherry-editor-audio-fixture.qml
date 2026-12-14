import QtQuick
import QtQuick.Window
import Quickshell
import "widgets/forest/ui2" as UI
import "widgets/forest/ui2/SharedConversationOwner.js" as SharedOwner
import "services/speech" as Speech

// Actual editor, coordinator and shared conversation owner. Independent
// owner-issued lease/draft checks; recipient and transport are fixture-only.
// No Runtime, physical audio, file read or inference.
ShellRoot {
    id: fixture
    property var owner: null
    property var leaseA: null
    property var leaseB: null
    property var currentLease: null
    property var observer: Object.freeze({id:"other-view"})
    property var observerSub: null
    property var host: null
    property var correlation: Object.freeze({token:"held-original"})
    property var originalRequest: null
    property int acknowledgements: 0
    property int withdrawals: 0
    property int stops: 0
    property bool granted: false
    property bool ownerPermitsAudio: true
    property int sends: 0
    property var fixtureReply: Object.freeze({id:"synthetic-held-reply"})
    property bool replyAuthorized: false
    onOwnerPermitsAudioChanged: mount.notifyReviewAuthorityChanged(owner)
    QtObject {
        id: broker
        property bool ready: true
        signal partial(int id,string text)
        signal finished(int id)
        signal retired(int id)
        signal failed(int id)
        function acquire(id) { return true; }
        function stop(id) { return true; }
        function cancel(id) {}
    }
    Speech.HyperVoiceInputService { id: input; microphoneHost: broker }
    QtObject {
        id: player
        property bool busy: false
        property bool warm: false
        property bool workerOutstanding: false
        property bool retirementUnknown: false
        property string lastRead: ""
        property bool seekableActive:false
        property bool playbackPaused:false
        property bool playbackReady:false
        property bool engineSelectionReady:true
        property int maximumSeekableTextLength:4096
        property real playbackPosition:0
        property real playbackDuration:60
        property int playbackRequests:0
        signal speechCompleted()
        signal speechFailed(string reason)
        signal speechRetired(bool clean)
        function speak(text) { lastRead=text; busy=true; workerOutstanding=true; return true; }
        function endSession() { busy=true; warm=false; return true; }
        function speakSeekable(text) {
            if(busy||workerOutstanding||text.length>maximumSeekableTextLength)return false;
            lastRead=text;busy=true;workerOutstanding=true;seekableActive=true;
            playbackPaused=false;playbackReady=true;playbackPosition=0;return true;
        }
        function requestPlayback(action,seconds) {
            if(!seekableActive||!playbackReady)return false;
            if(action==="PAUSE"&&!playbackPaused)playbackPaused=true;
            else if(action==="PLAY"&&playbackPaused)playbackPaused=false;
            else if(action==="SEEK"&&Number.isFinite(seconds))playbackPosition=Math.max(0,Math.min(playbackDuration,seconds));
            else return false;
            playbackRequests++;return true;
        }
        function retire() {
            playbackReady=false;seekableActive=false;playbackPaused=false;
            busy=false;warm=false;workerOutstanding=false;speechRetired(true);
        }
    }
    Speech.HyperVoiceSession { id: session; inputService: input; speechService: player }
    Speech.HyperVoiceModeCoordinator {
        id: audioCoordinator
        inputService: input
        speechService: player
        talkSession: session
        onSubmitRequested: (owner,request) => fixture.submitOriginal(owner,request)
    }
    Speech.HyperVoiceSurfaceBinding {
        id: mount
        coordinator: audioCoordinator
        surfaceView: cherry
    }
    readonly property var reviewPanel: cherry.transcriptReviewPanel
    Window {
        width: 560; height: 560; visible: true
        UI.CherryCompactSurface {
            id: cherry
            anchors.fill: parent
            inputReady: fixture.granted
            viewLease: fixture.currentLease
            allowedActions: ["MIC","READ","STOP_AUDIO","TALK"]
            chatAudioObservation: mount.chatAudioObservation
            chatPlaybackRun:mount.chatPlaybackRun
            localTransportComponent:Component {
                Item {
                    property var compactView:null
                    property bool chatTransport:false
                    implicitHeight:60
                }
            }
            transcriptReviewGranted: mount.bound
            transcriptReviewGeneration: mount.reviewGeneration
            transcriptCaptureVerifier: function(c) { return mount.verifyReviewCapture(c); }
            transcriptReviewer: function(c) { return mount.reviewTranscript(c); }
            transcriptChanger: function(c,ref,action,text) { return mount.changeTranscript(c,ref,action,text); }
            transcriptInserter: function(c,ref) { return mount.insert(c,ref); }
        }
    }
    function findNamed(item,name) {
        if(item.objectName===name)return item;
        for(const child of item.children||[]){
            const found=findNamed(child,name);if(found)return found;
        }
        return null;
    }
    function findDraftEditor(item) { return findNamed(item,"cherryDraftEditor"); }
    function valid(lease,surface,revision) {
        return granted && !!lease && lease===currentLease && surface===cherry.surface
            && revision===cherry.currentRevision()
            && owner.client.verifyLease(cherry.conversationClient.subscription,lease)
            && owner.client.verifyDraft(cherry.conversationClient.subscription,lease,revision);
    }
    function mountOwner() {
        host={
            observe:function(e){return e===1;},
            submit:function(model,draft,epoch){
                if(model!=="fixture:local" || draft!=="spoken question" || epoch!==1) return null;
                fixture.sends++;
                return {accepted:true,correlation:fixture.correlation};
            },
            attach:function(c){fixture.acknowledgements++;return c===fixture.correlation;},
            stop:function(c){fixture.stops++;return c===fixture.correlation;},
            withdraw:function(c){fixture.withdrawals++;return c===fixture.correlation;}
        };
        const binding={ownerId:"held-owner",sessionId:"held-session",treeKey:"cherry",revision:1,model:"fixture:local"};
        owner=SharedOwner.createOwner(host,binding,
            function(v){return (v===cherry && fixture.ownerPermitsAudio) || v===fixture.observer;},
            function(v){return v===cherry?cherry.currentRevision():0;});
        const sub=owner.client.subscribe(cherry);
        observerSub=owner.client.subscribe(observer);
        leaseA=owner.client.acquire(sub);
        check(!!leaseA && !!observerSub && owner.start(),"actual shared owner and lease");
        currentLease=leaseA;
        cherry.conversationClient.ownerClient=owner.client;
        cherry.conversationClient.subscription=sub;
        cherry.conversationClient.inputLease=leaseA;
    }
    function submitOriginal(source,request) {
        if(source!==owner || !valid(currentLease,"CHAT",cherry.chatRevision)) return;
        if(!owner.client.submit(currentLease,request.text,cherry.chatRevision)) return;
        originalRequest=request;
        check(acknowledgements===1 && audioCoordinator.accept(owner,{type:"TURN_ACCEPTED",token:request.token,
            session:request.session,tree:request.tree,correlation:correlation}),"original accepted by shared owner");
    }
    function bindAudio() {
        return mount.bindSharedOwner(owner,cherry.conversationClient.subscription,
            currentLease,"held-session",function(ref,o,l,s) {
                return fixture.replyAuthorized && ref===fixture.fixtureReply && o===fixture.owner
                    && l===fixture.currentLease && s==="held-session" ? "exact synthetic reply" : null;
            },true);
    }
    function insert(capture,ref) {
        return mount.insert(capture,ref===undefined?mount.reviewTranscript(capture):ref);
    }
    function check(ok,msg) { if (!ok) throw Error(msg); }
    function gesture(action) {
        mount.lastAccepted=false;
        check(cherry.request(action,currentLease,cherry.surface) && mount.lastAccepted,"gesture "+action);
    }
    function talkGesture() {
        const talk=findNamed(cherry,"cherrySpeechModeDial");
        if(talk.currentIndex!==0)talk.selectionRequested(0,"TALK");
        check(!!talk && talk.visible && talk.activationEnabled,"actual conversational dial control");
        mount.lastAccepted=false;
        talk.activationPressed();
        talk.activationRequested();
        check(mount.lastAccepted,"waveform routes original TALK gesture");
    }
    function captureSpeech(text) {
        const isChat=cherry.surface==="CHAT";
        const mic=findNamed(cherry,isChat?"cherrySpeechModeDial":"cherryComposerMic");
        if(isChat)mic.selectionRequested(2,"MIC");
        check(!!mic && (isChat?mic.activationEnabled:mic.backendReady&&mic.available),"actual dictation control");
        function click(){
            if(isChat){mic.activationPressed();mic.activationRequested();}
            else{mic.pressStateChanged(true);mic.toggleRequested();}
        }
        mount.lastAccepted=false;
        click();
        check(mount.lastAccepted && input.busy,"shared microphone routes original capture");
        mount.lastAccepted=false;
        click();
        check(mount.lastAccepted,"shared microphone routes original finish");
        broker.partial(input.epoch,text); broker.finished(input.epoch);
        check(!audioCoordinator.reviewedText,"before mic retirement");
        broker.retired(input.epoch);
        check(audioCoordinator.reviewedText===text,"reviewable transcript after retirement");
    }
    Timer {
        // Initial geometry includes the shared Coffee button's 170ms animation.
        // Measure the settled visual baseline, not a transient startup frame.
        interval: 350; running: true; repeat: false
        onTriggered: {
            try {
                check(!cherry.request("MIC",leaseA,"CHAT"),"held default");
                const sharedStatus=findNamed(cherry,"cherryConversationStatus");
                const sharedFeed=cherry.conversationClient.feed;
                check(!!sharedStatus&&!!sharedFeed&&sharedStatus.parent===sharedFeed.parent
                    &&!sharedStatus.visible&&sharedFeed.y===0&&!sharedFeed.showComposer
                    &&!sharedFeed.sendEnabled,"shared panel retains held feed and status geometry");
                const outerFrame=findNamed(sharedFeed,"conversationOuterFrame");
                const headDivider=findNamed(cherry,"cherryChatHeaderDivider");
                const composerDivider=findNamed(cherry,"cherryChatComposerDivider");
                const promptField=findNamed(cherry,"cherryComposerField");
                check(sharedFeed.flatPresentation&&!!outerFrame&&!outerFrame.visible
                    &&!!promptField&&!promptField.flatPresentation&&promptField.border.width>=1
                    &&!!headDivider&&headDivider.visible&&headDivider.height===1
                    &&!composerDivider,
                    "unboxed conversation, original input field and no extra composer divider");
                const coffeeHost=findNamed(cherry,"cherryRightCoffeeRailHost");
                const coffeeButton=coffeeHost?findNamed(coffeeHost,"forestReasoningCoffee"):null;
                const baselineComposer=findNamed(cherry,"cherryComposerRow");
                const composerBottom=baselineComposer.mapToItem(cherry,0,baselineComposer.height).y;
                check(!!coffeeHost&&!!coffeeButton
                    &&Math.abs(coffeeHost.mapToItem(cherry,0,coffeeHost.height).y-composerBottom)<1
                    &&Math.abs(coffeeButton.mapToItem(cherry,0,coffeeButton.height).y-composerBottom)<1,
                    "actual coffee button and rail share composer bottom edge: composer="+composerBottom
                    +" host="+(coffeeHost?coffeeHost.mapToItem(cherry,0,coffeeHost.height).y:"missing")
                    +" button="+(coffeeButton?coffeeButton.mapToItem(cherry,0,coffeeButton.height).y:"missing"));
                const newChat=findNamed(cherry,"cherryNewChat");
                const settingsRail=findNamed(cherry,"cherryBottomSettingsRail");
                const settingsButton=settingsRail?settingsRail.selectorRepeater.itemAt(0):null;
                check(!!newChat&&newChat.visible&&!newChat.available&&!!settingsButton,
                    "shared NEW CHAT remains held and settings control is mounted");
                const newChatBottom=newChat.mapToItem(cherry,0,newChat.height).y;
                const settingsBottom=settingsButton.mapToItem(cherry,0,settingsButton.height).y;
                check(Math.abs(cherry.height-composerBottom-13)<1
                    &&Math.abs(newChatBottom-composerBottom)<1
                    &&Math.abs(settingsBottom-composerBottom)<1,
                    "prompt, NEW CHAT and SETTINGS share 13px footer baseline: prompt="+composerBottom
                    +" new="+newChatBottom+" settings="+settingsBottom+" body="+cherry.height);
                check(reviewPanel.parent.parent===baselineComposer.parent&&reviewPanel.parent.y<=baselineComposer.y,
                    "CHAT review is mounted above the composer");
                const nav=findNamed(cherry,"cherryNavigationRail");
                const identity=findNamed(cherry,"cherryIdentityRail");
                check(!!nav&&nav.compact&&nav.selectorRepeater.count===2&&nav.selectedIndex===-1
                    &&!!identity&&identity.selectorRepeater.count===1&&identity.selectedIndex===0,
                    "actual Tree selector and two upper modes");
                if(nav&&identity&&nav.selectorRepeater.count===2&&identity.selectorRepeater.count===1){
                    const voice=nav.selectorRepeater.itemAt(0);
                    const chat=identity.selectorRepeater.itemAt(0);
                    check(!!voice&&!!chat&&chat.open&&!voice.open,"shared DockButton selection state");
                    voice.leftClicked(null);
                    check(cherry.surface==="VOICE"&&voice.open&&!chat.open,"shared navigation switches to voice");
                    chat.leftClicked(null);
                    check(cherry.surface==="CHAT"&&chat.open&&!input.busy&&sends===0,
                        "shared navigation returns without provider or mic dispatch");
                }
                const heading=findNamed(cherry,"cherryConversationHeading");
                check(!!heading&&heading.surfaceLabel==="CHAT"&&heading.activeTree.name==="CHERRY",
                    "shared conversation heading uses original Cherry identity");
                const modelButton=findNamed(cherry,"cherryModelPickerButton");
                const composerMic=findNamed(cherry,"cherrySpeechModeDial");
                const draftViewport=findNamed(cherry,"cherryDraftScroll");
                check(!!modelButton && !modelButton.open && !!composerMic && !!draftViewport
                    && modelButton.parent===composerMic.parent
                    && composerMic.parent===draftViewport.parent
                    && Math.abs(composerMic.x-modelButton.x-modelButton.width-6)<0.01
                    && modelButton.y+modelButton.height/2===composerMic.y+composerMic.height/2
                    && draftViewport.x+draftViewport.width<=modelButton.x,
                    "fruit left of mounted dial with glow clearance, shared centerline and reserved editor space");
                const mountPlate=findNamed(composerMic,"selectorDialMount");
                check(!!mountPlate&&mountPlate.active&&mountPlate.item&&mountPlate.item.showScrews
                    &&mountPlate.item.screwsFit&&mountPlate.item.width<=composerMic.width+0.01
                    &&mountPlate.item.screwDiameter===4.5&&Math.abs(mountPlate.item.faceDiameter-31)<0.01,
                    "real InstrumentChassis mounts compact face with all screws fitting");
                const composer=findNamed(cherry,"cherryComposerRow");
                const sendControl=findNamed(cherry,"cherryComposerSend");
                const stopControl=findNamed(cherry,"cherryComposerStopReply");
                check(!!composer && !!sendControl && !stopControl
                    && sendControl.x>=composer.fieldGuide.x+composer.fieldGuide.width
                    && sendControl.width===composer.primaryWidth
                    &&sendControl.height===40&&composer.height===40
                    &&sendControl.y+sendControl.height===composer.height
                    && !sendControl.enabledAction,
                    "shared composer has same minimum height and single contextual primary action as Forest");
                const composerParent=modelButton.parent;
                const leftDivider=findNamed(composerParent,"forestSpeechDialLeftDivider");
                const rightDivider=findNamed(composerParent,"forestSpeechDialRightDivider");
                const dialRight=composerMic.mapToItem(composer,composerMic.width,0).x;
                const leftGap=composerMic.x-modelButton.x-modelButton.width;
                const rightGap=sendControl.mapToItem(composer,0,0).x-dialRight;
                check(Math.abs(leftGap-rightGap)<0.01&&Math.abs(rightGap-6)<0.01,
                    "equal physical clearance on both sides of the speech dial");
                check(!!leftDivider&&!!rightDivider&&leftDivider.visible&&rightDivider.visible
                    &&leftDivider.x===composerMic.x
                    &&rightDivider.x+rightDivider.width===composerMic.x+composerMic.width
                    &&leftDivider.y===composerMic.y&&rightDivider.y===composerMic.y
                    &&leftDivider.height===composerMic.height&&rightDivider.height===composerMic.height
                    &&leftDivider.width===composerParent.border.width&&rightDivider.width===composerParent.border.width
                    &&Qt.colorEqual(leftDivider.color,composerParent.border.color)
                    &&Qt.colorEqual(rightDivider.color,composerParent.border.color),
                    "inset divider edges match the live prompt border and dial footprint");
                modelButton.leftClicked(null);
                check(cherry.surface==="CHAT" && heading.surfaceLabel==="CHAT" && modelButton.open
                    && cherry.modelPopupOpen && cherry.preferenceScope==="MODELS"
                    && modelButton.parent===composerParent && modelButton.visible
                    && !cherry.settingsPanel.ready,"same picker opens independent held model menu without granting access");
                modelButton.leftClicked(null);
                check(cherry.surface==="CHAT" && !modelButton.open && !cherry.modelPopupOpen
                    && modelButton.parent===composerParent
                    && !input.busy && sends===0,"picker returns to composer without dispatch");
                const talk=composerMic;
                check(!!talk&&talk.visible&&!talk.activationEnabled&&talk.interactive
                    &&talk.currentIndex===1&&talk.options.length===3
                    &&talk.angleForIndex(0)===-150&&talk.angleForIndex(1)===-90&&talk.angleForIndex(2)===-30
                    &&talk.normalizedIndex(-1)===0&&talk.normalizedIndex(3)===2
                    &&!findNamed(cherry,"cherryComposerTalk"),
                    "one compact bounded three-detent selector, neutral by default");
                const lamps=findNamed(cherry,"cherrySpeechModeLamps");
                const leftLamp=findNamed(lamps,"cherrySpeechModeLamp0");
                const centerLamp=findNamed(lamps,"cherrySpeechModeLamp1");
                const rightLamp=findNamed(lamps,"cherrySpeechModeLamp2");
                const innerRing=findNamed(talk,"selectorInnerRing");
                check(!!lamps&&lamps.visible&&!!leftLamp&&!!centerLamp&&!!rightLamp
                    &&lamps.mapToItem(cherry,0,lamps.height).y<talk.mapToItem(cherry,0,0).y
                    &&!!innerRing&&innerRing.visible&&centerLamp.selected&&!leftLamp.selected&&!rightLamp.selected
                    &&Qt.colorEqual(innerRing.border.color,centerLamp.color),"neutral ring and external lamps agree");
                talk.selectionRequested(0,"TALK");
                check(talk.currentIndex===0&&!talk.activationEnabled&&leftLamp.selected&&!centerLamp.selected&&!rightLamp.selected
                    &&Qt.colorEqual(innerRing.border.color,leftLamp.color),"held TALK lamp and inner ring update without grant");
                talk.activationPressed();talk.activationRequested();
                talk.selectionRequested(2,"MIC");
                check(talk.currentIndex===2&&!talk.activationEnabled&&rightLamp.selected&&!leftLamp.selected&&!centerLamp.selected
                    &&Qt.colorEqual(innerRing.border.color,rightLamp.color),"held dictation lamp and ring update without grant");
                talk.activationPressed();talk.activationRequested();
                talk.selectionRequested(1,"NEUTRAL");
                check(talk.currentIndex===1&&!input.busy&&!audioCoordinator.occupied,"held selection never dispatches audio");
                const replySpeaker=findNamed(cherry,"cherrySpeakReply");
                const removedStop=findNamed(cherry,"cherryComposerStopAudio");
                const readerActions=findNamed(cherry,"cherryReaderActionFlow");
                const paperclipControl=findNamed(cherry,"promptAttachmentPicker");
                const previewControl=findNamed(cherry,"cherryPublicPreviewButton");
                check(!!replySpeaker&&replySpeaker.visible&&!replySpeaker.available
                    &&replySpeaker.parent===heading.parent&&replySpeaker.x+replySpeaker.width<=previewControl.x
                    &&heading.x+heading.width<=replySpeaker.x
                    &&!removedStop&&!replySpeaker.stopping&&!!paperclipControl
                    &&!!readerActions&&!readerActions.visible,
                    "CHAT has one contextual header speaker and no redundant audio stop or bottom row");
                replySpeaker.pressStateChanged(true);replySpeaker.leftClicked(null);
                check(!input.busy&&!player.busy&&!audioCoordinator.occupied,"held playback controls cannot dispatch");
                const heldMic=findNamed(cherry,"cherryComposerMic");
                check(!!heldMic && !heldMic.visible && !heldMic.backendReady && !heldMic.available,
                    "VOICE-only microphone hidden in CHAT");
                heldMic.toggleRequested();
                check(!input.busy && !audioCoordinator.occupied,"no default microphone grant");
                mountOwner();
                granted=true;
                ownerPermitsAudio=false;
                check(!bindAudio() && !mount.bound,"independent verifier refuses bind");
                ownerPermitsAudio=true;
                check(bindAudio() && !bindAudio(),"explicit mount once");
                ownerPermitsAudio=false;
                check(cherry.request("MIC",leaseA,"CHAT") && !mount.lastAccepted
                    && !audioCoordinator.occupied,"independent verifier refuses gesture");
                ownerPermitsAudio=true;
                cherry.allowedActions=["MIC","READ","STOP_AUDIO","TALK","INSERT_TRANSCRIPT","SPEAK_REPLY",
                    "REVIEW_TRANSCRIPT","EDIT_TRANSCRIPT","CLEAR_TRANSCRIPT"];
                const actions=cherry.allowedActions;
                cherry.allowedActions=[];
                check(!mount.route(leaseA,"CHAT","MIC",cherry.currentText(),cherry.currentRevision())
                    && !audioCoordinator.occupied,"lease does not grant audio");
                cherry.allowedActions=actions;
                const sharedEditor=findDraftEditor(cherry);
                check(!!sharedEditor && sharedEditor===cherry.editor,"shared editor identity");
                check(cherry.edit("first line\nsecond line"),"multiline draft accepted");
                sharedEditor.cursorPosition=0;
                const firstY=sharedEditor.cursorRectangle.y;
                sharedEditor.cursorPosition=sharedEditor.text.length;
                check(sharedEditor.text==="first line\nsecond line"
                    && sharedEditor.cursorRectangle.y>firstY,"multiline insertion geometry");
                check(sends===0,"multiline editing does not submit");
                const sendButton=findNamed(cherry,"cherryComposerSend");
                const stopButton=findNamed(cherry,"cherryComposerStopReply");
                check(!!sendButton && !stopButton && sendButton.askLabel==="SEND"
                    &&sendButton.action==="SEND","single original shared primary control");
                check(!sendButton.enabledAction,"no default primary grant");
                cherry.allowedActions=actions.concat(["SEND","STOP_REPLY"]);
                cherry.conversationClient.refresh();
                check(cherry.edit("spoken question"),"draft for stale primary capture");
                sendButton.pressStateChanged(true);
                check(cherry.edit("changed draft"),"change revision after press");
                sendButton.primaryRequested();
                check(sends===0,"stale primary button capture cannot submit");
                cherry.allowedActions=actions;
                const paperclip=findNamed(cherry,"promptAttachmentPicker");
                const composerField=findNamed(cherry,"cherryComposerField");
                check(!!paperclip&&!!composerField&&paperclip.parent===composerField
                    &&paperclip.visible&&!paperclip.available,"paperclip mounted in prompt; no default attachment grant");
                if(paperclip){
                    paperclip.pressStateChanged(true);
                    paperclip.leftClicked(null);
                    check(cherry.pickerCapture===null,"held paperclip cannot open picker");
                }
                const attachmentList=findNamed(cherry,"cherryComposerAttachments");
                check(!!attachmentList && attachmentList.rows.length===0,"shared attachment list");
                const fileCapture=cherry.captureInput(0,0);
                const syntheticUrl="file:///fixture/unopened.txt";
                check(!cherry.requestFiles([syntheticUrl],fileCapture),"attachment needs explicit grant");
                cherry.allowedActions=actions.concat(["ATTACH"]);
                check(!!paperclip&&paperclip.available,"paperclip observes existing attachment grant");
                if(paperclip){
                    paperclip.pressStateChanged(true);
                    cherry.edit("stale attachment press");
                    paperclip.leftClicked(null);
                    check(cherry.pickerCapture===null,"stale draft cannot open file picker");
                    // The real picker can be opened only by a fresh gesture.
                    paperclip.pressStateChanged(true);
                    paperclip.leftClicked(null);
                    check(!!cherry.pickerCapture&&cherry.pickerCapture.lease===leaseA,
                        "fresh paperclip routes original picker with captured lease");
                    cherry.cancelPicker();
                    check(cherry.pickerCapture===null,"picker cancellation retires capture");
                }
                check(cherry.requestFiles([syntheticUrl],cherry.captureInput(0,0))
                    && attachmentList.rows.length===1,"owner-checked attachment metadata");
                check(!cherry.requestFiles([syntheticUrl],fileCapture),"duplicate attachment refused");
                // Repeater materializes the real shared row. No picker or file read.
                const removeButton=findNamed(cherry,"promptAttachmentRemove");
                const insertButton=findNamed(cherry,"promptAttachmentInsert");
                check(!!removeButton && !!insertButton && !insertButton.available,"import stays held");
                removeButton.pressStateChanged(true);
                removeButton.leftClicked(null);
                check(attachmentList.rows.length===0,"shared removal routes original lease");
                cherry.allowedActions=actions;
                check(cherry.edit("chat: "),"CHAT editor");
                const stale=cherry.captureInput(6,6);
                captureSpeech("hello");
                const originalReview=mount.reviewTranscript(stale);
                check(!!originalReview && originalReview.text==="hello" && reviewPanel.ready
                    && reviewPanel.reference===originalReview && reviewPanel.reviewedText==="hello","actual panel shows exact review");
                check(!mount.changeTranscript(stale,Object.freeze({text:"hello"}),"CLEAR_TRANSCRIPT",""),
                    "copied review identity refused");
                ownerPermitsAudio=false;
                check(mount.reviewTranscript(stale)===null && !reviewPanel.ready && !reviewPanel.reviewedText
                    && !mount.changeTranscript(stale,originalReview,"EDIT_TRANSCRIPT","bad"),"owner refusal clears visible review");
                ownerPermitsAudio=true;
                check(reviewPanel.ready && reviewPanel.perform("EDIT_TRANSCRIPT",stale,originalReview,"hello edited"),"actual panel edits review");
                const editedReview=mount.reviewTranscript(stale);
                check(!!editedReview && editedReview!==originalReview && editedReview.text==="hello edited"
                    && !mount.changeTranscript(stale,originalReview,"CLEAR_TRANSCRIPT",""),"stale review cannot clear edit");
                check(reviewPanel.perform("CLEAR_TRANSCRIPT",stale,editedReview,"") && !reviewPanel.ready
                    && mount.reviewTranscript(stale)===null && cherry.chatDraft==="chat: " && sends===0,
                    "clear only reviewed transcript");
                captureSpeech("hello");
                const newReview=mount.reviewTranscript(stale);
                check(!!newReview && newReview!==originalReview && newReview.text==="hello"
                    && !mount.changeTranscript(stale,originalReview,"CLEAR_TRANSCRIPT",""),"same text new capture identity");
                check(cherry.edit("new chat: "),"edit during review");
                check(mount.reviewTranscript(stale)===null
                    && !mount.changeTranscript(stale,newReview,"CLEAR_TRANSCRIPT",""),"stale draft cannot clear review");
                check(!insert(stale) && audioCoordinator.reviewedText==="hello","stale capture retained");
                const current=cherry.captureInput(10,10);
                mount.lastAccepted=false;
                check(!cherry.requestTranscript(current) && !mount.lastAccepted
                    && audioCoordinator.reviewedText==="hello","old bare gesture cannot insert");
                check(!insert(current,originalReview) && !insert(current,editedReview)
                    && !insert(current,Object.freeze({text:"hello"}))
                    && !mount.insert(current),"old copied or missing review cannot insert");
                const draftEditor=findDraftEditor(cherry);
                check(!!draftEditor,"actual compact draft editor");
                draftEditor.select(10,10);
                const selection=reviewPanel.captureProvider();
                check(selection.from===10&&selection.to===10&&selection.source===cherry.chatDraft,"actual editor capture");
                check(reviewPanel.ready && reviewPanel.reference===newReview
                    && reviewPanel.perform("INSERT_TRANSCRIPT",selection,newReview,"hello")
                    && !reviewPanel.ready && cherry.chatDraft==="new chat: hello","actual panel CHAT insertion");
                check(!insert(current) && mount.reviewTranscript(cherry.captureInput(0,0))===null && sends===0,"no duplicate or SEND");
                gesture("STOP_AUDIO");
                check(!audioCoordinator.occupied,"manual lease retired");
                const replyCapture=cherry.captureInput(0,0);
                cherry.committedReplyRef=fixtureReply;
                check(replySpeaker.available&&!replySpeaker.stopping,"existing exact reply grant exposed");
                replySpeaker.pressStateChanged(true);
                cherry.committedReplyRef=Object.freeze({id:"replacement"});
                mount.lastAccepted=false;
                replySpeaker.leftClicked(null);
                check(!mount.lastAccepted&&!player.busy,"stale committed reply gesture refused");
                cherry.committedReplyRef=fixtureReply;
                check(!cherry.request("SPEAK_REPLY",leaseA,"CHAT"),"generic draft speech refused");
                check(!cherry.requestReply(replyCapture,Object.freeze({id:"synthetic-held-reply"})),"copied ref refused");
                mount.lastAccepted=false;
                check(cherry.requestReply(replyCapture,fixtureReply) && !mount.lastAccepted && !player.busy,"resolver refusal");
                replyAuthorized=true;
                ownerPermitsAudio=false;
                check(cherry.requestReply(replyCapture,fixtureReply) && !mount.lastAccepted && !player.busy,"owner refusal");
                ownerPermitsAudio=true;
                const originalResolver=mount.replyResolver;
                mount.replyResolver=function(ref,o,l,s) {
                    mount.replyResolver=originalResolver;
                    return "stale replaced resolver";
                };
                check(cherry.requestReply(replyCapture,fixtureReply) && !mount.lastAccepted
                    && !player.busy && !audioCoordinator.occupied,"resolver replacement during read refuses playback");
                mount.replyResolver=function(ref,o,l,s) {
                    mount.notifyReviewAuthorityChanged(fixture.owner);
                    return "stale authority";
                };
                check(cherry.requestReply(replyCapture,fixtureReply) && !mount.lastAccepted
                    && !player.busy && !audioCoordinator.occupied,"authority invalidation during read refuses playback");
                mount.replyResolver=originalResolver;
                // Revoke at the actual audio acquisition boundary, after a
                // valid text resolution but before the player can receive it.
                const revokeDuringAcquire=function() {
                    if(audioCoordinator.occupied) fixture.ownerPermitsAudio=false;
                };
                audioCoordinator.occupiedChanged.connect(revokeDuringAcquire);
                check(cherry.requestReply(replyCapture,fixtureReply) && !mount.lastAccepted
                    && !player.busy && !audioCoordinator.occupied,"acquisition boundary rechecks recipient");
                audioCoordinator.occupiedChanged.disconnect(revokeDuringAcquire);
                ownerPermitsAudio=true;
                mount.lastAccepted=false;
                replySpeaker.pressStateChanged(true);replySpeaker.leftClicked(null);
                check(mount.lastAccepted&&player.lastRead==="exact synthetic reply"&&sends===0,
                    "actual speaker reads only exact committed reply");
                check(replySpeaker.stopping&&replySpeaker.available,"same speaker becomes stop for mounted audio custody");
                const run=mount.chatPlaybackRun;
                const deck=findNamed(cherry,"cherryChatTransportMount");
                check(!!run&&player.seekableActive&&deck.visible&&deck.active
                    &&deck.item&&deck.item.chatTransport&&deck.item.compactView===cherry,
                    "actual chat transport mount with exact reply run");
                check(mount.controlChatPlayback(run,"PAUSE")&&player.playbackPaused&&deck.visible,
                    "pause retains contextual deck");
                check(mount.controlChatPlayback(run,"FORWARD")&&player.playbackPosition===10
                    &&mount.controlChatPlayback(run,"SEEK",35)&&player.playbackPosition===35
                    &&mount.controlChatPlayback(run,"REWIND")&&player.playbackPosition===25
                    &&mount.controlChatPlayback(run,"PLAY")&&!player.playbackPaused,
                    "pause resume and seek use same physical service");
                const requests=player.playbackRequests;
                check(!mount.controlChatPlayback(Object.freeze({}),"PAUSE")
                    &&!mount.controlChatPlayback(run,"SEEK",NaN)
                    &&!mount.controlChatPlayback(run,"START")&&player.playbackRequests===requests,
                    "foreign run, invalid seek and start refused");
                ownerPermitsAudio=false;
                check(!mount.controlChatPlayback(run,"PAUSE")&&player.playbackRequests===requests,
                    "owner withdrawal refuses playback effect");
                ownerPermitsAudio=true;
                const preservedDraft=cherry.chatDraft;
                replySpeaker.pressStateChanged(true);
                cherry.edit("stale audio stop press");
                mount.lastAccepted=false;
                replySpeaker.leftClicked(null);
                check(!mount.lastAccepted&&player.busy,"stale audio stop cannot retire playback");
                cherry.edit(preservedDraft);
                replySpeaker.pressStateChanged(true);replySpeaker.leftClicked(null);
                check(mount.lastAccepted&&stops===0&&sends===0,"contextual audio stop never stops model generation");
                player.retire();
                check(!audioCoordinator.occupied&&!replySpeaker.stopping&&!deck.visible&&!mount.chatPlaybackRun
                    &&!mount.controlChatPlayback(run,"PLAY"),"reply retired, deck hidden and stale run refused");
                replySpeaker.pressStateChanged(true);replySpeaker.leftClicked(null);
                const nextRun=mount.chatPlaybackRun;
                check(mount.lastAccepted&&nextRun&&nextRun!==run&&!mount.controlChatPlayback(run,"PAUSE"),"new reply run cannot reuse old capture");
                player.retire();
                check(!audioCoordinator.occupied&&!deck.visible&&!mount.chatPlaybackRun,"natural completion retires current playback without user stop");
                cherry.committedReplyRef=null; replyAuthorized=false;
                check(cherry.selectSurface("VOICE") && !audioCoordinator.occupied,"surface retires idle manual lease");
                check(cherry.edit("say: "),"VOICE editor");
                captureSpeech("read me");
                draftEditor.select(0,4);
                const voiceCapture=reviewPanel.captureProvider();
                check(voiceCapture.from===0&&voiceCapture.to===4&&voiceCapture.surface==="VOICE","actual selected voice text");
                check(reviewPanel.ready && reviewPanel.perform("INSERT_TRANSCRIPT",voiceCapture,reviewPanel.reference,"read me")
                    && !reviewPanel.ready && cherry.voiceDraft==="read me ","actual panel VOICE selection replacement");
                check(cherry.edit("say exactly this"),"review edit");
                gesture("READ");
                check(player.lastRead==="say exactly this" && sends===0,"read exact editor text only");
                check(cherry.selectSurface("CHAT") && audioCoordinator.occupied,"switch waits speech retirement");
                check(!cherry.request("MIC",leaseB,"CHAT"),"foreign lease denied");
                player.retire();
                check(!audioCoordinator.occupied && cherry.chatDraft==="new chat: hello"
                    && cherry.voiceDraft==="say exactly this" && sends===0,"drafts preserved without inference");
                // Leave the visual token intentionally unchanged after
                // the canonical owner transfers input. The independent
                // verifier must refuse the stale gesture even then.
                const old=leaseA;
                const other=owner.client.transfer(old,observerSub);
                check(!!other && !owner.client.verifyLease(old.subscription,old),"owner transfer");
                check(cherry.viewLease===old && mount.bound
                    && cherry.request("MIC",old,"CHAT") && !mount.lastAccepted
                    && !audioCoordinator.occupied,"stale visual token cannot capture");
                check(mount.unbind(),"explicit stale mount withdrawal");
                leaseA=owner.client.transfer(other,old.subscription);
                check(!!leaseA && leaseA!==old,"fresh owner-issued lease");
                currentLease=leaseA;
                cherry.conversationClient.inputLease=leaseA;
                check(bindAudio(),"fresh verified mount");
                gesture("MIC");
                const captureEpoch=input.epoch;
                granted=false;
                check(!mount.bound && audioCoordinator.occupied && input.busy,"readiness loss fences and retires capture");
                granted=true;
                check(!bindAudio(),"no rebind during retirement");
                broker.retired(captureEpoch);
                check(!audioCoordinator.occupied && !mount.bound,"no automatic rebind");
                check(bindAudio(),"explicit fresh bind after retirement");
                const waveform=findNamed(cherry,"cherrySpeechModeDial");
                waveform.selectionRequested(0,"TALK");
                check(waveform.currentIndex===0&&!input.busy&&!audioCoordinator.occupied,
                    "dial selection alone never starts audio");
                waveform.activationPressed();
                cherry.edit("stale talk press");
                mount.lastAccepted=false;
                waveform.activationRequested();
                check(!mount.lastAccepted&&!input.busy&&!audioCoordinator.occupied,"stale waveform gesture refused");
                // Authority disappears after a valid TALK gesture but
                // before the microphone releases its transcript.
                talkGesture(); talkGesture();
                ownerPermitsAudio=false;
                broker.partial(input.epoch,"never submit"); broker.finished(input.epoch); broker.retired(input.epoch);
                check(sends===0 && !audioCoordinator.occupied && !session.active
                    && !input.busy && stops===0 && withdrawals===0,"owner revoked at actual submit boundary");
                ownerPermitsAudio=true;
                // TALK must submit through the actual owner, not an
                // independent conversation or the manual insertion path.
                talkGesture(); talkGesture();
                broker.partial(input.epoch,"spoken question"); broker.finished(input.epoch);
                check(sends===0,"no submit before microphone retirement");
                broker.retired(input.epoch);
                check(sends===1 && acknowledgements===1 && !!originalRequest,"one original owner submit");
                cherry.conversationClient.refresh();
                check(cherry.conversationClient.feed.messages.length===1
                    && cherry.conversationClient.feed.messages[0].body==="spoken question","shared projection");
                check(mount.unbind() && !mount.bound && audioCoordinator.revoking,"retire original audio view");
                leaseB=owner.client.transfer(leaseA,observerSub);
                check(!!leaseB && owner.client.detach(leaseA.subscription),"transfer and detach old view");
                currentLease=null; granted=false;
                check(!owner.client.submit(leaseA,"stale",cherry.chatRevision)
                    && withdrawals===0 && stops===0,"stale view cannot submit or end");
                check(owner.transport.receive(host,1,correlation,{sequence:1,status:"UNKNOWN_HOLD",text:"",
                    local_outcome:"ABORTED_LOCAL",provisional:false,native_admitted:false}),"held terminal projection");
                const terminal=owner.client.read(observerSub,leaseB);
                check(terminal && terminal.state.status==="UNKNOWN_HOLD" && !terminal.canSubmit
                    && audioCoordinator.occupied && session.phase==="THINKING"
                    && player.lastRead==="say exactly this" && !input.busy,"projection is not settlement or rearm");
                console.info("CHERRY_EDITOR_AUDIO_PASS"); Qt.quit();
            } catch(e) { console.error("CHERRY_EDITOR_AUDIO_FAIL "+e.message); Qt.exit(1); }
        }
    }
}
