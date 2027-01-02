import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../components"
import "../services/files"
import "../components/MediaCassettePhysical.js" as Cassette
import "../components/MediaFormatArtwork.js" as MediaFormats
import "../components/PhysicalPhotoPrintPolicy.js" as Photo
import "CredenzaMediaSlotPolicy.js" as TopSlot
import "MediaDeckSourceReturnPolicy.js" as SourceReturn
import "CredenzaMediaBrowsing.js" as MediaBrowse
import "CredenzaSoulSavePolicy.js" as SavePolicy
import "CredenzaFilePickerPolicy.js" as PickerPolicy
import "../services/tesseract/ResizeCurve.js" as ResizeCurve

// CREDENZA // Read-only local browse using the same provider as App Control.
PanelWindow {
    id: root
    objectName: "shelfWindow"
    readonly property bool tomographMediaBrowseBusy: ordinaryFiles.scanLoading && ordinaryFiles.scanShelfMedia
    readonly property bool tomographFileBrowseBusy: ordinaryFiles.scanLoading && !ordinaryFiles.scanShelfMedia
    readonly property bool tomographFileEditRunning: fileEditProcess.running
    property bool menuOpen: false
    property var geometryStore:null
    readonly property alias placementOwner:placement
    property int sizeTick: 0
    // A single listing/navigation owner. Only the previously admitted media
    // locations use the pinned scanner and receive physical media receipts.
    property string mediaCassetteRoot: ""
    FileService {
        id: ordinaryFiles
        shelfUnifiedBrowse:true
        shelfMediaBrowse:MediaBrowse.allowed(currentDir,homeDir,root.mediaCassetteRoot)
        shelfCassetteRoot:root.mediaCassetteRoot
        measureDirectoryWitness:true
    }
    readonly property bool filesView:true // legacy readback; not a second mode
    CredenzaBrowsePreferences { id:viewPreferences }
    readonly property string activeDirectory: ordinaryFiles.currentDir || "/"
    readonly property bool admittedMediaListing: !ordinaryFiles.scanLoading && !ordinaryFiles.scanError
        && ordinaryFiles.browseRowsDirectory===ordinaryFiles.currentDir
        && MediaBrowse.allowed(ordinaryFiles.currentDir,ordinaryFiles.homeDir,mediaCassetteRoot)
        && ordinaryFiles.scanShelfMedia && ordinaryFiles.browseDirectoryIdentity.length===2
    function mediaRow(row){return admittedMediaListing && !soulImagePick && row===fileBody.selectedEntry
        && !!MediaFormats.supportedLocalMediaFormat(row) && row.kind==="f" && Array.isArray(row.identity)
        && row.identity.length===2 && !!row.modifiedExact;}
    // One picker lease for the requesting in-process owner. The ordinary Credenza
    // geometry/preferences and physical media ports are not reassigned.
    property var soulImagePick:null
    readonly property bool soulPickerActive:!!soulImagePick
    function ownsSoulPicker(owner){return !!soulImagePick&&soulImagePick.owner===owner;}
    function beginSoulPick(owner,accepted,canceled,purpose,spec=null){
        if(soulImagePick||!owner||typeof accepted!=="function"||typeof canceled!=="function"
                ||editor||editorRequest||pendingCd||pendingTape||pendingCassetteReturn||pendingDisc||pendingDvd||pendingCassetteIssue||pendingFileOutlet||usbRequest
                ||owner.screen&&owner.screen!==screen)return false;
        soulImagePick={owner,accepted,canceled,purpose,spec,wasOpen:menuOpen,
            wasFilter:fileBody.fileFilter,wasPane:fileBody.compactPane,startPath:ordinaryFiles.currentDir};
        openOrdinaryFiles();fileBody.closeFilter();fileBody.fileFilter="";fileBody.selectedPath="";fileBody.selectedDirectory=null;fileBody.compactPane="explorer";
        if(soulImagePick.wasOpen)ordinaryFiles.refreshBrowse();
        return true;
    }
    function beginSoulImagePick(owner,accepted,canceled,purpose="open"){
        return ["open","import"].includes(purpose)&&beginSoulPick(owner,accepted,canceled,purpose);
    }
    function beginSoulSavePick(owner,spec,accepted,canceled){
        return SavePolicy.spec(spec)&&beginSoulPick(owner,accepted,canceled,"save",Object.freeze(Object.assign({},spec)));
    }
    function ownsGeneralPicker(owner){return ownsSoulPicker(owner)&&(soulImagePick.purpose==="general"||soulImagePick.purpose==="save"&&SavePolicy.generic(soulImagePick.spec));}
    function beginGeneralNew(owner,spec,accepted,canceled){return SavePolicy.generic(spec)&&beginSoulSavePick(owner,spec,accepted,canceled);}
    property string generalInitialPending:""
    function beginGeneralPick(owner,spec,accepted,canceled){
        const exact=PickerPolicy.spec(spec);
        if(!exact||!beginSoulPick(owner,accepted,canceled,"general",exact))return false;
        generalInitialPending=exact.startDirectory;
        if(generalInitialPending)Qt.callLater(acceptGeneralInitialDirectory);
        return true;
    }
    function acceptGeneralInitialDirectory(){
        if(!generalInitialPending||soulImagePick?.purpose!=="general"||ordinaryFiles.scanLoading)return;
        const target=generalInitialPending;generalInitialPending="";
        if(target!==ordinaryFiles.currentDir)fileBody.goExternal(target);
    }
    function cancelGeneralPick(owner,notify=true){
        if(!ownsGeneralPicker(owner))return false;
        const q=soulImagePick;if(!retireSoulPick(q))return false;
        if(notify)q.canceled();return true;
    }
    function finishGeneralPick(rows){
        const q=soulImagePick;if(!q||q.purpose!=="general"||!menuOpen||editor||editorRequest)return false;
        if(!Array.isArray(rows)||rows.length!==fileBody.generalSelectedRows.length
                ||rows.some((row,i)=>row!==fileBody.generalSelectedRows[i]))return false;
        const chosen=PickerPolicy.selection(q.spec,ordinaryFiles,rows);
        if(!chosen||!retireSoulPick(q))return false;
        q.accepted(chosen);return true;
    }
    function retireSoulPick(q,restore=true){
        if(q!==soulImagePick)return false;
        soulImagePick=null;generalInitialPending="";cancelEditor();
        if(restore&&q.wasOpen&&ordinaryFiles.currentDir===q.startPath){fileBody.fileFilter=q.wasFilter;fileBody.compactPane=q.wasPane;}
        if(restore)menuOpen=q.wasOpen;
        return true;
    }
    function cancelSoulImagePick(owner=null,restore=true){
        const q=soulImagePick;if(!q||(owner&&q.owner!==owner))return false;
        if(!retireSoulPick(q,restore))return false;q.canceled();return true;
    }
    function finishSoulImagePick(row){
        const q=soulImagePick;if(!q||!["open","import"].includes(q.purpose)||!menuOpen||editor||editorRequest||ordinaryFiles.scanLoading||ordinaryFiles.scanError||ordinaryFiles.browseRowsDirectory!==ordinaryFiles.currentDir||row!==fileBody.selectedEntry||row.kind!=="f"||!Array.isArray(row.identity)||!row.modifiedExact||!row.changeExact||!(/\.(png|jpe?g|webp|gif|svg|tiff?)$/i).test(row.name))return false;
        if(!retireSoulPick(q))return false;q.accepted(row);return true;
    }
    function finishSoulSavePick(name){
        const q=soulImagePick;if(!q||q.purpose!=="save"||!menuOpen||editor||editorRequest)return false;
        const target=SavePolicy.destination(q.spec,name,ordinaryFiles);
        if(!target)return false; // recheck full, unfiltered current listing
        if(!retireSoulPick(q))return false;q.accepted(target);return true;
    }
    property string externalDirectoryPending: ""
    function openOrdinaryFiles() {
        menuOpen = true;
    }
    function openOrdinaryDirectory(path) {
        if (soulPickerActive) return false;
        if (!path.startsWith("/") || path.startsWith("//") || path.length > 4096
                || /[\x00-\x1f\x7f]/.test(path)
                || path.split("/").some(part => part === "." || part === "..")) return false;
        externalDirectoryPending = path;
        openOrdinaryFiles();
        acceptExternalDirectory();
        return true;
    }
    function acceptExternalDirectory() {
        if (!externalDirectoryPending || !menuOpen || !fileBody) return;
        const path = externalDirectoryPending;
        externalDirectoryPending = "";
        if (!fileBody.goExternal(path)) externalDirectoryPending=path;
    }
    IpcHandler {
        target: "credenza"
        function openFiles(): void { root.openOrdinaryFiles(); }
        function openDirectory(path: string): bool { return root.openOrdinaryDirectory(path); }
    }
    // Existing installed shelf-open and desktop shortcuts retain their route.
    IpcHandler {
        target: "shelf"
        function openFiles(): void { root.openOrdinaryFiles(); }
        function openDirectory(path: string): bool { return root.openOrdinaryDirectory(path); }
    }
    Connections {
        target: ordinaryFiles
        function onScanLoadingChanged() {
            if(!ordinaryFiles.scanLoading&&root.generalInitialPending)Qt.callLater(root.acceptGeneralInitialDirectory);
            if (!ordinaryFiles.scanLoading && root.externalDirectoryPending)
                Qt.callLater(root.acceptExternalDirectory);
        }
    }
    function refreshActiveFiles() {
        if (!menuOpen) return;
        // Explicit IPC/cassette intent goes through the same browser queue.
        if(externalDirectoryPending)acceptExternalDirectory();
        else ordinaryFiles.refreshBrowse();
    }
    property var editor: null
    property var editorRequest: null
    property bool editingReady: !!editor && !!editor.receipt && !editorRequest
    function cancelEditor() { editor = null; }
    function requestEdit(action, entry) {
        if (!menuOpen || soulPickerActive&&action==="rename" || editor || editorRequest || !fileBody.canEditFolder
                || (action !== "mkdir" && action !== "rename")) return;
        if (action === "rename" && (!entry || entry !== fileBody.selectedEntry || !entry.identity)) return;
        const draft = {action, path: ordinaryFiles.currentDir, entry, receipt: null};
        editor = draft;
        editorRequest = {draft, preparing: true};
        fileEditProcess.exec(["/usr/bin/python3", Quickshell.shellPath("scripts/credenza_file_mutation.py"),
            "prepare", "--folder=" + draft.path, "--old=" + (entry ? entry.name : "")]);
    }
    function submitEdit(newName) {
        if (!editingReady || !menuOpen || ordinaryFiles.currentDir !== editor.path
                || !fileBody.canEditFolder || (editor.entry && fileBody.selectedEntry !== editor.entry)) return;
        const draft = editor;
        editorRequest = {draft, preparing: false};
        fileEditProcess.exec(["/usr/bin/python3", Quickshell.shellPath("scripts/credenza_file_mutation.py"),
            draft.action, "--folder=" + draft.path, "--old=" + (draft.entry ? draft.entry.name : ""),
            "--new=" + newName, "--receipt=" + JSON.stringify(draft.receipt)]);
    }
    Process {
        id: fileEditProcess
        stdout: StdioCollector { id: fileEditResult }
        onExited: code => {
            const request = root.editorRequest;
            root.editorRequest = null;
            if (!request) return;
            let result = null;
            try { if (!code) result = JSON.parse(fileEditResult.text); } catch (_) {}
            if (request.draft !== root.editor) {
                if (!request.preparing && result?.ok && ordinaryFiles.currentDir === request.draft.path)
                    ordinaryFiles.refreshBrowse();
                return;
            }
            if (request.preparing) {
                if (result?.ok && (!root.editor.entry
                    || (root.editor.entry.identity[0] === result.result.source[0]
                    && root.editor.entry.identity[1] === result.result.source[1]))) {
                    root.editor = {action: request.draft.action, path: request.draft.path,
                        entry: request.draft.entry, receipt: result.result};
                } else {
                    root.cancelEditor();
                    fileBody.fileFeedback = result?.message || "SELECTION CHANGED";
                }
            } else if (result?.ok) {
                root.cancelEditor();
                fileBody.fileFeedback = request.draft.action === "mkdir" ? "FOLDER CREATED" : "RENAMED";
                ordinaryFiles.refreshBrowse();
            } else {
                fileBody.fileFeedback = result?.message || "CHANGE COULD NOT BE COMPLETED";
            }
        }
    }
    Connections {
        target: ordinaryFiles
        function onCurrentDirChanged() { root.cancelEditor(); }
    }
    property string opticalUsbLink: ""
    property bool opticalUsbAvailable: false
    property int usbEpoch: 1
    property var usbRequest: null
    property string usbFeedback: ""
    signal credenzaUsbRequested(var request)
    readonly property bool usbSourceVisible: menuOpen && admittedMediaListing && !soulImagePick && !!screen
    readonly property string usbSelection: {
        const row = fileBody.selectedEntry;
        return usbSourceVisible && row && !ordinaryFiles.scanLoading
            && ordinaryFiles.browseRowsDirectory === ordinaryFiles.currentDir && row.kind === "f"
            ? JSON.stringify([row.path,row.name,row.sizeBytes,row.modifiedExact,row.identity]) : "";
    }
    onUsbSourceVisibleChanged: usbEpoch++
    onUsbSelectionChanged: { usbEpoch++; if (!usbRequest) usbFeedback = ""; }
    onScreenChanged: usbEpoch++
    function sendUsb(row) {
        const selection = usbSelection;
        const link = opticalUsbLink;
        const epoch = usbEpoch;
        const destination = screen;
        if (!mediaRow(row) || !fileBody.canSendUsb || !opticalUsbAvailable || !selection || !link || usbRequest || !row
                || row.path !== fileBody.selectedEntry?.path || !/\.mp4$/i.test(row.name)
                || !Number.isSafeInteger(row.sizeBytes) || row.sizeBytes < 12 || row.sizeBytes > 268435456
                || !Array.isArray(row.identity) || !row.modifiedExact) return false;
        const ticket = Object.freeze({path:row.path, folder:ordinaryFiles.currentDir, bytes:row.sizeBytes,
            name:row.name, modified:row.modifiedExact, identity:row.identity.slice(), output:destination, link,
            stillSelected: function() { return root.usbSourceVisible && root.usbEpoch === epoch
                && root.usbSelection === selection && root.opticalUsbLink === link && root.screen === destination; },
            finish: function(ok,status) {
                if (root.usbRequest !== ticket) return;
                root.usbRequest = null;
                root.usbFeedback = status;
            }});
        usbRequest = ticket;
        usbFeedback = "USB-C SENDING " + row.sizeBytes + " B TO OPTICAL";
        credenzaUsbRequested(ticket);
        return true;
    }
    property var shelfMediaDeck: null
    property var topMediaPacket: null
    property var topMediaPreview: null
    property var pendingTape: null
    property var pendingCassetteReturn: null
    function slotReturnSpec(exact) {
        if (exact?.kind==="tape" && Cassette.valid(exact.media))
            return SourceReturn.folderSpec({folder:exact.media.folder,folderIdentity:exact.folderIdentity});
        if (exact?.kind==="cd") return SourceReturn.fileSpec(exact.media);
        return null;
    }
    function storeCredenzaCassette(exact) {
        const spec=slotReturnSpec(exact);
        if (!spec || !menuOpen || soulPickerActive || !topPort.visible || exact!==topMediaPacket
                || pendingCassetteReturn || pendingTape || pendingCd || pendingDisc || pendingCassetteIssue || pendingFileOutlet) return false;
        pendingCassetteReturn=Object.freeze({packet:exact,output:screen,spec});
        topMediaFeedback="VERIFYING ORIGINAL FILESYSTEM SOURCE";
        const tool=Quickshell.shellPath(spec.kind==="tape" ? "scripts/media/credenza_media_source.py" : "scripts/media/credenza_disc_source.py");
        const args=spec.kind==="tape" ? ["tape-exact",spec.path,spec.identity]
            : ["disc-recheck",spec.path,spec.folder,spec.identity];
        shelfCassetteReturn.exec(["/usr/bin/python3","-B",tool,...args]);
        return true;
    }
    function completeCredenzaCassetteReturn(request,proof) {
        if (!request || !menuOpen || soulPickerActive || !topPort.visible || screen!==request.output
                || topMediaPacket!==request.packet || !SourceReturn.matches(request.spec,proof)) {
            topMediaFeedback="ORIGINAL SOURCE UNAVAILABLE OR SLOT CHANGED / CARRIER KEPT";
            return false;
        }
        // The file or directory never left its filesystem. Returning its
        // physical reference releases the exact virtual mouth owner.
        topMediaPacket=null;
        topMediaFeedback="CARRIER RETURNED TO ORIGINAL FILESYSTEM / MOUTH FREE";
        return true;
    }
    Process {
        id:shelfCassetteReturn
        stdout:StdioCollector {id:shelfCassetteReturnProof}
        onExited: code => {
            const request=root.pendingCassetteReturn;
            root.pendingCassetteReturn=null;
            if (!request) return;
            let proof=null;
            try { if (code===0) proof=JSON.parse(shelfCassetteReturnProof.text); } catch (_) {}
            root.completeCredenzaCassetteReturn(request,proof);
        }
    }
    property var pendingDisc: null
    function exactDiscTarget(source,object,pose) {
        return !soulPickerActive && !!object && !topMediaPacket && !pendingCd && !pendingTape
            && !pendingCassetteIssue && !pendingFileOutlet && source?.disc===object
            && source.parkedOutput===screen && Number.isFinite(pose?.width) && pose.width>=32
            && Math.abs(pose.height-pose.width)<=.5 && Math.abs((source?.parkedRect?.width ?? 0)-pose.width)<=.5
            && (object.kind==="shelf-file" && Photo.kind(object.name)
                ? !!Photo.slotFit(topPort,pose,object.shelfFile?.photo,object.name,source.looseFaceAngle)
                : TopSlot.canReceive(topPort,pose,pose.width,true));
    }
    function completeCredenzaDiscAdmission(request,proof) {
        if (!request || !request.source) return false;
        const source=request.source;
        const valid=source.sourceReturnPending && source.disc===request.object
            && request.output===screen && source.parkedOutput===screen
            && menuOpen && topPort.visible && Math.hypot(topPort.point.x-request.port.point.x,topPort.point.y-request.port.point.y)<=2
            && exactDiscTarget(source,request.object,source.parkedRect)
            && SourceReturn.matches(request.spec,proof);
        const photoGuide=source.photoCarrier?Photo.slotFit(topPort,source.parkedRect,request.object.shelfFile?.photo,request.object.name,source.looseFaceAngle):null;
        source.sourceReturnPending=false;
        if(source.photoCarrier)source.photoMouthPreview=false;
        if (!valid || !source.retireExact(request.object)) {
            topMediaFeedback="ORIGINAL FILE UNAVAILABLE OR SLOT CHANGED / CARRIER KEPT";
            return false;
        }
        topMediaPacket=Object.freeze(Object.assign({kind:"cd",media:request.object,diameter:request.diameter,
            label:request.object.caption||request.object.name||"FILE",returnable:true},photoGuide?{photoEntryAngle:photoGuide.entryAngle,photoGuideAngle:photoGuide.guideAngle}:{}));
        topMediaFeedback="FILE CARRIER PRESENTED / MIDDLE TO RETURN / RIGHT TO EJECT";
        return true;
    }
    Process {
        id:shelfDiscAdmission
        stdout:StdioCollector {id:shelfDiscAdmissionProof}
        onExited: code => {
            const request=root.pendingDisc;
            root.pendingDisc=null;
            let proof=null;
            try {if (code===0) proof=JSON.parse(shelfDiscAdmissionProof.text);} catch (_) {}
            root.completeCredenzaDiscAdmission(request,proof);
        }
    }
    property var pendingCd: null
    property var pendingCassetteIssue: null
    property string cassetteIssueFeedback: ""
    property var pendingFileOutlet: null
    property string fileOutletFeedback: ""
    readonly property bool fileOutletAvailable: !!shelfMediaDeck && topPort.visible && !topMediaPacket
        && !pendingTape && !pendingCd && !pendingDisc && !pendingCassetteIssue && !pendingFileOutlet
    property string topMediaFeedback: ""
    readonly property var topPort: ({point:shelfMediaSlotPort.point, visible:shelfMediaSlotPort.visible,
        screen:shelfMediaSlotPort.screen, aperture:shelfMediaSlotPort.openingWidth})
    function setOutCredenzaFile(row) {
        const provider=ordinaryFiles;
        const view=fileBody;
        if (!menuOpen || soulPickerActive || !fileOutletAvailable || !row || row!==view.selectedEntry
                || row.kind!=="f" || row.isParent || row.isDir || provider.scanLoading || provider.scanError
                || provider.browseRowsDirectory!==provider.currentDir || !Array.isArray(row.identity)
                || row.identity.length!==2 || !row.identity.every(value=>/^[0-9]+$/.test(value))
                || !Number.isSafeInteger(row.sizeBytes) || row.sizeBytes<0 || !row.modifiedExact)
            return false;
        const ticket=Object.freeze({row, provider, view, folder:provider.currentDir, screen:screen});
        pendingFileOutlet=ticket;
        fileOutletFeedback="VERIFYING SELECTED FILE / NO FILE COPIES";
        const photo=Photo.receipt(row,ticket.folder);
        const args=photo ? ["photo-disc",...photo.args]
            : ["disc",row.path,ticket.folder,String(row.identity[0]),String(row.identity[1]),String(row.sizeBytes),row.modifiedExact];
        shelfGenericVerifier.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/credenza_disc_source.py"),...args]);
        return true;
    }
    Process {
        id:shelfGenericVerifier
        stdout:StdioCollector { id:shelfGenericProof }
        onExited: code => {
            const ticket=root.pendingFileOutlet;
            root.pendingFileOutlet=null;
            if (!ticket) return;
            let proof=null;
            try { if (code===0) proof=JSON.parse(shelfGenericProof.text); } catch (_) {}
            const port=root.topPort;
            if (!root.menuOpen || !port.visible || port.screen!==ticket.screen
                    || root.topMediaPacket || ticket.provider.scanLoading || ticket.provider.scanError
                    || ticket.provider.currentDir!==ticket.folder || ticket.provider.browseRowsDirectory!==ticket.folder
                    || ticket.view.selectedEntry!==ticket.row || proof?.kind!=="shelf-file"
                    || proof.path!==ticket.row.path || proof.folder!==ticket.folder || proof.name!==ticket.row.name
                    || proof.bytes!==ticket.row.sizeBytes) {
                root.fileOutletFeedback="FILE CHANGED, INACCESSIBLE, OR NOT SELECTED";
                return;
            }
            root.fileOutletFeedback=root.shelfMediaDeck?.setOutCredenzaFile(proof,port) || "FILE COULD NOT BE SET OUT";
        }
    }
    function setOutCredenzaCassette(row) {
        const port=topPort;
        if (!menuOpen || soulPickerActive || !fileOutletAvailable
                || !port.visible || !shelfMediaDeck || row!==fileBody.selectedEntry || row?.kind!=="d" || row.isParent
                || ordinaryFiles.scanLoading || ordinaryFiles.scanError
                || ordinaryFiles.browseRowsDirectory!==ordinaryFiles.currentDir || row.path===ordinaryFiles.homeDir
                || !Array.isArray(row.identity) || row.identity.length!==2
                || !row.identity.every(part=>/^[0-9]+$/.test(part))) {
            cassetteIssueFeedback="SELECT A SPECIFIC ACCESSIBLE FOLDER / CLEAR TOP SLOT";
            return false;
        }
        pendingCassetteIssue=Object.freeze({row, parent:ordinaryFiles.currentDir, screen:port.screen,
            identity:row.identity.join(":")});
        cassetteIssueFeedback="VERIFYING SELECTED FOLDER / NO FILE COPIES";
        shelfCassetteIssueVerifier.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/credenza_media_source.py"),
            "tape-selected",row.path,ordinaryFiles.currentDir,String(row.identity[0]),String(row.identity[1])]);
        return true;
    }
    Process {
        id:shelfCassetteIssueVerifier
        stdout:StdioCollector {id:shelfCassetteProof}
        onExited: code => {
            const ticket=root.pendingCassetteIssue;
            root.pendingCassetteIssue=null;
            if (!ticket) return;
            let proof=null;
            try { if (code===0) proof=JSON.parse(shelfCassetteProof.text); } catch (_) {}
            const here=root.topPort;
            if (!root.menuOpen || !here.visible || here.screen!==ticket.screen
                    || root.topMediaPacket || ordinaryFiles.scanLoading || ordinaryFiles.scanError
                    || ordinaryFiles.currentDir!==ticket.parent || ordinaryFiles.browseRowsDirectory!==ticket.parent
                    || fileBody.selectedEntry!==ticket.row || proof?.folder!==ticket.row.path || proof.identity!==ticket.identity) {
                root.cassetteIssueFeedback="FOLDER CHANGED, INACCESSIBLE, OR NOT SELECTED";
                return;
            }
            const labelSnapshot=fileBody.cassetteLabelSnapshot(ticket.row,proof.desktopIdentity);
            const presentation=labelSnapshot?Object.assign({},proof,{labelSnapshot}):proof;
            root.cassetteIssueFeedback=root.shelfMediaDeck?.setOutCredenzaCassette(presentation,here)
                || "CASSETTE COULD NOT BE SET OUT";
        }
    }
    function opticalWriteSelectionCurrent(ticket) {
        return !!ticket && menuOpen && admittedMediaListing && !soulImagePick && topPort.visible
            && ticket.output===screen && ticket.folder===ordinaryFiles.currentDir
            && !ordinaryFiles.scanLoading && !ordinaryFiles.scanError
            && ordinaryFiles.browseRowsDirectory===ticket.folder && fileBody.selectedEntry===ticket.row;
    }
    function setOutCredenzaCd(row, write=false) {
        const port=topPort;
        if (!menuOpen || !mediaRow(row) || topMediaPacket || pendingTape || pendingCd || pendingDisc || pendingCassetteIssue || pendingFileOutlet || !port.visible
                || !shelfMediaDeck || row!==fileBody.selectedEntry || !MediaFormats.supportedLocalMediaFormat(row) || !MediaFormats.audioSeatAllowed(row?.name)
                || ordinaryFiles.scanLoading || ordinaryFiles.scanError || ordinaryFiles.browseRowsDirectory!==ordinaryFiles.currentDir
                || !Array.isArray(row.identity) || row.identity.length!==2 || !row.modifiedExact) return false;
        const blank=write ? shelfMediaDeck.opticalBlankDisc : null;
        if (write && (!shelfMediaDeck.opticalWriteReady || !blank || !/\.wav$/i.test(row.name))) return false;
        const ticket=Object.freeze({row,folder:ordinaryFiles.currentDir,output:screen,write,blank});
        pendingCd=ticket;
        topMediaFeedback="VERIFYING SELECTED "+MediaFormats.formatFor(row.name).toUpperCase();
        shelfTopVerify.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/credenza_media_source.py"),
            "cd",row.path,ticket.folder,String(row.identity[0]),String(row.identity[1]),String(row.sizeBytes),row.modifiedExact]);
        return true;
    }
    function shelfTapeTarget(source, object) {
        return !soulPickerActive && !topMediaPacket && !pendingCd && !pendingTape && !pendingDisc && !pendingCassetteIssue && !pendingFileOutlet && Cassette.valid(object)
            && source?.token===object && source.parkedOutput===screen
            && TopSlot.canReceive(topPort,source.pose,object.width);
    }
    function offerTopTape(source, object, release) {
        const visible = shelfTapeTarget(source,object);
        const armed = topMediaPreview?.source===source && topMediaPreview?.media===object;
        if (topMediaPreview?.kind!=="cd") topMediaPreview=visible && !release ? {kind:"tape",source,media:object} : null;
        if (!visible || (release && !armed)) return false;
        if (release) {
            pendingTape={source,object,output:screen,port:topPort};
            source.receiving=true;
            topMediaFeedback="CHECKING CASSETTE FOLDER";
            shelfTopVerify.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/credenza_media_source.py"),
                ...(object.folderIdentity ? ["tape-exact",object.folder,object.folderIdentity] : ["tape",object.folder])]);
        }
        return true;
    }
    function offerTopVoice(source, object, pose, release) {
        const spec=SourceReturn.fileSpec(object);
        const admissible=!pendingDisc && !source?.sourceReturnPending && exactDiscTarget(source,object,pose);
        const armed=topMediaPreview?.source===source && topMediaPreview?.media===object;
        if(source?.photoCarrier)source.photoMouthPreview=admissible&&(!release||armed);
        if (topMediaPreview?.kind!=="tape") topMediaPreview=admissible && !release ? {kind:"cd",source,media:object} : null;
        if (!admissible || (release && !armed)) return false;
        if (release) {
            if (spec) {
                pendingDisc=Object.freeze({source,object,spec,port:topPort,output:screen,diameter:pose.width});
                source.sourceReturnPending=true;
                topMediaFeedback="CHECKING ORIGINAL FILE";
                shelfDiscAdmission.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/credenza_disc_source.py"),
                    "disc-recheck",spec.path,spec.folder,spec.identity]);
                return true;
            }
            // Existing explicitly admitted PX stock media has no ordinary
            // filesystem source. It may be staged/ejected, never absorbed.
            if (!source.retireExact(object)) return false;
            topMediaPacket=Object.freeze({kind:"cd",media:object,diameter:pose.width,label:object.caption||"DISC"});
            topMediaFeedback=(object.kind.startsWith("px7-ogg-") ? "OGG DISC" : object.kind.startsWith("px7-flac-") ? "FLAC DISC"
                : object.kind.startsWith("px7-mp3-") ? "MP3 DISC" : ["data-cdr","px7-data-cdr-recorded"].includes(object.kind) ? "DATA CD-R"
                : ["mini-cdr","px7-mini-cdr-recorded"].includes(object.kind) ? "MINI CD-R"
                : object.kind.startsWith("px7-aiff-") ? "AIFF DISC" : object.kind.startsWith("px7-alac-") ? "ALAC DISC"
                : object.kind.startsWith("px7-wma2-") ? "WMA2 DISC" : "VOICE-O-GRAPH")
                + " PRESENTED / RIGHT-CLICK SLOT TO EJECT";
        }
        return true;
    }
    function ejectCredenzaMedia(exact) {
        if (soulPickerActive || !exact || exact!==topMediaPacket || pendingCassetteReturn || pendingTape || pendingCd) return false;
        const object=exact.media;
        const dest=TopSlot.ejectPosition(topPort,object.width||exact.diameter,object.height||exact.diameter);
        if (!dest || !shelfMediaDeck?.returnCredenzaMedia(exact,topPort,dest)) {
            topMediaFeedback="MAKE ROOM ABOVE CREDENZA TO EJECT";
            return false;
        }
        topMediaPacket=null;
        topMediaFeedback=exact.kind==="tape" ? "CASSETTE EJECTED / BROWSING LOCATION UNCHANGED" : "DISC EJECTED";
        return true;
    }
    Process {
        id:shelfTopVerify
        stdout:StdioCollector {id:shelfTopProof}
        onExited: code => {
            let proof=null;
            try { if (code===0) proof=JSON.parse(shelfTopProof.text); } catch (_) {}
            const request=root.pendingCd, tape=root.pendingTape;
            root.pendingCd=null;root.pendingTape=null;
            if (request) {
                const here=root.topPort;
                if (proof?.path!==request.row.path || proof.format!==MediaFormats.formatFor(request.row.name) || !root.menuOpen || !root.mediaRow(request.row) || !here.visible || root.topMediaPacket
                        || request.output!==root.screen || request.folder!==ordinaryFiles.currentDir
                        || ordinaryFiles.scanLoading || ordinaryFiles.scanError || ordinaryFiles.browseRowsDirectory!==request.folder
                        || fileBody.selectedEntry!==request.row) {
                    root.topMediaFeedback="SELECTION CHANGED OR AUDIO UNAVAILABLE";
                    return;
                }
                if (request.write) {
                    root.topMediaFeedback=root.shelfMediaDeck?.requestOpticalCdrWrite(proof,request,root)
                        ? "PX-9 WRITING EXACT SELECTED WAV / ORIGINAL UNCHANGED" : "PX-9 BLANK OR SELECTION CHANGED";
                    return;
                }
                const placed=root.shelfMediaDeck?.setOutCredenzaCd(proof,here);
                root.topMediaFeedback=placed ? "DISC SET OUT / DRAG TO OPTICAL" : "MAKE ROOM ABOVE CREDENZA TO SET OUT CD";
            } else if (tape) {
                tape.source.receiving=false;
                const here=root.topPort;
                if (proof?.folder!==tape.object.folder || !/^[0-9]+:[0-9]+$/.test(proof?.identity ?? "")
                        || (tape.object.folderIdentity && proof.identity!==tape.object.folderIdentity)
                        || root.topMediaPacket || here.screen!==tape.output
                        || Math.hypot(here.point.x-tape.port.point.x,here.point.y-tape.port.point.y)>2
                        || !root.shelfTapeTarget(tape.source,tape.object) || !tape.source.retire(tape.object)) {
                    root.topMediaFeedback="CASSETTE FOLDER UNAVAILABLE / TAPE NOT SEATED";
                    return;
                }
                root.topMediaPacket=Object.freeze({kind:"tape",media:tape.object,label:tape.object.label,folderIdentity:proof.identity});
                fileBody.compactPane="explorer";
                root.mediaCassetteRoot=proof.folder;
                root.externalDirectoryPending=proof.folder;
                root.acceptExternalDirectory();
                root.topMediaFeedback="CASSETTE FOLDER OPEN / MIDDLE TO RETURN / RIGHT-CLICK TO EJECT";
            }
        }
    }
    signal credenzaDvdRequested(var request)
    property var pendingDvd: null
    property string dvdFeedback: ""
    function setOutDvd(row) {
        const exact = row && ordinaryFiles.entries.find(candidate => candidate.path === row.path
            && candidate.id === row.id && candidate.sizeBytes === row.sizeBytes
            && candidate.modifiedEpoch === row.modifiedEpoch);
        const dirId=ordinaryFiles.browseDirectoryIdentity;
        if (!menuOpen || !mediaRow(row) || pendingDvd || !screen || !exact || row!==fileBody.selectedEntry
                || exact.kind !== "f" || !/\.mp4$/i.test(exact.name) || !fileBody.canSetOutDvd
                || ordinaryFiles.scanLoading || ordinaryFiles.scanError || ordinaryFiles.browseRowsDirectory!==ordinaryFiles.currentDir
                || !Array.isArray(exact.identity) || exact.identity.length!==2 || !exact.modifiedExact
                || !Array.isArray(dirId) || dirId.length!==2) return false;
        const ticket = Object.freeze({path:exact.path,folder:ordinaryFiles.currentDir,
            bytes:exact.sizeBytes,modifiedExact:exact.modifiedExact,output:screen,
            identity:exact.identity.slice(), folderIdentity:dirId.slice(),
            stillSelected:function() { return root.menuOpen && root.mediaRow(exact) && root.pendingDvd===ticket
                && root.screen===ticket.output && !ordinaryFiles.scanLoading && !ordinaryFiles.scanError
                && ordinaryFiles.browseRowsDirectory===ticket.folder && ordinaryFiles.currentDir===ticket.folder
                && ordinaryFiles.browseDirectoryIdentity.join(":")===ticket.folderIdentity.join(":")
                && fileBody.selectedEntry===exact; },
            edge:viewportWidth-margins.right-width+panel.x,
            top:viewportHeight-margins.bottom-height+panel.y,
            finish: function(ok, status) {
                if (root.pendingDvd !== ticket) return;
                root.pendingDvd = null;
                root.dvdFeedback = status;
            }});
        pendingDvd = ticket;
        dvdFeedback = "VERIFYING LOCAL MP4";
        credenzaDvdRequested(ticket);
        return true;
    }
    onMenuOpenChanged: {
        if (!menuOpen) { cancelSoulImagePick(null,false);externalDirectoryPending = ""; cancelEditor(); fileBody?.closeFilter(); }
        refreshActiveFiles();
    }
    readonly property int viewportWidth: screen ? screen.width : 560
    readonly property int viewportHeight: screen ? screen.height : 625
    readonly property int maximumWidth: Math.max(1, viewportWidth - 30)
    readonly property int maximumHeight: Math.max(1, viewportHeight - 165)
    function boundedStop(tick, label, width, height) {
        return {tick: tick, label: label, width: Math.min(width, maximumWidth),
                height: Math.min(height, maximumHeight)};
    }
    // Re-anchor only Credenza: compact is the old 18% actual geometry,
    // medium the old 67%. Sample the historical clamped curve so a small
    // output never inherits a falsely large physical anchor. Expanded
    // divides the available remaining room evenly before the unchanged
    // maximum; persisted logical levels and slider ticks remain intact.
    readonly property var sizeStops: {
        const previous = [
            boundedStop(0, "COMPACT", 560, 460),
            boundedStop(33, "MEDIUM", 780, 590),
            boundedStop(67, "EXPANDED", 1000, 720),
            boundedStop(100, "FULL", maximumWidth, maximumHeight)
        ];
        const compact = ResizeCurve.sample(18, previous);
        const medium = previous[2];
        const full = previous[3];
        return [
            boundedStop(0, "COMPACT", compact.width, compact.height),
            boundedStop(33, "MEDIUM", medium.width, medium.height),
            boundedStop(67, "EXPANDED", Math.round((medium.width + full.width) / 2),
                Math.round((medium.height + full.height) / 2)),
            full
        ];
    }
    readonly property var shelfGeometry: ResizeCurve.sample(sizeTick, sizeStops) || sizeStops[0]
    readonly property bool canResize: maximumWidth > sizeStops[0].width || maximumHeight > sizeStops[0].height
    function requestSizeTick(tick) {
        if (soulPickerActive || !menuOpen || !placement.ready || placement.dimensionLocked || !canResize || !ResizeCurve.validTick(tick) || tick === sizeTick
                || (panel.managedManagementOpen && !panel.managedManagementOwnerActive))
            return false;
        sizeTick = tick;
        return true;
    }
    function toggle() { menuOpen = !menuOpen; }
    function close() { menuOpen = false; }

    ManagedTopLeftPlacement {
        id:placement
        widgetId:"shelf";geometryStore:root.geometryStore;outputScreen:root.screen;open:root.menuOpen
        // The persistent pose denotes the actual shelf chassis. A seated
        // media grip adds top-only surface reserve; preserve its bottom and
        // never move during its outstanding media admission receipts.
        movable:!root.soulPickerActive&&root.topGripReserve<=0&&!root.pendingDvd&&!root.pendingTape&&!root.pendingCd&&!root.pendingDisc&&!root.pendingCassetteIssue&&!root.pendingFileOutlet
        retainPlacement:true
        footprint:({width:root.shelfGeometry.width,height:root.shelfGeometry.height})
        usableArea:root.screen?({x:15,y:0,width:Math.max(0,root.viewportWidth-30),height:Math.max(0,root.viewportHeight-73)}):null
        defaultOrigin:Qt.point(root.viewportWidth-root.shelfGeometry.width-15,root.viewportHeight-root.shelfGeometry.height-73)
        allowedLevels:["compact","medium","expanded","full"]
        storedLevel:placement.allowedLevels[root.sizeStops.findIndex(stop=>stop.tick===root.sizeTick)]||""
        restoreLevel:level=>{const i=placement.allowedLevels.indexOf(level);if(i<0)return false;root.sizeTick=root.sizeStops[i].tick;return true;}
    }
    // A picker is a temporary foreground placement, not a persistent
    // Tesseract adjustment. Seated media stays at its physical port.
    readonly property bool centeredSoulPicker:soulPickerActive&&!topMediaPacket&&!topGripReserve
    readonly property var pickerGeometry:centeredSoulPicker?boundedStop(33,"PICKER",780,590):shelfGeometry
    anchors { bottom: true; right: true }
    margins {
        bottom:centeredSoulPicker?Math.max(0,Math.floor((root.viewportHeight-root.pickerGeometry.height)/2)):
            placement.custom?Math.max(0,root.viewportHeight-root.shelfGeometry.height-placement.top):73
        right:centeredSoulPicker?Math.max(0,Math.floor((root.viewportWidth-root.pickerGeometry.width)/2)):
            placement.custom?Math.max(0,root.viewportWidth-root.shelfGeometry.width-placement.left):15
    }
    // Keep the same top/bottom reserve and anchor throughout the resize curve.
    implicitWidth: pickerGeometry.width
    // Extra transparent room above the chassis is only the seated grip.
    // Bottom anchor, chassis size and output-local connectors stay fixed.
    readonly property real topGripReserve: menuOpen ? shelfTopMediaSlot.seatedExposure : 0
    implicitHeight: pickerGeometry.height + topGripReserve
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer:soulPickerActive?WlrLayer.Overlay:WlrLayer.Top
    // Ordinary browsing receives keys only after the compositor admits window focus.
    WlrLayershell.keyboardFocus:soulPickerActive?WlrKeyboardFocus.Exclusive:
        menuOpen?WlrKeyboardFocus.OnDemand:WlrKeyboardFocus.None
    mask: Region {
        x: panel.x
        y: panel.y
        width: root.menuOpen ? panel.width : 0
        height: root.menuOpen ? panel.height : 0
        Region {
            x: shelfTopMediaSlot.x
            y: shelfTopMediaSlot.y
            width: shelfTopMediaSlot.visible && !!shelfTopMediaSlot.packet ? shelfTopMediaSlot.width : 0
            height: shelfTopMediaSlot.height
            intersection: Intersection.Combine
        }
        CredenzaGripBand { band: 0 }
        CredenzaGripBand { band: 1 }
        CredenzaGripBand { band: 2 }
        CredenzaGripBand { band: 3 }
        CredenzaGripBand { band: 4 }
        CredenzaGripBand { band: 5 }
        CredenzaGripBand { band: 6 }
        CredenzaGripBand { band: 7 }
    }
    component CredenzaGripBand: Region {
        required property int band
        readonly property rect grip: shelfTopMediaSlot.exposedBand(band,8)
        x: shelfTopMediaSlot.x + grip.x
        y: shelfTopMediaSlot.y + grip.y
        width: root.menuOpen && shelfTopMediaSlot.visible ? grip.width : 0
        height: grip.height
        intersection: Intersection.Combine
    }

    // Resolves in output-local coordinates, without owning a media token or
    // making an empty slot intercept input outside the Shelf chassis.
    readonly property var shelfMediaSlotPort: {
        const p = shelfTopMediaSlot.mouthCenter;
        const shown = !!root.screen && root.visible && shelfTopMediaSlot.visible;
        return {
            screen: root.screen, visible: shown, outward: Qt.point(0,-1),
            openingWidth: shown ? shelfTopMediaSlot.openingWidth : 0,
            point: shown ? Qt.point(viewportWidth-margins.right-width+p.x,
                viewportHeight-margins.bottom-height+p.y) : Qt.point(-1,-1)
        };
    }

    MediaDeckOpticalSourceCartridge {
        id: shelfTopMediaSlot
        objectName: "shelfTopMediaSlot"
        outwardUp: true
        seatExposureLimit: Math.max(0,root.viewportHeight-root.margins.bottom-root.shelfGeometry.height)
        packet: root.topMediaPacket
        inserting:!!root.pendingCassetteReturn
        onInsertRequested: exact => root.storeCredenzaCassette(exact)
        preview: !!root.topMediaPreview
        onEjectRequested: exact => root.ejectCredenzaMedia(exact)
        x: panel.x + 14
        y: panel.y - chassisInset + 2
        // A 195px reference CD scales to a 247.65px six-inch postcard.
        // Leave real side clearance, and don't paint over the existing USB-C.
        width: Math.max(0,Math.min(258,usbCSocket.x-x-12))
        z: 1
        visible: root.menuOpen && width >= 38
    }

    // Digital visual endpoint only. It is not in the analog registry and
    // exposes no file actions or pointer region. Desktop coordinates here
    // are local to this output, like the other deck cable surfaces.
    readonly property var usbCPatchPort: {
        const pose = usbCSocket.poseIn(root.contentItem,Qt.point(viewportWidth-margins.right-width,
            viewportHeight-margins.bottom-height));
        const shown = !!root.screen && root.visible && root.menuOpen
            && usbCSocket.visible && usbCSocket.status === Image.Ready;
        return {
            id: "shelf:usb-c", connector: "usb-c", screen: root.screen,
            point: shown && pose ? pose.point : Qt.point(-1,-1),
            outward: pose?.outward ?? Qt.point(0,-1), visible: shown && !!pose,
            dataRole: "tx", dataEpoch: usbSourceVisible ? usbEpoch : 0
        };
    }

    // The rotated art mounts over the chassis edge, in the transparent
    // gutter. It does not occupy the Explorer or widen Shelf's hit region.
    MediaDeckUsbCSocket {
        id: usbCSocket

        objectName: "shelfUsbCPatchSocket"
        width: 33
        height: width * 8 / 34
        x: panel.x + panel.width - 66 - width
        y: panel.y - height + .15
        z: 1
        source: "../assets/icons/hifi-usbc-receptacle.svg"
        sourceSize: Qt.size(Math.ceil(width * 2), Math.ceil(height * 2))
        visible: root.menuOpen && panel.width >= 135
        enabled: false
        Accessible.role: Accessible.Graphic
        Accessible.name: "Credenza USB-C receptacle"
    }

    WindowPanelFrame {
        id: panel
        objectName: "shelfPanel"
        anchors.fill: parent
        anchors.margins: 10
        anchors.topMargin: 10 + root.topGripReserve
        visible: root.menuOpen
        fillColor: "#0B0410"
        borderColor: Colors.white
        glowColor: Colors.blue
        borderWidth: 1
        clipContent: true
        managed: true
        widgetName: "CREDENZA"
        widgetHeading: widgetName + " // " + root.activeDirectory
        managedHeadingColor: Colors.blue
        managedHeaderTitle: CredenzaEngravedText {
            objectName: "credenzaDirectoryHeader"
            Accessible.name: text
            text: panel.widgetHeading
            ink: panel.managedHeadingColor
            recess: panel.shelfMaterial.recess
            highlight: panel.shelfMaterial.highlight
            pixelSize: 16
            luminousCut: true
        }
        managedHeaderPlasticMaterial: Object.assign({}, shelfMaterial, {seamIllumination: true, carvedContextArtwork: true})
        managedDividerColor: "transparent"
        managedDividerDecoration: EngravedPlasticDivider {
            objectName: "shelfEngravedHeaderDivider"
            material: panel.shelfMaterial
            ink: Colors.blue
            glowActive: root.menuOpen
        }
        // Use the canonical managed header: Soul, Prism, Reload, Cube, Close.
        // Reload is visible but unavailable until the actual file service exists.
        reloadSupported: true
        reloadAvailable: false
        currentSize: "fixed"
        sizeOptions: [{ id: "fixed", label: "COMPACT" }]
        tesseractResizeParent: true
        tesseractResizeProgress: root.canResize ? root.sizeTick : -1
        tesseractResizeStops: root.sizeStops
        onManagedResizeProgressRequested: tick => root.requestSizeTick(tick)
        geometryReady:placement.ready
        positionSupported:placement.movable
        geometryOutputName:root.screen?root.screen.name:""
        geometryOutput:placement.output;geometryArea:placement.usableArea;geometryFootprint:placement.footprint
        managedTitlePosition:placement.titleMargins;managedTitleDragObjectName:"shelfPositionDrag"
        managedTitleDragSubmit:(operation,args)=>placement.submit(operation,args)
        positionCustom:placement.custom;positionReadout:placement.custom?"CUSTOM":"DOCK DEFAULT"
        lockSupported:true;positionLocked:placement.positionLocked;dimensionLocked:placement.dimensionLocked
        onManagedPositionRequested:(output,x,y)=>placement.request(output,x,y)
        onManagedPositionResetRequested:placement.reset()
        onManagedLocksRequested:(position,dimensions)=>placement.locks(position,dimensions)
        persistenceSupported:!!root.geometryStore;persistenceAvailable:placement.saveAvailable
        persistenceDeferred:placement.deferred;persistenceReadout:placement.readout
        onManagedGeometrySaveRequested:replace=>placement.save(replace)
        soulExplanation: "Credenza gives your local belongings a place. FILES reads immediate folder contents, opens files and measures folders on request. Create folders or rename permitted Home items without replacement. MEDIA browses supported media. Set a file or folder out as a carrier or cassette without changing the original; Hi-Fi admits compatible media separately."
        prismExplanation: "Blue identifies Credenza and its storage domain."
        onManagedCloseRequested: root.close()
        // Two continuous physical housings, behind the shared chrome.
        // Only artwork reaches the perimeter; control hitboxes remain inset.
        readonly property var shelfMaterial: Colors.shelfPlastic
        PlasticTopDeck {
            id: topHousing
            objectName: "shelfTopHousing"
            parent: panel.contentItem
            x: 0
            y: 0
            width: parent.width
            height: Math.max(0, Math.min(parent.height,
                panel.managedBodyTop + shelfViews.topDeckHeight))
            plastic: panel.shelfMaterial.base
            plasticEdge: panel.shelfMaterial.edge
            plasticHighlight: panel.shelfMaterial.highlight
            recessShadow: panel.shelfMaterial.recess
            visible: root.menuOpen && !!panel.managedBodyHost
            z: -1
        }
        PlasticTopDeck {
            id: bottomHousing
            objectName: "shelfBottomHousing"
            parent: panel.contentItem
            x: 0
            y: Math.max(0, Math.min(parent.height,
                panel.managedBodyTop + shelfViews.bottomDeckTop))
            width: parent.width
            height: Math.max(0, parent.height - y)
            plastic: panel.shelfMaterial.base
            plasticEdge: panel.shelfMaterial.edge
            plasticHighlight: panel.shelfMaterial.highlight
            recessShadow: panel.shelfMaterial.recess
            visible: root.menuOpen && !!panel.managedBodyHost
            z: -1
        }
        // Bevels belong only to the two physical screen/housing junctions.
        Rectangle {
            parent: panel.contentItem
            x: 0; y: Math.max(0, topHousing.height - 4)
            width: parent.width; height: 4
            color: panel.shelfMaterial.recess
            visible: topHousing.visible
            z: -1
            Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: panel.shelfMaterial.highlight }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Colors.blue; opacity: 0.65 }
        }
        Rectangle {
            parent: panel.contentItem
            x: 0; y: bottomHousing.y
            width: parent.width; height: 4
            color: panel.shelfMaterial.recess
            visible: bottomHousing.visible
            z: -1
            Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: Colors.blue; opacity: 0.65 }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: panel.shelfMaterial.highlight }
        }
        managedBodyItem: shelfViews
        Item {
            id: shelfViews
            parent: panel.managedBodyHost
            anchors.fill: parent
            visible: root.menuOpen && !!panel.managedBodyHost
            readonly property Item activeView: fileBody
            readonly property real topDeckHeight: activeView.topDeckHeight
            readonly property real bottomDeckTop: activeView.bottomDeckTop
            readonly property real bottomInset: panel.managedBodyHost
                ? Math.max(0, panel.height - panel.managedBodyTop - panel.managedBodyHost.height) : 12

            CredenzaExplorerLayout {
                id: fileBody
                objectName: "shelfOrdinaryFiles"
                anchors.fill: parent
                visible:true
                filesView:true
                unifiedBrowser:true
                mediaCassetteRoot:root.mediaCassetteRoot
                pinnedMediaListing:root.admittedMediaListing
                gridMode:[1,2].includes(viewPreferences.activeUnifiedMode)
                galleryMode:viewPreferences.activeUnifiedMode===2
                onViewModeSelected:mode=>viewPreferences.choose("unified",mode)
                fileProvider: ordinaryFiles
                soulImagePicker:!!root.soulImagePick
                soulImagePickerPurpose:root.soulImagePick?.purpose??"open"
                soulSaveSpec:root.soulImagePick?.purpose==="save"?root.soulImagePick.spec:null
                generalPickerSpec:root.soulImagePick?.purpose==="general"?root.soulImagePick.spec:null
                onGeneralChosen:rows=>root.finishGeneralPick(rows)
                onSoulSaveChosen:name=>root.finishSoulSavePick(name)
                onSoulImageChosen:row=>root.finishSoulImagePick(row)
                onSoulImageCanceled:root.cancelSoulImagePick()
                storageActive: root.menuOpen
                fileOutletAvailable:!root.soulPickerActive&&root.fileOutletAvailable
                fileOutletFeedback:root.fileOutletFeedback
                onFileOutletRequested: row => root.setOutCredenzaFile(row)
                cassetteAvailable: !root.soulPickerActive&&root.fileOutletAvailable
                cassetteFeedback:root.cassetteIssueFeedback
                onCassetteRequested: folder => root.setOutCredenzaCassette(folder)
                editAction: root.editor?.action || ""
                editOriginal: root.editor?.entry?.name || ""
                editReady: root.editingReady
                onEditRequested: (action, entry) => root.requestEdit(action, entry)
                onEditSubmitted: name => root.submitEdit(name)
                onEditCanceled: root.cancelEditor()
                // Both CD issue and passive/file/cassette Set Out use
                // the exact same top-slot admission and pending ownership.
                cdAvailable: !root.soulPickerActive && root.fileOutletAvailable
                cdFeedback: root.topMediaFeedback
                onCdRequested: row => root.setOutCredenzaCd(row)
                writeCdrVisible: root.shelfMediaDeck?.opticalBlankDisc?.kind === "data-cdr"
                writeCdrAvailable: cdAvailable && root.shelfMediaDeck?.opticalWriteReady === true
                onWriteCdrRequested: row => root.setOutCredenzaCd(row,true)
                dvdAvailable: !root.pendingDvd
                dvdFeedback: root.dvdFeedback
                onDvdRequested: row => root.setOutDvd(row)
                usbConnected: !!root.opticalUsbLink
                usbAvailable: root.opticalUsbAvailable && !!root.opticalUsbLink && !root.usbRequest
                usbFeedback: root.usbFeedback
                onUsbRequested: row => root.sendUsb(row)
                material: panel.shelfMaterial
                screenColor: panel.fillColor
                outerBottomInset: shelfViews.bottomInset
            }
        }
    }
}
