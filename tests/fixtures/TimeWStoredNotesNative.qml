// Disposable actual TimeW/Quickshell. Two synthetic records, no live data.
import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id: h
    property int stage: 0
    property int ticks: 0
    property string originalId: ""
    property string originalName: ""
    property int burnDelay:0
    TestEvent { id: pointer }
    TimeW { id: panel; menuOpen: false; screen: Quickshell.screens[0]; keyboardActive: true }
    function find(item,predicate) {
        if (!item || !item.visible) return null;
        if (predicate(item)) return item;
        for (const child of item.children ?? []) { const result=find(child,predicate); if(result)return result; }
        return null;
    }
    function get(name) { return find(panel.contentItem,i=>i.objectName===name); }
    function button(label) { return find(panel.contentItem,i=>i.label===label && i.available===true && i.width>0 && i.height>0); }
    function reveal(item) {
        if (!item) return false;
        for (let parent=item.parent;parent;parent=parent.parent) {
            if (typeof parent.contentY==="number" && parent.contentItem) {
                const p=item.mapToItem(parent.contentItem,item.width/2,item.height/2);
                parent.contentY=Math.max(0,Math.min(parent.contentHeight-parent.height,p.y-parent.height/2)); return true;
            }
        } return true;
    }
    function click(item) { return reveal(item) && pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0); }
    function type(item,key) {
        if (!click(item)) return false;
        item.forceActiveFocus();
        // Native editor API, not an owner/draft assignment. Headless layer
        // shell keyboard delivery varies by compositor; test the actual
        // focused TextInput/TextEdit and its edit signal independently.
        item.remove(0,item.length);
        item.insert(0,key===Qt.Key_R?"r":"n");
        if (item.objectName==="machineCheckpointRename") item.textEdited();
        return item.activeFocus;
    }
    function check(ok,msg) { if(!ok){console.error("TIMEW_STORED_NOTES_FAIL",stage,msg);Qt.exit(1);} return ok; }
    Timer {
        interval: 200; repeat: true; running: true
        onTriggered: {
            if(++h.ticks>150){h.check(false,"deadline");return;}
            if(!h.check(!panel.machineAutoRestoreBusy,"notes must never restore"))return;
            const name=h.get("machineCheckpointRename"), plus=h.get("machineCheckpointNotePlus"), note=h.get("machineCheckpointNote"), save=h.get("machineCheckpointNoteSave"), cancel=h.get("machineCheckpointNoteCancel");
            switch(h.stage) {
            case 0:panel.toggle();h.stage++;return;
            case 1:if(!h.click(h.get("timeMainMode_machine")))return;h.stage++;return;
            case 2:if(!h.click(h.button("STORED")))return;h.stage++;return;
            case 3:
                if(!panel.machineNotesEditable || !name || !plus)return;
                if(!h.check(panel.machineSavedCheckpoints.length===2 && !name.readOnly && !note && !save.available && panel.machineNotesLoaded.revision===0,"selected revision loaded and inline name/plus with no write"))return;
                const restore=h.get("machineCheckpointRestore");
                if(!h.check(!!restore && restore.available && save.parent===cancel.parent
                            && cancel.parent===restore.parent && save.x<cancel.x && cancel.x<restore.x
                            && save.height===restore.height,"actual Restore is adjacent to Save and Cancel"))return;
                h.originalId=panel.machineSavedItem.id;h.originalName=name.text;
                if(!h.check(h.type(name,Qt.Key_R),"native rename input"))return;h.stage++;return;
            case 4:
                
                if(!h.check(panel.machineNotesDirty && name.text==="r" && !h.button(">") && !h.get("machineCheckpointRestore").available,"dirty change prevents selection"))return;
                if(!h.check(h.click(plus),"actual note Plus"))return;h.stage++;return;
            case 5:
                if(!note)return;
                if(!h.check(h.type(note,Qt.Key_N),"native note input"))return;h.stage++;return;
            case 6:
                
                if(!h.check(panel.machineNotesDraftText==="n" && panel.machineNotesLoaded.revision===0 && cancel.cancelActive && cancel.redActionFace,"unsaved draft with canonical red Cancel"))return;
                const art=h.find(cancel,i=>i.objectName==="cancelStopArtwork");
                const hash=h.find(cancel,i=>i.objectName==="cancelStopArtworkHash");
                const caption=h.find(cancel,i=>i.objectName==="cancelRenderedCaption");
                if(!h.check(!!art && !!hash && !caption && cancel.contentGlowSource===null && hash.safeSource===art && hash.x===art.x && hash.y===art.y,"actual Time Cancel one local hash, generic icon-only"))return;
                if(!h.check(h.click(cancel),"native Cancel"))return;h.stage++;return;
            case 7:
                if(!h.check(!panel.machineNotesDirty && name.text===h.originalName && !note && panel.machineNotesLoaded.revision===0,"cancel restores both drafts, hides note without write"))return;
                if(!h.check(h.type(name,Qt.Key_R),"native second rename"))return;
                if(!h.check(h.click(plus),"native Plus again"))return;h.stage++;return;
            case 8:
                if(!note)return;
                if(!h.check(h.type(note,Qt.Key_N),"native second note"))return;h.stage++;return;
            case 9:
                
                if(!h.check(save.compactIconOnly && save.available && !save.saved && panel.machineNotesDirty,"actual SD Save admits dirty exact draft"))return;
                if(!h.check(h.click(save),"native SD Save"))return;h.stage++;return;
            case 10:
                if(panel.machineSaveBridgeBusy)return;
                if(!h.check(panel.machineNotesLoaded.revision===1 && panel.machineNotesLoaded.display_name==="r" && panel.machineNotesLoaded.note==="n" && !panel.machineNotesDirty && save.saved,"actual verified revision receipt"))return;
                if(!h.check(h.click(h.button(">")),"next selected checkpoint actual pointer"))return;h.stage++;return;
            case 11:
                if(!panel.machineNotesEditable)return;
                if(!h.check(panel.machineSavedItem.id!==h.originalId && name.text!=="r" && panel.machineNotesLoaded.revision===0 && !note,"next record has separate exact read, no draft bleed"))return;
                if(!h.check(h.click(h.button("<")),"previous selected checkpoint actual pointer"))return;h.stage++;return;
            case 12:
                if(!panel.machineNotesEditable)return;
                if(!h.check(panel.machineSavedItem.id===h.originalId && name.text==="r" && panel.machineNotesLoaded.note==="n" && panel.machineNotesLoaded.revision===1,"durable reload on previous pointer"))return;
                panel.toggle();h.stage++;return;
            case 13:panel.toggle();h.stage++;return;
            case 14:
                if(!panel.machineNotesEditable)return;
                if(!h.check(name.text==="r" && plus.available && !note,"normal reopen displays rename and Plus"))return;
                if(!h.check(h.click(plus),"saved note reveal"))return;h.stage++;return;
            case 15:
                if(!note)return;
                if(!h.check(note.text==="n" && !panel.machineNotesDirty,"exact saved note still present"))return;
                const trash=h.get("machineCheckpointTrash"),burn=h.get("machineCheckpointBurn"),retRestore=h.get("machineCheckpointRestore");
                if(!h.check(trash&&burn&&retRestore&&trash.parent===retRestore.parent&&burn.parent===retRestore.parent&&retRestore.x+retRestore.width<=trash.x&&trash.x+trash.width<=burn.x&&burn.x+burn.width<=burn.parent.width+1,"Restore adjacent exact compact Trash / Burn bounds"))return;
                if(!panel.machineRetentionReady)return;
                if(!h.check(h.click(trash),"actual selected checkpoint Trash pointer"))return;h.stage++;return;
            case 16:
                if(panel.machineStoreBusy||panel.machineSaveBridgeBusy)return;
                if(!h.check(panel.machineSavedCheckpoints.length===1&&panel.machineSavedItem.id!==h.originalId,"exact active record removed; sibling retained"))return;
                if(!h.check(h.click(h.get("machineCheckpointTrashView")),"open recoverable Trash"))return;h.stage++;return;
            case 17:
                if(panel.machineStoreBusy)return;
                if(!h.check(panel.machineTrashView&&panel.machineSavedItem===null&&panel.machineRetentionItem.id===h.originalId&&panel.machineSavedCheckpoints.length===1,"trashed checkpoint exact; no desktop restore"))return;
                if(!h.check(h.click(h.get("machineCheckpointRecover")),"actual Recover pointer"))return;h.stage++;return;
            case 18:
                if(panel.machineStoreBusy)return;
                if(!h.check(panel.machineTrashView&&panel.machineSavedCheckpoints.length===0,"recovery removed from Trash"))return;
                if(!h.check(h.click(h.get("machineCheckpointTrashView")),"back to stored"))return;h.stage++;return;
            case 19:
                if(!panel.machineNotesEditable||panel.machineStoreBusy||panel.machineSaveBridgeBusy)return;
                if(!h.check(panel.machineSavedCheckpoints.length===2&&panel.machineSavedItem.id===h.originalId&&panel.machineNotesLoaded.note==="n","recovered exact note and record"))return;
                if(!h.check(h.click(h.get("machineCheckpointBurn")),"first Burn pointer arms"))return;h.stage++;return;
            case 20:
                if(!h.check(h.get("machineCheckpointBurn").burnArmedState&&panel.machineSavedCheckpoints.length===2,"first click does not burn"))return;
                if(++h.burnDelay<2)return;
                if(!h.check(h.click(h.get("machineCheckpointBurn")),"second deliberate Burn pointer"))return;h.stage++;return;
            case 21:
                if(panel.machineStoreBusy||panel.machineSaveBridgeBusy)return;
                if(!h.check(panel.machineSavedCheckpoints.length===1&&panel.machineSavedItem.id!==h.originalId,"exact Burn removed selected; sibling retained"))return;
                console.info("TIMEW_STORED_NOTES_NATIVE_PASS");Qt.quit();return;
            }
        }
    }
}
