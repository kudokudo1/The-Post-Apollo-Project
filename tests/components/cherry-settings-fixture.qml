import QtQuick
import QtQuick.Window
import Quickshell
import "widgets/forest/ui2" as UI
import "components" as Components
ShellRoot {
    id:root
    property bool failed:false
    property var ticket:Object.freeze({id:"settings-fixture"})
    property var events:[]
    function check(ok,reason){if(!ok){failed=true;console.error("CHERRY_SETTINGS_FAIL "+reason);}}
    Window {
        visible:true;width:440;height:380
        UI.CherrySettingsPanel {
            id:panel
            anchors.fill:parent
            verifyObservation:(o,r,t,a)=>o===root.ticket&&r===2&&t==="CHERRY"
            onPreferenceRequested:(o,r,a,v)=>root.events=root.events.concat([{action:a,value:v}])
        }
    }
    property var mountedEvents:[]
    property int voiceSelections:0
    property var voiceObservation:null
    property bool voiceAllowed:true
    function selectEngine(observation,engine){
        if(!voiceAllowed||observation!==voiceObservation||!observation.selectable
            ||["espeak","piper","kokoro"].indexOf(engine)<0)return false;
        voiceSelections++;
        voiceObservation=Object.freeze({engine:engine,selectable:true});
        return true;
    }
    Window {
        visible:true;width:480;height:380
        UI.CherryCompactSurface {
            id:compact
            anchors.fill:parent
            verifySettingsObservation:(o,r,t,a)=>o===root.ticket&&r===2&&t==="CHERRY"&&a==="FORM"
            voiceEngineObservation:root.voiceObservation
            voiceEngineSelector:(o,engine)=>root.selectEngine(o,engine)
            onSettingsPreferenceRequested:(o,r,a,v)=>root.mountedEvents=root.mountedEvents.concat([{observation:o,revision:r,action:a,value:v}])
        }
    }
    function supplyMounted(trees) {
        compact.settingsObservation=root.ticket;
        compact.settingsTrees=trees;
        compact.settingsRevision=2;
        compact.settingsInventoryStatus="REACHABLE";
        compact.settingsModels=[{name:"fixture:local"}];
        compact.settingsAllowedActions=["FORM","SAVE"];
        compact.settingsObservationCurrent=true;
    }
    function findItem(item,name) {
        if(item.objectName===name)return item;
        for(const child of item.children||[]){
            const found=findItem(child,name);if(found)return found;
        }
        return null;
    }
    property string longDraft:("long draft line\n").repeat(48)
    property double scrollRevision:-1
    property real fixedMenuY:0
    Timer {
        interval:200;running:true;repeat:true
        property int phase:0
        onTriggered:{
            if(phase===0){
                root.check(compact.edit(root.longDraft),"bounded long draft");
                root.scrollRevision=compact.chatRevision;
                phase++;return;
            }
            if(phase===1){
                const viewport=root.findItem(compact,"cherryDraftScroll");
                const editor=root.findItem(compact,"cherryDraftEditor");
                root.check(!!viewport&&!!editor&&viewport.clip
                    &&viewport.contentHeight>viewport.height,"long draft uses clipped scroll viewport");
                if(viewport&&editor){
                    editor.cursorPosition=editor.length;
                    viewport.revealCursor();
                    root.check(viewport.contentY>0&&viewport.contentY<=viewport.contentHeight-viewport.height
                        &&editor.cursorRectangle.y+editor.cursorRectangle.height<=viewport.contentY+viewport.height+1,
                        "end caret reachable inside viewport");
                    root.check(compact.chatRevision===root.scrollRevision&&compact.chatDraft===root.longDraft,
                        "scroll does not change exact draft");
                }
                root.check(compact.selectSurface("VOICE")&&compact.selectSurface("CHAT")
                    &&compact.chatDraft===root.longDraft,"scrollable draft survives surface change");
                phase++;return;
            }
            if(phase===3){
                const menu=root.findItem(compact,"cherrySharedModelMenu");
                const viewport=root.findItem(compact,"cherrySharedInventory");
                const host=root.findItem(compact,"cherryModelPopupHost");
                root.check(!!menu&&!!viewport&&!!host&&menu.visible
                    &&Math.abs(menu.height-host.height)<1
                    &&viewport.height>0&&viewport.contentHeight>viewport.height,
                    "model menu fits actual host with bounded internal scroll");
                if(menu&&viewport){
                    root.fixedMenuY=menu.mapToItem(compact,0,0).y;
                    viewport.positionViewAtEnd();
                }
                phase++;return;
            }
            if(phase===4){
                stop();
                const menu=root.findItem(compact,"cherrySharedModelMenu");
                const viewport=root.findItem(compact,"cherrySharedInventory");
                root.check(!!menu&&!!viewport
                    &&Math.abs(menu.mapToItem(compact,0,0).y-root.fixedMenuY)<1
                    &&viewport.contentY>viewport.originY,
                    "inventory scroll does not move menu chrome");
                if(!root.failed)console.info("CHERRY_SETTINGS_PASS");
                Qt.quit();return;
            }
            const trees={};
            for(const k of ["CHERRY","MAPLE","BRISTLECONE_PINE","CEDAR","MACINTOSH"])
                trees[k]={small:"",big:"",form:"AUTO",reasoning:0};
            panel.trees=trees;
            panel.allowedActions=["FORM","SMALL","BIG","REASONING","SPOKEN_REPLIES","SAVE"];
            root.check(!panel.capture()&&!panel.request(null,"FORM","BIG"),"default held");
            root.check(panel.persistenceNotice==="SETTINGS NOT CURRENT"&&panel.inventoryNotice==="","no invented status while held");
            panel.observation=root.ticket;panel.observationCurrent=true;panel.revision=2;
            const actions=panel.allowedActions;
            panel.allowedActions=["LOAD"];
            root.check(panel.persistenceNotice==="LOAD REQUIRED // READ EXISTING PREFERENCES"
                &&panel.inventoryNotice==="MODEL INVENTORY UNAVAILABLE // FOREST: SCAN ALL","explicit recovery guidance");
            panel.allowedActions=["FORM"];
            root.check(panel.persistenceNotice==="REV 2 // NO SAVE OFFERED","no fabricated save receipt");
            panel.allowedActions=actions;
            panel.inventoryStatus="REACHABLE";panel.models=[];
            root.check(panel.inventoryNotice==="NO INSTALLED MODELS IN CURRENT INVENTORY","empty inventory distinct from unchecked");
            panel.models=[{name:"fixture:local"}];
            root.check(panel.inventoryNotice==="1 INSTALLED MODEL // FOREST INVENTORY"
                &&panel.persistenceNotice==="REV 2 // SAVE AVAILABLE"&&root.events.length===0,"status is presentation only");
            const c=panel.capture();
            root.check(panel.request(c,"SMALL","fixture:local")&&!panel.request(c,"BIG","unknown"),"installed model only");
            root.check(panel.request(c,"FORM","AUTO")&&!panel.request(c,"FORM","INVALID"),"existing form policy");
            root.check(panel.request(c,"REASONING",3)&&!panel.request(c,"REASONING",4),"existing reasoning policy");
            root.check(panel.request(c,"SPOKEN_REPLIES",true)&&!panel.request(c,"SPOKEN_REPLIES","true"),"explicit boolean");
            root.check(panel.request(c,"SAVE",null)&&!panel.request(c,"LOAD",null),"action scope");
            root.check(root.events.length===5&&panel.choice.form==="AUTO"&&!panel.spokenReplies,"intent only");
            panel.revision=3;
            root.check(!panel.request(c,"FORM","BIG"),"stale revision refused");
            panel.revision=2;panel.observation={id:"settings-fixture"};
            root.check(!panel.request(panel.capture(),"FORM","BIG"),"copied observation refused");
            root.check(compact.edit("preserve chat")&&compact.selectSurface("VOICE")&&compact.edit("preserve voice"),"separate drafts");
            root.check(compact.selectSurface("CHAT")&&compact.setModelPopup(true)&&compact.surface==="CHAT"&&compact.settingsPanel.visible&&!compact.settingsPanel.capture(),"model popup opens without leaving chat");
            root.supplyMounted(trees);
            const modelMenu=root.findItem(compact,"cherrySharedModelMenu");
            root.check(!!modelMenu&&modelMenu.visible&&modelMenu.closeEnabled
                &&modelMenu.preferenceLabel==="SAVE"&&!modelMenu.scanEnabled
                &&modelMenu.scanLabel==="SCAN OFF","shared model menu acknowledges only offered actions");
            if(modelMenu){modelMenu.preferencePressed();modelMenu.preferenceRequested();}
            root.check(root.mountedEvents.length===0,"shared header cannot bypass recipient verifier");
            const slots=root.findItem(compact,"cherryModelEquipmentSlots");
            root.check(!!modelMenu&&modelMenu.owner&&modelMenu.owner.selectedTreeIndex===0,"shared workspace mounted on Cherry-only owner");
            if(modelMenu){modelMenu.autoPreviewOpen=true;root.check(!modelMenu.benchmarkReportsOpen,"AUTO page independent");modelMenu.benchmarkReportsOpen=true;root.check(!modelMenu.autoPreviewOpen,"BENCH page replaces AUTO");modelMenu.benchmarkReportsOpen=false;}
            root.check(!!slots&&slots.smallLabel==="EMPTY"&&slots.bigLabel==="EMPTY"
                &&!slots.clearOffered&&!slots.clearEnabled,"shared equipment rows retain held clear permission");
            const popupCapture=compact.settingsPanel.capture();
            if(modelMenu){modelMenu.autoPreviewOpen=true;modelMenu.closeRequested();root.check(!modelMenu.autoPreviewOpen&&!modelMenu.benchmarkReportsOpen,"close resets independent submenu");}
            root.check(compact.surface==="CHAT"&&!compact.modelPopupOpen&&!compact.settingsObservation&&!compact.settingsPanel.request(popupCapture,"FORM","BIG"),"close retires popup capture");
            const settings=compact.settingsPanel;
            root.check(compact.selectSurface("SETTINGS")&&!modelMenu.visible&&!compact.preferenceScope
                &&!settings.visible&&!settings.captureVoiceEngine(),"settings empty");
            const identity=root.findItem(compact,"cherryIdentityRail");
            const tree=root.findItem(compact,"forestNarrowTreeButton");
            const glyph=root.findItem(compact,"forestNarrowTreeGlyph");
            const rail=root.findItem(compact,"cherryIdentityAndModes");
            const modes=root.findItem(compact,"cherryNavigationRail");
            const role=root.findItem(compact,"forestNarrowTreeRole");
            root.check(!!identity&&!!tree&&!!glyph&&!!rail&&identity.narrowIdentity,"shared original Tree mounted");
            if(tree&&glyph&&rail){
                root.check(Math.abs(tree.width-96)<1&&tree.height===34&&glyph.visible
                    &&rail.height<=compact.height,"Tree geometry "+tree.width+"x"+tree.height+" rail "+rail.height+"/"+compact.height+" glyph "+glyph.visible);
                const settingsRail=root.findItem(compact,"cherryBottomSettingsRail");
                const settingsBoard=root.findItem(settingsRail,"settingsBoardArtwork");
                root.check(!!settingsBoard&&settingsBoard.visible
                    &&String(settingsBoard.source).endsWith("/assets/icons/settings-board.svg"),
                    "one approved Settings artwork, independent Tree identity");
                const treesHeading=root.findItem(compact,"cherryTreesHeading");
                const name=root.findItem(compact,"forestNarrowTreeName");
                root.check(!!modes&&modes.selectorRepeater.count===2
                    &&[0,1].every(i=>modes.selectorRepeater.itemAt(i).height===tree.height)
                    &&!!settingsRail&&settingsRail.selectorRepeater.count===1
                    &&settingsRail.selectorRepeater.itemAt(0).height===tree.height
                    &&Math.abs(settingsRail.y+settingsRail.height-rail.height)<1,
                    "equal Tree/mode keys, SETTINGS pinned to rail bottom");
                root.check(!!treesHeading&&treesHeading.text==="TREES // 01"
                    &&!!name&&name.x===glyph.x+glyph.width+6,
                    "actual Tree count and original title gap");
                root.check(!!role&&role.text==="GENERAL // ASSISTANT"&&role.height===12
                    &&role.y>=glyph.height&&role.width*role.transform[0].xScale<=role.availableWidth+0.01,
                    "complete role fits one line under artwork");
                const asset=tree.open||tree.pressed?"cherry-open-magenta.svg":tree.hovered?"cherry-hover-orange.svg":"cherry-outline.svg";
                root.check(String(glyph.source).endsWith("/"+asset),"Tree state SVG "+String(glyph.source));
            }
            if(identity)identity.selectionRequested(0);
            root.check(compact.surface==="CHAT","Tree button returns to CHAT");
            const status=root.findItem(compact,"cherryMiddleStatus");
            const newChat=root.findItem(compact,"cherryNewChat");
            const railHeader=root.findItem(status,"forestChatRailHeader");
            const headerDivider=root.findItem(status,"forestChatRailHeaderDivider");
            const inventory=root.findItem(status,"forestChatRailInventory");
            const leftDivider=root.findItem(status,"forestChatRailLeftDivider");
            const rightDivider=root.findItem(status,"forestChatRailRightDivider");
            const footer=root.findItem(status,"forestChatRailFooter");
            root.check(!!railHeader&&!!headerDivider&&!!inventory&&!!leftDivider&&!!rightDivider&&!!footer
                &&railHeader.y===0&&railHeader.height===55&&headerDivider.height===1
                &&inventory.y===55&&inventory.height===56
                &&leftDivider.visible&&leftDivider.width===1&&rightDivider.width===1
                &&leftDivider.height===status.height&&rightDivider.height===status.height
                &&footer.y+footer.height+Components.VisualLanguage.forestComposerBottomGap===status.height
                &&newChat.parent===footer,
                "original Forest heading/inventory/divider geometry, new action in footer");
            root.check(!!status&&status.visible&&!status.statusOnly&&!status.inventoryObserved
                &&!status.selectionEnabled&&!status.hostConnected&&!!newChat&&!newChat.available
                &&tree.open&&compact.nonChatModes.join(",")==="VOICE,HISTORY,SETTINGS","Tree is CHAT and permanent rail held without owner");
            compact.statusObservation=Object.freeze({inventoryStatus:"REACHABLE",discoveredModels:2,selectedModel:"fixture:local"});
            root.check(status.inventoryObserved&&status.discoveredModels===2&&status.selectedModel==="fixture:local"
                &&!status.requestSession("unknown",1),"actual supplied status only");
            compact.statusObservation=null;
            const records=[{session_id:"a",tree_key:"CHERRY",title:"Cherry conversation",state:"OPEN",revision:2,created_at_ms:1,updated_at_ms:2},
                {session_id:"b",tree_key:"CHERRY_BONSAI",title:"Other identity",state:"OPEN",revision:1,created_at_ms:1,updated_at_ms:2}];
            const observation=Object.freeze({treeKey:"CHERRY",records:records,actions:["LIST","SELECT","NEW"],selectedSessionId:"a"});
            let calls=0;
            compact.verifyActiveChatObservation=(o,tree,action,id,rev)=>o===observation&&tree==="CHERRY"
                &&(action!=="SELECT"||id==="a"&&rev===2);
            compact.activeChatRequest=(o,tree,action,id,rev,current)=>{
                if(o!==observation||tree!=="CHERRY"||!current())return false;
                calls++;return true;
            };
            compact.activeChatObservation=observation;
            root.check(status.hostConnected&&status.visibleSessions.length===1&&status.selectedSessionId==="a"
                &&newChat.available&&!status.requestSession("b",1)&&!status.requestSession("a",1),"exact Tree list and selection");
            root.check(status.requestSession("a",2)&&calls===1,"select goes to original mounting owner");
            root.check(compact.performActiveChat(compact.captureActiveChat("NEW","",-1))&&calls===2,"new intent uses same owner");
            const stale=compact.captureActiveChat("SELECT","a",2);
            root.check(compact.selectSurface("VOICE")&&!status.visible&&!tree.open
                &&!compact.performActiveChat(stale)&&compact.selectSurface("CHAT")
                &&status.visible&&tree.open&&!compact.performActiveChat(stale),"mode transition retires gesture; VOICE layout unchanged");
            compact.activeChatObservation=null;
            root.check(!status.hostConnected&&!status.inventoryObserved&&!newChat.available&&!status.requestSession("a",2)
                &&calls===2,"source loss clears list and new grant");
            const coffee=root.findItem(compact,"cherryReasoningRail");
            const coffeeButton=root.findItem(compact,"forestReasoningCoffee");
            const rightHost=root.findItem(compact,"cherryRightCoffeeRailHost");
            root.check(!!coffee&&!!coffeeButton&&coffee.parent===rightHost&&coffee.visible
                &&!coffee.reasoningRailExpanded&&!coffee.selectionEnabled
                &&Math.abs(compact.width-rightHost.mapToItem(compact,rightHost.width,0).x-1)<1,
                "shared Coffee held at right of CHAT with reduced edge inset");
            coffeeButton.leftClicked(null);
            root.check(compact.surface==="CHAT"&&compact.preferenceScope==="COFFEE"
                &&coffee.reasoningRailExpanded&&!coffee.selectionEnabled,"Coffee expands without SETTINGS or grant");
            coffeeButton.leftClicked(null);
            root.check(!coffee.reasoningRailExpanded&&!compact.preferenceScope,"Coffee collapses and retires scope");
            root.check(!settings.voiceEngineKnown&&!settings.captureVoiceEngine(),"voice unavailable by default");
            root.voiceObservation=Object.freeze({engine:"espeak",selectable:true});
            const voice=settings.captureVoiceEngine();
            root.check(!!voice&&!settings.requestVoiceEngine(voice,"espeak")
                &&!settings.requestVoiceEngine(voice,"unknown"),"only explicit different engine");
            const picker=root.findItem(compact,"forestHeadingIconButton");
            const heading=root.findItem(compact,"cherryConversationHeading");
            root.check(!!heading&&heading.iconInteractive&&!!picker&&picker.parent.parent===heading
                &&!root.findItem(compact,"cherryVoicePickerButton"),"existing heading Tree icon is the only voice launcher");
            const voiceMenu=root.findItem(compact,"cherryVoiceMenu");
            const piper=root.findItem(compact,"cherryVoiceEnginePiper");
            const espeak=root.findItem(compact,"cherryVoiceEngineEspeak");
            root.check(!!picker&&picker.visible&&!!voiceMenu&&!voiceMenu.visible&&root.voiceSelections===0,"voice menu initially closed");
            picker.clicked(null);
            root.check(compact.voicePopupOpen&&voiceMenu.visible&&compact.preferenceScope==="VOICE"
                &&!!piper&&piper.available&&!!espeak&&espeak.selected&&root.voiceSelections===0,
                "explicit independent voice menu; opening does not switch engine");
            piper.pressStateChanged(true);
            piper.leftClicked(null);
            root.check(root.voiceSelections===1&&piper.selected&&!piper.available&&espeak.available
                &&!settings.requestVoiceEngine(voice,"espeak"),"owner acknowledgement and stale observation");
            const captured=settings.captureVoiceEngine();
            root.voiceAllowed=false;
            root.check(!settings.requestVoiceEngine(captured,"espeak")&&root.voiceSelections===1,"owner refusal");
            root.voiceAllowed=true;
            root.voiceObservation=Object.freeze({engine:"piper",selectable:false});
            root.check(settings.voiceEngineKnown&&!settings.voiceEngineReady&&!settings.captureVoiceEngine(),"busy locked");
            root.voiceObservation=Object.freeze({engine:"piper",selectable:true});
            espeak.pressStateChanged(true);
            picker.clicked(null);
            picker.clicked(null);
            espeak.leftClicked(null);
            root.check(root.voiceSelections===1,"old menu gesture cannot switch engine after reopening");
            const priorVoice=settings.captureVoiceEngine();
            root.check(compact.selectSurface("VOICE")&&!compact.voicePopupOpen&&picker.visible
                &&!settings.requestVoiceEngine(priorVoice,"espeak"),"surface change closes menu and retires prior gesture");
            picker.clicked(null);
            root.check(voiceMenu.visible&&piper.selected&&espeak.available,"same voice owner shown in VOICE");
            espeak.pressStateChanged(true);espeak.leftClicked(null);
            root.check(root.voiceSelections===2&&espeak.selected,"VOICE selects same owner");
            const kokoro=root.findItem(compact,"cherryVoiceEngineKokoro");
            root.check(!!kokoro&&kokoro.available&&!kokoro.selected,"Kokoro offered in the same voice slot");
            kokoro.pressStateChanged(true);kokoro.leftClicked(null);
            root.check(root.voiceSelections===3&&kokoro.selected&&espeak.available&&piper.available,
                "Kokoro selected through the same owner");
            root.check(compact.selectSurface("CHAT")&&compact.setModelPopup(true),"model popup remains independent");
            root.supplyMounted(trees);
            const mounted=settings.capture();
            root.check(!!mounted&&settings.request(mounted,"FORM","BIG")
                &&!settings.request(mounted,"SAVE",null),"mounted owner verified intent only");
            root.check(root.mountedEvents.length===1&&root.mountedEvents[0].action==="FORM","exact forwarded request");
            root.check(compact.chatDraft==="preserve chat"&&compact.voiceDraft==="preserve voice","drafts preserved");
            compact.visible=false;
            root.check(!compact.settingsObservationCurrent&&!settings.capture(),"hide retires observation");
            compact.visible=true;
            root.check(compact.setModelPopup(true),"fresh popup for scroll witness");
            root.supplyMounted(trees);
            compact.settingsModels=Array.from({length:15},(_,i)=>({name:"fixture:model"+i}));
            phase++;
        }
    }
}
