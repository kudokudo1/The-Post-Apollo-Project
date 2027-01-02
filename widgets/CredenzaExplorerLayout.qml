import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import "../components"
import "../components/DaggerGlyph.js" as DaggerGlyph
import "../components/OpenPresentationPolicy.js" as OpenPresentation
import "../components/MediaFormatArtwork.js" as Formats
import "../components/PhysicalPhotoPrintPolicy.js" as Photo
import "../components/MenuKeyboardFocusPolicy.js" as MenuFocus
import "../components/WidgetContentSpatialPolicy.js" as Spatial
import "../components/MediaCassettePhysical.js" as CassettePhysical
import "../components/MediaFormatReference.js" as FormatReference
import "CredenzaFileSizes.js" as Sizes
import "CredenzaMediaBrowsing.js" as MediaBrowse
import "CredenzaSoulSavePolicy.js" as SavePolicy
import "CredenzaFilePickerPolicy.js" as PickerPolicy
import "CredenzaSetOutPolicy.js" as Outlet

// One live browser uses the existing media artwork, file and physical carrier controls.
// Legacy isolated layout fixtures retain their original scope.
FocusScope {
    id: root
    objectName: "shelfExplorerLayout"
    property bool gridMode: true
    property bool galleryMode: false
    readonly property int viewMode: !gridMode ? 0 : galleryMode ? 2 : 1
    signal viewModeSelected(int mode)
    function selectViewMode(mode){
        if(![0,1,2].includes(mode))return false
        gridMode=mode!==0;galleryMode=mode===2
        viewModeSelected(mode);return true
    }
    readonly property int galleryIconSize:readable(compactLayout?136:158)
    CredenzaPhotoThumbnailOwner {
        id:galleryPhotos
        active:root.storageActive&&root.visible&&!root.generalPicker&&!root.soulSavePicker&&root.galleryMode&&root.gridMode&&!root.scanning&&!root.fileProvider.scanError
        folder:root.currentPath;rows:root.rows
        first:Math.max(0,Math.floor((files.contentY-files.originY)/Math.max(1,files.cellHeight)))*files.galleryColumnCount
        count:(Math.ceil(files.height/Math.max(1,files.cellHeight))+2)*files.galleryColumnCount
    }
    readonly property real galleryCassetteAspect:CassettePhysical.front.width/CassettePhysical.front.height
    readonly property int galleryCellMinWidth:Math.ceil(galleryIconSize*(rows.some(row=>row.kind==="d"&&row.isDir)?galleryCassetteAspect:1))+12
    property bool filesView: false
    property bool unifiedBrowser:false
    property bool pinnedMediaListing:false
    readonly property bool mediaContext:!filesView||(unifiedBrowser&&pinnedMediaListing&&!soulImagePicker)
    readonly property bool mediaActionRow:mediaContext&&selectedEntry?.kind==="f"&&!!Formats.supportedLocalMediaFormat(selectedEntry)
        && Array.isArray(selectedEntry.identity)&&selectedEntry.identity.length===2&&!!selectedEntry.modifiedExact
    property string fileFilter: ""
    property int fileSort: 0
    property bool filterEditing: false
    property bool storageActive: false
    onStorageActiveChanged: if (!storageActive) closeFilter()
    function closeFilter() {
        filterEditing=false;
        listingFilter.focus=false;
    }
    onVisibleChanged: if (!visible) { closeFilter(); pendingMediaPlace="";pendingExternal=false; keyboardPrimary=false; }
    onFileFilterChanged: {
        if(generalPicker)generalSelectedRows=generalSelectedRows.filter(row=>rows.includes(row));
        if (filesView && selectedPath && !rows.some(row=>row.path===selectedPath)) selectedPath="";
    }

    property string mediaCassetteRoot: ""
    signal viewRequested()
    signal editRequested(string action, var entry)
    signal editSubmitted(string name)
    signal editCanceled()
    property string editAction: ""
    property string editOriginal: ""
    property bool editReady: false
    readonly property bool canEditFolder: filesView && !scanning && !fileProvider.scanError
        && fileProvider.browseRowsDirectory === currentPath
        && (currentPath === homePath || currentPath.startsWith(homePath + "/"))
    onEditActionChanged:{changeName.text=editOriginal;if(!editAction&&visible)Qt.callLater(()=>root.resumeBrowseFocus())}
    onEditOriginalChanged: changeName.text = editOriginal
    onEditReadyChanged: if (editReady) { changeName.forceActiveFocus(); changeName.selectAll(); }
    property string fileFeedback: ""
    property bool soulImagePicker:false
    property var generalPickerSpec:null
    property var generalSelectedRows:[]
    readonly property bool generalPicker:!!generalPickerSpec
    readonly property bool generalMultiple:generalPicker&&generalPickerSpec.mode==="files"
    readonly property bool generalDirectory:generalPicker&&generalPickerSpec.mode==="directory"
    readonly property var generalResult:generalPicker?PickerPolicy.selection(generalPickerSpec,fileProvider,generalSelectedRows):null
    signal generalChosen(var rows)
    onGeneralPickerSpecChanged: {generalSelectedRows=[];if(generalPicker)Qt.callLater(()=>root.resumeBrowseFocus());}
    function generalSelect(row,modifiers){
        if(!generalPicker)return;
        if(!PickerPolicy.file(generalPickerSpec,row,currentPath)){generalSelectedRows=[];return;}
        if(generalMultiple&&(modifiers&Qt.ControlModifier)){
            const found=generalSelectedRows.includes(row);
            if(found)generalSelectedRows=generalSelectedRows.filter(v=>v!==row);
            else if(generalSelectedRows.length<PickerPolicy.maxFiles)generalSelectedRows=generalSelectedRows.concat([row]);
        }else generalSelectedRows=[row];
    }
    property string soulImagePickerPurpose:"open"
    property var soulSaveSpec:null
    readonly property bool soulSavePicker:soulImagePicker&&soulImagePickerPurpose==="save"&&SavePolicy.spec(soulSaveSpec)
    property string soulSaveName:""
    readonly property var soulSaveDestination:soulSavePicker?SavePolicy.destination(soulSaveSpec,soulSaveName,fileProvider):null
    readonly property string soulSaveFilename:soulSavePicker?SavePolicy.filename(soulSaveName,soulSaveSpec.format):""
    readonly property bool soulSaveCollision:!!soulSaveFilename&&providerRows.some(row=>!row.isParent&&row.name===soulSaveFilename)
    readonly property string soulSaveHint:!soulSavePicker?"":scanning?"READING DESTINATION":
        fileProvider.scanError?"DESTINATION UNREADABLE":
        !soulSaveFilename?"ENTER A NEW NAME WITH THE SELECTED FORMAT":
        soulSaveCollision?"FILE EXISTS // CHOOSE A NEW NAME":
        soulSaveDestination?"NEW FILE ONLY // "+soulSaveDestination.name:"DESTINATION UNAVAILABLE // CHOOSE AN ACCESSIBLE FOLDER"
    onSoulSaveSpecChanged:if(soulSaveSpec){soulSaveName=SavePolicy.proposed(soulSaveSpec);saveFocus.restart();}
    onSoulSavePickerChanged:if(soulSavePicker)saveFocus.restart();else saveFocus.stop()
    Timer{id:saveFocus;interval:100;onTriggered:if(root.soulSavePicker&&root.visible){saveNameInput.forceActiveFocus();saveNameInput.selectAll();}}
    signal soulSaveChosen(string name)
    focus:visible
    Keys.priority:Keys.AfterItem
    Keys.onPressed:event=>{if(root.handleBrowseKey(event.key,event.modifiers,event.isAutoRepeat))event.accepted=true}

    signal soulImageChosen(var row)
    signal soulImageCanceled()
    property string selectedPath: ""
    property bool dvdAvailable: false
    property string dvdFeedback: ""
    signal dvdRequested(var row)
    property bool fileOutletAvailable: false
    property string fileOutletFeedback: ""
    signal fileOutletRequested(var row)
    readonly property bool regularOutletRow: selectedEntry?.kind==="f" && !selectedEntry.isDir && !selectedEntry.isParent
    property bool cassetteAvailable: false
    property string cassetteFeedback: ""
    signal cassetteRequested(var folder)
    readonly property bool cassetteFolderSelected: filesView && selectedEntry?.kind==="d" && !selectedEntry.isParent
    property bool writeCdrAvailable: false
    property bool writeCdrVisible: false
    signal writeCdrRequested(var row)
    property bool cdAvailable: false
    property string cdFeedback: ""
    signal cdRequested(var row)
    property bool usbConnected: false
    property bool usbAvailable: false
    property string usbFeedback: ""
    signal usbRequested(var row)
    readonly property bool canSendUsb: mediaActionRow && usbAvailable && !scanning && !!selectedEntry
        && /\.mp4$/i.test(selectedEntry.name) && selectedEntry.sizeBytes >= 12
        && selectedEntry.sizeBytes <= 268435456 && !!selectedEntry.identity && !!selectedEntry.modifiedExact
        && [homePath,homePath+"/Music",homePath+"/Videos"].includes(currentPath)
    readonly property bool canSetOutDvd: mediaActionRow && dvdAvailable && !scanning && !!selectedEntry
        && /\.mp4$/i.test(selectedEntry.name) && MediaBrowse.typedDvdFolder(currentPath,homePath)
    // One physical Eject key. This is the single current admitted route;
    // CredenzaW's existing exact asynchronous owner remains authoritative.
    readonly property bool writingToOptical: writeCdrVisible && /\.wav$/i.test(selectedEntry?.name ?? "")
    readonly property bool canWriteCdr: writingToOptical && writeCdrAvailable && !scanning
        && !soulImagePicker && !editAction && mediaActionRow && Formats.audioSeatAllowed(selectedEntry?.name)
    readonly property var outletDefault: Outlet.route(selectedEntry,currentPath,{
        blocked:soulImagePicker||scanning||!!editAction,
        cassette:cassetteFolderSelected&&cassetteAvailable,
        file:regularOutletRow&&fileOutletAvailable,
        cd:!writingToOptical&&cdAvailable&&mediaActionRow&&Formats.audioSeatAllowed(selectedEntry?.name),
        dvd:canSetOutDvd
    })
    readonly property string outletRoute: outletDefault?.id??""
    readonly property string outletFeedback: outletRoute==="cassette"?cassetteFeedback:
        outletRoute==="cd"?cdFeedback:outletRoute==="dvd"?dvdFeedback:fileOutletFeedback
    function captureOutlet(){return Outlet.ticket(selectedEntry,currentPath,outletDefault)}
    function outletCurrent(ticket){return Outlet.current(ticket,selectedEntry,currentPath,outletDefault)}
    function sendOut(ticket) {
        const id=ticket?.route;
        if(!outletCurrent(ticket))return false;
        if(id==="cassette")cassetteRequested(ticket.row);
        else if(id==="file")fileOutletRequested(ticket.row);
        else if(id==="cd")cdRequested(ticket.row);
        else if(id==="dvd")dvdRequested(ticket.row);
        else return false;
        return true;
    }
    required property var fileProvider
    readonly property string currentPath: fileProvider.currentDir
    readonly property string homePath: fileProvider.homeDir
    readonly property bool scanning: fileProvider.scanLoading
    readonly property var providerRows: !scanning && !fileProvider.scanError
        && fileProvider.browseRowsDirectory === currentPath ? fileProvider.entries : []
    readonly property var rows: filesView ? Sizes.list(generalPicker?providerRows.filter(row=>PickerPolicy.visible(generalPickerSpec,row)):providerRows,fileFilter,fileSort,folderMeter.results)
        : providerRows.filter(row => MediaBrowse.visibleDirectory(row,currentPath,homePath,mediaCassetteRoot)
            || !!Formats.supportedLocalMediaFormat(row))
    // File sizes are apparent lengths; measured folder sizes are allocated
    // totals. Both groups sort internally and unmeasured folders stay last.
    // Immediate counts follow the exact visible read-only listing even on
    // external storage. Recursive allocated-size requests remain Home-only.
    readonly property string folderCountScope: storageActive && visible && !scanning && !fileProvider.scanError
        && fileProvider.browseRowsDirectory===currentPath && Sizes.ids(fileProvider.measuredDirectoryIdentity)
        && currentPath!=="/" ? JSON.stringify([currentPath].concat(fileProvider.measuredDirectoryIdentity)) : ""
    readonly property string measurementScope: folderCountScope && homePath!=="/"
        && (currentPath===homePath || currentPath.startsWith(homePath+"/")) ? folderCountScope : ""
    CredenzaFolderMeasurements {
        id:folderMeter
        objectName:"credenzaFolderMeter"
        context:root.folderCountScope
        filter:root.fileFilter
        selection:root.selectedPath
    }
    // One bounded, low-priority child count batch at a time. No lifetime
    // directory quota, no recursive scan on selection, and no offscreen queue.
    // Each completed row is cached under its exact listing revision.
    readonly property bool automaticFolderCountReady: !soulImagePicker && folderMeter.ready
        && (files.visible && files.height>0 && files.cellHeight>0 && files.cellWidth>0 || showDetails && !!selectedEntry)
    onFolderCountScopeChanged: if(mediaMeasureDebounce)mediaMeasureDebounce.restart()
    onAutomaticFolderCountReadyChanged: if(automaticFolderCountReady)mediaMeasureDebounce.restart()
    onRowsChanged: if(mediaMeasureDebounce&&automaticFolderCountReady)mediaMeasureDebounce.restart()
    onSelectedPathChanged: if(mediaMeasureDebounce&&automaticFolderCountReady)mediaMeasureDebounce.restart()
    function prefillFolderCounts() {
        if(!automaticFolderCountReady||files.moving)return;
        const cols=Math.max(1,Math.floor(files.width/Math.max(1,files.cellWidth)+0.0001));
        const first=files.visible?Math.max(0,Math.floor((files.contentY-files.originY)/files.cellHeight))*cols:0;
        const last=files.visible?Math.min(rows.length,Math.ceil((files.contentY-files.originY+files.height)/files.cellHeight)*cols):0;
        const candidates=Sizes.visibleCountCandidates(rows,currentPath,folderMeter.countResults,first,last,showDetails?selectedEntry:null);
        if(candidates.length)folderMeter.startContents(candidates,currentPath,fileProvider.measuredDirectoryIdentity);
    }
    Timer {
        id:mediaMeasureDebounce; interval:240
        onTriggered:root.prefillFolderCounts()
    }
    readonly property var measureRows: !measurementScope ? []
        : rows.filter(row=>!!Sizes.destination(row,currentPath))
    function measureRowsNow(batch) {
        if(!measurementScope)return false;
        if(batch)return folderMeter.requestManual(measureRows,currentPath,fileProvider.measuredDirectoryIdentity,true);
        if(selectedEntry)return folderMeter.requestManual([selectedEntry],currentPath,fileProvider.measuredDirectoryIdentity,false);
        return false;
    }
    function folderCountsLabel(row,compact=false) {
        if(!row || !folderCountScope || !Sizes.destination(row,currentPath))return "COUNT UNAVAILABLE";
        return Sizes.countLabel(folderMeter.countResults[Sizes.key(row)],compact);
    }
    function cassetteSizeLabel(row) {
        const hit=folderMeter.results[Sizes.key(row)];
        // Read an existing exact receipt even while a passive face is reused.
        const size=hit&&["ready","partial"].includes(hit.state)?Sizes.resultLabel(hit,false):folderDetailText(row);
        if(size==="…")return "MEASURING SIZE…";
        if(size==="NOT MEASURED")return "X // X";
        if(size==="FOLDER CHANGED")return "SIZE CHANGED";
        if(size==="COULD NOT MEASURE"||size==="FOLDER TOTAL UNAVAILABLE")return "X // X";
        return size;
    }
    function cassetteLabelSnapshot(row,verifiedIdentity) {
        const target=Sizes.destination(row,currentPath);
        if(!target||verifiedIdentity!==target.identity.join(":")+":"+target.revision)return null;
        // UI observations only, tied to the exact verified issuance revision.
        // Never trigger a size/count scan when a folder is set out.
        const key=Sizes.key(row);
        return CassettePhysical.verifiedLabelSnapshot({identity:verifiedIdentity,
            allocation:folderMeter.results[key],contents:folderMeter.countResults[key]},verifiedIdentity);
    }
    function fileRowSize(row, detail=false) {
        if (!row) return "—";
        if (!row.isDir) return fileProvider.humanBytes(row.sizeBytes);
        const key=Sizes.key(row),hit=folderMeter.results[key];
        if(folderMeter.manualActive&&((folderMeter.job&&Sizes.key(folderMeter.job.item)===key)||folderMeter.queue.some(item=>Sizes.key(item)===key)))return "…";
        return Sizes.resultLabel(hit,!detail);
    }
    property var selectedDirectory: null
    property var folderClick: null
    readonly property var selectedEntry: rows.find(row => row.path === selectedPath
        && (selectedDirectory ? row===selectedDirectory : !row.isDir)) ?? null
    readonly property bool canOpenFolder: selectedEntry?.kind==="d" && !selectedEntry.isParent
        && canNavigate(selectedEntry.path)
    property var knownMediaPlaces: []
    readonly property var mediaPlaces: [{name:"Home",path:homePath}].concat(knownMediaPlaces,
        filesView&&fileProvider.picturesPlace&&!knownMediaPlaces.some(p=>p.path===fileProvider.picturesPlace)?[{name:"Pictures",path:fileProvider.picturesPlace}]:[],
        unifiedBrowser&&mediaCassetteRoot&&mediaCassetteRoot!==homePath&&!knownMediaPlaces.some(p=>p.path===mediaCassetteRoot)?[{name:"Cassette",path:mediaCassetteRoot}]:[])
    readonly property string parentLocation: filesView ? fileProvider.parentPath(currentPath)
        : MediaBrowse.up(currentPath,homePath,mediaCassetteRoot)
    readonly property int mediaFolderCount: filesView ? 0 : rows.filter(row=>row.isDir).length
    readonly property int mediaFileCount: filesView ? 0 : rows.length-mediaFolderCount
    readonly property string mediaBrowseSummary: mediaFileCount
        ? mediaFileCount + " MEDIA ITEMS" + (mediaFolderCount ? " / " + mediaFolderCount + " FOLDERS" : "")
        : mediaFolderCount ? mediaFolderCount + " FOLDERS / NO MEDIA HERE" : "NO MEDIA IN THIS FOLDER"
    readonly property bool canOpenSelection: generalPicker ? !editAction&&!!generalResult : !soulSavePicker && !editAction && filesView && !!selectedEntry && selectedEntry.kind === "f"
        && selectedEntry.path.startsWith("/") && selectedEntry.permissions.length >= 10
        && !/[xst]/.test(selectedEntry.permissions[3]+selectedEntry.permissions[6]+selectedEntry.permissions[9])
        && !/\.desktop$/i.test(selectedEntry.name)
        && (!soulImagePicker || /\.(png|jpe?g|webp|gif|svg|tiff?)$/i.test(selectedEntry.name))
    readonly property string browseStatus: pendingMediaPlace
        ? "NEXT LOCATION // " + (mediaPlaces.find(place=>place.path===pendingMediaPlace)?.name ?? "")
        : scanning ? "READING LOCATION"
        : fileProvider.scanError ? "LOCATION COULD NOT BE READ"
        : filesView ? (fileFeedback || fileOutletFeedback || cassetteFeedback || (unifiedBrowser?(usbFeedback||dvdFeedback||cdFeedback):"") || (cassetteFolderSelected?"SELECTED FOLDER / SET OUT CASSETTE":(rows.length + " ITEMS"))) : (usbFeedback || dvdFeedback || cdFeedback || fileOutletFeedback || mediaBrowseSummary)
    property var history: []
    property int historyIndex: -1
    // Unlike row selection or carrier admission, an already-admitted root
    // place does not require a fresh listing of the current location.
    // Keep only the latest explicit destination while the provider retires
    // its current scan. Closing/switching the view cancels that intent.
    property string pendingMediaPlace: ""
    property bool pendingExternal:false
    onScanningChanged: if (!scanning && pendingMediaPlace) Qt.callLater(flushMediaPlace)
    onFilesViewChanged: if (filesView) pendingMediaPlace=""
    onCurrentPathChanged: {
        generalSelectedRows=[];
        pendingMediaPlace="";pendingExternal=false;
        selectedPath=""; selectedDirectory=null; folderClick=null; fileFeedback="";
        if (filesView) {closeFilter();fileFilter="";}
    }
    onProviderRowsChanged: {
        if(generalPicker)generalSelectedRows=generalSelectedRows.filter(row=>providerRows.includes(row));
        if (currentPath === homePath && !scanning && !fileProvider.scanError
                && fileProvider.browseRowsDirectory === homePath)
            knownMediaPlaces = providerRows.filter(row => row.kind==="d" && row.isDir && !row.isParent
                && (row.name === "Music" || row.name === "Videos")
                && row.path === homePath + "/" + row.name)
                .map(row => ({name:row.name,path:row.path}));
    }

    function canNavigate(path) {
        return !scanning && !!path && path !== currentPath && (filesView
            ? path === homePath || path === parentLocation || history.includes(path)
                || unifiedBrowser&&mediaPlaces.some(place=>place.path===path)
                || rows.some(row => row.isDir && row.path === path)
            : MediaBrowse.allowed(path,homePath,mediaCassetteRoot)
                && (path===parentLocation || mediaPlaces.some(place=>place.path===path)
                    || history.includes(path) || rows.some(row=>row.isDir && row.path===path)));
    }
    function canRequestMediaPlace(path) {
        return (!filesView||unifiedBrowser) && visible && (MediaBrowse.allowed(path,homePath,mediaCassetteRoot)||filesView&&path===fileProvider.picturesPlace)
            && mediaPlaces.some(place=>place.path===path);
    }
    function requestMediaPlace(path) {
        if (!canRequestMediaPlace(path)) return false;
        pendingExternal=false;
        if (path===currentPath) {
            pendingMediaPlace="";
            compactPane="explorer";
            return true;
        }
        if (scanning) {
            pendingMediaPlace=path;
            compactPane="explorer";
            return true;
        }
        pendingMediaPlace="";
        return go(path,0);
    }
    function flushMediaPlace() {
        if (scanning || !pendingMediaPlace) return;
        const path=pendingMediaPlace, external=pendingExternal;
        pendingMediaPlace="";pendingExternal=false;
        if(external)goExternal(path);
        else if (canRequestMediaPlace(path) && path!==currentPath) go(path,0);
    }
    function goExternal(path) {
        // Only the already validated external IPC path or a verified cassette
        // receipt reaches this method. Both participate in the same history.
        if(!unifiedBrowser||!path)return false;
        pendingMediaPlace="";pendingExternal=false;
        if(scanning){pendingMediaPlace=path;pendingExternal=true;return true;}
        if(path===currentPath){compactPane="explorer";if(fileProvider.browseRowsDirectory!==path||fileProvider.shelfMediaBrowse!==fileProvider.scanShelfMedia)fileProvider.refreshBrowse();return true;}
        return go(path,0,true);
    }
    function go(path, step, external=false) {
        if (!(external&&unifiedBrowser&&!scanning&&path&&path!==currentPath) && !canNavigate(path)) return false;
        const from=currentPath;
        const next=step ? history : (historyIndex < 0 ? [from] : history.slice(0,historyIndex+1)).concat([path]);
        const nextIndex=step ? historyIndex+step : next.length-1;
        // History records admitted navigations, never an ignored click or
        // a provider refusal. The exact provider owns the directory change.
        if (!fileProvider.enterDirectory({isDir:true,path:path})) return false;
        history=next;
        historyIndex=nextIndex;
        compactPane="explorer";
        return true;
    }
    // QML item-model delegates receive a value copy of a JS row. Resolve
    // it back to the current listing, while rejecting a recycled index.
    function listedRow(index, path, kind) {
        const row = rows[index];
        return row && row.path === path && row.kind === kind ? row : null;
    }
    function selectRow(row, armFolder=false, modifiers=Qt.NoModifier) {
        if (scanning || !row || !rows.includes(row) || row.isParent) return false;
        const folder=row.kind==="d" && row.isDir;
        selectedDirectory=folder ? row : null;
        selectedPath=row.path;
        generalSelect(row,modifiers);
        folderClick=folder && armFolder
            ? Object.freeze({row,path:currentPath}) : null;
        fileFeedback="";
        return true;
    }
    function openFolder(row=selectedEntry, doubleClick=false) {
        if (!canOpenFolder || row!==selectedEntry || row!==selectedDirectory
                || !rows.includes(row)) return false;
        if (doubleClick && (folderClick?.row!==row || folderClick.path!==currentPath)) return false;
        folderClick=null;
        return go(row.path,0);
    }
    // One window-local keyboard owner. The ordinary listing is virtualized;
    // navigate exact model rows, not just instantiated visible delegate Items.
    property bool keyboardPrimary:false
    property int placeKeyboardIndex:-1
    readonly property bool browseKeyboardAvailable:visible&&activeFocus&&!filterEditing&&!editAction
        && !MenuFocus.protectedFocus(root.Window.window?.activeFocusItem)
    Item{id:browseKeyFocus;focus:true;objectName:"shelfBrowseKeyFocus"}
    function resumeBrowseFocus(pointer=false){
        if(!visible||filterEditing||editAction)return false;
        if(pointer)keyboardPrimary=false;
        browseKeyFocus.forceActiveFocus(pointer?Qt.MouseFocusReason:Qt.OtherFocusReason);
        return true;
    }
    // Tab is the established Apollo main-mode rail. The wide chassis keeps
    // all three panes visible; the cursor still belongs to exactly one pane.
    Shortcut{sequence:"Tab";context:Qt.WindowShortcut;enabled:root.browseKeyboardAvailable
        onActivated:root.cycleBrowsePane(1)}
    Shortcut{sequence:"Shift+Tab";context:Qt.WindowShortcut;enabled:root.browseKeyboardAvailable
        onActivated:root.cycleBrowsePane(-1)}
    function cycleBrowsePane(delta){
        if(!browseKeyboardAvailable)return false;
        keyboardPrimary=true;
        const panes=["places","explorer","details"];
        compactPane=panes[(panes.indexOf(compactPane)+delta+panes.length)%panes.length];
        if(compactPane==="places"){
            placeKeyboardIndex=Math.max(0,mediaPlaces.findIndex(p=>p.path===currentPath));
            placeList.positionViewAtIndex(placeKeyboardIndex,ListView.Contain);
        }
        return true;
    }
    function chooseKeyboardRow(index,delta=1){
        if(scanning||!rows.length)return false;
        index=Math.max(0,Math.min(rows.length-1,index));
        let row=rows[index];
        if(row?.isParent){
            const direction=delta<0?-1:1;
            let n=index;while(n>=0&&n<rows.length&&rows[n]?.isParent)n+=direction;
            if(n<0||n>=rows.length)return false;
            index=n;row=rows[n];
        }
        if(!selectRow(row))return false;
        files.positionViewAtIndex(index,GridView.Contain);
        return true;
    }
    function moveListingKey(dx,dy,page=false){
        if(!rows.length||scanning)return false;
        const index=rows.indexOf(selectedEntry);
        const columns=gridMode?Math.max(1,Math.round(files.width/Math.max(1,files.cellWidth))):1;
        const amount=page?Math.max(1,Math.floor(files.height/Math.max(1,files.cellHeight)))*columns:dy?columns:1;
        const delta=(dy||dx)*amount;
        return chooseKeyboardRow(index<0?0:index+delta,delta);
    }
    function handleBrowseKey(key,modifiers,repeat=false){
        if(!browseKeyboardAvailable)return false;
        const unmodified=modifiers===Qt.NoModifier, alt=modifiers===Qt.AltModifier,
            ctrl=modifiers===Qt.ControlModifier;
        // Explicit actions and navigation history fire once per physical key
        // press; holding arrows still traverses rows normally.
        if((alt&&(key===Qt.Key_Left||key===Qt.Key_Right||key===Qt.Key_Up))||(unmodified&&key===Qt.Key_Backspace)){
            if(!repeat){
                const delta=key===Qt.Key_Right?1:-1;
                if(alt&&key===Qt.Key_Up)go(parentLocation,0);
                else if(historyIndex+delta>=0&&historyIndex+delta<history.length)go(history[historyIndex+delta],delta);
            }
            keyboardPrimary=true;return true;
        }
        if(modifiers===Qt.ShiftModifier&&(key===Qt.Key_Left||key===Qt.Key_Right)){
            if(!repeat){compactPane="explorer";selectViewMode((viewMode+(key===Qt.Key_Right?1:2))%3);}
            keyboardPrimary=true;return true;
        }
        if((ctrl&&key===Qt.Key_F)&&filesView){
            if(!repeat){filterEditing=true;Qt.callLater(()=>listingFilter.forceActiveFocus());}
            return true;
        }
        if((unmodified&&key===Qt.Key_F5)||(ctrl&&key===Qt.Key_R)){
            if(!repeat&&!scanning)fileProvider.refreshBrowse();
            return true;
        }
        if(unmodified&&key===Qt.Key_F2){
            if(!repeat&&filesView&&!soulImagePicker&&canEditFolder&&selectedEntry
                    && (selectedEntry.kind==="f"||selectedEntry.kind==="d"))
                editRequested("rename",selectedEntry);
            return true;
        }
        if(modifiers===(Qt.ControlModifier|Qt.ShiftModifier)&&key===Qt.Key_N){
            if(!repeat&&filesView&&canEditFolder)editRequested("mkdir",null);
            return true;
        }
        if(ctrl&&key===Qt.Key_Space&&generalMultiple){if(!repeat&&selectedEntry)generalSelect(selectedEntry,Qt.ControlModifier);return true;}
        if(!unmodified)return false;
        if(key===Qt.Key_Escape&&soulImagePicker){if(!repeat)soulImageCanceled();return true;}
        const direction=Spatial.directionForKey(key), home=key===Qt.Key_Home, end=key===Qt.Key_End,
            page=key===Qt.Key_PageUp||key===Qt.Key_PageDown;
        const activate=key===Qt.Key_Return||key===Qt.Key_Enter;
        if(!direction&&!home&&!end&&!page&&!activate)return false;
        keyboardPrimary=true;
        if(compactPane==="details")return true; // read-only pane, no hidden action
        if(compactPane==="places"){
            const count=mediaPlaces.length;
            if(!count)return true;
            if(activate){
                const place=mediaPlaces[placeKeyboardIndex];
                if(!repeat&&place){
                    if(unifiedBrowser||!filesView)requestMediaPlace(place.path);
                    else if(place.path!==currentPath)go(place.path,0);
                    else compactPane="explorer";
                }
            }else{
                const step=direction?(direction[1]||direction[0]):key===Qt.Key_PageUp?-1:1;
                placeKeyboardIndex=home?0:end?count-1:Math.max(0,Math.min(count-1,placeKeyboardIndex+step));
                placeList.positionViewAtIndex(placeKeyboardIndex,ListView.Contain);
            }
            return true;
        }
        if(activate){
            if(!repeat&&!scanning){
                if(canOpenFolder)openFolder();
                else if(canOpenSelection)openSelection();
                else if(!selectedEntry)chooseKeyboardRow(0);
            }
        }else if(home||end)chooseKeyboardRow(home?0:rows.length-1,home?1:-1);
        else if(page)moveListingKey(0,key===Qt.Key_PageUp?-1:1,true);
        else moveListingKey(direction[0],direction[1]);
        return true;
    }
    function folderDetailText(row) {
        if (!measurementScope) return "FOLDER TOTAL UNAVAILABLE";
        const key=Sizes.key(row);
        if (folderMeter.manualActive && ((folderMeter.job && Sizes.key(folderMeter.job.item)===key)
                || folderMeter.queue.some(item=>Sizes.key(item)===key))) return "…";
        return fileRowSize(row,true);
    }
    function folderContentsText(row) {
        return folderCountsLabel(row);
    }
    function folderDescendantsText(row) {
        const hit=folderMeter.results[Sizes.key(row)];
        if(!hit||!["ready","partial"].includes(hit.state))return "";
        const prefix=hit.state==="partial"?"≥ ":"";
        return prefix+hit.files+" UNIQUE "+(hit.files===1?"FILE":"FILES")+" / "
            +prefix+hit.folders+" "+(hit.folders===1?"SUBFOLDER":"SUBFOLDERS");
    }
    function openSelection() {
        if (!canOpenSelection || scanning) return false;
        if(generalPicker){generalChosen(generalSelectedRows.slice());return true;}
        if(soulImagePicker){soulImageChosen(selectedEntry);return true;}
        if (!fileProvider.openEntry(selectedEntry)) {
            fileFeedback = "FILE COULD NOT BE OPENED"; return false;
        }
        fileFeedback = "OPEN REQUESTED";
        return true;
    }
    function squareDocumentCarrier(entry) {
        const extension=Formats.extension(entry?.name);
        return entry?.kind==="f" && (String(entry.mime??"").startsWith("text/")
            || ["application/json","application/xml","application/javascript","application/rtf"].includes(entry.mime)
            || ["txt","md","markdown","log","csv","tsv","rtf"].includes(extension));
    }
    function formatLabel(entry) {
        if(!entry)return "—";
        if(entry.isDir)return "FOLDER // CASSETTE";
        if(entry.kind==="l")return "SYMBOLIC LINK";
        if(entry.kind!=="f")return entry.mime||"SPECIAL FILE";
        // A filename extension identifies the existing file type; the exact
        // art/spindle rule identifies its passive representation, not a decoder.
        const type=Formats.extension(entry.name).toUpperCase()||entry.mime||"FILE";
        const format=Formats.supportedLocalMediaFormat(entry);
        const spindle=Formats.spindleKind(format);
        const carrier=Formats.artworkName(format)
            ? (spindle==="mini-cd"?"CD":spindle?spindle.toUpperCase():format==="aac"?"DATAPLAY":format==="opus"?"RECORD":"FILE CARRIER")
            : squareDocumentCarrier(entry)?"DOCUMENT":"FILE CARRIER";
        return type+" // "+carrier;
    }
    // Use the actual managed body, not screen size or requested window mode.
    readonly property bool compactLayout: width < 620 || height < 380
    readonly property bool narrowLayout: width < 420
    readonly property bool shortLayout: height < 300
    property string compactPane: "explorer"
    readonly property real typeScale: Math.max(1,Math.min(1.48,width/540,height/355))
    function readable(px) { return Math.round(px*typeScale); }
    readonly property real hardwareScale: (narrowLayout ? .40 : .47)*typeScale
    readonly property int toolSize: readable(narrowLayout ? 25 : 29)
    readonly property int toolHeight: readable(compactLayout ? 26 : 28)
    readonly property int rowIconSize: readable(22)
    readonly property int mediaIconSize: readable(compactLayout ? 29 : 34)
    readonly property int paneInset: compactLayout ? 4 : 6
    property var material: ({base:"#301C3A", edge:"#584363", highlight:"#907B9D", recess:"#0B0610"})
    property color screenColor: "#0B0410"
    property int outerBottomInset: 12
    readonly property int deckInset: compactLayout ? 4 : 6
    // Report actual allocated rail heights to the outer, edge-to-edge housing.
    readonly property real topDeckHeight: navigationDeck.y + navigationDeck.height
    readonly property real bottomDeckTop: actionDeck.y
    readonly property bool showPlaces: !compactLayout || compactPane === "places"
    readonly property bool showExplorer: !compactLayout || compactPane === "explorer"
    readonly property bool showDetails: !compactLayout || compactPane === "details"
    component Tool: ActionButton {
        implicitWidth: root.toolSize
        implicitHeight: root.toolHeight
        Layout.preferredWidth: implicitWidth
        Layout.preferredHeight: implicitHeight
        Layout.minimumWidth: implicitWidth
        Layout.maximumWidth: implicitWidth
        Layout.minimumHeight: implicitHeight
        Layout.maximumHeight: implicitHeight
        contentPadding: 2
        labelPixelSize: root.readable(16)
        acceptedButtons: Qt.LeftButton
        normalFace: true
        idleFillColor: root.material.base
        contentGlowEnabled: false
        softGlowEnabled: false
        wideGlowEnabled: false
        available: false
        Accessible.name: label
    }
    // The CRT cap still supplies the same input and artwork behavior.
    // Labeled keys give the full label its own measured face at actual size.
    component HardwareKey: Item {
        id: key
        property string label: ""
        property string accessibleLabel: label
        property color accentColor: Colors.cyan
        property bool available: false
        property bool selected: false
        property bool wide: false
        property bool cassetteGlyph: false
        property bool openKey: false
        property bool cancelKey: false
        property bool retryKey: false
        property string loadingPhase: "idle"
        property int engravingSize: 12
        property real engravingRotation: 0
        property real engravingCenterOffsetX: 0
        signal triggered()
        readonly property real keyScale: root.hardwareScale
        HoverHandler{id:retryHover;enabled:key.retryKey&&key.available}
        TextMetrics {
            id: labelMeasure
            text: key.label
            font.family: "GohuFont 11 Nerd Font Mono"
            font.pixelSize: root.readable(Math.max(12,key.engravingSize))
        }
        implicitWidth: Math.max(Math.ceil(84 * keyScale),
            wide && !cassetteGlyph ? Math.ceil(labelMeasure.advanceWidth + root.readable(16) + (openKey?Math.ceil(OpenPresentation.minimumArtWidth(Math.min(28,Math.max(0,Math.ceil(62*keyScale)-12)))):0)) : 0)
        implicitHeight: Math.ceil(62 * keyScale)
        Layout.preferredWidth: implicitWidth
        Layout.minimumWidth: implicitWidth
        Layout.maximumWidth: wide ? Infinity : implicitWidth
        Layout.preferredHeight: implicitHeight
        Layout.minimumHeight: implicitHeight
        Layout.maximumHeight: implicitHeight
        DeckButton {
            objectName: key.objectName + "PlasticFace"
            anchors.centerIn: parent
            uiScale: key.keyScale
            width: key.width
            height: key.height
            alternateFace: key.wide ? widerKey : null
            available: key.available
            opacity: key.available ? 1 : 0.78
            accessibleLabel: key.accessibleLabel
            plastic: key.selected ? "#59405F" : root.material.base
            plasticEdge: key.cancelKey ? Colors.red : key.selected || (key.openKey && pressed) ? Colors.magenta : key.openKey ? Colors.orange : root.material.edge
            plasticHighlight: root.material.highlight
            artwork: [
                GohuText {
                    visible: !key.wide && !key.cancelKey && !key.retryKey
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: key.engravingCenterOffsetX
                    anchors.verticalCenterOffset: -1
                    rotation: key.engravingRotation
                    text: key.label
                    color: root.material.recess
                    font.pixelSize: 29
                },
                GohuText {
                    objectName: key.objectName + "PlasticInk"
                    visible: !key.wide && !key.cancelKey && !key.retryKey
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: key.engravingCenterOffsetX
                    rotation: key.engravingRotation
                    text: key.label
                    color: key.selected ? Colors.yellow : key.accentColor
                    opacity: key.available ? 0.94 : 0.68
                    font.pixelSize: 29
                },
                Loader {
                    anchors.fill:parent
                    active:key.retryKey
                    opacity:key.available || key.loadingPhase==="running" ? .94 : .68
                    sourceComponent:Item {
                        id: loadingCap
                        objectName:key.objectName+"RetryArtwork"
                        readonly property bool compactIconOnly:true
                        readonly property Item artworkItem: glyph
                        readonly property color ink:engravedButton.pressed?Colors.magenta:retryHover.hovered?Colors.orange:key.accentColor
                        readonly property bool glowEnabled:key.available&&!engravedButton.pressed
                        readonly property bool showToolTip:key.available&&retryHover.hovered&&!engravedButton.pressed
                        readonly property string tooltipText:key.accessibleLabel
                        Controls.ToolTip.visible:showToolTip&&visible
                        Controls.ToolTip.delay:500
                        Controls.ToolTip.text:tooltipText
                        LoadingOuroboros {
                            id:glyph
                            objectName:key.objectName+"LoadingArtwork"
                            anchors.centerIn:parent
                            width:Math.max(0,Math.min(parent.width-4,parent.height-4,24))
                            height:width
                            phase:key.loadingPhase
                            ink:loadingCap.ink
                            failureInk:engravedButton.pressed||retryHover.hovered ? loadingCap.ink : Colors.red
                        }
                        ArtworkHashGlow {
                            anchors.fill:glyph
                            safeSource:glyph
                            requestedVisible:loadingCap.visible&&loadingCap.glowEnabled
                            stateOpacity:requestedVisible?1:0
                            z:-1
                        }
                    }
                }
            ]
            onTriggered: key.triggered()
            id: engravedButton
        }
        Component {
            id: widerKey
            Rectangle {
                anchors.fill: parent
                color: root.material.recess
                border.color: root.material.edge
                Rectangle {
                    x: 2
                    y: engravedButton.pressed ? 3 : 1
                    width: Math.max(0,parent.width-4)
                    height: Math.max(0,parent.height-4)
                    radius: 2
                    color: engravedButton.plastic
                    border.color: engravedButton.plasticEdge
                    Rectangle {
                        x: 3; y: 2; width: Math.max(0,parent.width-6); height: 1
                        color: root.material.highlight; opacity: .6
                    }
                    Loader {
                        active: key.cassetteGlyph
                        anchors.centerIn: parent
                        width: Math.min(parent.width-8,root.readable(28))
                        height: Math.min(parent.height-6,root.readable(21))
                        opacity: key.available ? 1 : .70
                        sourceComponent: MediaCassetteIcon {
                            cassettePalette: "apollo"
                            detailed: false
                            Accessible.ignored: true
                        }
                    }
                    Loader {
                        active:key.openKey
                        anchors.fill:parent;anchors.margins:4
                        opacity:key.available?1:.70
                        sourceComponent:OpenActionContent {
                            caption:key.label;captionPixelSize:labelMeasure.font.pixelSize
                            compactIconOnly:true
                            captionColor:key.selected?Colors.yellow:Colors.orange
                            artworkHovered:key.available&&engravedButton.hovered;artworkPressed:key.available&&engravedButton.pressed;artworkSelected:key.available&&key.selected
                            illuminate:key.available&&!engravedButton.pressed&&!key.selected
                        }
                    }
                    Loader {
                        active:key.cancelKey
                        anchors.fill:parent;anchors.margins:3
                        sourceComponent:CancelActionContent {
                            caption:key.label;captionPixelSize:labelMeasure.font.pixelSize
                            ink:engravedButton.pressed?Colors.black:Colors.white
                            glowEnabled:key.available&&!engravedButton.pressed
                        }
                    }
                    CredenzaEngravedText {
                        visible: !key.cassetteGlyph && !key.openKey && !key.cancelKey
                        anchors.fill: parent
                        anchors.leftMargin: 4
                        anchors.rightMargin: 4
                        text: key.label
                        ink: key.selected ? Colors.yellow : key.accentColor
                        recess: root.material.recess
                        highlight: root.material.highlight
                        opacity: key.available ? .97 : .78
                        alignment: Text.AlignHCenter
                        pixelSize: labelMeasure.font.pixelSize
                    }
                }
            }
        }
    }
    component EngravedStatus: Item {
        id: legend
        property string text: ""
        property int alignment: Text.AlignRight
        property string loadingPhase: "idle"
        property real loadingProgress: -1
        readonly property bool showLoading: loadingPhase !== "idle" && width >= 16
        readonly property real loadingInset: showLoading ? Math.min(height,20)+3 : 0
        readonly property int fittedPixelSize: largerLegend.advanceWidth <= width-loadingInset ? root.readable(13) : root.readable(11)
        readonly property bool fittedBold: compactLegend.advanceWidth <= width-loadingInset
        implicitHeight: root.readable(17)
        Layout.minimumWidth: 0
        TextMetrics {
            id: largerLegend
            text: legend.text
            font.family: "GohuFont 11 Nerd Font Mono"
            font.pixelSize: root.readable(13)
            font.bold: true
        }
        TextMetrics {
            id: compactLegend
            text: legend.text
            font.family: largerLegend.font.family
            font.pixelSize: root.readable(11)
            font.bold: true
        }
        Loader {
            anchors.left:parent.left
            anchors.verticalCenter:parent.verticalCenter
            width:Math.min(parent.height,20)
            height:width
            active:legend.showLoading
            visible:active
            sourceComponent:LoadingOuroboros {
                objectName:legend.objectName+"Loading"
                phase:legend.loadingPhase
                progress:legend.loadingProgress
                ink:Colors.yellow
            }
        }
        // No illuminated ink: the offset material lip shapes the recess.
        GohuText {
            anchors.fill: parent
            anchors.leftMargin: legend.loadingInset
            anchors.topMargin: 1
            text: legend.text
            textFormat: Text.PlainText
            color: root.material.highlight
            opacity: 0.70
            font.pixelSize: legend.fittedPixelSize
            font.bold: legend.fittedBold
            horizontalAlignment: legend.alignment
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        GohuText {
            anchors.fill: parent
            anchors.leftMargin: legend.loadingInset
            text: legend.text
            textFormat: Text.PlainText
            color: root.material.recess
            font.pixelSize: legend.fittedPixelSize
            font.bold: legend.fittedBold
            horizontalAlignment: legend.alignment
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
    }
    component Heading: GohuText {
        color: Colors.magenta
        font.pixelSize: root.readable(13)
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: root.compactLayout ? 4 : 6

        Item {
            id: navigationDeck
            Layout.fillWidth: true
            Layout.preferredHeight: navigationColumn.implicitHeight + 2 * root.deckInset
            ColumnLayout {
                id: navigationColumn
                anchors.fill: parent
                anchors.margins: root.deckInset
                spacing: 4
                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.compactLayout ? 3 : 5
                    // The same molded key as Forward, with canonical dagger
                    // ink engraved on the plastic instead of a glass overlay.
                    HardwareKey {
                        objectName: "shelfBack"
                        label: DaggerGlyph.cross
                        engravingRotation: 90
                        engravingCenterOffsetX: 3
                        accentColor: Colors.red
                        accessibleLabel: "Back to previous location"
                        available: root.historyIndex > 0 && root.canNavigate(root.history[root.historyIndex-1])
                        onTriggered: root.go(root.history[root.historyIndex-1],-1)
                    }
                    HardwareKey { label: "→"; accentColor: Colors.green; accessibleLabel: "Forward to next location"
                        objectName: "shelfForward"
                        available: root.historyIndex >= 0 && root.historyIndex+1 < root.history.length
                            && root.canNavigate(root.history[root.historyIndex+1])
                        onTriggered: root.go(root.history[root.historyIndex+1],1) }
                    HardwareKey { label: "↑"; accentColor: Colors.yellow; accessibleLabel: "Parent folder"
                        objectName: "shelfParent"
                        available: root.canNavigate(root.parentLocation)
                        onTriggered: root.go(root.parentLocation,0) }
                    HardwareKey { visible:!root.unifiedBrowser;objectName: "shelfSwitchView"; label: root.filesView ? "MEDIA" : "FILES"; wide: true
                        accentColor: Colors.magenta
                        accessibleLabel: root.filesView ? "Switch to Credenza Media" : "Switch to Credenza Files"
                        onTriggered: root.viewRequested()
                        available: true }
                    Rectangle {
                        Layout.fillWidth:true
                        Layout.minimumWidth:0
                        Layout.preferredHeight:Math.ceil(62*root.hardwareScale)
                        color: root.screenColor
                        border.color: root.filterEditing ? Colors.cyan : root.material.edge
                        GohuText {
                            anchors.fill:parent; anchors.leftMargin:root.filesView?30:5; anchors.rightMargin:5
                            visible:!listingFilter.text && !root.filterEditing
                            text:root.filesView?"SEARCH THIS FOLDER":root.currentPath
                            color:Colors.magenta
                            font.pixelSize: root.readable(12)
                            verticalAlignment:Text.AlignVCenter
                            elide:Text.ElideRight
                        }
                        Image {objectName:"credenzaLocalSearchIcon";anchors.left:parent.left;anchors.leftMargin:6;anchors.verticalCenter:parent.verticalCenter;width:18;height:18;source:"../assets/icons/local-search-microscope.svg";fillMode:Image.PreserveAspectFit;visible:root.filesView}
                        PromptCompactInput {
                            id:listingFilter
                            objectName:"shelfFilesFilter"
                            visible:root.filesView
                            anchors.fill:parent; anchors.leftMargin:30; anchors.rightMargin:5
                            text:root.fileFilter
                            enabled:root.filesView&&root.filterEditing
                            maximumLength:128
                            color:Colors.white
                            clip:true
                            selectByMouse:true
                            font.pixelSize: root.readable(12)
                            font.family:"GohuFont 11 Nerd Font Mono"
                            verticalAlignment:TextInput.AlignVCenter
                            onTextEdited:root.fileFilter=text
                            onAccepted:{root.closeFilter();root.resumeBrowseFocus()}
                            captureEscape:true
                            onEscapeRequested:{root.closeFilter();root.resumeBrowseFocus()}
                            accessibleName:"Search filenames in this folder"
                        }
                        MouseArea {
                            anchors.fill:parent
                            enabled:root.filesView&&!root.filterEditing
                            onClicked:{
                                root.filterEditing=true;
                                Qt.callLater(()=>listingFilter.forceActiveFocus());
                            }
                        }
                    }
                    HardwareKey {
                        visible:root.filesView&&!!root.fileFilter
                        objectName:"credenzaSearchClear";label:"×"; accentColor:Colors.cyan; available:true
                        accessibleLabel:"Clear the current folder filter"
                        onTriggered:root.fileFilter=""
                    }
                    HardwareKey { label: "RESCAN"; accentColor: Colors.cyan
                        retryKey: true
                        // Existing readback, not a simulated progress clock. A
                        // stale browse receipt cannot complete another location.
                        loadingPhase: root.scanning ? "running"
                            : root.fileProvider.scanError && root.fileProvider.scanActiveDir===root.currentPath ? "failure"
                            : !root.fileProvider.scanError && !!root.currentPath
                                && root.fileProvider.browseRowsDirectory===root.currentPath ? "success" : "idle"
                        accessibleLabel: root.fileProvider.scanError ? "Retry reading current location" : "Refresh current location"
                        objectName: "shelfRefresh"
                        available: !root.scanning
                        onTriggered: root.fileProvider.refreshBrowse() }
                }

                RowLayout {
                    visible: root.filesView
                    Layout.fillWidth: true
                    spacing: 4
                    HardwareKey {
                        objectName:"shelfFilesSort"
                        label:["NAME","SIZE ↓","SIZE ↑"][root.fileSort]
                        wide:true; available:true; accentColor:Colors.cyan
                        accessibleLabel:["Sorted by name. Sort largest first", "Sorted largest first. Sort smallest first",
                            "Sorted smallest first. Sort by name"][root.fileSort]
                        onTriggered:root.fileSort=(root.fileSort+1)%3
                    }
                }
                RowLayout {
                    visible:root.filesView
                    Layout.fillWidth:true
                    spacing:4
                    HardwareKey {
                        objectName:"shelfMeasureFolders"
                        label:folderMeter.manualActive ? "CANCEL" : "MEASURE FOLDERS"
                        cancelKey:folderMeter.manualActive
                        engravingSize:10
                        wide:true; accentColor:Colors.yellow
                        available:folderMeter.manualActive || ((folderMeter.ready||folderMeter.contentsActive) && root.measureRows.length>0)
                        accessibleLabel:folderMeter.manualActive ? "Cancel folder measurements" : "Measure folders in this listing"
                        onTriggered:if(folderMeter.manualActive) folderMeter.abandon("MEASUREMENT CANCELED");
                            else root.measureRowsNow(true);
                    }
                    HardwareKey {
                        objectName:"shelfMeasureSelected"
                        visible:root.cassetteFolderSelected && !folderMeter.manualActive
                        label:"MEASURE ONE"; wide:true; accentColor:Colors.cyan
                        available:!!root.measurementScope && (folderMeter.ready||folderMeter.contentsActive) && !!Sizes.destination(root.selectedEntry,root.currentPath)
                        accessibleLabel:"Measure the selected folder"
                        onTriggered:root.measureRowsNow(false)
                    }
                    EngravedStatus {
                        objectName:"credenzaMeasurementStatus"
                        Layout.fillWidth:true
                        alignment:Text.AlignLeft
                        loadingPhase:folderMeter.manualPresentationPhase
                        loadingProgress:folderMeter.manualPresentationProgress
                        text:folderMeter.notice || (root.fileFilter ? root.rows.length+" MATCHES" : "")
                    }
                }

                // Compact mode exposes every pane without squeezing three columns.
                RowLayout {
                    visible: root.compactLayout
                    Layout.fillWidth: true
                    spacing: 4
                    Repeater {
                        model: [{key:"places", label:"PLACES"}, {key:"explorer", label:root.filesView ? "FILES" : "MEDIA"}, {key:"details", label:"DETAILS"}]
                        delegate: HardwareKey {
                            required property var modelData
                            objectName: "shelfPane_" + modelData.key
                            label: modelData.label
                            wide: true
                            accentColor: modelData.key === "details" ? Colors.magenta : Colors.cyan
                            available: true
                            selected: root.compactPane === modelData.key
                            onTriggered: {root.compactPane = modelData.key;root.resumeBrowseFocus(true)}
                        }
                    }
                    Item { Layout.fillWidth: true; Layout.minimumWidth: 0 }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 0
            spacing: root.compactLayout ? 4 : 6

            SectionFrame {
                id: places
                visible: root.showPlaces
                Layout.fillWidth: root.compactLayout
                Layout.preferredWidth: root.compactLayout ? 1 : Math.min(180, Math.max(96, root.width * 0.23))
                Layout.minimumWidth: 0
                Layout.fillHeight: true
                Layout.minimumHeight: 0
                borderColor:root.keyboardPrimary&&root.activeFocus&&root.compactPane==="places"?Colors.orange:Colors.cyan
                borderWidth: 1
                fillColor: root.screenColor
                inset: root.paneInset
                clipContent: true
                ColumnLayout {
                    anchors.fill: parent
                    spacing: 4
                    Heading { Layout.fillWidth: true; text: "PLACES //" }
                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Colors.cyan }
                    ListView {
                        id: placeList
                        keyNavigationEnabled:false
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 0
                        clip: true
                        model: root.mediaPlaces
                        delegate: Item {
                            required property var modelData
                            required property int index
                            width: placeList.width
                            height: root.readable(root.compactLayout ? 23 : 26)
                            ActionButton {
                                objectName: "shelfPlace_" + modelData.name
                                anchors.fill: parent
                                label: modelData.name
                                labelPixelSize: root.readable(12)
                                selected: modelData.path === (root.pendingMediaPlace || root.currentPath)
                                keyboardSelected:root.keyboardPrimary&&root.activeFocus&&root.compactPane==="places"&&index===root.placeKeyboardIndex
                                available: root.unifiedBrowser||!root.filesView ? root.canRequestMediaPlace(modelData.path) : !root.scanning
                                acceptedButtons: Qt.LeftButton
                                onLeftClicked: {
                                    root.resumeBrowseFocus(true);
                                    if (!root.filesView||root.unifiedBrowser) root.requestMediaPlace(modelData.path);
                                    else if (modelData.path !== root.currentPath) root.go(modelData.path,0);
                                    else root.compactPane = "explorer";
                                }
                            }
                        }
                    }
                }
            }

            SectionFrame {
                id: explorer
                visible: root.showExplorer
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.fillHeight: true
                Layout.minimumHeight: 0
                borderColor:root.keyboardPrimary&&root.activeFocus&&root.compactPane==="explorer"?Colors.orange:Colors.blue
                borderWidth: 1
                fillColor: root.screenColor
                inset: root.paneInset
                clipContent: true

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 5
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Heading { Layout.fillWidth: true; Layout.minimumWidth: 0; text: root.filesView ? "FILES //" : "MEDIA //" }
                        Tool {
                            idleFillColor: root.screenColor
                            label: "\uf03a"; accentColor: Colors.yellow
                            available: true
                            objectName:"shelfViewList"
                            selected: root.viewMode===0
                            Accessible.name: "List view"
                            onLeftClicked: root.selectViewMode(0)
                        }
                        Tool {
                            idleFillColor: root.screenColor
                            label: "\uf00a"; accentColor: Colors.cyan
                            available: true
                            objectName:"shelfViewGrid"
                            selected: root.viewMode===1
                            Accessible.name: "Grid view"
                            onLeftClicked: root.selectViewMode(1)
                        }
                        Tool {
                            objectName:"shelfViewGallery"
                            idleFillColor:root.screenColor
                            label:"◉";accentColor:Colors.magenta
                            available:true
                            selected:root.viewMode===2
                            Accessible.name:"Carrier gallery // filename and metadata printed on media"
                            onLeftClicked:root.selectViewMode(2)
                        }
                    }
                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Colors.cyan }
                    GohuText {
                        visible:root.compactLayout
                        Layout.preferredHeight:Math.ceil(font.pixelSize*1.4)
                        Layout.fillWidth:true
                        Layout.minimumWidth:0
                        text:root.canOpenFolder ? "FOLDER / "+root.selectedEntry?.name+" / "
                            +(root.selectedEntry?.permissions || (root.selectedEntry ? "X//X" : "X//X"))+" / "+root.folderDetailText(root.selectedEntry) : ""
                        textFormat:Text.PlainText
                        font.pixelSize: root.readable(11)
                        color:Colors.cyan
                        elide:Text.ElideRight
                    }
                    Item {
                        id: listingViewport
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 0
                        Layout.minimumWidth: 0
                        GridView {
                            id: files
                            keyNavigationEnabled:false
                            objectName: root.filesView ? "shelfOrdinaryEntries" : "shelfMediaEntries"
                            anchors.fill: parent
                            anchors.rightMargin: listingRail.reservedExtent
                            clip: true
                            flickableDirection: Flickable.VerticalFlick
                            boundsBehavior: Flickable.StopAtBounds
                            model: root.rows
                            // Preserve at least two columns whenever two ordinary
                            // gallery squares fit. Cassette paint then fits the
                            // actual allocated width without cropping.
                            readonly property int galleryColumnCount:Math.max(
                                width>=2*(root.galleryIconSize+12)?2:1,
                                Math.floor(width/root.galleryCellMinWidth))
                            cellWidth: root.gridMode ? width / (root.galleryMode ? galleryColumnCount
                                : Math.max(1,Math.floor(width/root.readable(root.compactLayout ? 86 : 96)))) : width
                            cellHeight: root.galleryMode && root.gridMode ? Math.max(0,Math.min(root.galleryIconSize,cellWidth-10))+12
                                : root.gridMode ? root.mediaIconSize+root.readable(60)
                                : Math.max(root.rowIconSize+6,root.toolHeight)
                            highlightFollowsCurrentItem: false
                            onDragStarted: root.folderClick=null
                            onFlickStarted: root.folderClick=null
                            onMovementEnded: if(root.automaticFolderCountReady)mediaMeasureDebounce.restart()
                            onContentYChanged: if(root.automaticFolderCountReady)mediaMeasureDebounce.restart()
                            onCellHeightChanged:if(root.automaticFolderCountReady)mediaMeasureDebounce.restart()
                            onCellWidthChanged:if(root.automaticFolderCountReady)mediaMeasureDebounce.restart()
                            interactive: true
                            delegate: ActionButton {
                                id: entryButton
                                required property int index
                                required property var modelData
                                width: Math.max(0, files.cellWidth - 3)
                                height: files.cellHeight - 3
                                normalFace: true
                                objectName: (root.filesView ? "shelfFile_" : "shelfMedia_") + index
                                accentColor: Colors.cyan
                                idleFillColor: root.galleryMode ? "transparent" : root.screenColor
                                hoverFillColor: root.galleryMode ? "transparent" : Colors.yellow
                                selectedFillColor: root.galleryMode ? "transparent" : Colors.yellow
                                pressedFillColor: root.galleryMode ? "transparent" : Colors.magenta
                                idleBorderWidth: root.galleryMode ? 0 : 1
                                hoverBorderWidth: root.galleryMode ? 0 : 1
                                selectedBorderWidth: root.galleryMode ? 0 : 1
                                pressedBorderWidth: root.galleryMode ? 0 : 1
                                keyboardSelectedBorderWidth: root.galleryMode ? 0 : 2
                                perimeterGlowEnabled: !root.galleryMode
                                // The physical carrier is the complete visible tile.
                                // A selected carrier is raised/full intensity, not put in a generic frame.
                                readonly property real galleryScale: selected ? 1 : hovered ? .98 : .94
                                readonly property real galleryOpacity: selected || hovered ? 1 : .94
                                function currentRow() {
                                    return root.listedRow(index,modelData.path,modelData.kind);
                                }
                                selected: root.generalMultiple&&currentRow()?.kind==="f"?root.generalSelectedRows.includes(currentRow()):!!root.selectedEntry && root.selectedEntry === currentRow()
                                contentGlowEnabled: false
                                softGlowEnabled: false
                                wideGlowEnabled: false
                                acceptedButtons: root.filesView ? Qt.LeftButton | Qt.RightButton : Qt.LeftButton
                                leftDoubleClickEnabled: modelData.kind==="d" && modelData.isDir && !modelData.isParent
                                onRightClicked: {root.resumeBrowseFocus(true);root.compactPane="explorer";root.selectRow(currentRow())}
                                Accessible.name: (modelData.isDir ? "Select folder. Double-click to open: "
                                    : root.filesView ? "Inspect file " : "Inspect media ") + modelData.name
                                onLeftClicked: event=>{root.resumeBrowseFocus(true);root.compactPane="explorer";root.selectRow(currentRow(),true,event?.modifiers??Qt.NoModifier)}
                                onLeftDoubleClicked: root.openFolder(currentRow(),true)
                                // The ActionButton owns its MouseArea's wheel event:
                                // forward it rather than swallowing a wheel over a tile.
                                onWheel: event => { root.folderClick=null; listingRail.handleWheel(event); }
                                readonly property bool mediaFolderCassette: (root.mediaContext || root.galleryMode)
                                    && modelData.kind==="d" && modelData.isDir && (!modelData.isParent || root.galleryMode)
                                LocalFileMediaArtwork {
                                    id: mediaFace
                                    objectName:"shelfEntryCarrier_"+entryButton.index
                                    x: root.gridMode ? (parent.width-width)/2 : 5
                                    y: root.galleryMode&&root.gridMode ? (parent.height-height)/2 : root.gridMode ? 6 : (parent.height-height)/2
                                    width: root.galleryMode&&root.gridMode ? Math.max(0,Math.min(root.galleryIconSize,parent.width-8))
                                        : root.gridMode ? root.mediaIconSize : root.rowIconSize
                                    height: width
                                    scale:root.galleryMode ? entryButton.galleryScale : 1
                                    opacity:root.galleryMode ? entryButton.galleryOpacity : 1
                                    galleryPrintEnabled:root.galleryMode&&root.gridMode
                                    fileRecord: entryButton.mediaFolderCassette ? null : modelData
                                }
                                Loader {
                                    x:mediaFace.x+(mediaFace.width-width)/2; y:mediaFace.y
                                    // Reserve the real molded shell aspect, not a square tile
                                    // with an oversized loader spilling into adjacent rows.
                                    width:root.galleryMode ? Math.max(0,Math.min(parent.width-8,mediaFace.height*root.galleryCassetteAspect)) : mediaFace.width
                                    height:mediaFace.height
                                    scale:root.galleryMode ? entryButton.galleryScale : 1
                                    opacity:root.galleryMode ? entryButton.galleryOpacity : 1
                                    active:entryButton.mediaFolderCassette
                                    sourceComponent:root.galleryMode ? galleryCassetteFace : folderCassetteIcon
                                    Component {
                                        id:folderCassetteIcon
                                        MediaCassetteIcon {
                                            cassettePalette:"apollo"
                                            Accessible.ignored:true
                                        }
                                    }
                                    Component {
                                        id:galleryCassetteFace
                                        Item {
                                            // Use the same molded front and layered hardware as
                                            // a physically ejected cassette, without issuing media.
                                            MediaCassetteArtwork {
                                                id:physicalFace
                                                objectName:"shelfGalleryPhysicalCassette"
                                                frontOn:true
                                                readonly property real paintScale:Math.max(0,Math.min(
                                                    Math.max(0,parent.width-4)/frontPaintBounds.width,
                                                    Math.max(0,parent.height-4)/frontPaintBounds.height))
                                                width:implicitWidth*paintScale
                                                height:implicitHeight*paintScale
                                                x:(parent.width-frontPaintBounds.width*paintScale)/2-frontPaintBounds.x*paintScale
                                                y:(parent.height-frontPaintBounds.height*paintScale)/2-frontPaintBounds.y*paintScale
                                                filesystemCarrier:true
                                                filesystemParent:CassettePhysical.parentFolderName(entryButton.currentRow()?.path??"")
                                                filesystemSize:root.cassetteSizeLabel(entryButton.currentRow())
                                                trackTitle:modelData.name
                                                artist:root.folderCountsLabel(entryButton.currentRow())
                                                Accessible.ignored:true
                                            }
                                        }
                                    }
                                }
                                Loader {
                                    x:mediaFace.x;y:mediaFace.y;width:mediaFace.width;height:mediaFace.height
                                    active:root.galleryMode&&!entryButton.mediaFolderCassette&&!mediaFace.artworkReady
                                    scale:entryButton.galleryScale;opacity:entryButton.galleryOpacity
                                    sourceComponent:PassiveFileCarrierFace {
                                        fileName:modelData.name
                                        extension:Formats.extension(modelData.name)
                                        squareDocument:root.squareDocumentCarrier(modelData)
                                        photoPrintEnabled:!!Photo.receipt(entryButton.currentRow(),root.currentPath)
                                        photo:galleryPhotos.preview(entryButton.currentRow())
                                        Accessible.ignored:true
                                    }
                                }
                                GohuText {
                                    visible: !root.galleryMode && !entryButton.mediaFolderCassette
                                        && (root.filesView || modelData.isDir || root.galleryMode) && !mediaFace.artworkReady
                                    x: root.gridMode ? 0 : 5
                                    y: root.gridMode ? 5 : 0
                                    width: root.gridMode ? parent.width : root.rowIconSize
                                    height: root.galleryMode&&root.gridMode ? Math.max(0,parent.height-root.readable(modelData.isDir?42:29))
                                        : root.gridMode ? root.mediaIconSize : parent.height
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: modelData.isDir ? "\uf07b" : modelData.kind === "l" ? "↗" : "\uf15b"
                                    color: entryButton.selected ? Colors.black : modelData.isDir ? Colors.orange : Colors.cyan
                                    font.pixelSize: root.readable(root.galleryMode&&root.gridMode ? 34 : root.gridMode ? 23 : 15)
                                }
                                GohuText {
                                    objectName:"shelfEntryExternalName_"+entryButton.index
                                    visible:!root.galleryMode
                                    x: root.gridMode ? 3 : root.rowIconSize+10
                                    y: root.galleryMode&&root.gridMode ? Math.max(0,parent.height-height-4-(folderTileTotal.visible?folderTileTotal.height:0))
                                        : root.gridMode ? root.mediaIconSize+7 : 0
                                    width: Math.max(0, parent.width - x - 3 - (sizeLabel.visible ? sizeLabel.width+4 : 0))
                                    height: root.gridMode ? root.readable(folderTileTotal.visible?18:21) : parent.height
                                    text: modelData.name
                                    textFormat: Text.PlainText
                                    color: entryButton.selected ? Colors.black : Colors.white
                                    font.pixelSize: root.readable(12)
                                    elide: Text.ElideRight
                                    horizontalAlignment: root.gridMode ? Text.AlignHCenter : Text.AlignLeft
                                    verticalAlignment: Text.AlignVCenter
                                }
                                GohuText {
                                    id:folderTileTotal
                                    objectName:"shelfGridFolderTotal_"+entryButton.index
                                    visible:root.gridMode&&!root.galleryMode&&modelData.isDir&&!modelData.isParent
                                    x:3;y:parent.height-height-root.readable(13)-3;width:Math.max(0,parent.width-6);height:root.readable(14)
                                    text:root.fileRowSize(entryButton.currentRow())
                                    textFormat:Text.PlainText
                                    color:entryButton.selected?Colors.black:Colors.cyan
                                    font.pixelSize:root.readable(10);elide:Text.ElideRight
                                    horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter
                                }
                                GohuText {
                                    id:sizeLabel
                                    objectName:"shelfRowFolderTotal_"+index
                                    visible:!root.gridMode && parent.width>=118 && (root.filesView||modelData.isDir)
                                    x:parent.width-width-5; y:0
                                    width:Math.min(root.readable(modelData.isDir?104:88),parent.width*.43)
                                    height:modelData.isDir?parent.height/2:parent.height
                                    text:root.fileRowSize(entryButton.currentRow())
                                    textFormat:Text.PlainText
                                    color:entryButton.selected ? Colors.black : Colors.cyan
                                    font.pixelSize: root.readable(11)
                                    horizontalAlignment:Text.AlignRight
                                    verticalAlignment:Text.AlignVCenter
                                    elide:Text.ElideRight
                                }
                                GohuText {
                                    objectName:"shelfFolderCount_"+index
                                    visible:!root.galleryMode&&modelData.isDir&&!modelData.isParent
                                        && (root.gridMode||sizeLabel.visible)
                                    x:root.gridMode?3:sizeLabel.x
                                    y:root.gridMode?parent.height-height-3:parent.height/2
                                    width:root.gridMode?Math.max(0,parent.width-6):sizeLabel.width
                                    height:root.gridMode?root.readable(13):parent.height/2
                                    text:root.folderCountsLabel(entryButton.currentRow(),width<root.readable(94))
                                    Accessible.name:root.folderCountsLabel(entryButton.currentRow())
                                    textFormat:Text.PlainText
                                    color:entryButton.selected?Colors.black:Colors.orange
                                    font.pixelSize:root.readable(10);elide:Text.ElideRight
                                    horizontalAlignment:root.gridMode?Text.AlignHCenter:Text.AlignRight
                                    verticalAlignment:Text.AlignVCenter
                                }
                            }
                        }
                        NeonScrollBar {
                            id: listingRail
                            objectName: "shelfListingScrollBar"
                            flickable: files
                            mountingParent: listingViewport
                            geometryHost: listingViewport
                            accountForContentOrigin: true
                            handleStyle: "star"
                            starSceneGraphRenderer: true
                            keyboardEnabled: false
                            visible: files.visible && scrollable && height >= starHandleSize
                        }
                    }
                }
            }

            SectionFrame {
                id: details
                visible: root.showDetails
                Layout.fillWidth: root.compactLayout
                Layout.preferredWidth: root.compactLayout ? 1 : Math.min(220, Math.max(100, root.width * 0.25))
                Layout.minimumWidth: 0
                Layout.fillHeight: true
                Layout.minimumHeight: 0
                borderColor:root.keyboardPrimary&&root.activeFocus&&root.compactPane==="details"?Colors.orange:Colors.magenta
                borderWidth: 1
                fillColor: root.screenColor
                inset: root.paneInset
                clipContent: true
                Flickable {
                    id: detailScroll
                    anchors.fill: parent
                    clip: true
                    contentWidth: width
                    contentHeight: detailColumn.implicitHeight
                    flickableDirection: Flickable.VerticalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    ColumnLayout {
                        id: detailColumn
                        width: detailScroll.width
                        spacing: root.compactLayout ? 3 : 5
                        Heading { Layout.fillWidth: true; text: "DETAILS //" }
                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Colors.cyan }
                        Item {
                            visible: !root.shortLayout && !!root.selectedEntry
                            Layout.fillWidth: true
                            Layout.preferredHeight: root.readable(root.compactLayout ? 38 : 52)
                            LocalFileMediaArtwork {
                                anchors.centerIn: parent
                                height: parent.height
                                width: height
                                fileRecord: root.selectedEntry
                            }
                        }
                        GohuText {
                            Layout.fillWidth: true
                            text: root.selectedEntry ? root.selectedEntry.name : root.filesView ? "Select a file" : "Select media"
                            textFormat: Text.PlainText
                            color: Colors.white
                            font.pixelSize: root.readable(12)
                            wrapMode: Text.WrapAnywhere
                        }
                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Colors.cyan }
                        Repeater {
                            model: [{label:root.filesView ? "TYPE" : "FORMAT", value:root.formatLabel(root.selectedEntry)},
                                    {label:root.selectedEntry?.isDir ? "ON DISK" : "SIZE",
                                     value:root.selectedEntry?.isDir ? root.folderDetailText(root.selectedEntry)
                                     : root.filesView ? root.fileRowSize(root.selectedEntry,true)
                                     : root.selectedEntry ? root.fileProvider.humanBytes(root.selectedEntry.sizeBytes) : "—"},
                                    {label:"MODIFIED", value:root.selectedEntry ? root.fileProvider.modifiedText(root.selectedEntry) : "—"}]
                                .concat(root.selectedEntry?.isDir ? [{label:"CONTENTS",value:root.folderContentsText(root.selectedEntry)}] : [])
                                .concat(root.selectedEntry?.isDir&&root.folderDescendantsText(root.selectedEntry) ? [{label:"RECURSIVE CONTENTS",value:root.folderDescendantsText(root.selectedEntry)}] : [])
                                .concat(root.filesView || root.selectedEntry?.isDir ? [{label:root.selectedEntry?.isDir ? "FOLDER MODE" : "PERMISSIONS",
                                    value:root.selectedEntry?.permissions || (root.selectedEntry ? "X//X" : "X//X")}] : [])
                            delegate: ColumnLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 2
                                GohuText { Layout.fillWidth: true; text: modelData.label; color: Colors.orange; font.pixelSize: root.readable(11); elide: Text.ElideRight }
                                GohuText { objectName:modelData.label==="TYPE"||modelData.label==="FORMAT"?"shelfEntryTypeValue":modelData.label==="ON DISK"?"shelfFolderDetailValue":modelData.label==="CONTENTS"?"shelfFolderContentsValue":modelData.label==="RECURSIVE CONTENTS"?"shelfFolderDescendantsValue":""; Layout.fillWidth: true; text: modelData.value; color: Colors.white; font.pixelSize: root.readable(12); wrapMode: Text.WrapAnywhere }
                            }
                        }
                        GohuText {
                            objectName: "shelfSelectedFormatGuide"
                            readonly property var formatReference: root.selectedEntry?.kind === "f"
                                ? FormatReference.referenceFor(root.selectedEntry.name) : null
                            visible: !!formatReference
                            Layout.fillWidth: true
                            text: formatReference ? "FORMAT GUIDE // "+formatReference.title+"\n"
                                +formatReference.tier+"\n"+FormatReference.summary(formatReference) : ""
                            textFormat: Text.PlainText
                            color: Colors.white
                            font.pixelSize: root.readable(11)
                            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                        }
                        HardwareKey {
                            objectName:"shelfDetailMeasureSelected"
                            visible:root.canOpenFolder && !!root.measurementScope && !folderMeter.manualActive
                            label:"MEASURE ONE"; wide:true; accentColor:Colors.cyan
                            available:!!root.measurementScope && (folderMeter.ready||folderMeter.contentsActive) && !!Sizes.destination(root.selectedEntry,root.currentPath)
                            accessibleLabel:"Measure the selected folder contents"
                            onTriggered:root.measureRowsNow(false)
                        }
                    }
                }
            }
        }

        Item {
            id: actionDeck
            Layout.fillWidth: true
            Layout.preferredHeight: actionColumn.implicitHeight + 2 * root.deckInset + root.outerBottomInset
            ColumnLayout {
                id: actionColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: root.deckInset
                anchors.rightMargin: root.deckInset
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: root.outerBottomInset / 2
                height: implicitHeight
                spacing: 3
                ColumnLayout {
                    visible:root.soulSavePicker
                    Layout.fillWidth:true;spacing:3
                    SoulMenuHashText{
                        Layout.fillWidth:true
                        text:root.soulSavePicker?(SavePolicy.generic(root.soulSaveSpec)?root.soulSaveSpec.title:"SAVE NEW "+root.soulSaveSpec.format.toUpperCase()+" // "+({"paper":"WITH BACKGROUND","alpha":"ARTWORK ONLY (ALPHA)","guide":"WITH VISIBLE GUIDE"})[root.soulSaveSpec.background]):""
                        color:Colors.yellow;font.pixelSize:root.readable(11);elide:Text.ElideRight
                    }
                    RowLayout {
                        Layout.fillWidth:true;spacing:4
                        Rectangle {
                            Layout.fillWidth:true;Layout.minimumWidth:0;Layout.preferredHeight:root.toolHeight
                            color:root.screenColor;border.color:saveNameInput.activeFocus?Colors.yellow:root.material.edge;border.width:1
                            ApolloTextInput {
                                id:saveNameInput;objectName:"shelfSoulSaveName"
                                anchors.fill:parent;anchors.margins:5
                                text:root.soulSaveName;onTextEdited:root.soulSaveName=text
                                maximumLength:240;selectByMouse:true;clip:true;color:Colors.white;font.pixelSize:root.readable(12)
                                verticalAlignment:TextInput.AlignVCenter
                                Accessible.name:"New artwork filename"
                                onAccepted:if(root.soulSaveDestination&&!root.editAction)root.soulSaveChosen(root.soulSaveName)
                                Keys.onEscapePressed:event=>{root.soulImageCanceled();event.accepted=true}
                            }
                        }
                        HardwareKey {
                            objectName:"shelfSoulSaveNew";label:"SAVE NEW";wide:true;accentColor:Colors.cyan
                            available:!!root.soulSaveDestination&&!root.editAction
                            accessibleLabel:"Save a new artwork file in the current folder without replacing an existing file"
                            onTriggered:root.soulSaveChosen(root.soulSaveName)
                        }
                    }
                    EngravedStatus{objectName:"shelfSoulSaveHint";Layout.fillWidth:true;text:root.soulSaveHint}
                }
                RowLayout {
                    // This hardware row does not change position as a folder
                    // becomes selected. Keep it separate from file edits.
                    Layout.fillWidth: true
                    spacing: 4
                    MediaEjectButton {
                        id:outletEject
                        objectName:"shelfSetOutEject"
                        Layout.preferredWidth:Math.ceil(62*root.hardwareScale)
                        Layout.minimumWidth:Layout.preferredWidth
                        Layout.maximumWidth:Layout.preferredWidth
                        Layout.preferredHeight:Math.ceil(62*root.hardwareScale)
                        Layout.minimumHeight:Layout.preferredHeight
                        Layout.maximumHeight:Layout.preferredHeight
                        ejectMaterial:root.material
                        available:!!root.outletDefault
                        visible:!root.soulImagePicker
                        acceptedButtons:Qt.LeftButton
                        keyboardActivationSignal:"leftClicked"
                        activeFocusOnTab:available
                        Accessible.name:root.outletDefault?.label??"Set out selected item"
                        Accessible.description:"Eject the selected item as its displayed carrier."
                        property var pressedOutlet:null
                        onPressedChanged:if(pressed)pressedOutlet=root.captureOutlet()
                        onAvailableChanged:if(!available){pressedOutlet=null;keyboardPressPaint=false}
                        onActiveFocusChanged:if(!activeFocus&&keyboardPressPaint){keyboardPressPaint=false;pressedOutlet=null}
                        onLeftClicked:event=>{
                            const ticket=event?pressedOutlet:root.captureOutlet();
                            pressedOutlet=null;
                            if(ticket?.route===root.outletRoute)root.sendOut(ticket);
                        }
                        Accessible.onPressAction:if(available)root.sendOut(root.captureOutlet())
                        Keys.onPressed:event=>{
                            if(!available)return;
                            if([Qt.Key_Space,Qt.Key_Return,Qt.Key_Enter].includes(event.key)&&event.modifiers===Qt.NoModifier){
                                if(!event.isAutoRepeat)keyboardPressPaint=true;event.accepted=true;
                            }
                        }
                        Keys.onReleased:event=>{
                            if([Qt.Key_Space,Qt.Key_Return,Qt.Key_Enter].includes(event.key)&&keyboardPressPaint&&!event.isAutoRepeat){
                                const ticket=pressedOutlet;keyboardPressPaint=false;pressedOutlet=null;
                                if(ticket?.route===root.outletRoute)root.sendOut(ticket);event.accepted=true;
                            }
                        }
                    }
                    HardwareKey {
                        visible: !root.soulImagePicker&&(root.unifiedBrowser||(!root.filesView && root.usbConnected))
                        objectName: "shelfSendOpticalUsb"; label: "SEND USB"; wide: true; accentColor: Colors.cyan
                        accessibleLabel: "Send the selected MP4 and its bytes to the connected Optical USB-C inbox"
                        available: root.canSendUsb
                        onTriggered: root.usbRequested(root.selectedEntry)
                    }
                    HardwareKey {
                        visible:root.canOpenFolder
                        objectName:"shelfOpenFolder"
                        label:"OPEN FOLDER"; wide:true; openKey:true; accentColor:Colors.orange
                        available:root.canOpenFolder
                        accessibleLabel:"Open the selected folder"
                        onTriggered:root.openFolder()
                    }
                    ColumnLayout {
                        Layout.fillWidth:true;Layout.minimumWidth:0;spacing:1
                        visible:!root.soulImagePicker
                        GohuText {
                            Layout.fillWidth:true;Layout.minimumWidth:0
                            text:root.outletDefault?.label??"SET OUT // UNAVAILABLE"
                            font.pixelSize:root.readable(11)
                            color:root.outletDefault?Colors.cyan:Colors.rose
                            elide:Text.ElideRight
                        }
                        GohuText {
                            Layout.fillWidth:true;Layout.minimumWidth:0
                            text:root.outletFeedback
                            font.pixelSize:root.readable(9);color:Colors.white;opacity:.78
                            elide:Text.ElideRight;visible:text.length>0
                        }
                    }
                }
                RowLayout {
                    visible:root.writingToOptical&&!root.soulImagePicker
                    Layout.fillWidth: true
                    spacing: 4
                    // A real CD-R write is not a Set Out operation.
                    // Retain its explicit separate action when the current
                    // exact blank and selected WAV admit it.
                    HardwareKey {
                        visible:root.writingToOptical&&!root.soulImagePicker
                        objectName:"shelfWriteCdr";label:"WRITE CD-R";wide:true;accentColor:Colors.yellow
                        accessibleLabel:"Write the selected WAV to the seated PX-9 Data CD-R"
                        available:root.canWriteCdr
                        onTriggered:if(root.canWriteCdr)root.writeCdrRequested(root.selectedEntry)
                    }
                    Item{Layout.fillWidth:true;Layout.minimumWidth:0}
                }
                ColumnLayout {
                    visible:root.generalPicker;Layout.fillWidth:true;spacing:2
                    GohuText {objectName:"credenzaPickerTitle";Layout.fillWidth:true;Layout.minimumWidth:0
                        text:root.generalPickerSpec?.title??"";font.pixelSize:root.readable(11);color:Colors.yellow;elide:Text.ElideRight}
                    GohuText {objectName:"credenzaPickerSelectionCount";Layout.fillWidth:true;Layout.minimumWidth:0
                        visible:root.generalMultiple;text:root.generalSelectedRows.length+" SELECTED // CTRL+CLICK TO ADD OR REMOVE"
                        font.pixelSize:root.readable(9);color:Colors.cyan;elide:Text.ElideRight}
                }
                RowLayout {
                    visible:root.filesView
                    Layout.fillWidth:true;spacing:4
                    HardwareKey {
                        visible: root.filesView&&!root.soulSavePicker
                        objectName: "shelfOpenFile"; label: root.generalPicker?(root.generalDirectory?"SELECT FOLDER":root.generalMultiple?"SELECT FILES":"SELECT FILE"):root.soulImagePicker?(root.soulImagePickerPurpose==="import"?"IMPORT INTO SOUL":"OPEN IN SOUL"):"OPEN"; wide: true; openKey:!root.soulImagePicker||root.soulImagePickerPurpose!=="import"&&!root.generalPicker; accentColor: openKey?Colors.orange:Colors.cyan
                        accessibleLabel: root.generalPicker?"Return the selected local items to the requesting app":root.soulImagePicker?(root.soulImagePickerPurpose==="import"?"Import the selected artwork into current Apollo Engine canvas":"Open the selected artwork in Apollo Engine"):"Open the selected ordinary file in its default app"
                        available: root.canOpenSelection
                        onTriggered: root.openSelection()
                    }
                    HardwareKey {
                        visible: root.soulImagePicker
                        objectName:"shelfSoulImageCancel";label:"CANCEL";cancelKey:true;wide:true;accentColor:Colors.red;available:true;accessibleLabel:"Cancel file selection"
                        onTriggered:root.soulImageCanceled()
                    }
                    HardwareKey {
                        visible: root.filesView
                        label: "NEW FOLDER"; wide: true
                        available: root.canEditFolder && !root.editAction
                        onTriggered: root.editRequested("mkdir", null)
                    }
                    HardwareKey {
                        visible: root.filesView
                        label: "RENAME"; wide: true
                        available: !root.soulImagePicker && root.canEditFolder && !root.editAction && !!root.selectedEntry
                            && (root.selectedEntry.kind === "f" || root.selectedEntry.kind === "d")
                        onTriggered: root.editRequested("rename", root.selectedEntry)
                    }
                    EngravedStatus {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        visible: !root.narrowLayout
                        text: root.browseStatus
                    }
                    Item { visible: root.narrowLayout; Layout.fillWidth: true; Layout.minimumWidth: 0 }
                }
                RowLayout {
                    visible: root.filesView && !!root.editAction
                    Layout.fillWidth: true
                    TextInput {
                        id: changeName
                        objectName:"shelfEditName"
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.toolHeight
                        clip: true
                        verticalAlignment: TextInput.AlignVCenter
                        color: Colors.white
                        selectionColor: Colors.cyan
                        enabled: root.editReady
                        Accessible.name: root.editAction === "rename" ? "New name" : "Folder name"
                        onAccepted: if (root.editReady && text.length) root.editSubmitted(text)
                        Keys.onEscapePressed:event=>{root.editCanceled();event.accepted=true}
                    }
                    HardwareKey {
                        label: root.editAction === "rename" ? "SAVE NAME" : "CREATE"; wide: true
                        available: root.editReady && !!changeName.text
                        onTriggered: root.editSubmitted(changeName.text)
                    }
                    HardwareKey { label: "CANCEL"; cancelKey:true;wide: true; available: true; onTriggered: root.editCanceled() }
                }
                EngravedStatus {
                    visible: root.narrowLayout
                    Layout.fillWidth: true
                    text: root.browseStatus
                    alignment: Text.AlignLeft
                }
            }
        }
    }
}
