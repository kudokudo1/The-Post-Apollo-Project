import QtQuick
import Quickshell
import "../../components"
import QtQuick.Effects
import Qt5Compat.GraphicalEffects
import qs.services.social

Rectangle {
    id: appSelector

    // ============================================================
    // STATE
    // ============================================================

    property int selectedIndex: 0
    // Controller-owned visible app, not the keyboard/hover preview cursor.
    property int activeAppIndex: -1
    // Exact existing Sway windows, including scratchpad, not visit history.
    property var backgroundOpenServiceIds: []
    property bool keyboardActive: false
    property string statusText: ""
    // Entry-point shell only. Identity storage, credentials and family layouts
    // are deliberately reserved for subsequent operator-reviewed slices.
    property bool settingsOpen: false
    // UI-only companion pane: not an app index, identity grant or adapter.
    property bool phoneOpen: false
    // P1 companion workspace; never a provider account or service index.
    property bool publisherOpen: false
    // Local UI selection only. Not a sign-in state or authorized organization.
    property string settingsSection: "SOCIAL LAYOUT"
    // Browser identity sessions are explicitly opt-in and live in MessagingW.
    // The launcher rail, family metadata, and credential notes stay separate.
    property bool isolatedBrowserModeActive: false
    property bool isolatedBrowserToggleAllowed: false
    signal isolatedBrowserModeToggleRequested()
    // The controller owns diagnostics and launching. Settings only requests
    // actions for the selected, confirmed identity and service.
    signal browserWindowCheckRequested(string serviceId, string identityId)
    signal browserOpenSignInRequested(string serviceId, string identityId)
    property var browserWindowInspection: ({ windowState: "NOT_CHECKED",
                                             authentication: "UNKNOWN" })
    property string browserWindowInspectionServiceId: ""
    property string browserWindowInspectionIdentityId: ""
    property bool browserWindowInspectionBusy: false
    property bool browserWindowActionAllowed: false

    // Telegram authorization is provider-reported for the actual shared or
    // explicitly selected private session, never inferred from account labels.
    property bool sharedTelegramActive: false
    property string sharedTelegramBackendMode: "UNAVAILABLE"
    property bool sharedTelegramLoginInProgress: false
    property bool telegramIdentityModeActive: false
    property string telegramIdentityScopeId: ""
    property bool telegramIsolationToggleAllowed: true
    signal telegramIdentityModeToggleRequested()
    signal sharedTelegramOpenRequested()
    signal sharedTelegramRecheckRequested()
    signal sharedTelegramApplicationKeysRequested(string keyScope)

    function sharedTelegramStatusText() {
        if (appSelector.accountSelectedServiceId !== "telegram")
            return "";
        if (appSelector.telegramIdentityModeActive
                && appSelector.telegramIdentityScopeId !== appSelector.identitySnapshot.activeId)
            return "CHANGING TELEGRAM IDENTITY // NOT YET CHECKED";
        const sessionLabel = appSelector.telegramIdentityModeActive
                           ? "PRIVATE SESSION // " + appSelector.telegramIdentityScopeId
                           : "SHARED SESSION";
        if (!appSelector.sharedTelegramActive)
            return "NOT CHECKED IN THIS VIEW // OPEN TELEGRAM";
        if (appSelector.sharedTelegramLoginInProgress)
            return "TELEGRAM PAIRING IN PROGRESS // " + sessionLabel;
        var mode = String(appSelector.sharedTelegramBackendMode || "UNAVAILABLE");
        if (mode === "READY")
            return "PROVIDER AUTHORIZED AT LAST CHECK // " + sessionLabel;
        if (mode === "AUTH_REQUIRED")
            return "SIGN-IN REQUIRED // " + sessionLabel;
        if (mode === "APP_REQUIRED")
            return "TELEGRAM APP SETUP REQUIRED // " + sessionLabel;
        if (mode === "DEPENDENCY_MISSING")
            return "TELEGRAM PROVIDER UNAVAILABLE // DEPENDENCY MISSING";
        if (mode === "PROBING")
            return "CHECKING TELEGRAM PROVIDER...";
        return "TELEGRAM STATUS UNAVAILABLE // " + sessionLabel;
    }

    function browserAccountServiceSupported(serviceId) {
        // Browser-backed providers only; Telegram, Discord and unsupported
        // personal services cannot share the Chromium sign-in workflow.
        var options = identitySnapshot.appChoices || [];
        return options.some(function(candidate) {
            var idx = candidate.serviceIndex;
            return candidate.id === serviceId
                   && ((idx >= 3 && idx <= 13) || (idx >= 16 && idx <= 25));
        });
    }

    function browserWindowStatusText() {
        if (!isolatedBrowserModeActive)
            return "ISOLATED BROWSERS OFF // NO IDENTITY-SPECIFIC CHECK";
        if (!browserAccountServiceSupported(accountSelectedServiceId))
            return "SELECT A WEBSITE-BACKED APP TO CHECK ITS WINDOW";
        if (browserWindowInspectionBusy)
            return "CHECKING THIS IDENTITY'S BROWSER WINDOW...";
        if (browserWindowInspectionServiceId !== accountSelectedServiceId
                || browserWindowInspectionIdentityId !== identitySnapshot.activeId)
            return "NOT CHECKED // SIGN-IN UNKNOWN";
        var state = String(browserWindowInspection.windowState || "UNAVAILABLE");
        if (state === "OPEN_VISIBLE")
            return "WINDOW VISIBLE // SIGN-IN UNKNOWN";
        if (state === "OPEN_HIDDEN")
            return "WINDOW HIDDEN // SIGN-IN UNKNOWN";
        if (state === "NOT_OPEN")
            return "WINDOW NOT OPEN // SIGN-IN UNKNOWN";
        if (state === "AMBIGUOUS_WINDOW" || state === "UNVERIFIED_WINDOW")
            return "WINDOW AMBIGUOUS OR UNVERIFIED // NO AUTOMATIC RECONNECT";
        return "WINDOW CHECK UNAVAILABLE // SIGN-IN UNKNOWN";
    }
    // Set by MessagingW to the shared content surface, not a new window.
    property Item settingsWorkspaceParent: null
    property int settingsContactWidth: 200
    property bool creatingIdentity: false
    property bool identityCreatePending: false
    property string identityCreateMode: "default"
    property string copyIdentityId: "identity-1"
    readonly property var identitySnapshot: SocialIdentityStore.snapshot
    readonly property var railRows: identitySnapshot.railRows || []
    readonly property var visibleAppIndices: identitySnapshot.visibleAppIndices || []
    // Non-authenticated profile hints and account labels, held in a private
    // local file distinct from the existing organization layout document.
    property string accountEditorIdentityId: ""
    property string accountSelectedServiceId: ""
    property string accountSelectedEntryId: ""
    property string pendingAccountRemovalId: ""
    property bool accountManagerOpen: false
    property bool accountAppPickerOpen: false
    readonly property var accountDetails:
        SocialAccountDetailsStore.recordFor(identitySnapshot.activeId)

    function matchingAccountServices(query) {
        var term = String(query || "").trim().toLowerCase();
        return (identitySnapshot.appChoices || []).filter(function(c) {
            var a = messagingApps[c.serviceIndex];
            return a && (!term || a.name.toLowerCase().indexOf(term) !== -1
                         || c.id.indexOf(term) !== -1);
        });
    }

    function accountNamesFor(serviceId) {
        if (!serviceId || !identitySnapshot.activeId)
            return [];
        return SocialAccountDetailsStore.accountNamesFor(
            identitySnapshot.activeId, serviceId);
    }

    function selectAccountService(serviceId) {
        accountSelectedServiceId = serviceId;
        accountSelectedEntryId = "";
        pendingAccountRemovalId = "";
        accountLabelInput.text = "";
        accountAppPickerOpen = false;
        accountServiceSearchInput.text = "";
    }

    function selectAccountEntry(entry) {
        if (!entry || !entry.id)
            return;
        accountSelectedEntryId = entry.id;
        pendingAccountRemovalId = "";
        accountLabelInput.text = entry.label;
    }

    function selectedAccountPosition() {
        var entries = accountNamesFor(accountSelectedServiceId);
        return entries.findIndex(function(item) {
            return item.id === accountSelectedEntryId;
        });
    }

    function refreshAccountForm() {
        var id = identitySnapshot.activeId;
        // On an identity switch never temporarily rebind the previous
        // identity's selected service/account ID to the new identity.
        if (accountEditorIdentityId !== id) {
            accountSelectedServiceId = "";
            accountSelectedEntryId = "";
            pendingAccountRemovalId = "";
            accountAppPickerOpen = false;
        }
        accountEditorIdentityId = id;
        var entry = SocialAccountDetailsStore.recordFor(id);
        accountEmailInput.text = entry.email || "";
        accountPhoneInput.text = entry.phone || "";
        var entries = accountNamesFor(accountSelectedServiceId);
        var selected = entries.find(function(a) {
            return a.id === accountSelectedEntryId;
        });
        if (!selected)
            accountSelectedEntryId = "";
        accountLabelInput.text = selected ? selected.label : "";
        if (pendingAccountRemovalId !== "" && !selected)
            pendingAccountRemovalId = "";
    }

    // Family editing only touches metadata for the identity active when its
    // controls were selected. Switches clear stale selections, even if two
    // identities happen to use the same stable family ID.
    property bool editingFamilies: false
    property string familyEditorIdentityId: ""
    property string editedFamilyId: ""
    property string editedAppId: ""
    property bool familyCreatePending: false
    property string pendingNewFamilyId: ""
    property string removalTargetFamilyId: ""
    property string removalConfirmIdentityId: ""
    property string removalConfirmFamilyId: ""
    property string removalConfirmTargetId: ""

    // A confirmation is scoped to a particular identity, family and target.
    function resetFamilyRemovalConfirmation() {
        removalConfirmIdentityId = "";
        removalConfirmFamilyId = "";
        removalConfirmTargetId = "";
    }

    function rehomeFamilyOptions() {
        if (!familyIsSelected()) return [];
        return (identitySnapshot.familyOptions || []).filter(function(f) {
            return f.id !== editedFamilyId;
        });
    }

    function removalTargetValid() {
        return rehomeFamilyOptions().some(function(f) {
            return f.id === removalTargetFamilyId;
        });
    }

    function familyCanBeRemoved() {
        var selected = selectedFamilyOption();
        return !!selected && (selected.count === 0 || removalTargetValid());
    }

    function familyRemovalConfirmationMatches() {
        var family = selectedFamilyOption();
        if (!family || !familyCanBeRemoved()) return false;
        return removalConfirmIdentityId === identitySnapshot.activeId
            && removalConfirmFamilyId === editedFamilyId
            && removalConfirmTargetId ===
               (family.count > 0 ? removalTargetFamilyId : "");
    }

    function familyIsSelected() {
        if (familyEditorIdentityId !== identitySnapshot.activeId)
            return false;
        return (identitySnapshot.familyOptions || []).some(function(f) {
            return f.id === editedFamilyId;
        });
    }

    function selectedAppNeedsMove() {
        if (!familyIsSelected() || !editedAppId) return false;
        var app = (identitySnapshot.appChoices || []).find(function(c) {
            return c.id === editedAppId;
        });
        return !!app && app.familyId !== editedFamilyId;
    }

    function selectedFamilyOption() {
        if (!familyIsSelected()) return null;
        return (identitySnapshot.familyOptions || []).find(function(f) {
            return f.id === editedFamilyId;
        }) || null;
    }

    function selectedAppOption() {
        if (familyEditorIdentityId !== identitySnapshot.activeId
                || !editedAppId) return null;
        return (identitySnapshot.appChoices || []).find(function(c) {
            return c.id === editedAppId;
        }) || null;
    }

    function familyCanStep(direction) {
        var family = selectedFamilyOption();
        return !!family && (direction === -1 || direction === 1)
               && family.orderIndex + direction >= 0
               && family.orderIndex + direction < family.familyCount;
    }

    function appCanStep(direction) {
        var app = selectedAppOption();
        return familyIsSelected() && !!app
               && app.familyId === editedFamilyId
               && (direction === -1 || direction === 1)
               && app.orderIndex + direction >= 0
               && app.orderIndex + direction < app.siblingCount;
    }

    // Search by existing displayed app names, with a short initial list.
    // No second service catalog or invented provider indices.
    function matchingFamilyApps(query) {
        var term = String(query || "").trim().toLowerCase();
        return (identitySnapshot.appChoices || []).filter(function(c) {
            var a = messagingApps[c.serviceIndex];
            return !!a && (!term || a.name.toLowerCase().indexOf(term) >= 0
                          || c.id.indexOf(term) >= 0);
        }).slice(0, 8);
    }

    // Cursor tracks the legacy provider index, not a re-ordered visual row.
    function isAppVisible(index) {
        return visibleAppIndices.indexOf(index) !== -1;
    }
    function ensureValidSelection() {
        if (!visibleAppIndices.length) selectedIndex = -1;
        else if (!isAppVisible(selectedIndex)) selectedIndex = visibleAppIndices[0];
    }
    function moveSelection(direction) {
        var list = visibleAppIndices;
        if (!list.length) { selectedIndex = -1; return; }
        var pos = list.indexOf(selectedIndex);
        selectedIndex = pos < 0
            ? (direction < 0 ? list[list.length - 1] : list[0])
            : list[(pos + direction + list.length) % list.length];
    }
    function nextActiveAppIndex(activeIndex, reverse) {
        var list = visibleAppIndices;
        if (!list.length) return -1;
        var pos = list.indexOf(activeIndex);
        return pos < 0 ? (reverse ? list[list.length - 1] : list[0])
            : list[(pos + (reverse ? -1 : 1) + list.length) % list.length];
    }
    onIdentitySnapshotChanged: Qt.callLater(function() {
        appSelector.ensureValidSelection();
        appSelector.ensureSelectedVisible();
        appSelector.resetFamilyRemovalConfirmation();
        if (appSelector.accountEditorIdentityId !== appSelector.identitySnapshot.activeId) {
            appSelector.accountSelectedServiceId = "";
            appSelector.accountSelectedEntryId = "";
            appSelector.pendingAccountRemovalId = "";
            appSelector.accountAppPickerOpen = false;
            accountServiceSearchInput.text = "";
            accountLabelInput.text = "";
            appSelector.refreshAccountForm();
        }
        if (appSelector.familyEditorIdentityId !== appSelector.identitySnapshot.activeId) {
            appSelector.familyEditorIdentityId = appSelector.identitySnapshot.activeId;
            appSelector.editedFamilyId = "";
            appSelector.editedAppId = "";
            appSelector.removalTargetFamilyId = "";
            familyNameInput.text = "";
            familySearchInput.text = "";
        } else if (appSelector.editedFamilyId !== ""
                   && !appSelector.familyIsSelected()
                   && !appSelector.familyCreatePending) {
            // A confirmed save removed the selected family.
            appSelector.editedFamilyId = "";
            appSelector.editedAppId = "";
            appSelector.removalTargetFamilyId = "";
            familyNameInput.text = "";
        }
    })

    // Inputs belong to one identity; the QML fields are never copied when
    // CREATE uses another identity's organization layout.
    onAccountDetailsChanged: Qt.callLater(function() {
        if (SocialAccountDetailsStore.state === "ready"
                && accountEditorIdentityId === identitySnapshot.activeId)
            appSelector.refreshAccountForm();
    })

    Connections {
        target: SocialAccountDetailsStore
        function onStateChanged() {
            if (SocialAccountDetailsStore.state === "ready")
                Qt.callLater(function() { appSelector.refreshAccountForm(); });
        }
    }

    onSettingsOpenChanged: {
        if (settingsOpen) {
            phoneOpen = false;
            publisherOpen = false;
            // Preserve the established editor as the default settings screen.
            settingsSection = "SOCIAL LAYOUT";
            appSelector.refreshAccountForm();
            // The broader editor opens ready to organize, without requiring
            // a second click through the old narrow "EDIT FAMILIES" control.
            editingFamilies = true;
            familyEditorIdentityId = identitySnapshot.activeId;
        } else {
            accountManagerOpen = false;
            accountAppPickerOpen = false;
            pendingAccountRemovalId = "";
            appSelector.resetFamilyRemovalConfirmation();
        }
    }

    // Only clear the form after the actual atomic FileView save succeeds.
    Connections {
        target: SocialIdentityStore
        function onStorageStateChanged() {
            if (appSelector.identityCreatePending) {
                if (SocialIdentityStore.storageState === "ready") {
                    newIdentityName.text = "";
                    appSelector.creatingIdentity = false;
                    appSelector.identityCreatePending = false;
                } else if (SocialIdentityStore.storageState === "error"
                           || SocialIdentityStore.storageState === "unsupported") {
                    appSelector.identityCreatePending = false;
                }
            }
            if (appSelector.familyCreatePending) {
                if (SocialIdentityStore.storageState === "ready") {
                    appSelector.editedFamilyId = appSelector.pendingNewFamilyId;
                    appSelector.familyCreatePending = false;
                    appSelector.pendingNewFamilyId = "";
                } else if (SocialIdentityStore.storageState === "error"
                           || SocialIdentityStore.storageState === "unsupported") {
                    appSelector.familyCreatePending = false;
                    appSelector.pendingNewFamilyId = "";
                }
            }
        }
    }

    // Emitted ONLY when a button is actually clicked.
    signal appActivated(int index)

    // ============================================================
    // APPS
    // ============================================================

    property var messagingApps: [
        {
            name: "SESSIONS",
            icon: "../../assets/Sessions.png"
        },
        {
            name: "DISCORD",
            icon: ""
        },
        {
            name: "TELEGRAM",
            icon: ""
        },
        {
            name: "X",
            icon: ""
        },
        {
            name: "INSTAGRAM",
            icon: ""
        },
        {
            name: "FACEBOOK",
            icon: ""
        },
        {
            name: "REDDIT",
            icon: ""
        },
        {
            name: "THREADS",
            icon: ""
        },
        {
            name: "PINTEREST",
            icon: ""
        },
        {
            name: "TRUTH SOCIAL",
            icon: ""
        },
        {
            name: "BLUESKY",
            icon: ""
        },
        {
            name: "TUMBLR",
            icon: ""
        },
        {
            name: "TIKTOK",
            icon: ""
        },
        {
            name: "SNAPCHAT",
            icon: ""
        },
        {
            name: "WHATSAPP",
            icon: ""
        },
        {
            name: "MESSENGER",
            icon: ""
        },
        {
            name: "LINKEDIN",
            icon: ""
        },
        {
            name: "MASTODON",
            icon: ""
        },
        {
            name: "NEXTDOOR",
            icon: ""
        },
        {
            name: "STEAM CHAT",
            icon: ""
        },
        {
            name: "ELEMENT",
            icon: ""
        },
        {
            name: "GROUPME",
            icon: ""
        },
        {
            name: "LEMON8",
            icon: ""
        },
        {
            name: "QUORA",
            icon: ""
        },
        {
            name: "PIXELFED",
            icon: ""
        },
        {
            name: "ZALO",
            icon: ""
        },
        {
            name: "SIGNAL",
            icon: ""
        },
        {
            name: "WECHAT",
            icon: ""
        },
        {
            name: "LINE",
            icon: ""
        },
        {
            name: "VIBER",
            icon: ""
        },
        {
            name: "KAKAOTALK",
            icon: ""
        },
        {
            name: "BEREAL",
            icon: ""
        }
    ]

    // ============================================================
    // SIZE / PANEL
    // ============================================================

    implicitWidth: 110
    implicitHeight: 700

    opacity: 0.90
    color: Colors.black

    border.width: 1
    border.color: Colors.cyan

    radius: 0

    // ============================================================
    // APP BUTTONS
    // ============================================================

    // Rail drag is a transient pointer selection, never an app activation.
    // Layout mutations are admitted only on a valid drop of the exact stored
    // identity and layout. Settings arrows use the same placement owner.
    readonly property bool railDragEnabled:identitySnapshot.writable&&!settingsOpen&&!phoneOpen&&!publisherOpen&&visible
    property var railDrag:null
    property var railDrop:null
    property point railDragPoint:Qt.point(-1,-1)
    onRailDragEnabledChanged:if(!railDragEnabled)cancelRailDrag()
    function familyOf(row){
        return row.kind==="family"?row.familyId:(identitySnapshot.appChoices||[]).find(a=>a.id===row.serviceId)?.familyId??"";
    }
    function beginRailDrag(row,point){
        if(!railDragEnabled||!["app","family"].includes(row.kind))return false;
        railDrag={kind:row.kind,id:row.kind==="family"?row.familyId:row.serviceId,family:familyOf(row),identity:identitySnapshot.activeId,signature:identitySnapshot.layoutSignature};
        forceActiveFocus();updateRailDrag(point);return true;
    }
    function cancelRailDrag(){railDrag=null;railDrop=null;}
    function updateRailDrag(point){
        railDragPoint=point;railDrop=null;
        if(!railDrag||point.x<0||point.x>appScroll.width||point.y<0||point.y>appScroll.height)return;
        if(!railDragEnabled||railDrag.identity!==identitySnapshot.activeId||railDrag.signature!==identitySnapshot.layoutSignature){cancelRailDrag();return;}
        // Use actual mounted geometry, including spacing and scroll offset.
        for(let i=0;i<railRepeater.count;i++){
            const item=railRepeater.itemAt(i);if(!item)continue;
            const p=item.mapToItem(appScroll,0,0),row=item.modelData;
            if(point.y<p.y-appColumn.spacing/2||point.y>p.y+item.height+appColumn.spacing/2)continue;
            if(point.x<p.x-5||point.x>p.x+item.width+5||row.kind==="empty")return;
            const family=familyOf(row);if(!family)return;
            if(railDrag.kind==="family"){
                if(family===railDrag.id)return;
                const after=row.kind!=="family"||point.y>=p.y+item.height/2;
                // A folder moves as a unit, with marker at the actual group edge.
                let first=item,last=item;
                for(let j=0;j<railRepeater.count;j++){const q=railRepeater.itemAt(j);if(q&&familyOf(q.modelData)===family){if(q.modelData.kind==="family")first=q;last=q;}}
                const edge=(after?last:first).mapToItem(appScroll,0,after?last.height:0);
                railDrop={family:family,anchor:family,after:after,x:edge.x,y:edge.y,width:item.width,height:2,into:false};
            }else if(row.kind==="family"){
                // Header is an explicit drop-into target, including collapsed
                // and empty folders. Keep its collapse state unchanged.
                railDrop={family:family,anchor:"",after:true,x:p.x,y:p.y,width:item.width,height:item.height,into:true};
            }else{
                if(row.serviceId===railDrag.id)return;
                const after=point.y>=p.y+item.height/2;
                railDrop={family:family,anchor:row.serviceId,after:after,x:p.x,y:p.y+(after?item.height:0),width:item.width,height:2,into:false};
            }
            return;
        }
    }
    function finishRailDrag(point){
        updateRailDrag(point);const source=railDrag,dest=railDrop;cancelRailDrag();
        if(!source||!dest)return false;
        return source.kind==="family"
            ?SocialIdentityStore.placeFamily(source.id,dest.anchor,dest.after,source.identity,source.signature)
            :SocialIdentityStore.placeApp(source.id,source.family,dest.family,dest.anchor,dest.after,source.identity,source.signature);
    }
    Keys.onEscapePressed:event=>{if(railDrag){cancelRailDrag();event.accepted=true;}}
    Timer{
        interval:45;repeat:true;running:!!appSelector.railDrag
        onTriggered:{
            const p=appSelector.railDragPoint;
            if(p.x<0||p.x>appScroll.width||p.y<0||p.y>appScroll.height)return;
            const edge=Math.min(30,appScroll.height/4),delta=p.y<edge?-12:p.y>appScroll.height-edge?12:0;
            if(!delta)return;
            const next=Math.max(0,Math.min(appScroll.contentHeight-appScroll.height,appScroll.contentY+delta));
            if(next!==appScroll.contentY){appScroll.contentY=next;appSelector.updateRailDrag(p);}
        }
    }

    // Scroll within Social's existing fixed-height cyan selector frame.
    // Keyboard/Tab selection stays visible without changing activation rules.
    function ensureSelectedVisible() {
        if (railDrag || appScroll.height <= 0 || selectedIndex < 0) return;
        var rowTop = 10;
        var rowBottom = -1;
        for (var i = 0; i < railRows.length; i++) {
            var row = railRows[i];
            var height = row.kind === "family" ? 42
                       : row.kind === "empty" ? 56 : 50;
            if (row.kind === "app" && row.serviceIndex === selectedIndex) {
                rowBottom = rowTop + height;
                break;
            }
            rowTop += height + appColumn.spacing;
        }
        if (rowBottom < 0) return; // A collapsed app has no scroll target.
        var target = appScroll.contentY;
        if (rowTop < target) target = rowTop;
        else if (rowBottom > target + appScroll.height)
            target = rowBottom - appScroll.height;
        appScroll.contentY = Math.max(0, Math.min(
            target, Math.max(0, appScroll.contentHeight - appScroll.height)));
    }

    onSelectedIndexChanged: Qt.callLater(function() {
        appSelector.ensureSelectedVisible();
    })

    Flickable {
        id: appScroll
        objectName:"socialRailViewport"
        interactive:!appSelector.railDrag
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            bottom: statusMessage.visible ? statusMessage.top : publisherFooter.top
        }
        contentWidth: width
        contentHeight: appColumn.height + 20
        // Live preview: family and app positions update after each saved edit.
        visible: true
        clip: true
        flickableDirection: Flickable.VerticalFlick
        boundsBehavior: Flickable.StopAtBounds
        onHeightChanged: appSelector.ensureSelectedVisible()
        onContentHeightChanged: appSelector.ensureSelectedVisible()

        Column {
            id: appColumn
    
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
                topMargin: 10
            }
    
            spacing: 10
    
            Repeater {
                id:railRepeater
                model: appSelector.railRows
    
                delegate: Item {
                    id: buttonContainer
    
                    required property var modelData
                    required property int index
                    objectName:isFamilyRow?"socialRailFolder_"+modelData.familyId:isAppRow?"socialRailApp_"+modelData.serviceId:"socialRailEmpty"
                    readonly property bool isAppRow: modelData.kind === "app"
                    readonly property bool isFamilyRow: modelData.kind === "family"
                    readonly property var appData: isAppRow
                        ? appSelector.messagingApps[modelData.serviceIndex]
                        : appSelector.messagingApps[0]

                    width: 90
                    height: isFamilyRow ? 42 : modelData.kind === "empty" ? 56 : 50

                    readonly property bool heldHoverPaint: railGesture.held&&appSelector.railDrag?.id===(isFamilyRow?modelData.familyId:modelData.serviceId)&&!!appSelector.railDrag
                    RailDragGesture {
                        id:railGesture
                        enabled:appSelector.railDragEnabled&&(buttonContainer.isFamilyRow||buttonContainer.isAppRow)
                        onBegan:point=>appSelector.beginRailDrag(buttonContainer.modelData,buttonContainer.mapToItem(appScroll,point.x,point.y))
                        onMoved:point=>appSelector.updateRailDrag(buttonContainer.mapToItem(appScroll,point.x,point.y))
                        onDropped:point=>appSelector.finishRailDrag(buttonContainer.mapToItem(appScroll,point.x,point.y))
                        onAborted:appSelector.cancelRailDrag()
                    }
                    RailFolderButton {
                        anchors.fill: parent
                        visible: buttonContainer.isFamilyRow
                        objectName:"socialRailFolderFace_"+(buttonContainer.modelData.familyId??"")
                        heldHoverPaint:buttonContainer.heldHoverPaint
                        interactive: visible && appSelector.identitySnapshot.writable
                        folderTitle: buttonContainer.modelData.title??""
                        expanded: buttonContainer.modelData.expanded===true
                        onTriggered: SocialIdentityStore.toggleFamily(
                            buttonContainer.modelData.familyId)
                    }

                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 4
                        visible: buttonContainer.modelData.kind === "empty"
                        text: "NO FAMILIES\nUSE SETTINGS"
                        color: Colors.orange
                        font.pixelSize: 9
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                    }

                    Rectangle {
                        id: appButton
                        objectName:"socialRailAppFace_"+(buttonContainer.modelData.serviceId??"")
                        readonly property bool heldHoverPaint:buttonContainer.heldHoverPaint
                        visible: buttonContainer.isAppRow
    
                        anchors.fill: parent
    
                        radius: 0
                        clip: false
    
                        // Outline is independent of yellow active fill and
                        // has no effect on hover/keyboard preview.
                        border.width: appButton.heldHoverPaint || appButton.isOpenStyled ? 1 : 0
                        border.color: appButton.heldHoverPaint ? Colors.orange : Colors.magenta

                        property bool isSelected: appSelector.selectedIndex === buttonContainer.modelData.serviceIndex
                        property bool isActive: appSelector.activeAppIndex === buttonContainer.modelData.serviceIndex
                        property bool isBackgroundOpen: !isActive
                            && appSelector.backgroundOpenServiceIds.indexOf(
                                buttonContainer.modelData.serviceId) !== -1
                        readonly property bool isOpenStyled: isActive || isBackgroundOpen
    
                        property bool isHovered: heldHoverPaint || (!appSelector.keyboardActive && appMouse.containsMouse)
    
                        property bool isPressed: appMouse.pressed
    
                        // ============================================
                        // POWER-STYLE BUTTON COLOR
                        // ============================================
    
                        // The displayed app alone gets yellow fill. Hover, keyboard
                        // preview and background-open providers stay dark.
                        color: appButton.heldHoverPaint ? Colors.yellow : appButton.isActive ? Colors.yellow
                             : appButton.isBackgroundOpen ? Colors.dark
                             : appButton.isPressed ? Colors.magenta
                             : Colors.dark
    
                        // ============================================
                        // CONTENT
                        // ============================================
    
                        Row {
                            id: appContent
    
                            anchors.centerIn: parent
    
                            spacing: buttonContainer.appData.icon !== "" ? 4 : 0
    
                            // ========================================
                            // APP ICON
                            // ========================================
    
                            Item {
                                id: iconContainer
    
                                width: buttonContainer.appData.icon !== "" ? 14 : 0
    
                                height: 18
    
                                visible: buttonContainer.appData.icon !== ""
    
                                Image {
                                    id: appIcon
    
                                    anchors.centerIn: parent
    
                                    width: 14
                                    height: 14
    
                                    source: buttonContainer.appData.icon !== "" ? Qt.resolvedUrl(buttonContainer.appData.icon) : ""
    
                                    fillMode: Image.PreserveAspectFit
    
                                    smooth: false
    
                                    opacity: appButton.isOpenStyled || appButton.isPressed
                                             || appButton.isSelected || appButton.isHovered ? 1.0 : 0.80
                                }
    
                                DropShadow {
                                    anchors.fill: appIcon
                                    source: appIcon
    
                                    horizontalOffset: 0
                                    verticalOffset: 0
    
                                    radius: 8
                                    samples: 12
    
                                    color: appButton.heldHoverPaint ? Colors.orange : appButton.isOpenStyled ? Colors.magenta
                                           : appButton.isPressed ? Colors.magenta
                                           : (appButton.isHovered || appButton.isSelected) ? Colors.orange
                                           : Colors.cyan
    
                                    opacity: appButton.isOpenStyled || appButton.isPressed ? 0.55
                                             : (appButton.isHovered || appButton.isSelected) ? 0.45 : 0.18
    
                                    transparentBorder: true
                                }
                            }
    
                            // ========================================
                            // APP NAME
                            // ========================================
    
                            // The crisp label stays on its own real text plane.
                            // A layer.effect replaced this face on software and
                            // left the held/hovered entry visibly blank.
                            Item {
                                width:appText.implicitWidth;height:appText.implicitHeight
                                anchors.verticalCenter:parent.verticalCenter
                                Text {
                                    id:appText
                                    objectName:"socialRailAppLabel_"+(buttonContainer.modelData.serviceId??"")
                                    anchors.fill:parent
                                    text:buttonContainer.appData.name
                                    font.family:"GohuFont 11 Nerd Font Mono"
                                    font.pixelSize:buttonContainer.appData.name==="TRUTH SOCIAL"?9:buttonContainer.appData.icon!==""?10:11
                                    color:appButton.heldHoverPaint?Colors.orange:appButton.isOpenStyled?Colors.magenta
                                        :appButton.isPressed?Colors.black:(appButton.isHovered||appButton.isSelected)?Colors.orange:Colors.cyan
                                }
                                ArtworkHashGlow {
                                    anchors.fill:appText;safeSource:appText;z:-1
                                    requestedVisible:GraphicsInfo.api!==GraphicsInfo.Software&&!appButton.isPressed
                                        &&(appButton.isOpenStyled||appButton.isSelected||appButton.isHovered)
                                    stateOpacity:1
                                }
                            }
                        }
    
                        // ============================================
                        // MOUSE
                        // ============================================
    
                        MouseArea {
                            id: appMouse
                            // Preview remains visible but cannot switch live accounts.
                            enabled: !appSelector.settingsOpen && !appSelector.phoneOpen
                                     && !appSelector.publisherOpen
    
                            anchors.fill: parent
    
                            hoverEnabled: true
    
                            acceptedButtons: Qt.LeftButton
    
                            // Hover may move the visual selector,
                            // but it does NOT activate/open an app.
                            onEntered: {
                                if(appSelector.railDrag)return;
                                appSelector.keyboardActive = false;
                                appSelector.selectedIndex = buttonContainer.modelData.serviceIndex;
                            }
    
                            // The button itself owns activation.
                            onClicked: function (mouse) {
                                if (appSelector.railDrag || mouse.button !== Qt.LeftButton
                                        || !appSelector.isAppVisible(buttonContainer.modelData.serviceIndex))
                                    return;
    
                                appSelector.selectedIndex = buttonContainer.modelData.serviceIndex;
    
                                appSelector.appActivated(buttonContainer.modelData.serviceIndex);
    
                                console.log("Selected:", buttonContainer.appData.name);
                            }
                        }
    
                        // ============================================
                        // OPEN-APP MAGENTA BORDER HALO
                        // ============================================
                        // Preserve existing yellow active close/wide glows;
                        // this separately lights active and background-open
                        // borders without filling background app buttons.
                        RectangularShadow {
                            anchors.fill: parent
                            spread: 3
                            color: Colors.magenta
                            opacity: appButton.isOpenStyled ? 0.55 : 0.0
                            z: -0.5
                        }

                        // ============================================
                        // CLOCK-STYLE CLOSE GLOW
                        // ============================================
    
                        RectangularShadow {
                            anchors.fill: parent
    
                            spread: 3
    
                            color: appButton.heldHoverPaint ? Colors.orange : appButton.isActive ? Colors.yellow
                                   : appButton.isBackgroundOpen ? Colors.magenta
                                   : appButton.isPressed ? Colors.magenta
                                   : (appButton.isHovered || appButton.isSelected) ? Colors.orange
                                   : Colors.cyan
    
                            opacity: appButton.heldHoverPaint ? 0.50 : appButton.isActive ? 0.55
                                     : appButton.isBackgroundOpen ? 0.0
                                     : appButton.isPressed ? 0.60
                                     : (appButton.isHovered || appButton.isSelected) ? 0.50 : 0.0
    
                            z: -1
                        }
    
                        // ============================================
                        // CLOCK-STYLE WIDE GLOW
                        // ============================================
    
                        RectangularShadow {
                            anchors.fill: parent
    
                            spread: 10
    
                            color: appButton.heldHoverPaint ? Colors.orange : appButton.isActive ? Colors.yellow
                                   : appButton.isBackgroundOpen ? Colors.magenta
                                   : appButton.isPressed ? Colors.magenta
                                   : (appButton.isHovered || appButton.isSelected) ? Colors.orange
                                   : Colors.cyan
    
                            opacity: appButton.isActive ? 0.12
                                     : appButton.isBackgroundOpen ? 0.0
                                     : appButton.isPressed ? 0.12
                                     : (appButton.isHovered || appButton.isSelected) ? 0.09 : 0.0
    
                            z: -2
                        }
                    }
                }
            }
        }
        Rectangle{
            parent:appScroll;z:20;objectName:"socialRailDropIndicator"
            visible:!!appSelector.railDrop
            x:appSelector.railDrop?.x??0;y:appSelector.railDrop?.y??0
            width:appSelector.railDrop?.width??0;height:appSelector.railDrop?.height??0
            color:appSelector.railDrop?.into?Qt.rgba(Colors.magenta.r,Colors.magenta.g,Colors.magenta.b,.16):Colors.magenta
            border.width:appSelector.railDrop?.into?1:0;border.color:Colors.magenta
        }

    }

    // One cursor recipe for all editable settings fields. Text color and
    // insertion point are separate semantic channels from the orange borders.
    // Qt Quick positions and shows this delegate only while the input owns
    // its editing cursor.
    Component {
        id: settingsOrangeCaret
        Rectangle {
            width: 2
            color: Colors.orange
        }
    }

    // The app rail remains an active, non-launching preview while settings
    // occupies the EXISTING contact-list and chat-feed areas of Social.
    // No second FloatingWindow or Sway geometry owner is introduced here.
    Rectangle {
        id: settingsPage
        parent: appSelector.settingsWorkspaceParent
                ? appSelector.settingsWorkspaceParent : appSelector
        anchors {
            top: parent.top
            bottom: parent.bottom
            left: appSelector.settingsWorkspaceParent
                  ? appSelector.right : parent.left
            right: parent.right
        }
        z: 10
        color: Colors.black
        visible: appSelector.settingsOpen
        clip: true
        border.width: 1
        border.color: Colors.cyan

        // One fixed header spans the entire settings workspace. settingsPage
        // already excludes the app selector rail, so the rail keeps its own
        // buttons and scroll state. Scrolling below remains column-local.
        Rectangle {
            id: settingsHeader
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 38
            color: Colors.dark
            border.width: 1
            border.color: Colors.magenta
            z: 1

            Text {
                anchors.centerIn: parent
                text: "USER // SETTINGS"
                color: Colors.magenta
                horizontalAlignment: Text.AlignHCenter
                font.family: "GohuFont 11 Nerd Font Mono"
                font.pixelSize: 12
                font.bold: true
            }
        }

        // This navigation is embedded in the existing workspace, not a new
        // Social window or a local authority for organization membership.
        IdentityCenterSettingsSections {
            id: identityCenterSettingsSections
            anchors.top: settingsHeader.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            activeSection: appSelector.settingsSection
            settingsOpen: appSelector.settingsOpen
            localDirectoryStore: SocialOrganizationDirectoryStore
            localPortfoliosStore: SocialLocalPortfoliosStore
            localStructureStore: SocialLocalOrganizationStructureStore
            localUnitLocationLinksStore: SocialLocalUnitLocationLinksStore
            localBranchLocationLinksStore: SocialLocalBranchLocationLinksStore
            localFunctionalReportingStore: SocialLocalFunctionalReportingStore
            localLinksStore: SocialOrganizationLinksStore
            socialIdentitiesSnapshot: appSelector.identitySnapshot
            socialAccountDetailsStore: SocialAccountDetailsStore
            onSectionRequested: function(section) {
                appSelector.settingsSection = section;
            }
        }

        // Keep the original editors alive and completely unchanged. Only
        // their visibility changes when visiting the read-only pilot sections.
        Row {
            id: settingsLegacyLayoutRow
            visible: appSelector.settingsSection === "SOCIAL LAYOUT"
            anchors {
                top: settingsHeader.bottom
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            anchors.topMargin: identityCenterSettingsSections.navigationHeight
            spacing: 0

            // Contact-list-sized identity and account setup column.
            Rectangle {
                id: settingsIdentityPane
                width: Math.min(parent.width, appSelector.settingsContactWidth)
                height: parent.height
                color: Colors.dark
                border.width: 1
                border.color: Colors.cyan

                Flickable {
                    anchors.fill: parent
                    contentWidth: width
                    contentHeight: settingsIdentityColumn.height + 24
                    flickableDirection: Flickable.VerticalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true

                    Column {
                        id: settingsIdentityColumn
                        anchors.top: parent.top
                        anchors.topMargin: 12
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.max(1, parent.width - 16)
                        spacing: 12
                Text {
                    width: parent.width
                    text: "IDENTITIES"
                    color: Colors.cyan
                    font.pixelSize: 10
                    font.bold: true
                    wrapMode: Text.WordWrap
                }
                Text {
                    width: parent.width
                    text: appSelector.telegramIdentityModeActive
                          ? "TELEGRAM // PRIVATE ACCOUNTS"
                          : appSelector.isolatedBrowserModeActive
                              ? "BROWSER SESSIONS // ISOLATED" : "LAYOUT ONLY"
                    color: Colors.orange
                    font.pixelSize: 9
                }
                Text {
                    width: parent.width
                    visible: !appSelector.identitySnapshot.writable
                    text: appSelector.identitySnapshot.state === "saving"
                          ? "Saving..." :
                          appSelector.identitySnapshot.error
                          ? "Storage blocked: " + appSelector.identitySnapshot.error
                          : "Loading..."
                    color: Colors.orange
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
                Repeater {
                    model: appSelector.identitySnapshot.identities
                    delegate: ActionButton {
                        required property var modelData
                        width: settingsIdentityColumn.width
                        height: 34
                        label: modelData.name
                        labelPixelSize: 9
                        contentPadding: 4
                        selected: appSelector.identitySnapshot.activeId === modelData.id
                        // Do not accept another identity while its predecessor
                        // is starting a browser or being hidden.
                        interactive: appSelector.identitySnapshot.writable
                                     && appSelector.telegramIsolationToggleAllowed
                                     && (!appSelector.isolatedBrowserModeActive
                                         || appSelector.isolatedBrowserToggleAllowed)
                        onTriggered: SocialIdentityStore.selectIdentity(modelData.id)
                    }
                }
                CancelButton {
                        cancelActive: appSelector.creatingIdentity
                    width: parent.width
                    height: 36
                    label: appSelector.creatingIdentity ? "CANCEL NEW" : "+ NEW ID"
                    accentColor: cancelActive ? Colors.red : Colors.magenta
                    labelPixelSize: 9
                    contentPadding: 3
                    interactive: appSelector.identitySnapshot.writable
                    onTriggered: {
                        appSelector.creatingIdentity = !appSelector.creatingIdentity;
                        appSelector.identityCreateMode = "default";
                        appSelector.copyIdentityId = appSelector.identitySnapshot.activeId;
                        newIdentityName.text = "";
                    }
                }
                Column {
                    width: parent.width
                    spacing: 8
                    visible: appSelector.creatingIdentity

                    Text {
                        width: parent.width
                        text: "NAME"
                        color: Colors.cyan
                        font.pixelSize: 9
                    }
                    Rectangle {
                        width: parent.width
                        height: 36
                        color: Colors.dark
                        border.width: 1
                        border.color: Colors.orange
                        TextInput {
                            id: newIdentityName
                            anchors.fill: parent
                            anchors.margins: 5
                            color: Colors.magenta
                            cursorDelegate: settingsOrangeCaret
                            font.family: "GohuFont 11 Nerd Font Mono"
                            font.pixelSize: 11
                            clip: true
                            selectByMouse: true
                            maximumLength: 32
                        }
                    }
                    Text {
                        width: parent.width
                        text: "START FROM"
                        color: Colors.cyan
                        font.pixelSize: 9
                    }
                    Repeater {
                        model: [
                            {mode:"default", title:"DEFAULT"},
                            {mode:"copy", title:"COPY"},
                            {mode:"empty", title:"EMPTY"}
                        ]
                        delegate: ActionButton {
                            required property var modelData
                            width: settingsIdentityColumn.width
                            height: 32
                            label: modelData.title
                            labelPixelSize: 9
                            selected: appSelector.identityCreateMode === modelData.mode
                            interactive: appSelector.identitySnapshot.writable
                            onTriggered: appSelector.identityCreateMode = modelData.mode
                        }
                    }
                    Text {
                        width: parent.width
                        visible: appSelector.identityCreateMode === "default"
                        text: "ALL APPS (TEMP)"
                        color: Colors.white
                        font.pixelSize: 9
                        wrapMode: Text.WordWrap
                    }
                    Text {
                        width: parent.width
                        visible: appSelector.identityCreateMode === "copy"
                        text: "COPY FROM"
                        color: Colors.cyan
                        font.pixelSize: 9
                    }
                    Repeater {
                        model: appSelector.identityCreateMode === "copy"
                               ? appSelector.identitySnapshot.identities : []
                        delegate: ActionButton {
                            required property var modelData
                            width: settingsIdentityColumn.width
                            height: 31
                            label: modelData.name
                            labelPixelSize: 9
                            selected: appSelector.copyIdentityId === modelData.id
                            interactive: appSelector.identitySnapshot.writable
                            onTriggered: appSelector.copyIdentityId = modelData.id
                        }
                    }
                    ActionButton {
                        width: parent.width
                        height: 36
                        label: appSelector.identityCreatePending ? "SAVING" : "CREATE"
                        labelPixelSize: 9
                        interactive: appSelector.identitySnapshot.writable
                                     && appSelector.telegramIsolationToggleAllowed
                                     && newIdentityName.text.trim().length > 0
                                     && !appSelector.identityCreatePending
                        onTriggered: {
                            appSelector.identityCreatePending =
                                SocialIdentityStore.createIdentity(
                                    newIdentityName.text,
                                    appSelector.identityCreateMode,
                                    appSelector.copyIdentityId);
                        }
                    }
                }
                Text {
                    width: parent.width
                    text: "Identity layout selection does not switch live accounts yet."
                    color: Colors.white
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
                Rectangle {
                    width: parent.width
                    height: 1
                    color: Colors.cyan
                }
                Text {
                    width: parent.width
                    text: "IDENTITY DETAILS"
                    color: Colors.orange
                    font.bold: true
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                }
                Text {
                    width: parent.width
                    text: "Contact defaults are saved locally, not sent to any service."
                    color: Colors.white
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
                Text {
                    width: parent.width
                    text: "DEFAULT EMAIL"
                    color: Colors.cyan
                    font.pixelSize: 9
                }
                Rectangle {
                    width: parent.width
                    height: 36
                    color: Colors.dark
                    border.color: Colors.orange
                    TextInput {
                        id: accountEmailInput
                        anchors.fill: parent
                        anchors.margins: 5
                        clip: true
                        selectByMouse: true
                        color: Colors.magenta
                        cursorDelegate: settingsOrangeCaret
                        font.pixelSize: 11
                        maximumLength: 254
                        inputMethodHints: Qt.ImhEmailCharactersOnly
                    }
                }
                Text {
                    width: parent.width
                    text: "DEFAULT PHONE"
                    color: Colors.cyan
                    font.pixelSize: 9
                }
                Rectangle {
                    width: parent.width
                    height: 36
                    color: Colors.dark
                    border.color: Colors.orange
                    TextInput {
                        id: accountPhoneInput
                        anchors.fill: parent
                        anchors.margins: 5
                        clip: true
                        selectByMouse: true
                        color: Colors.magenta
                        cursorDelegate: settingsOrangeCaret
                        font.pixelSize: 11
                        maximumLength: 24
                        inputMethodHints: Qt.ImhDialableCharactersOnly
                    }
                }
                ActionButton {
                    width: parent.width
                    height: 36
                    label: "SAVE CONTACT"
                    accentColor: Colors.green
                    labelPixelSize: 9
                    interactive: appSelector.identitySnapshot.writable
                                 && SocialAccountDetailsStore.state === "ready"
                                 && appSelector.accountEditorIdentityId ===
                                    appSelector.identitySnapshot.activeId
                    onTriggered: SocialAccountDetailsStore.saveContact(
                        appSelector.identitySnapshot.activeId,
                        accountEmailInput.text, accountPhoneInput.text)
                }
                Text {
                    width: parent.width
                    visible: SocialAccountDetailsStore.state !== "ready"
                             || SocialAccountDetailsStore.errorCode !== ""
                    text: SocialAccountDetailsStore.state === "saving"
                          ? "Saving details..."
                          : (SocialAccountDetailsStore.errorCode || "Loading details...")
                    color: Colors.orange
                    font.pixelSize: 9
                    wrapMode: Text.WrapAnywhere
                }
                ActionButton {
                    width: parent.width
                    height: 33
                    repeatArtwork: true; label: "RELOAD DETAILS"
                    repeatLifecycle: SocialAccountDetailsStore.readbackLifecycle ?? null
                    accentColor: Colors.yellow
                    labelPixelSize: 9
                    contentPadding: 3
                    interactive: SocialAccountDetailsStore.state === "error"
                                 || SocialAccountDetailsStore.errorCode !== ""
                    onTriggered: SocialAccountDetailsStore.refresh()
                }
                Rectangle {
                    width: parent.width
                    height: 1
                    color: Colors.cyan
                }
                // Keep account name management at the BOTTOM of the identity
                // column. Collapsed by default so contact and identity
                // controls stay visible without scrolling through services.
                ActionButton {
                    width: parent.width
                    height: 36
                    label: appSelector.accountManagerOpen
                           ? "▾ CLOSE ACCOUNT NAMES"
                           : "▸ ACCOUNT NAMES"
                    labelPixelSize: 9
                    contentPadding: 3
                    accentColor: Colors.orange
                    onTriggered: {
                        appSelector.accountManagerOpen =
                            !appSelector.accountManagerOpen;
                        if (!appSelector.accountManagerOpen)
                            appSelector.accountAppPickerOpen = false;
                    }
                }
                Column {
                    id: accountNameManager
                    width: parent.width
                    spacing: 12
                    visible: appSelector.accountManagerOpen

                Text {
                    width: parent.width
                    text: "ACCOUNT NAMES"
                    color: Colors.orange
                    font.bold: true
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                }
                // The closed picker consumes one row instead of 32 stacked
                // buttons. On open it shows the entire canonical service list,
                // not just the old eight matching entries.
                ActionButton {
                    width: parent.width
                    height: 36
                    label: appSelector.accountAppPickerOpen
                           ? "▴ CLOSE APP LIST"
                           : (appSelector.accountSelectedServiceId === ""
                              ? "▾ CHOOSE APP (32)"
                              : "▾ " + appSelector.accountSelectedServiceId.toUpperCase())
                    // Closed: dark background with orange text, border and
                    // halo. Expanded: shared selected-state yellow fill with
                    // magenta text, border and selected glow.
                    idleFillColor: Colors.dark
                    accentColor: appSelector.accountAppPickerOpen
                                 ? Colors.magenta : Colors.orange
                    selected: appSelector.accountAppPickerOpen
                    labelPixelSize: 9
                    contentPadding: 3
                    interactive: appSelector.identitySnapshot.writable
                    onTriggered: appSelector.accountAppPickerOpen =
                        !appSelector.accountAppPickerOpen
                }
                Column {
                    width: parent.width
                    spacing: 5
                    visible: appSelector.accountAppPickerOpen

                    Rectangle {
                        width: parent.width
                        height: 33
                        color: Colors.dark
                        border.color: Colors.orange
                        TextInput {
                            id: accountServiceSearchInput
                            anchors.fill: parent
                            anchors.margins: 5
                            color: Colors.magenta
                            cursorDelegate: settingsOrangeCaret
                            clip: true
                            selectByMouse: true
                            font.pixelSize: 11
                            maximumLength: 40
                        }
                    }
                    Rectangle {
                        id: accountAppPickerViewport
                        width: parent.width
                        height: Math.min(234, appSelector.matchingAccountServices(
                            accountServiceSearchInput.text).length * 31 + 6)
                        color: Colors.dark
                        border.color: Colors.cyan

                        Flickable {
                            id: accountAppFlickable
                            anchors.fill: parent
                            // Reserve a real lane for the star track so the
                            // faded app labels cannot sit underneath it.
                            anchors.rightMargin: 22
                            contentWidth: width
                            contentHeight: accountAppList.height + 8
                            flickableDirection: Flickable.VerticalFlick
                            boundsBehavior: Flickable.StopAtBounds
                            clip: true

                            Column {
                                id: accountAppList
                                width: parent.width
                                spacing: 1
                                Repeater {
                                    model: appSelector.matchingAccountServices(
                                        accountServiceSearchInput.text)
                                    delegate: ActionButton {
                                        required property var modelData
                                        readonly property int savedNames:
                                            appSelector.accountNamesFor(
                                                modelData.id).length
                                        width: accountAppList.width
                                        height: 30
                                        label: appSelector.messagingApps[
                                            modelData.serviceIndex].name
                                            + (savedNames ? " (" + savedNames + ")"
                                                          : " // NOT ADDED")
                                        labelPixelSize: 9
                                        labelMinimumPixelSize: 8
                                        contentPadding: 2
                                        selected: appSelector.accountSelectedServiceId ===
                                                  modelData.id
                                        // A faded app is not yet recorded
                                        // here. It stays selectable so the
                                        // first name can be added; never
                                        // infer real provider login state.
                                        available: savedNames > 0
                                        unavailableOpacity: 0.38
                                        interactive: appSelector.identitySnapshot.writable
                                        onTriggered: appSelector.selectAccountService(
                                            modelData.id)
                                    }
                                }
                            }
                        }

                        // The existing shared component owns pointer, wheel,
                        // drag and keyboard navigation. It attaches to this
                        // viewport, NOT the outer identity-pane Flickable.
                        NeonScrollBar {
                            flickable: accountAppFlickable
                            geometryHost: accountAppPickerViewport
                            geometryMode: "box"
                            handleStyle: "star"
                            starSceneGraphRenderer: true
                            railColor: Colors.cyan
                            handleColor: Colors.magenta
                            reserveSpace: false
                            rightInset: 2
                            nestedScrollMode: "contain"
                            visibilityMode: "auto"
                        }
                    }
                    Text {
                        width: parent.width
                        text: "FADED = NO NAME SAVED HERE. SELECT TO ADD."
                        color: Colors.orange
                        font.pixelSize: 9
                        wrapMode: Text.WordWrap
                    }
                }
                // Meeting client aliases belong to the same Social identity
                // metadata writer, but Zoom is NOT a 33rd messaging rail app.
                ActionButton {
                    width: parent.width
                    height: 34
                    label: appSelector.accountSelectedServiceId === "zoom"
                           ? "ZOOM // ACCOUNT NAMES SELECTED"
                           : "ZOOM // MANAGE ACCOUNT NAMES"
                    accentColor: Colors.cyan
                    labelPixelSize: 9
                    contentPadding: 3
                    selected: appSelector.accountSelectedServiceId === "zoom"
                    interactive: appSelector.identitySnapshot.writable
                    onTriggered: appSelector.selectAccountService("zoom")
                }
                Text {
                    width: parent.width
                    visible: appSelector.accountSelectedServiceId === "zoom"
                    text: "Zoom account names are labels only. Sign in through Zoom. Camera cannot verify account connection."
                    color: Colors.orange
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
                Text {
                    width: parent.width
                    visible: appSelector.accountSelectedServiceId !== ""
                    text: "ACCOUNT NAMES // LOCAL ONLY"
                    color: Colors.cyan
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
                Text {
                    width: parent.width
                    visible: appSelector.accountSelectedServiceId !== ""
                    text: "Names belong to this Post-Apollo identity. They are not sign-ins."
                    color: Colors.white
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
                ListView {
                    width: parent.width
                    height: Math.min(180, appSelector.accountNamesFor(
                        appSelector.accountSelectedServiceId).length * 33)
                    visible: appSelector.accountSelectedServiceId !== ""
                             && appSelector.accountNamesFor(
                                 appSelector.accountSelectedServiceId).length > 0
                    model: appSelector.accountNamesFor(
                        appSelector.accountSelectedServiceId)
                    clip: true
                    spacing: 2
                    delegate: Row {
                        id: accountNameRow
                        required property var modelData
                        required property int index
                        width: ListView.view.width
                        height: 31
                        spacing: 3

                        // Row-level actions target the entry at its persisted
                        // position, not the previously selected account name.
                        ActionButton {
                            width: 28
                            height: parent.height
                            label: "↑"
                            accentColor: Colors.orange
                            labelPixelSize: 13
                            contentPadding: 1
                            interactive: appSelector.identitySnapshot.writable
                                         && SocialAccountDetailsStore.state === "ready"
                                         && appSelector.accountEditorIdentityId ===
                                            appSelector.identitySnapshot.activeId
                                         && accountNameRow.index > 0
                            onTriggered: SocialAccountDetailsStore.moveAccountName(
                                appSelector.identitySnapshot.activeId,
                                appSelector.accountSelectedServiceId,
                                accountNameRow.modelData.id, -1)
                        }
                        ActionButton {
                            width: Math.max(1, accountNameRow.width - 62)
                            height: parent.height
                            label: accountNameRow.modelData.label
                            labelPixelSize: 9
                            labelMinimumPixelSize: 8
                            contentPadding: 2
                            selected: appSelector.accountSelectedEntryId ===
                                      accountNameRow.modelData.id
                            interactive: appSelector.identitySnapshot.writable
                            onTriggered: appSelector.selectAccountEntry(
                                accountNameRow.modelData)
                        }
                        ActionButton {
                            width: 28
                            height: parent.height
                            label: "↓"
                            accentColor: Colors.orange
                            labelPixelSize: 13
                            contentPadding: 1
                            interactive: appSelector.identitySnapshot.writable
                                         && SocialAccountDetailsStore.state === "ready"
                                         && appSelector.accountEditorIdentityId ===
                                            appSelector.identitySnapshot.activeId
                                         && accountNameRow.index <
                                            appSelector.accountNamesFor(
                                                appSelector.accountSelectedServiceId).length - 1
                            onTriggered: SocialAccountDetailsStore.moveAccountName(
                                appSelector.identitySnapshot.activeId,
                                appSelector.accountSelectedServiceId,
                                accountNameRow.modelData.id, 1)
                        }
                    }
                }
                ActionButton {
                    width: parent.width
                    height: 32
                    visible: appSelector.accountSelectedServiceId !== ""
                    label: "+ NEW ACCOUNT NAME"
                    labelPixelSize: 9
                    contentPadding: 3
                    interactive: appSelector.identitySnapshot.writable
                    onTriggered: {
                        appSelector.accountSelectedEntryId = "";
                        appSelector.pendingAccountRemovalId = "";
                        accountLabelInput.text = "";
                    }
                }
                Text {
                    width: parent.width
                    visible: appSelector.accountSelectedServiceId !== ""
                    text: appSelector.accountSelectedEntryId === ""
                          ? "NEW NAME // NO SECRETS"
                          : "EDIT SELECTED NAME"
                    color: Colors.cyan
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
                Rectangle {
                    width: parent.width
                    height: 36
                    visible: appSelector.accountSelectedServiceId !== ""
                    color: Colors.dark
                    border.color: Colors.orange
                    TextInput {
                        id: accountLabelInput
                        anchors.fill: parent
                        anchors.margins: 5
                        color: Colors.magenta
                        cursorDelegate: settingsOrangeCaret
                        clip: true
                        selectByMouse: true
                        font.pixelSize: 11
                        maximumLength: 48
                    }
                }
                ActionButton {
                    width: parent.width
                    height: 36
                    label: appSelector.accountSelectedEntryId === ""
                           ? "+ ACCOUNT NAME" : "SAVE ACCOUNT NAME"
                    accentColor: appSelector.accountSelectedEntryId === ""
                                 ? Colors.magenta : Colors.cyan
                    labelPixelSize: 9
                    labelMinimumPixelSize: 8
                    contentPadding: 3
                    interactive: appSelector.identitySnapshot.writable
                                 && SocialAccountDetailsStore.state === "ready"
                                 && appSelector.accountSelectedServiceId !== ""
                                 && accountLabelInput.text.trim() !== ""
                                 && appSelector.accountEditorIdentityId ===
                                    appSelector.identitySnapshot.activeId
                    onTriggered: {
                        appSelector.pendingAccountRemovalId = "";
                        if (appSelector.accountSelectedEntryId === "")
                            SocialAccountDetailsStore.addAccountName(
                                appSelector.identitySnapshot.activeId,
                                appSelector.accountSelectedServiceId,
                                accountLabelInput.text);
                        else
                            SocialAccountDetailsStore.renameAccountName(
                                appSelector.identitySnapshot.activeId,
                                appSelector.accountSelectedServiceId,
                                appSelector.accountSelectedEntryId,
                                accountLabelInput.text);
                    }
                }
                ActionButton {
                    width: parent.width
                    height: 33
                    visible: appSelector.accountSelectedServiceId !== ""
                             && appSelector.accountSelectedEntryId !== ""
                    label: appSelector.pendingAccountRemovalId ===
                           appSelector.accountSelectedEntryId
                           ? "CONFIRM REMOVE NAME" : "REMOVE ACCOUNT NAME"
                    labelPixelSize: 9
                    contentPadding: 3
                    interactive: appSelector.identitySnapshot.writable
                                 && SocialAccountDetailsStore.state === "ready"
                    onTriggered: {
                        if (appSelector.pendingAccountRemovalId !==
                                appSelector.accountSelectedEntryId) {
                            appSelector.pendingAccountRemovalId =
                                appSelector.accountSelectedEntryId;
                            return;
                        }
                        appSelector.pendingAccountRemovalId = "";
                        SocialAccountDetailsStore.removeAccountName(
                            appSelector.identitySnapshot.activeId,
                            appSelector.accountSelectedServiceId,
                            appSelector.accountSelectedEntryId);
                    }
                }
                Rectangle {
                    width: parent.width
                    height: 1
                    color: Colors.cyan
                }
                Text {
                    width: parent.width
                    text: "BROWSER SIGN-IN // MANUAL"
                    color: Colors.cyan
                    font.bold: true
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
                }
                Text {
                    width: parent.width
                    text: appSelector.browserWindowStatusText()
                    color: Colors.orange
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
                Text {
                    width: parent.width
                    text: "A running website window never proves login or an unexpired session."
                    color: Colors.white
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
                ActionButton {
                    width: parent.width
                    height: 33
                    label: "CHECK WINDOW"
                    labelPixelSize: 9
                    contentPadding: 3
                    interactive: appSelector.browserWindowActionAllowed
                                 && !appSelector.browserWindowInspectionBusy
                                 && appSelector.browserAccountServiceSupported(
                                        appSelector.accountSelectedServiceId)
                                 && appSelector.accountEditorIdentityId ===
                                    appSelector.identitySnapshot.activeId
                    onTriggered: appSelector.browserWindowCheckRequested(
                        appSelector.accountSelectedServiceId,
                        appSelector.identitySnapshot.activeId)
                }
                OpenButton {
                    width: parent.width
                    height: 36
                    label: "OPEN SIGN-IN WINDOW"
                    labelPixelSize: 9
                    labelMinimumPixelSize: 8
                    interactive: appSelector.browserWindowActionAllowed
                                 && appSelector.browserAccountServiceSupported(
                                        appSelector.accountSelectedServiceId)
                                 && appSelector.accountEditorIdentityId ===
                                    appSelector.identitySnapshot.activeId
                    onTriggered: appSelector.browserOpenSignInRequested(
                        appSelector.accountSelectedServiceId,
                        appSelector.identitySnapshot.activeId)
                }
                Text {
                    width: parent.width
                    text: "The provider website owns sign-in and reconnection. No cookies are inspected."
                    color: Colors.white
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
                Rectangle {
                    width: parent.width
                    height: 1
                    visible: appSelector.accountSelectedServiceId === "telegram"
                    color: Colors.cyan
                }
                Text {
                    width: parent.width
                    visible: appSelector.accountSelectedServiceId === "telegram"
                    text: appSelector.telegramIdentityModeActive
                          ? "TELEGRAM // PRIVATE ACCOUNT" : "TELEGRAM // SHARED SESSION"
                    color: Colors.cyan
                    font.bold: true
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
                }
                Text {
                    width: parent.width
                    visible: appSelector.accountSelectedServiceId === "telegram"
                    text: appSelector.telegramIdentityModeActive
                          ? "Only this selected identity's private Telegram session is used. New identities start signed out. The old shared Telegram account remains untouched."
                          : "Telegram uses one legacy personal session. Switching Post-Apollo identities does not switch Telegram accounts."
                    color: Colors.white
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
                Text {
                    width: parent.width
                    visible: appSelector.accountSelectedServiceId === "telegram"
                    text: appSelector.sharedTelegramStatusText()
                    color: Colors.orange
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
                ActionButton {
                    width: parent.width
                    height: 36
                    visible: appSelector.accountSelectedServiceId === "telegram"
                    label: appSelector.telegramIdentityModeActive
                           ? "USE SHARED TELEGRAM" : "USE PRIVATE TELEGRAM ACCOUNTS"
                    labelPixelSize: 9
                    labelMinimumPixelSize: 8
                    contentPadding: 3
                    interactive: appSelector.identitySnapshot.writable
                                 && appSelector.telegramIsolationToggleAllowed
                    onTriggered: appSelector.telegramIdentityModeToggleRequested()
                }
                Text {
                    width: parent.width
                    visible: appSelector.accountSelectedServiceId === "telegram"
                    text: "TELEGRAM APP CREDENTIALS // INSIDE SOCIAL"
                    color: Colors.cyan
                    font.bold: true
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
                }
                Text {
                    width: parent.width
                    visible: appSelector.accountSelectedServiceId === "telegram"
                    text: "Universal API keys work across local identities. Optional identity API keys are used only when that identity's private Telegram account is active. Keys do not automatically sign in an account."
                    color: Colors.white
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
                ActionButton {
                    width: parent.width
                    height: 34
                    visible: appSelector.accountSelectedServiceId === "telegram"
                    label: "CONFIGURE UNIVERSAL API KEYS"
                    labelPixelSize: 9
                    labelMinimumPixelSize: 8
                    contentPadding: 3
                    interactive: appSelector.identitySnapshot.writable
                                 && appSelector.accountEditorIdentityId ===
                                    appSelector.identitySnapshot.activeId
                                 && !appSelector.sharedTelegramLoginInProgress
                    onTriggered:
                        appSelector.sharedTelegramApplicationKeysRequested("universal")
                }
                ActionButton {
                    width: parent.width
                    height: 34
                    visible: appSelector.accountSelectedServiceId === "telegram"
                    label: "OPTIONAL IDENTITY API KEYS"
                    labelPixelSize: 9
                    labelMinimumPixelSize: 8
                    contentPadding: 3
                    interactive: appSelector.identitySnapshot.writable
                                 && appSelector.accountEditorIdentityId ===
                                    appSelector.identitySnapshot.activeId
                                 && !appSelector.sharedTelegramLoginInProgress
                    onTriggered:
                        appSelector.sharedTelegramApplicationKeysRequested("identity")
                }
                Text {
                    width: parent.width
                    visible: appSelector.accountSelectedServiceId === "telegram"
                    text: "Telegram alone issues new application keys. If Post-Apollo's universal keys are already configured, you do not need to register another app."
                    color: Colors.orange
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
                OpenButton {
                    width: parent.width
                    height: 33
                    visible: appSelector.accountSelectedServiceId === "telegram"
                    label: "OPEN TELEGRAM"
                    labelPixelSize: 9
                    interactive: appSelector.identitySnapshot.writable
                                 && appSelector.accountEditorIdentityId ===
                                    appSelector.identitySnapshot.activeId
                    onTriggered: appSelector.sharedTelegramOpenRequested()
                }
                ActionButton {
                    width: parent.width
                    height: 33
                    visible: appSelector.accountSelectedServiceId === "telegram"
                    label: "RECHECK SHARED TELEGRAM"
                    labelPixelSize: 9
                    labelMinimumPixelSize: 8
                    contentPadding: 3
                    interactive: appSelector.identitySnapshot.writable
                                 && appSelector.accountEditorIdentityId ===
                                    appSelector.identitySnapshot.activeId
                                 && appSelector.sharedTelegramActive
                                 && !appSelector.sharedTelegramLoginInProgress
                                 && appSelector.sharedTelegramBackendMode !== "PROBING"
                    onTriggered: appSelector.sharedTelegramRecheckRequested()
                }
                Text {
                    width: parent.width
                    text: "AUTHENTICATION // NOT CONNECTED BY THESE CONTROLS"
                    color: Colors.orange
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
                Text {
                    width: parent.width
                    text: "Existing Telegram and browser sign-in paths stay unchanged."
                    color: Colors.white
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
                } // accountNameManager (collapsed dropdown)
                    }
                }
            }

            // Chat-feed-sized organization workspace. Independent scrolling
            // means app edits do not lose the chosen family or identity.
            Rectangle {
                id: settingsEditorPane
                width: Math.max(1, parent.width - settingsIdentityPane.width)
                height: parent.height
                color: Colors.black

                Row {
                    anchors.fill: parent
                    spacing: 0

                    Rectangle {
                        id: settingsFamilyPane
                        width: Math.min(parent.width,
                                        Math.max(170, Math.round(parent.width * 0.36)))
                        height: parent.height
                        color: Colors.black
                        border.width: 1
                        border.color: Colors.cyan

                        Flickable {
                            anchors.fill: parent
                            contentWidth: width
                            contentHeight: settingsColumn.height + 24
                            flickableDirection: Flickable.VerticalFlick
                            boundsBehavior: Flickable.StopAtBounds
                            clip: true

                            Column {
                                id: settingsColumn
                                anchors.top: parent.top
                                anchors.topMargin: 12
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: Math.max(1, parent.width - 16)
                                spacing: 12
                Text {
                    width: parent.width
                    text: "BUTTON FAMILIES"
                    color: Colors.cyan
                    font.pixelSize: 9
                    font.bold: true
                    wrapMode: Text.WordWrap
                }
                Text {
                    width: parent.width
                    text: "Active: " + appSelector.identitySnapshot.activeName
                    color: Colors.white
                    font.pixelSize: 9
                    wrapMode: Text.WrapAnywhere
                }
                ActionButton {
                    width: parent.width
                    height: 36
                    label: appSelector.editingFamilies ? "CLOSE EDIT" : "EDIT FAMILIES"
                    // Editing is an open/active mode, not a destructive action.
                    // Reuse shared selected styling: yellow fill and magenta
                    // text, border and glow; closed edit stays cyan on dark.
                    accentColor: Colors.cyan
                    selected: appSelector.editingFamilies
                    labelPixelSize: 9
                    contentPadding: 3
                    interactive: appSelector.identitySnapshot.writable
                    onTriggered: {
                        appSelector.editingFamilies = !appSelector.editingFamilies;
                        appSelector.familyEditorIdentityId =
                            appSelector.identitySnapshot.activeId;
                        appSelector.editedFamilyId = "";
                        appSelector.editedAppId = "";
                        appSelector.removalTargetFamilyId = "";
                        appSelector.resetFamilyRemovalConfirmation();
                        familyNameInput.text = "";
                        familySearchInput.text = "";
                    }
                }
                                Column {
                                    width: parent.width
                                    spacing: 8
                                    visible: appSelector.editingFamilies
                    Text {
                        width: parent.width
                        text: "SELECT FAMILY"
                        color: Colors.cyan
                        font.pixelSize: 9
                        wrapMode: Text.WordWrap
                    }
                    Repeater {
                        model: appSelector.identitySnapshot.familyOptions || []
                        delegate: Row {
                            id: familyOptionRow
                            required property var modelData
                            width: settingsColumn.width
                            height: 33
                            spacing: 3

                            ActionButton {
                                width: 28
                                height: parent.height
                                objectName:"socialManualFamilyUp_"+familyOptionRow.modelData.id
                                label: "↑"
                                accentColor: Colors.orange
                                labelPixelSize: 13
                                contentPadding: 1
                                interactive: appSelector.identitySnapshot.writable
                                             && appSelector.familyEditorIdentityId ===
                                                appSelector.identitySnapshot.activeId
                                             && !appSelector.familyCreatePending
                                             && familyOptionRow.modelData.orderIndex > 0
                                onTriggered: SocialIdentityStore.reorderFamily(
                                    familyOptionRow.modelData.id, -1)
                            }
                            ActionButton {
                                width: Math.max(1, familyOptionRow.width - 62)
                                height: parent.height
                                objectName:"socialManualFamilySelect_"+familyOptionRow.modelData.id
                                label: familyOptionRow.modelData.title
                                labelPixelSize: 9
                                labelMinimumPixelSize: 8
                                contentPadding: 2
                                selected: appSelector.editedFamilyId ===
                                          familyOptionRow.modelData.id
                                interactive: appSelector.identitySnapshot.writable
                                             && appSelector.familyEditorIdentityId ===
                                                appSelector.identitySnapshot.activeId
                                onTriggered: {
                                    appSelector.editedFamilyId = familyOptionRow.modelData.id;
                                    appSelector.removalTargetFamilyId = "";
                                    appSelector.resetFamilyRemovalConfirmation();
                                    familyNameInput.text = familyOptionRow.modelData.title;
                                }
                            }
                            ActionButton {
                                width: 28
                                height: parent.height
                                objectName:"socialManualFamilyDown_"+familyOptionRow.modelData.id
                                label: "↓"
                                accentColor: Colors.orange
                                labelPixelSize: 13
                                contentPadding: 1
                                interactive: appSelector.identitySnapshot.writable
                                             && appSelector.familyEditorIdentityId ===
                                                appSelector.identitySnapshot.activeId
                                             && !appSelector.familyCreatePending
                                             && familyOptionRow.modelData.orderIndex <
                                                familyOptionRow.modelData.familyCount - 1
                                onTriggered: SocialIdentityStore.reorderFamily(
                                    familyOptionRow.modelData.id, 1)
                            }
                        }
                    }
                    Text {
                        width: parent.width
                        visible: appSelector.identitySnapshot.familyOptions.length === 0
                        text: "NO FAMILIES"
                        color: Colors.orange
                        font.pixelSize: 9
                    }
                    Text {
                        width: parent.width
                        text: "FAMILY NAME"
                        color: Colors.cyan
                        font.pixelSize: 9
                    }
                    Rectangle {
                        width: parent.width
                        height: 36
                        color: Colors.dark
                        border.width: 1
                        border.color: Colors.orange
                        TextInput {
                            id: familyNameInput
                            anchors.fill: parent
                            anchors.margins: 5
                            font.family: "GohuFont 11 Nerd Font Mono"
                            font.pixelSize: 11
                            color: Colors.magenta
                            cursorDelegate: settingsOrangeCaret
                            clip: true
                            selectByMouse: true
                            maximumLength: 32
                        }
                    }
                    ActionButton {
                        width: parent.width
                        height: 34
                        label: "+ FAMILY"
                        accentColor: Colors.magenta
                        labelPixelSize: 9
                        contentPadding: 3
                        interactive: appSelector.identitySnapshot.writable
                                     && familyNameInput.text.trim().length > 0
                                     && appSelector.identitySnapshot.familyOptions.length < 20
                                     && appSelector.familyEditorIdentityId ===
                                        appSelector.identitySnapshot.activeId
                                     && !appSelector.familyCreatePending
                        onTriggered: {
                            // The ID is derived from the validated store snapshot.
                            // Show the new selection only after storage confirms the save.
                            var newId = "family-" + appSelector.identitySnapshot.nextFamilyId;
                            if (SocialIdentityStore.createFamily(familyNameInput.text)) {
                                appSelector.pendingNewFamilyId = newId;
                                appSelector.familyCreatePending = true;
                            }
                        }
                    }
                    ActionButton {
                        width: parent.width
                        height: 34
                        label: "RENAME"
                        accentColor: Colors.orange
                        labelPixelSize: 9
                        contentPadding: 3
                        interactive: appSelector.identitySnapshot.writable
                                     && appSelector.familyIsSelected()
                                     && familyNameInput.text.trim().length > 0
                        onTriggered: SocialIdentityStore.renameFamily(
                            appSelector.editedFamilyId, familyNameInput.text)
                    }
                    Rectangle {
                        width: parent.width
                        height: 1
                        color: Colors.cyan
                    }
                    Text {
                        width: parent.width
                        text: "REMOVE FAMILY"
                        color: Colors.orange
                        font.pixelSize: 9
                        font.bold: true
                        wrapMode: Text.WordWrap
                    }
                    Text {
                        width: parent.width
                        visible: appSelector.familyIsSelected()
                        text: appSelector.selectedFamilyOption()
                              ? (appSelector.selectedFamilyOption().count
                                 + " assigned apps") : ""
                        color: Colors.white
                        font.pixelSize: 9
                        wrapMode: Text.WrapAnywhere
                    }
                    Text {
                        width: parent.width
                        visible: appSelector.selectedFamilyOption() !== null
                                 && appSelector.selectedFamilyOption().count > 0
                        text: "REHOME TO"
                        color: Colors.cyan
                        font.pixelSize: 9
                        wrapMode: Text.WordWrap
                    }
                    Repeater {
                        model: appSelector.selectedFamilyOption()
                               && appSelector.selectedFamilyOption().count > 0
                               ? appSelector.rehomeFamilyOptions() : []
                        delegate: ActionButton {
                            required property var modelData
                            width: settingsColumn.width
                            height: 32
                            label: modelData.title
                            labelPixelSize: 9
                            labelMinimumPixelSize: 8
                            contentPadding: 3
                            selected: appSelector.removalTargetFamilyId === modelData.id
                            interactive: appSelector.identitySnapshot.writable
                                         && appSelector.familyIsSelected()
                            onTriggered: {
                                appSelector.removalTargetFamilyId = modelData.id;
                                appSelector.resetFamilyRemovalConfirmation();
                            }
                        }
                    }
                    Text {
                        width: parent.width
                        visible: appSelector.selectedFamilyOption() !== null
                                 && appSelector.selectedFamilyOption().count > 0
                                 && appSelector.rehomeFamilyOptions().length === 0
                        text: "CREATE ANOTHER FAMILY FIRST"
                        color: Colors.orange
                        font.pixelSize: 9
                        wrapMode: Text.WordWrap
                    }
                    Text {
                        width: parent.width
                        visible: appSelector.familyIsSelected()
                        text: appSelector.selectedFamilyOption()
                              && appSelector.selectedFamilyOption().count > 0
                              ? "Apps append to destination. Hidden stays hidden."
                              : "Empty family: no apps to move."
                        color: Colors.white
                        font.pixelSize: 9
                        wrapMode: Text.WordWrap
                    }
                    ActionButton {
                        width: parent.width
                        height: 36
                        label: appSelector.familyRemovalConfirmationMatches()
                               ? "CONFIRM REMOVE" : "REMOVE FAMILY"
                        // Destructive action remains two-step confirmed; only
                        // the button's red identity/pressed styling changes.
                        destructive: true
                        accentColor: Colors.red
                        labelPixelSize: 9
                        labelMinimumPixelSize: 8
                        contentPadding: 3
                        interactive: appSelector.identitySnapshot.writable
                                     && appSelector.familyCanBeRemoved()
                                     && !appSelector.familyCreatePending
                        onTriggered: {
                            if (!appSelector.familyCanBeRemoved()) return;
                            var family = appSelector.selectedFamilyOption();
                            if (!family) return;
                            var destination = family.count > 0
                                ? appSelector.removalTargetFamilyId : "";
                            if (!appSelector.familyRemovalConfirmationMatches()) {
                                appSelector.removalConfirmIdentityId =
                                    appSelector.identitySnapshot.activeId;
                                appSelector.removalConfirmFamilyId =
                                    appSelector.editedFamilyId;
                                appSelector.removalConfirmTargetId = destination;
                            } else {
                                // Store validation independently enforces rehome.
                                if (SocialIdentityStore.removeFamily(
                                        appSelector.editedFamilyId, destination))
                                    appSelector.resetFamilyRemovalConfirmation();
                            }
                        }
                    }
                    Text {
                        width: parent.width
                        visible: SocialIdentityStore.familyActionError !== ""
                        text: "FAMILY: " + SocialIdentityStore.familyActionError
                        color: Colors.orange
                        font.pixelSize: 9
                        wrapMode: Text.WrapAnywhere
                    }
                    Rectangle {
                        width: parent.width
                        height: 1
                        color: Colors.cyan
                    }
                                } // end family editing actions

                // Browser session mode is a global session setting, not an
                // account nickname. Keep it independently accessible below
                // the family operations in the middle settings column.
                Rectangle {
                    width: parent.width
                    height: 1
                    color: Colors.cyan
                }
                Text {
                    width: parent.width
                    text: "BROWSER SESSIONS"
                    color: Colors.cyan
                    font.bold: true
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
                }
                Text {
                    width: parent.width
                    text: appSelector.isolatedBrowserModeActive
                          ? "ISOLATED // EACH IDENTITY HAS NEW, SEPARATE BROWSER SIGN-IN"
                          : "LEGACY // CURRENT BROWSER ACCOUNTS ARE SHARED"
                    color: Colors.white
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
                Text {
                    width: parent.width
                    text: "This session only. Existing profiles stay untouched. New profiles start signed out."
                    color: Colors.orange
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
                ActionButton {
                    width: parent.width
                    height: 36
                    label: appSelector.isolatedBrowserModeActive
                           ? "USE LEGACY BROWSERS" : "USE ISOLATED BROWSERS"
                    accentColor: Colors.magenta
                    labelPixelSize: 9
                    labelMinimumPixelSize: 8
                    contentPadding: 3
                    interactive: appSelector.isolatedBrowserToggleAllowed
                                 && appSelector.identitySnapshot.writable
                    onTriggered: appSelector.isolatedBrowserModeToggleRequested()
                }
                Text {
                    width: parent.width
                    text: "SETUP NOTES ONLY. A label does not connect or sign in."
                    color: Colors.white
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }

                            }
                        }
                    }

                    Rectangle {
                        id: settingsAppPane
                        width: Math.max(1, parent.width - settingsFamilyPane.width)
                        height: parent.height
                        color: Colors.black
                        border.width: 1
                        border.color: Colors.cyan

                        Flickable {
                            anchors.fill: parent
                            contentWidth: width
                            contentHeight: settingsAppsColumn.height + 24
                            flickableDirection: Flickable.VerticalFlick
                            boundsBehavior: Flickable.StopAtBounds
                            clip: true

                            Column {
                                id: settingsAppsColumn
                                anchors.top: parent.top
                                anchors.topMargin: 12
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: Math.max(1, parent.width - 20)
                                spacing: 12

                                Text {
                                    width: parent.width
                                    text: "APP ORGANIZATION"
                                    color: Colors.orange
                                    font.pixelSize: 13
                                    font.bold: true
                                    wrapMode: Text.WordWrap
                                }
                                Text {
                                    width: parent.width
                                    text: "Saved edits update the live rail on the left."
                                    color: Colors.white
                                    font.pixelSize: 11
                                    wrapMode: Text.WordWrap
                                }
                                Column {
                                    width: parent.width
                                    spacing: 8
                                    visible: appSelector.editingFamilies
                    Text {
                        width: parent.width
                        text: "MOVE APP"
                        color: Colors.cyan
                        font.pixelSize: 9
                    }
                    Text {
                        width: parent.width
                        text: "Select a family above, then search for an app."
                        color: Colors.white
                        font.pixelSize: 9
                        wrapMode: Text.WordWrap
                    }
                    Rectangle {
                        width: parent.width
                        height: 36
                        color: Colors.dark
                        border.width: 1
                        border.color: Colors.orange
                        TextInput {
                            id: familySearchInput
                            anchors.fill: parent
                            anchors.margins: 5
                            font.family: "GohuFont 11 Nerd Font Mono"
                            font.pixelSize: 11
                            color: Colors.magenta
                            cursorDelegate: settingsOrangeCaret
                            clip: true
                            selectByMouse: true
                            maximumLength: 40
                        }
                    }
                    Text {
                        width: parent.width
                        text: "First 8 matches"
                        color: Colors.white
                        font.pixelSize: 9
                    }
                    Repeater {
                        model: appSelector.matchingFamilyApps(familySearchInput.text)
                        delegate: Row {
                            id: organizationAppRow
                            required property var modelData
                            width: settingsAppsColumn.width
                            height: 32
                            spacing: 3

                            // Apps outside the selected family can still be
                            // selected and moved, but only apps IN this
                            // family can be reordered here.
                            ActionButton {
                                width: 28
                                height: parent.height
                                objectName:"socialManualAppUp_"+organizationAppRow.modelData.id
                                label: "↑"
                                accentColor: Colors.orange
                                labelPixelSize: 13
                                contentPadding: 1
                                interactive: appSelector.identitySnapshot.writable
                                             && appSelector.familyIsSelected()
                                             && organizationAppRow.modelData.familyId ===
                                                appSelector.editedFamilyId
                                             && organizationAppRow.modelData.orderIndex > 0
                                onTriggered: SocialIdentityStore.reorderApp(
                                    organizationAppRow.modelData.familyId,
                                    organizationAppRow.modelData.id, -1)
                            }
                            ActionButton {
                                width: Math.max(1, organizationAppRow.width - 62)
                                height: parent.height
                                label: appSelector.messagingApps[
                                    organizationAppRow.modelData.serviceIndex].name
                                labelPixelSize: 9
                                labelMinimumPixelSize: 8
                                contentPadding: 2
                                selected: appSelector.editedAppId ===
                                          organizationAppRow.modelData.id
                                interactive: appSelector.identitySnapshot.writable
                                             && appSelector.familyEditorIdentityId ===
                                                appSelector.identitySnapshot.activeId
                                onTriggered: appSelector.editedAppId =
                                    organizationAppRow.modelData.id
                            }
                            ActionButton {
                                width: 28
                                height: parent.height
                                objectName:"socialManualAppDown_"+organizationAppRow.modelData.id
                                label: "↓"
                                accentColor: Colors.orange
                                labelPixelSize: 13
                                contentPadding: 1
                                interactive: appSelector.identitySnapshot.writable
                                             && appSelector.familyIsSelected()
                                             && organizationAppRow.modelData.familyId ===
                                                appSelector.editedFamilyId
                                             && organizationAppRow.modelData.orderIndex <
                                                organizationAppRow.modelData.siblingCount - 1
                                onTriggered: SocialIdentityStore.reorderApp(
                                    organizationAppRow.modelData.familyId,
                                    organizationAppRow.modelData.id, 1)
                            }
                        }
                    }
                    Text {
                        width: parent.width
                        visible: appSelector.matchingFamilyApps(familySearchInput.text).length === 0
                        text: "NO MATCH"
                        color: Colors.orange
                        font.pixelSize: 9
                    }
                    ActionButton {
                        width: parent.width
                        height: 36
                        label: "MOVE HERE"
                        accentColor: Colors.orange
                        labelPixelSize: 9
                        contentPadding: 3
                        interactive: appSelector.identitySnapshot.writable
                                     && appSelector.selectedAppNeedsMove()
                        onTriggered: SocialIdentityStore.moveAppToFamily(
                            appSelector.editedAppId, appSelector.editedFamilyId)
                    }
                    Text {
                        width: parent.width
                        visible: appSelector.selectedAppOption() !== null
                        text: appSelector.selectedAppOption()
                              ? ("IN: " + appSelector.selectedAppOption().familyTitle
                                 + (appSelector.selectedAppOption().hidden
                                    ? " / HIDDEN" : " / SHOWN")) : ""
                        color: Colors.white
                        font.pixelSize: 9
                        wrapMode: Text.WrapAnywhere
                    }
                    ActionButton {
                        width: parent.width
                        height: 34
                        label: appSelector.selectedAppOption()
                               && appSelector.selectedAppOption().hidden
                               ? "SHOW APP" : "HIDE APP"
                        // White identifies the HIDE action; the inverse SHOW
                        // remains cyan. Both use their existing reversible
                        // visibility handler, not destructive removal.
                        accentColor: appSelector.selectedAppOption()
                                     && !appSelector.selectedAppOption().hidden
                                     ? Colors.white : Colors.cyan
                        labelPixelSize: 9
                        contentPadding: 3
                        interactive: appSelector.identitySnapshot.writable
                                     && appSelector.selectedAppOption() !== null
                                     && appSelector.selectedAppOption().familyId !== ""
                        onTriggered: {
                            var app = appSelector.selectedAppOption();
                            if (app)
                                SocialIdentityStore.setAppHidden(
                                    app.id, !app.hidden);
                        }
                    }
                    Text {
                        width: parent.width
                        text: "Hidden apps keep their family and account."
                        color: Colors.white
                        font.pixelSize: 9
                        wrapMode: Text.WordWrap
                    }
                    Text {
                        width: parent.width
                        text: "Only button placement changes. Logins stay unchanged."
                        color: Colors.white
                        font.pixelSize: 9
                        wrapMode: Text.WordWrap
                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    property var companionTransitionGuard: null
    function toggleCompanion(name) {
        if (companionTransitionGuard && companionTransitionGuard(function() { appSelector.toggleCompanion(name); })) return;
        if (name==="settings") {
            appSelector.settingsOpen = !appSelector.settingsOpen;
        } else if (name==="phone") {
            const next = !appSelector.phoneOpen;
            appSelector.settingsOpen = false;
            appSelector.publisherOpen = false;
            appSelector.phoneOpen = next;
        } else if (name==="publisher") {
            const next = !appSelector.publisherOpen;
            appSelector.settingsOpen = false;
            appSelector.phoneOpen = false;
            appSelector.publisherOpen = next;
        }
    }

    // P1 Publisher stays in the SAME Social window, never in provider IDs.
    ActionButton {
        id: publisherFooter
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: phoneFooter.top
        anchors.bottomMargin: 4
        width: parent.width - 12
        height: 38
        label: "PUBLISHER"
        labelPixelSize: 10
        contentPadding: 2
        accentColor: Colors.magenta
        selected: appSelector.publisherOpen
        onTriggered: appSelector.toggleCompanion("publisher")
    }

    // A companion Phone control, separate from provider app IDs and local
    // Social identity/family metadata. No phone action executes on this click.
    ActionButton {
        id: phoneFooter
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: settingsFooter.top
        anchors.bottomMargin: 4
        width: parent.width - 12
        height: 38
        label: "PHONE"
        labelPixelSize: 10
        contentPadding: 2
        accentColor: Colors.green
        selected: appSelector.phoneOpen
        onTriggered: appSelector.toggleCompanion("phone")
    }

    // This entry point is always visible, independently of app scrolling and
    // status/error text. Its click must never activate a provider app index.
    SettingsButton {
        id: settingsFooter
        objectName:"socialSettingsFooter"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 6
        width: parent.width - 12
        height: 44
        label: "USER // SETTINGS"
        labelPixelSize: 8
        labelMinimumPixelSize: 8
        accentColor: Colors.cyan
        selected: appSelector.settingsOpen
        onTriggered: appSelector.toggleCompanion("settings")
    }

    // Keep launch errors visible in the selector even when the external
    // browser owns the rest of Social's click-through window.
    Text {
        id: statusMessage
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: publisherFooter.top
        anchors.margins: 6
        visible: appSelector.statusText !== ""
        text: appSelector.statusText
        wrapMode: Text.WrapAnywhere
        font.pixelSize: 9
        color: Colors.orange
        maximumLineCount: 7
        elide: Text.ElideRight
    }

}
