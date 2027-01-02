import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import "FinanceChassisPolicy.js" as FinanceChassisPolicy
import "../services/tesseract/ResizeCurve.js" as ResizeCurve
import "../components"
import "../services/finance" as FinanceServices

// FinanceW navigation scaffold only. No services, money data, or input editors.
PanelWindow {
    id: root

    property bool menuOpen: false
    property var geometryStore:null
    readonly property alias placementOwner:placement
    property bool diagnosticsOpen: false // Weather-style in-widget service inspector
    property bool fundingReviewOpen: false
    // Budget experiences are presentation choices over the SAME budget source.
    // Simple is the default; neither mode grants financial write authority.
    property string budgetExperienceMode: "simple"
    readonly property bool advancedOpen: budgetExperienceMode === "advanced"
    property string budgetSection: "budget"
    property bool keyboardActive: false
    property bool keyboardLock: false
    property bool relationshipFocusModeActive: false
    property bool relationshipFocused: false
    signal keyboardOwnershipRequested()

    readonly property string tomographFinanceBudgetState: financeBudget.state

    readonly property string tomographFinanceMarketState: marketService.state

    readonly property string tomographFinanceCrawlState: crawlService.state

    readonly property string tomographFinanceSecState: secService.state

    readonly property string tomographFinanceSecDocumentState: secDocumentService.state

    readonly property string tomographFinanceSecPriceState: secPriceService.state

    FinanceServices.FinanceOpeningHistoryService {
        id: openingHistory
        sourceKey: financeBudget.snapshot ? financeBudget.snapshot.sourceKey : ""
        month: financeBudget.selectedMonth
    }

    // Public Market source is isolated from the protected Budget services.
    FinanceServices.FinanceMarketReadService {
        id: marketService
        monitoring: root.menuOpen && root.selectedMainMode === "market"
    }

    // Separate saved-crawl reader; it never executes a spider inside Quickshell.
    FinanceServices.FinanceCrawlReadService {
        id: crawlService
        monitoring: root.menuOpen && root.selectedMainMode === "research"
                    && root.researchTool === "crawl"
    }

    FinanceServices.FinanceSecReadService {
        id: secService
        monitoring: root.menuOpen && root.selectedMainMode === "research"
                    && root.researchTool === "sec"
    }

    // Document inspection is explicitly requested for one selected filing.
    FinanceServices.FinanceSecDocumentReadService {
        id: secDocumentService
        secFeed: secService
        monitoring: root.menuOpen && root.selectedMainMode === "research"
                    && root.researchTool === "sec"
    }

    // Historical market context is opt-in; no price fetch until PRICE CONTEXT.
    FinanceServices.FinanceSecPriceReadService {
        id: secPriceService
        secFeed: secService
        monitoring: root.menuOpen && root.selectedMainMode === "research"
                    && root.researchTool === "sec"
    }

    Component {
        id: marketPaneComponent
        FinanceMarketPane {
            marketFeed: marketService
            stocksSessionEnabled: root.menuOpen && root.selectedMainMode === "market"
            displayLevel: root.chassisLevel
        }
    }

    FinanceServices.FinanceBudgetReadService {
        id: financeBudget
        monitoring: root.menuOpen
        onSnapshotChanged: root.fundingReviewOpen = false
    }

    FinanceServices.FinanceLocalDraftStore {
        id: financeDrafts
        sourceKey: financeBudget.snapshot ? financeBudget.snapshot.sourceKey : ""
        month: financeBudget.selectedMonth
        onDraftSaved: transactionDraftPane.clear()
    }

    FinanceServices.FinanceAllocationGateCheck {
        id: allocationGateCheck
    }

    FinanceServices.FinanceFundingWriteService {
        id: financeFundingWrite
        onSaved: {
            quickAddPane.clear();
            guidedFundingPane.clear();
            if(root.menuOpen)
                financeBudget.refresh();
        }
    }

    FinanceServices.FinanceAllocationWriteService {
        id: financeAllocationWrite
        onSaved: {
            financeBudgetGrid.reset();
            allocationPreviewPane.clear();
            if (root.menuOpen)
                financeBudget.refresh();
        }
    }

    FinanceServices.FinanceTransactionWriteService {
        id: financeWrite
        onSaved: {
            transactionDraftPane.clear();
            expenseCategoryPreviewPane.clear();
            if (root.menuOpen)
                financeBudget.refresh();
        }
    }

    FinanceServices.FinanceCategoryWriteService {
        id: financeCategoryWrite
        onSaved: {
            financeCategoriesPane.clearDraft();
            if(root.menuOpen)
                financeBudget.refresh();
        }
    }

    FinanceServices.FinanceCategoryGroupWriteService {
        id: financeCategoryGroupWrite
        onSaved: {
            financeCategoriesPane.clearGroupDraft();
            if(root.menuOpen)
                financeBudget.refresh();
        }
    }

    readonly property bool hasBudgetFeed:
        selectedMainMode === "budget" && selectedBudgetSubMode === "budget"
    // NO FEED for reserved/unimplemented pages. LIVE means an authenticated
    // read succeeded AND the local source remains reachable.
    readonly property string feedStatus:
        selectedMainMode === "research" && researchTool === "sec"
          ? (!menuOpen ? "IDLE"
             : secService.loading ? "READING"
             : secService.state === "failed" ? "ERROR"
             : secService.state === "ready" ? "SNAPSHOT" : "NO FEED")
        : selectedMainMode === "research" && researchTool === "candidates"
          ? (!menuOpen ? "IDLE"
             : candidateHost.previewState === "loading" ? "READING"
             : candidateHost.previewState === "failed" ? "ERROR"
             : candidateHost.previewState === "ready"
               && candidateHost.previewResult
               && (candidateHost.previewResult.secPresent
                   || candidateHost.previewResult.demoPresent)
               ? "SNAPSHOT" : "NO FEED")
        : selectedMainMode === "research"
          ? (!menuOpen ? "IDLE"
             : crawlService.loading ? "READING"
             : crawlService.state === "failed" ? "ERROR"
             : crawlService.state === "ready" ? "SNAPSHOT" : "NO FEED")
        : selectedMainMode === "market"
          ? (!menuOpen ? "IDLE"
             : marketService.loading ? "READING"
             : marketService.state === "failed" ? "ERROR"
             : marketService.live ? "SNAPSHOT" : "NO FEED")
        : selectedMainMode === "banking" ? "MANUAL"
        : !hasBudgetFeed ? "NO FEED"
        : !menuOpen ? "IDLE"
        : financeBudget.healthStatus === "offline" ? "OFFLINE"
        : financeBudget.state === "failed" ? "ERROR"
        : financeBudget.loading ? "READING"
        : financeBudget.state === "ready"
          && financeBudget.snapshot
          && financeBudget.healthStatus === "online" ? "LIVE"
        : "CHECK"
    // Live read-only view over existing Finance owners. DIAG never starts a
    // reader, replays a write, changes a selected mode or creates a service.
    function diagnosticsRowState(monitoring, state) {
        if (!monitoring) return "IDLE";
        if (state === "loading" || state === "busy") return "READING";
        if (state === "failed") return "ERROR";
        if (state === "ready") return "SNAPSHOT";
        if (state === "setup") return "SETUP";
        return "WAITING";
    }
    readonly property var diagnosticServiceRows: [
        {
            label:"BUDGET / ACTUAL",
            state:!root.menuOpen ? "IDLE"
                : financeBudget.healthStatus === "offline" ? "OFFLINE"
                : financeBudget.state === "failed" ? "ERROR"
                : financeBudget.loading ? "READING"
                : financeBudget.state === "ready"
                  && financeBudget.snapshot
                  && financeBudget.healthStatus === "online" ? "LIVE"
                : "WAITING",
            age:"--"
        },
        {
            label:"MARKET / PUBLIC",
            state:root.diagnosticsRowState(marketService.monitoring,
                                           marketService.state),
            age:"--"
        },
        {
            label:"RESEARCH / SOURCE CRAWL",
            state:root.diagnosticsRowState(crawlService.monitoring,
                                           crawlService.state),
            age:"--"
        },
        {
            label:"RESEARCH / SEC EDGAR",
            state:root.diagnosticsRowState(secService.monitoring,
                                           secService.state),
            age:"--"
        },
        {
            label:"SEC DOCUMENT / INSPECT",
            state:root.diagnosticsRowState(secDocumentService.monitoring,
                                           secDocumentService.state),
            age:"--"
        },
        {
            label:"SEC PRICE / CONTEXT",
            state:root.diagnosticsRowState(secPriceService.monitoring,
                                           secPriceService.state),
            age:"--"
        },
        {
            label:"BANKING / MANUAL",
            state:root.menuOpen && root.selectedMainMode === "banking"
                  ? "MANUAL" : "IDLE",
            age:"--"
        }
    ]

    readonly property color feedStatusColor:
        feedStatus === "LIVE" ? Colors.green
        : feedStatus === "OFFLINE" || feedStatus === "ERROR" ? Colors.red
        : feedStatus === "NO FEED" ? Colors.orange
        : Colors.cyan
    // Border normally stays Omnitrix. Only genuinely unavailable source/
    // unimplemented page states inherit the interior text state.
    readonly property color feedBorderColor:
        feedStatus === "OFFLINE" || feedStatus === "ERROR"
        || feedStatus === "NO FEED" ? feedStatusColor : Colors.omnitrix

    // The header refresh re-reads the CURRENT visible source only. A live
    // public-market/SEC read is not an account connection or money transfer.
    // Unsupported panes stay disabled rather than pretending to sync data.
    readonly property bool headerReloadAvailable: root.menuOpen && (
        (selectedMainMode === "market" && !marketService.loading)
        || (selectedMainMode === "research"
            && (researchTool === "sec" || researchTool === "crawl")
            && (researchTool === "sec" ? !secService.loading
                                      : !crawlService.loading))
        || (selectedMainMode === "budget"
            && selectedBudgetSubMode === "budget"
            && !financeBudget.loading && !fundingReviewOpen
            && !transactionDraftPane.open
            && !envelopeMovePreviewPane.open
            && financeWrite.state !== "pending"
            && financeWrite.state !== "uncertain"
            && financeCategoryWrite.state !== "pending"
            && financeCategoryWrite.state !== "uncertain"
            && financeFundingWrite.state !== "pending"
            && financeAllocationWrite.state !== "pending")
    )

    function refreshFinanceVisibleSource() {
        if (!headerReloadAvailable)
            return false;
        if (selectedMainMode === "market")
            return marketService.refresh();
        if (selectedMainMode === "research")
            return researchTool === "sec"
                   ? secService.refresh() : crawlService.refresh();
        if (selectedMainMode === "budget" && selectedBudgetSubMode === "budget")
            return financeBudget.refresh();
        return false;
    }

    function selectBudgetSection(section) {
        if(["budget","transactions","accounts","categories"].indexOf(section)<0)
            return false;
        // Never hide an unfinished transaction editor or an active write.
        if((transactionDraftPane.open && section!=="transactions")
                || financeWrite.state==="pending"
                || financeWrite.state==="uncertain"
                || financeCategoryWrite.state==="pending"
                || financeCategoryWrite.state==="uncertain"
                || financeCategoryGroupWrite.state==="pending"
                || financeCategoryGroupWrite.state==="uncertain")
            return false;
        budgetSection=section;
        budgetScroll.contentY=0;
        return true;
    }

    // Do not hide an unsent editor or an unresolved write behind a mode switch.
    // This guard affects visibility only; every existing financial gate remains.
    readonly property bool budgetExperienceSwitchBlocked:
        transactionDraftPane.open
        || quickAddPane.open
        || guidedFundingPane.expanded
        || allocationPreviewPane.open
        || envelopeMovePreviewPane.open
        || financeCategoriesPane.openMode !== ""
        || financeCategoriesPane.groupDraftMode !== ""
        || financeDrafts.state === "pending"
        || financeWrite.state === "pending"
        || financeWrite.state === "uncertain"
        || financeFundingWrite.state === "pending"
        || financeFundingWrite.state === "uncertain"
        || financeAllocationWrite.state === "pending"
        || financeAllocationWrite.state === "uncertain"
        || financeCategoryWrite.state === "pending"
        || financeCategoryWrite.state === "uncertain"
        || financeCategoryGroupWrite.state === "pending"
        || financeCategoryGroupWrite.state === "uncertain"

    // M2c is a view-only launcher. Neither this property nor the UI can
    // invoke the dormant paired writer from M2b.
    readonly property bool envelopeMoveLaunchReady:
        menuOpen
        && selectedMainMode === "budget"
        && selectedBudgetSubMode === "budget"
        && budgetExperienceMode === "simple"
        && budgetSection === "budget"
        && financeBudget.state === "ready"
        && !financeBudget.loading
        && !budgetExperienceSwitchBlocked
        && envelopeMovePreviewPane.sourceReady
        && envelopeMovePreviewPane.choices.length >= 2

    function selectBudgetExperience(next) {
        if (next !== "simple" && next !== "advanced") return false;
        if (next === budgetExperienceMode) return true;
        if (budgetExperienceSwitchBlocked) return false;
        budgetExperienceMode = next;
        // Review-only content must not linger unseen across view switches.
        fundingReviewOpen = false;
        return true;
    }

    // Unified lower-submode keys for the four *existing* Budget section
    // buttons. Never bypass the guarded selectBudgetSection write/editor
    // checks; a focused money or date input retains Ctrl+word navigation.
    readonly property bool lowerSectionKeysAvailable:
        standardKeysAvailable && selectedMainMode === "budget"
        && selectedBudgetSubMode === "budget"
        && financeKeyboardAnchor.activeFocus
        && !quickAddPane.open
    function cycleBudgetSection(direction) {
        if (!lowerSectionKeysAvailable) return false;
        const sections = ["budget","transactions","accounts","categories"];
        const current = Math.max(0,sections.indexOf(budgetSection));
        const step = Number(direction) < 0 ? -1 : 1;
        return selectBudgetSection(
            sections[(current + step + sections.length) % sections.length]);
    }

    function accountTotalCents() {
        const data = financeBudget.snapshot;
        if (!data || !Array.isArray(data.accounts))
            return null;
        let sum = 0;
        for (let i = 0; i < data.accounts.length; ++i) {
            if (!Number.isSafeInteger(data.accounts[i].balanceCents))
                return null;
            sum += data.accounts[i].balanceCents;
            if (!Number.isSafeInteger(sum))
                return null;
        }
        return sum;
    }

    function moneyText(cents) {
        if (!Number.isSafeInteger(cents))
            return "—";
        return (cents < 0 ? "-$" : "$")
            + (Math.abs(cents) / 100).toFixed(2);
    }

    readonly property alias contentKeyboardSelectorItem: financeContentKeys

    // Independent navigation state; no financial services are attached.
    readonly property var mainModes: [
        { id: "banking", name: "Banking", icon: "₊˚⋆🏛⊹", prefix: "₊˚⋆", core: "🏛", suffix: "⊹", coreSize: 30 },
        { id: "budget", name: "Budget", icon: "⋆$🗓₊˚" },
        { id: "market", name: "Market", icon: "₊˚$🗠๋࣭⭑", prefix: "₊˚", dollar: "$", core: "🗠๋࣭", suffix: "⭑" },
        { id: "radar", name: "Radar", icon: "࣪ ˖(˓🛰₊˚⊹", prefix: "࣪ ˖(˓", core: "🛰", suffix: "₊˚⊹", coreSize: 30 },
        { id: "research", name: "Research", icon: "⋆˚🗃₊" },
        { id: "strategies", name: "Strategies", icon: "˙°⚖︎๋࣭⭑", prefix: "˙°", core: "⚖︎๋࣭", suffix: "⭑", coreSize: 28 },
        { id: "safety", name: "Safety", icon: "🛡๋࣭⭑", prefix: "", core: "🛡๋࣭", suffix: "⭑", coreSize: 28 },
        { id: "agentic", name: "Agentic", icon: "⋆˚⚡︎๋࣭⭑", prefix: "⋆˚", core: "⚡︎๋࣭", suffix: "⭑" },
        { id: "later-shop", name: "Later", icon: "🛍", future: true },
        { id: "later-print", name: "Later", icon: "🖨", future: true }
    ]
    readonly property var budgetSubModes: [
        { id: "budget", name: "Budget", icon: "˗ˋˏ˖⛁⛀๋࣭⭑ˎˊ˗", prefix: "˗ˋˏ˖", core: "⛁⛀๋࣭", suffix: "⭑ˎˊ˗" },
        { id: "reports", name: "Reports", icon: "₊˚$🗠๋࣭⭑", prefix: "₊˚", dollar: "$", core: "🗠๋࣭", suffix: "⭑" },
        { id: "schedules", name: "Schedules", icon: "⋆$🗓₊˚" }
    ]
    property string selectedMainMode: "budget"
    property string researchTool: "crawl"
    property string selectedBudgetSubMode: "budget"


    // Keyboard follows the shared Post-Apollo control grammar. The two
    // future slots never enter the keyboard selection cycle.
    property string navigationZone: "main"
    // Main navigation starts on the actual Budget mode, not the first
    // (Banking) row. Hotkey admission is not a keyboard hover by itself.
    property int navigationIndex: 1
    property bool modeRailKeyboardPrimary: false
    property point modeRailPointerScene: Qt.point(-10000,-10000)
    function observeModeRailPointer(position) {
        if (!Number.isFinite(position.x) || !Number.isFinite(position.y)) return;
        if (position.x !== modeRailPointerScene.x || position.y !== modeRailPointerScene.y)
            modeRailKeyboardPrimary = false;
        modeRailPointerScene = position;
    }
    function synchronizeMainNavigation() {
        navigationZone = "main";
        navigationIndex = Math.max(0, activeMainModes().findIndex(mode=>mode.id===selectedMainMode));
    }
    // Presentation-only selector samples: no finance service, transaction
    // mutation, storage writer or persistent account selection.
    property string selectorPreviewActive: "a"
    readonly property bool standardKeysAvailable:
        menuOpen && keyboardActive && !transactionDraftPane.open
        && !diagnosticsOpen

    function activeMainModes() {
        return mainModes.filter(function(mode) { return !mode.future; });
    }

    function cycleMainMode(direction) {
        modeRailKeyboardPrimary = true;
        const modes = activeMainModes();
        const at = Math.max(0, modes.findIndex(function(mode) {
            return mode.id === selectedMainMode;
        }));
        const step = Number(direction) < 0 ? -1 : 1;
        const next = (at + step + modes.length) % modes.length;
        selectMainMode(modes[next].id);
        navigationZone = "main";
        navigationIndex = next;
    }

    function cycleBudgetSubMode(direction) {
        if (selectedMainMode !== "budget")
            return;
        modeRailKeyboardPrimary = false;
        const at = Math.max(0, budgetSubModes.findIndex(function(mode) {
            return mode.id === selectedBudgetSubMode;
        }));
        const step = Number(direction) < 0 ? -1 : 1;
        navigationIndex = (at + step + budgetSubModes.length)
                          % budgetSubModes.length;
        navigationZone = "sub";
        selectedBudgetSubMode = budgetSubModes[navigationIndex].id;
    }

    // Main-mode selection belongs to Tab, top Budget submodes belong to
    // Shift+arrows and lower Budget sections to Ctrl+arrows. Unmodified
    // directions/HJKL and Enter operate only in the current CONTENT pane.
    function moveContentKey(key,modifiers) {
        if(!standardKeysAvailable || !financeKeyboardAnchor.activeFocus)
            return false;
        return financeContentKeys.handleDirectionKey(key,modifiers);
    }
    function moveNavigationCursor(direction) {
        return financeContentKeys.move(0,Number(direction)<0?-1:1);
    }
    function moveNavigationZone(direction) {
        return financeContentKeys.move(Number(direction)<0?-1:1,0);
    }
    function activateNavigationCursor() {
        return financeContentKeys.activate();
    }
    function restoreFinanceContentFocus() {
        if(!standardKeysAvailable) return;
        financeKeyboardAnchor.forceActiveFocus();
        Qt.callLater(function() {
            if(financeContentKeys.navigationActive)
                financeContentKeys.selectInitial();
        });
    }
    Connections {
        target: root
        function onSelectedMainModeChanged() {
            if(root.navigationZone==="main" || root.selectedMainMode!=="budget")
                root.synchronizeMainNavigation();
            if(root.selectedMainMode!=="budget") {
                envelopeMovePreviewPane.clear();
                expenseCategoryPreviewPane.clear();
            }
            financeContentKeys.reset();
            Qt.callLater(function() {
                if(financeContentKeys.navigationActive)
                    financeContentKeys.selectInitial();
            });
        }
        function onSelectedBudgetSubModeChanged() {
            if(root.navigationZone==="sub")
                root.navigationIndex=Math.max(0,root.budgetSubModes.findIndex(mode=>mode.id===root.selectedBudgetSubMode));
            if(root.selectedBudgetSubMode!=="budget") {
                envelopeMovePreviewPane.clear();
                expenseCategoryPreviewPane.clear();
            }
            financeContentKeys.reset();
            Qt.callLater(function() {
                if(financeContentKeys.navigationActive)
                    financeContentKeys.selectInitial();
            });
        }
        function onBudgetSectionChanged() {
            if(root.budgetSection!=="budget")
                envelopeMovePreviewPane.clear();
            if(root.budgetSection!=="transactions")
                expenseCategoryPreviewPane.clear();
            financeContentKeys.reset();
            Qt.callLater(function() {
                if(financeContentKeys.navigationActive)
                    financeContentKeys.selectInitial();
            });
        }
    }

    function mainModeName() {
        for (let i = 0; i < mainModes.length; ++i) {
            if (mainModes[i].id === selectedMainMode)
                return mainModes[i].name;
        }
        return "Budget";
    }

    function selectMainMode(id) {
        for (let i = 0; i < mainModes.length; ++i) {
            if (mainModes[i].id === id && !mainModes[i].future) {
                selectedMainMode = id;
                return;
            }
        }
    }

    function budgetSubColor(id) {
        return id === "budget" ? Colors.omnitrix
             : id === "reports" ? Colors.white : Colors.green;
    }

    function budgetSubGlow(id) {
        return id === "schedules" ? Colors.green : Colors.omnitrix;
    }

    // Display coordinates relative to DP-5, supplied by shell.qml.
    property real dockCenterX: 0
    property real chassisTopY: 0

    // The one mapped layer-shell surface resizes; editors, services and
    // navigation are not recreated across the five resize tiers.
    property string chassisLevel: "compact"
    property int customSizeTick: -1
    readonly property var sizeTicks: [0, 25, 50, 75, 100]
    readonly property int sizeTick: customSizeTick >= 0 ? customSizeTick
        : sizeTicks[Math.max(0, FinanceChassisPolicy.financeLevels.indexOf(chassisLevel))]

    readonly property int glowGutter: 12
    // All five levels share the same visible top edge (9px). Reserve
    // 8px beneath the visible frame for the operator's Sway bottom gap.
    readonly property int frameTopInset: 9
    readonly property int bottomScreenGap: 8
    function chassisForLevel(level) {
        return FinanceChassisPolicy.frame(level, root.screen ? root.screen.width : 456,
            root.screen ? root.screen.height : 768,
            glowGutter, frameTopInset, bottomScreenGap, "finance");
    }
    // Finance has five established intentional sizes, not the typical
    // four. Compact labels fit all five without changing shared chrome.
    readonly property var sizeStops: ["CMPCT", "EXP", "TALL", "LARGE", "FULL"].map((label, index) => {
        const size = chassisForLevel(FinanceChassisPolicy.financeLevels[index]);
        return {tick: sizeTicks[index], label: label, width: size.width, height: size.height};
    })
    readonly property var chassisFrame:
        (customSizeTick >= 0 ? ResizeCurve.sample(customSizeTick, sizeStops) : null)
        || chassisForLevel(chassisLevel)
    readonly property int frameWidth: chassisFrame.width
    readonly property int frameHeight: chassisFrame.height

    function expandChassis() {
        return requestSizeTick(sizeTicks.find(tick => tick > sizeTick));
    }
    function collapseChassis() {
        return requestSizeTick(sizeTicks.slice().reverse().find(tick => tick < sizeTick));
    }
    function requestChassisLevel(level) {
        if (!menuOpen || !placement.ready || placement.dimensionLocked || FinanceChassisPolicy.financeLevels.indexOf(level) < 0
                || (level === chassisLevel && customSizeTick < 0)) return false;
        chassisLevel = level;
        customSizeTick = -1;
        keyboardOwnershipRequested();
        return true;
    }
    function requestSizeTick(tick) {
        if (!menuOpen || !placement.ready || placement.dimensionLocked || !ResizeCurve.validTick(tick) || tick === sizeTick)
            return false;
        const index = sizeTicks.indexOf(tick);
        if (index >= 0)
            return requestChassisLevel(FinanceChassisPolicy.financeLevels[index]);
        // Effective geometry is continuous; mode rendering and the Full
        // shell sentinel remain keyed to the last exact tier below it.
        chassisLevel = tick > 75 ? "large" : tick > 50 ? "tall" : tick > 25 ? "expanded" : "compact";
        customSizeTick = tick;
        keyboardOwnershipRequested();
        return true;
    }
    function open() { menuOpen = true; }
    function close() { menuOpen = false; }
    function toggle() {
        if (menuOpen) close();
        else open();
    }

    onMenuOpenChanged: {
        modeRailKeyboardPrimary = false;
        modeRailPointerScene = Qt.point(-10000,-10000);
        synchronizeMainNavigation();
        if (menuOpen) {
            // Refresh on each real closed → open transition, not shell boot.
            financeBudget.refresh();
            if (keyboardActive)
                Qt.callLater(root.restoreFinanceContentFocus);
        } else {
            diagnosticsOpen = false;
            transactionDraftPane.clear();
            envelopeMovePreviewPane.clear();
            expenseCategoryPreviewPane.clear();
        }
    }
    onKeyboardActiveChanged: {
        if (menuOpen && keyboardActive)
            Qt.callLater(root.restoreFinanceContentFocus);
    }

    implicitWidth: frameWidth + glowGutter * 2
    implicitHeight: frameHeight + frameTopInset + bottomScreenGap

    anchors {
        top: true
        bottom: false
        left: true
        right: false
    }

    // Intermediate tiers remain dock-centered and viewport-clamped; fullscreen
    // fills the space between the common 9px top and 8px bottom border gaps.
    ManagedTopLeftPlacement {
        id:placement
        widgetId:"finance";geometryStore:root.geometryStore;outputScreen:root.screen;open:root.menuOpen
        movable:root.chassisLevel!=="fullscreen"
        footprint:({width:root.implicitWidth,height:root.implicitHeight})
        usableArea:root.screen?({x:0,y:0,width:root.screen.width,height:root.screen.height}):null
        defaultOrigin:Qt.point(FinanceChassisPolicy.leftMargin(root.chassisLevel,root.dockCenterX,root.screen?root.screen.width:root.implicitWidth,root.implicitWidth),
            FinanceChassisPolicy.topMargin(root.chassisLevel, root.chassisTopY,root.screen?root.screen.height:root.implicitHeight,root.implicitHeight, root.frameTopInset))
        allowedLevels:FinanceChassisPolicy.financeLevels
        storedLevel:root.customSizeTick<0?root.chassisLevel:""
        restoreLevel:level=>{root.chassisLevel=level;root.customSizeTick=-1;return true;}
    }
    margins {
        top: placement.top
        left: placement.left
    }

    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay

    // Only the current shared owner can receive keys. A bounded acquisition
    // pulse is used at open/pointer entry; never hold Exclusive indefinitely.
    WlrLayershell.keyboardFocus:
        !root.menuOpen || !root.keyboardActive
        ? WlrKeyboardFocus.None
        : root.keyboardLock
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.OnDemand
    focusable: root.menuOpen && root.keyboardActive

    color: "transparent"
    surfaceFormat.opaque: false

    // Map once: repeated show/hide of layer-shell windows previously caused
    // native crashes. A zero-size input mask makes the closed panel inert.
    visible: true
    mask: Region {
        x: root.glowGutter
        y: root.frameTopInset
        width: root.menuOpen ? root.frameWidth : 0
        height: root.menuOpen ? root.frameHeight : 0
    }


    Item {
        id: financeKeyboardAnchor
        anchors.fill: parent
        enabled: root.standardKeysAvailable
        focus: root.standardKeysAvailable
        z: -1000

        // Qt can consume Tab as focus-chain navigation before Shortcut.
        Keys.priority: Keys.BeforeItem
        Keys.onShortcutOverride: function(event) {
            if (!root.standardKeysAvailable)
                return;
            if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab
                    || event.key === Qt.Key_Escape
                    || (root.lowerSectionKeysAvailable
                        && (event.modifiers & Qt.ControlModifier) !== 0
                        && (event.modifiers & (Qt.ShiftModifier | Qt.AltModifier)) === 0
                        && (event.key === Qt.Key_Left
                            || event.key === Qt.Key_Right))
                    || (financeKeyboardAnchor.activeFocus
                        && event.modifiers === Qt.NoModifier
                        && (event.key === Qt.Key_Left
                            || event.key === Qt.Key_Right
                            || event.key === Qt.Key_Up
                            || event.key === Qt.Key_Down
                            || event.key === Qt.Key_H
                            || event.key === Qt.Key_J
                            || event.key === Qt.Key_K
                            || event.key === Qt.Key_L)))
                event.accepted = true;
        }
        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape && root.diagnosticsOpen) {
                root.diagnosticsOpen = false;
                event.accepted = true;
                return;
            }
            if (!root.standardKeysAvailable)
                return;
            if (event.key === Qt.Key_Escape) {
                root.menuOpen = false;
                event.accepted = true;
            } else if (event.key === Qt.Key_Tab
                       || event.key === Qt.Key_Backtab) {
                const reverse = event.key === Qt.Key_Backtab
                    || (event.modifiers & Qt.ShiftModifier) !== 0;
                root.cycleMainMode(reverse ? -1 : 1);
                event.accepted = true;
            } else if (root.lowerSectionKeysAvailable
                       && (event.modifiers & Qt.ControlModifier) !== 0
                       && (event.modifiers & (Qt.ShiftModifier | Qt.AltModifier)) === 0
                       && (event.key === Qt.Key_Left
                           || event.key === Qt.Key_Right)) {
                root.cycleBudgetSection(event.key === Qt.Key_Right ? 1 : -1);
                event.accepted = true;
            } else if (financeKeyboardAnchor.activeFocus
                       && event.modifiers === Qt.NoModifier
                       && (event.key === Qt.Key_Left
                           || event.key === Qt.Key_Right
                           || event.key === Qt.Key_Up
                           || event.key === Qt.Key_Down
                           || event.key === Qt.Key_H
                           || event.key === Qt.Key_J
                           || event.key === Qt.Key_K
                           || event.key === Qt.Key_L)) {
                if(root.moveContentKey(event.key,event.modifiers))
                    event.accepted = true;
            } else if (financeKeyboardAnchor.activeFocus
                       && event.modifiers === Qt.NoModifier
                       && (event.key === Qt.Key_Return
                           || event.key === Qt.Key_Enter)) {
                if(root.activateNavigationCursor())
                    event.accepted = true;
            }
        }
    }

    Shortcut {
        sequence: "Tab"
        context: Qt.WindowShortcut
        enabled: root.standardKeysAvailable
                 && financeKeyboardAnchor.activeFocus
        onActivated: root.cycleMainMode(1)
    }
    Shortcut {
        sequence: "Shift+Tab"
        context: Qt.WindowShortcut
        enabled: root.standardKeysAvailable
                 && financeKeyboardAnchor.activeFocus
        onActivated: root.cycleMainMode(-1)
    }
    Shortcut {
        sequence: "Shift+Left"
        context: Qt.WindowShortcut
        enabled: root.standardKeysAvailable
                 && financeKeyboardAnchor.activeFocus
        onActivated: root.cycleBudgetSubMode(-1)
    }
    Shortcut {
        sequence: "Shift+Right"
        context: Qt.WindowShortcut
        enabled: root.standardKeysAvailable
                 && financeKeyboardAnchor.activeFocus
        onActivated: root.cycleBudgetSubMode(1)
    }
    Shortcut {
        sequence: "Ctrl+Left"
        context: Qt.WindowShortcut
        enabled: root.lowerSectionKeysAvailable
        onActivated: root.cycleBudgetSection(-1)
    }
    Shortcut {
        sequence: "Ctrl+Right"
        context: Qt.WindowShortcut
        enabled: root.lowerSectionKeysAvailable
        onActivated: root.cycleBudgetSection(1)
    }
    Shortcut {
        sequence: "Up"
        context: Qt.WindowShortcut
        enabled: root.standardKeysAvailable && financeKeyboardAnchor.activeFocus
        onActivated: root.moveNavigationCursor(-1)
    }
    Shortcut {
        sequence: "Down"
        context: Qt.WindowShortcut
        enabled: root.standardKeysAvailable && financeKeyboardAnchor.activeFocus
        onActivated: root.moveNavigationCursor(1)
    }
    Shortcut {
        sequence: "Left"
        context: Qt.WindowShortcut
        enabled: root.standardKeysAvailable && financeKeyboardAnchor.activeFocus
        onActivated: root.moveNavigationZone(-1)
    }
    Shortcut {
        sequence: "Right"
        context: Qt.WindowShortcut
        enabled: root.standardKeysAvailable && financeKeyboardAnchor.activeFocus
        onActivated: root.moveNavigationZone(1)
    }
    Shortcut {
        sequence: "Return"
        context: Qt.WindowShortcut
        enabled: root.standardKeysAvailable && financeKeyboardAnchor.activeFocus
        onActivated: root.activateNavigationCursor()
    }
    Shortcut {
        sequence: "Enter"
        context: Qt.WindowShortcut
        enabled: root.standardKeysAvailable && financeKeyboardAnchor.activeFocus
        onActivated: root.activateNavigationCursor()
    }
    Shortcut {
        sequence: "Esc"
        context: Qt.WindowShortcut
        // Escape follows the same close path as the X button even when a
        // transaction draft editor is open. Other mode/navigation keys keep
        // their stricter standardKeysAvailable editing guard.
        enabled: root.menuOpen && root.keyboardActive
        onActivated: {
            if (root.diagnosticsOpen)
                root.diagnosticsOpen = false;
            else if (!financeFrame.dismissMenus())
                root.menuOpen = false;
        }
    }

    WindowPanelFrame {
        id: financeFrame
        objectName: "financeManagedFrame"
        anchors.fill: parent
        anchors.margins: root.glowGutter
        anchors.topMargin: root.frameTopInset
        anchors.bottomMargin: root.bottomScreenGap
        visible: root.menuOpen

        fillColor: Colors.black
        fillOpacity: 0.95
        borderColor: Colors.omnitrix
        borderWidth: 1
        radius: 0

        glowVisible: root.menuOpen
        glowColor: Colors.omnitrix

        HoverHandler {
            enabled: root.menuOpen
            onHoveredChanged: {
                if (hovered)
                    root.keyboardOwnershipRequested();
            }
        }

        managed: true
        widgetName: "FINANCE"
        widgetHeading: "FINANCE // " + root.mainModeName().toUpperCase()
        managedHeadingColor: Colors.magenta
        managedDividerColor: Colors.cyan
        soulExplanation: "Finance workspace. The header controls presentation and read-only refresh; financial actions remain in their existing reviewed views."
        prismExplanation: "Omnitrix green identifies Finance. Magenta identifies the active mode; the feed badge reports the existing source state. Yellow identifies reload and diagnostics."
        currentSize: root.chassisLevel
        sizeOptions: FinanceChassisPolicy.financeLevels.map(level => ({
            id: level, label: level === "fullscreen" ? "FULL" : level.toUpperCase()
        }))
        tesseractResizeParent: true
        tesseractResizeProgress: root.sizeTick
        tesseractResizeStops: root.sizeStops
        onManagedResizeProgressRequested: tick => root.requestSizeTick(tick)
        onManagedSizeRequested: level => root.requestChassisLevel(level)
        geometryReady:placement.ready
        positionSupported:placement.movable
        geometryOutputName:root.screen?root.screen.name:""
        geometryOutput:placement.output;geometryArea:placement.usableArea;geometryFootprint:placement.footprint
        managedTitlePosition:placement.titleMargins;managedTitleDragObjectName:"financePositionDrag"
        managedTitleDragSubmit:(operation,args)=>placement.submit(operation,args)
        positionCustom:placement.custom;positionReadout:placement.custom?"CUSTOM":"DOCK DEFAULT"
        lockSupported:true;positionLocked:placement.positionLocked;dimensionLocked:placement.dimensionLocked
        onManagedPositionRequested:(output,x,y)=>placement.request(output,x,y)
        onManagedPositionResetRequested:placement.reset()
        onManagedLocksRequested:(position,dimensions)=>placement.locks(position,dimensions)
        persistenceSupported:!!root.geometryStore;persistenceAvailable:placement.saveAvailable
        persistenceDeferred:placement.deferred;persistenceReadout:placement.readout
        onManagedGeometrySaveRequested:replace=>placement.save(replace)
        reloadSupported: true
        reloadAvailable: root.headerReloadAvailable
        managedReloadColor: Colors.yellow
        managedReloadAccessibleName: root.selectedMainMode === "market"
                     || (root.selectedMainMode === "research" && root.researchTool === "sec")
                     ? "Resync visible public Finance data"
                     : "Refresh visible local Finance data"
        onManagedReloadRequested: root.refreshFinanceVisibleSource()
        onManagedCloseRequested: root.menuOpen = false
        managedHeaderExtrasItem: financeHeaderExtras
        Item {
            id: financeHeaderExtras
            parent: financeFrame.managedHeaderExtrasHost
            anchors.fill: parent
            implicitWidth: financeHeaderRow.implicitWidth
            Row {
                id: financeHeaderRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: 7
                DiagnosticsDockButton {
                    id: financeDiagnosticsButton
                    diagnosticsOpen: root.diagnosticsOpen
                    available: root.menuOpen && !transactionDraftPane.open
                    onToggleRequested: root.diagnosticsOpen = !root.diagnosticsOpen
                }
                Rectangle {
                    id: financeFeedIndicator
                    width: 68
                    height: 26
                    y: 3
                    color: Colors.dark
                    border.width: 1
                    border.color: root.feedBorderColor
    
                    RectangularShadow {
                        anchors.fill: parent
                        z: -1
                        spread: 4
                        opacity: root.menuOpen ? 0.54 : 0
                        color: root.feedBorderColor
                    }
    
                    GohuText {
                        id: financeFeedText
                        anchors.centerIn: parent
                        text: root.feedStatus
                        font.pixelSize: 9
                        color: root.feedStatusColor
                        textFormat: Text.PlainText
                    }
                    SafeDropShadow {
                        anchors.fill: financeFeedText
                        safeSource: financeFeedText
                        requestedVisible: root.menuOpen
                        horizontalOffset: 0
                        verticalOffset: 0
                        radius: 6
                        samples: 9
                        opacity: 0.82
                        color: root.feedStatusColor
                        transparentBorder: true
                    }
                }
            }
        }

        managedBodyItem: financeBody
        Item {
            id: financeBody
            parent: financeFrame.managedBodyHost
            anchors.fill: parent
        // MAIN MODE: AppControl's borderless, centered icon/label column.
        // All ten positions share one rail centerline; later slots are inert.
        Column {
            id: mainModeRail
            anchors.top: parent.top
            anchors.topMargin: 0
            anchors.left: parent.left
            anchors.leftMargin: 0
            width: 102
            spacing: 8

            // Same passive rail-level input handoff as the Clock: synthetic
            // stationary hover updates cannot erase real keyboard primary.
            HoverHandler {
                target: null
                onPointChanged: if (hovered) root.observeModeRailPointer(point.scenePosition)
            }
            Repeater {
                model: root.mainModes

                ModeButton {
                    id: mainModeButton
                    objectName: "financeMainMode_" + modelData.id
                    required property var modelData
                    required property int index
                    width: mainModeRail.width
                    height: 55
                    interactive: !modelData.future
                    selected: root.selectedMainMode === modelData.id
                    keyboardActive: root.standardKeysAvailable && root.modeRailKeyboardPrimary
                    keyboardSelected: keyboardActive && selected
                    opacity: modelData.future ? 0.42 : 1.0
                    customArtwork: true
                    customPrimaryGlowSource: mainIcon
                    customLabelGlowSource: mainModeLabel
                    // Keep the sampled effect on the same coordinate plane
                    // as its direct source, like AppControl's moving KILL icon.
                    // No stale mapToItem() projection during centered layout,
                    // hover transitions, or glyph width changes.
                    primaryGlowHost: mainIconSlot
                    labelGlowHost: mainModeLabelSlot
                    primaryGlowEnabled: !modelData.future
                    labelGlowEnabled: !modelData.future
                    bordered: false

                    // Center the complete icon/label stack, not two separately
                    // offset items. This is the same arrangement as AppControl.
                    Column {
                        id: mainModeContent
                        anchors.centerIn: parent
                        width: parent.width
                        spacing: 2

                        // A Column-owned slot positions the icon; the glow
                        // is an independent sibling of the sampled mainIcon.
                        // Avoid attaching sampled effects directly to a Column.
                        Item {
                            id: mainIconSlot
                            width: parent.width
                            height: 31

                            Item {
                                id: mainIcon
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: parent.width - 6
                                height: parent.height

                                GohuText {
                                    anchors.centerIn: parent
                                    visible: !modelData.core
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: modelData.icon
                                    textFormat: Text.PlainText
                                    font.pixelSize: 24
                                    fontSizeMode: Text.Fit
                                    minimumPixelSize: 15
                                    color: mainModeButton.primaryColor
                                }

                                // Center the meaningful core, not the uneven
                                // prefix/core/suffix string. Decorations extend
                                // outward from that stable rail centerline.
                                Item {
                                    id: mainGlyphParts
                                    anchors.centerIn: parent
                                    visible: !!modelData.core
                                    width: mainCoreGlyph.implicitWidth
                                           + 2 * Math.max(mainLeadingGlyphs.implicitWidth,
                                                          mainTrailingGlyph.implicitWidth)
                                    height: Math.max(mainCoreGlyph.implicitHeight,
                                                     mainLeadingGlyphs.implicitHeight,
                                                     mainTrailingGlyph.implicitHeight)
                                    scale: Math.min(1, mainIcon.width
                                                    / Math.max(1, width))

                                    GohuText {
                                        id: mainCoreGlyph
                                        anchors.centerIn: parent
                                        text: modelData.core || ""
                                        font.pixelSize: modelData.coreSize || 34
                                        color: mainModeButton.primaryColor
                                    }

                                    Row {
                                        id: mainLeadingGlyphs
                                        anchors.right: mainCoreGlyph.left
                                        anchors.verticalCenter: mainCoreGlyph.verticalCenter
                                        spacing: 0

                                        GohuText {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: modelData.prefix || ""
                                            font.pixelSize: 15
                                            color: mainModeButton.primaryColor
                                        }

                                        // Keep Market's $ at Budget's font size,
                                        // vertically centered with the core chart.
                                        GohuText {
                                            visible: !!modelData.dollar
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: modelData.dollar || ""
                                            font.pixelSize: 24
                                            color: mainModeButton.primaryColor
                                        }
                                    }

                                    GohuText {
                                        id: mainTrailingGlyph
                                        anchors.left: mainCoreGlyph.right
                                        anchors.verticalCenter: mainCoreGlyph.verticalCenter
                                        text: modelData.suffix || ""
                                        font.pixelSize: 15
                                        color: mainModeButton.primaryColor
                                    }
                                }
                            }
                        }

                        // The caption uses an identical local glow plane.
                        // It remains a Column slot, not a layout-affecting
                        // effect child or a separately projected texture.
                        Item {
                            id: mainModeLabelSlot
                            width: parent.width
                            height: mainModeLabel.implicitHeight

                            GohuText {
                                id: mainModeLabel
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: parent.width - 4
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData.future ? "LATER" : modelData.name.toUpperCase()
                                font.pixelSize: 10
                                elide: Text.ElideRight
                                // AppControl: muted secondary caption, with the
                                // glyph carrying the primary mode identity.
                                color: mainModeButton.pressed ? Colors.black : Colors.white
                                opacity: mainModeButton.pressed ? 0.42
                                         : mainModeButton.selected || mainModeButton.hovered
                                         ? 0.48 : 0.34
                            }
                        }
                    }

                    onTriggered: {
                        root.modeRailKeyboardPrimary = false;
                        root.selectMainMode(modelData.id);
                        root.navigationZone = "main";
                        root.navigationIndex = index;
                        root.keyboardOwnershipRequested();
                    }
                }
            }
        }

        Rectangle {
            id: mainRailDivider
            anchors.left: mainModeRail.right
            anchors.leftMargin: 6
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 2
            color: Colors.omnitrix
            opacity: 1.0
        }

        // Separate sampled glow preserves the line's color and geometry.
        SafeDropShadow {
            id: mainRailDividerGlow
            anchors.fill: mainRailDivider
            safeSource: mainRailDivider
            requestedVisible: root.menuOpen
            horizontalOffset: 0
            verticalOffset: 0
            radius: 10
            samples: 21
            color: Colors.omnitrix
            opacity: 0.70
            transparentBorder: true
        }

        Item {
            id: workArea
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.left: mainRailDivider.right
            anchors.right: parent.right
            anchors.leftMargin: 8
            anchors.rightMargin: 8

            // Unified orange preview / activated magenta selection follows
            // actual ActionButtons; no independent yellow keyboard outline.
            // It never overlaps the separate left Main Mode rail.
            WidgetContentKeyboardNavigator {
                id: financeContentKeys
                anchors.fill: parent
                contentRoot: workArea
                navigationActive: root.standardKeysAvailable
                    && financeKeyboardAnchor.activeFocus
            }

            GohuText {
                id: sectionTitle
                anchors.top: parent.top
                anchors.topMargin: 16
                anchors.left: parent.left
                anchors.right: selectorPreviewRow.left
                anchors.rightMargin: 8
                text: root.mainModeName().toUpperCase()
                font.pixelSize: 15
                font.bold: true
                color: Colors.white
                elide: Text.ElideRight
            }

            // Interactive selection demonstration. Preview A starts as a
            // REAL activated magenta button. Hover/keyboard-preview B to
            // see orange; click or safely Enter B to activate magenta.
            // Neither option changes financial accounts, plans or budgets.
            Row {
                id: selectorPreviewRow
                anchors.top: parent.top
                anchors.topMargin: 9
                anchors.right: parent.right
                spacing: 6
                z: 4

                ActionButton {
                    id: selectorPreviewA
                    width: 72
                    height: 28
                    label: "CURSOR A"
                    labelPixelSize: 9
                    contentPadding: 3
                    keyboardActivationSignal: "leftClicked"
                    selected: root.selectorPreviewActive === "a"
                    Accessible.name: "Select preview cursor A"
                    onLeftClicked: root.selectorPreviewActive = "a"
                }
                ActionButton {
                    id: selectorPreviewB
                    width: 72
                    height: 28
                    label: "CURSOR B"
                    labelPixelSize: 9
                    contentPadding: 3
                    keyboardActivationSignal: "leftClicked"
                    selected: root.selectorPreviewActive === "b"
                    Accessible.name: "Select preview cursor B"
                    onLeftClicked: root.selectorPreviewActive = "b"
                }
            }

            // BUDGET SUB MODES: symbol and glow colors are independent.
            Row {
                id: budgetSubRail
                visible: root.selectedMainMode === "budget"
                anchors.top: sectionTitle.bottom
                anchors.topMargin: 14
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: 5

                Repeater {
                    model: root.budgetSubModes

                    ActionButton {
                        id: budgetSubButton
                        objectName: "financeBudgetSubMode_" + modelData.id
                        required property var modelData
                        required property int index
                        readonly property color identityColor:
                            root.budgetSubColor(modelData.id)
                        readonly property color identityGlow:
                            root.budgetSubGlow(modelData.id)

                        width: (budgetSubRail.width - budgetSubRail.spacing * 2) / 3
                        height: 72
                        showLabel: false
                        keyboardNavTarget: false  // Shift+arrow owns this top subrail
                        selected: root.selectedBudgetSubMode === modelData.id
                        keyboardSelected: root.standardKeysAvailable
                                          && root.navigationZone === "sub"
                                          && selected
                        accentColor: identityColor
                        idleForegroundColor: identityColor
                        hoverForegroundColor: identityColor
                        pressedForegroundColor: identityColor
                        selectedForegroundColor: identityColor
                        idleContentGlowColor: identityGlow
                        hoverContentGlowColor: identityGlow
                        pressedContentGlowColor: identityGlow
                        selectedContentGlowColor: identityGlow
                        // DropShadow also paints the foreground. Its mapped
                        // source can become displaced on compact/wide reflow.
                        // Use one exact visible glyph plus a local blurred
                        // hidden ink mask, retaining the original halo hue.
                        contentGlowEnabled: false
                        contentGlowSource: null
                        idleSoftGlowColor: identityGlow
                        hoverSoftGlowColor: identityGlow
                        pressedSoftGlowColor: identityGlow
                        selectedSoftGlowColor: identityGlow
                        idleBorderColor: identityColor
                        hoverBorderColor: identityColor
                        selectedBorderColor: identityColor

                        Item {
                            id: subIconSlot
                            anchors.top: parent.top
                            anchors.topMargin: 10
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width - 8
                            height: 35
                            FinanceBudgetGlyph {
                                id: subGlowMask
                                objectName: "financeBudgetMask_" + budgetSubButton.modelData.id
                                anchors.fill: parent
                                modelData: budgetSubButton.modelData
                                ink: budgetSubButton.identityGlow
                                visible: false
                            }
                            SafeGaussianBlur {
                                objectName: "financeBudgetIconGlow_" + budgetSubButton.modelData.id
                                anchors.fill: subGlowMask
                                safeSource: subGlowMask
                                requestedVisible: budgetSubButton.visible
                                    && budgetSubButton.effectiveContentGlowOpacity > 0
                                radius: budgetSubButton.contentGlowRadius
                                samples: budgetSubButton.contentGlowSamples
                                opacity: budgetSubButton.effectiveContentGlowOpacity
                                transparentBorder: true
                            }
                            FinanceBudgetGlyph {
                                id: subIcon
                                objectName: "financeBudgetIcon_" + budgetSubButton.modelData.id
                                anchors.fill: parent
                                modelData: budgetSubButton.modelData
                                ink: budgetSubButton.foregroundColor
                            }
                        }

                        GohuText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 9
                            width: parent.width - 6
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData.name.toUpperCase()
                            font.pixelSize: 10
                            color: Colors.white
                            elide: Text.ElideRight
                        }

                        onLeftClicked: {
                            root.modeRailKeyboardPrimary = false;
                            root.selectedBudgetSubMode = modelData.id;
                            root.navigationZone = "sub";
                            root.navigationIndex = index;
                            root.keyboardOwnershipRequested();
                        }
                    }
                }
            }

            Rectangle {
                id: emptyPage
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: root.selectedMainMode === "budget"
                             ? budgetSubRail.bottom : sectionTitle.bottom
                anchors.topMargin: 14
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 12
                color: Colors.dark
                border.width: 1
                border.color: Colors.cyan
                opacity: 0.78

                // Read-only on open/month change or manual REFRESH.
                // Snapshots stay in process memory, never tracked on disk.
                Column {
                    id: actualBudgetPage
                    anchors.fill: parent
                    anchors.margins: 9
                    spacing: 9
                    visible: root.selectedMainMode === "budget"
                             && root.selectedBudgetSubMode === "budget"

                    Row {
                        width: parent.width
                        spacing: 7

                        GohuText {
                            width: parent.width - refreshBudget.width - 7
                            height: 30
                            verticalAlignment: Text.AlignVCenter
                            text: financeBudget.state === "ready"
                                  ? (financeBudget.healthStatus === "offline"
                                     ? "ACTUAL // CACHED" : "ACTUAL // READ ONLY")
                                  : financeBudget.state === "loading"
                                  ? "ACTUAL // READING"
                                  : "ACTUAL // NOT LOADED"
                            font.pixelSize: 10
                            color: Colors.cyan
                            elide: Text.ElideRight
                        }
                        ActionButton {
                            id: refreshBudget
                            width: 78
                            height: 30
                            label: financeBudget.loading ? "LOADING" : "REFRESH"
                            labelPixelSize: 10
                            accentColor: Colors.omnitrix
                            available: !financeBudget.loading
                            interactive: available && financeWrite.state !== "pending"
                            onLeftClicked: financeBudget.refresh()
                        }
                    }

                    // Month changes automatically queue a read; the previous
                    // month is hidden immediately, even during slow downloads.
                    Row {
                        id: financeMonthRail
                        width: parent.width
                        spacing: 7

                        ActionButton {
                            id: previousBudgetMonth
                            width: 40
                            height: 28
                            label: "‹"
                            labelPixelSize: 16
                            accentColor: Colors.cyan
                            interactive: financeWrite.state !== "pending"
                            onLeftClicked: financeBudget.shiftMonth(-1)
                        }
                        GohuText {
                            width: parent.width - previousBudgetMonth.width
                                   - nextBudgetMonth.width - financeMonthRail.spacing * 2
                            height: 28
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: financeBudget.selectedMonth
                            textFormat: Text.PlainText
                            font.pixelSize: 13
                            color: Colors.white
                        }
                        ActionButton {
                            id: nextBudgetMonth
                            width: 40
                            height: 28
                            label: "›"
                            labelPixelSize: 16
                            accentColor: Colors.cyan
                            interactive: financeWrite.state !== "pending"
                            onLeftClicked: financeBudget.shiftMonth(1)
                        }
                    }

                    GohuText {
                        visible: financeBudget.state === "ready"
                        text: "TO BUDGET "
                              + root.moneyText(financeBudget.snapshot
                                  ? financeBudget.snapshot.toBudgetCents : null)
                        font.pixelSize: 13
                        color: Colors.white
                        width: parent.width
                        elide: Text.ElideRight
                    }

                    GohuText {
                        width: parent.width
                        visible: financeBudget.state === "ready"
                                 && !!financeBudget.snapshot
                        text: financeBudget.snapshot && financeBudget.snapshot.toBudgetCents < 0
                            ? "FUNDING // TO BUDGET BELOW ZERO; REVIEW EXISTING ALLOCATIONS"
                            : financeBudget.snapshot && financeBudget.snapshot.toBudgetCents === 0
                            ? "FUNDING // NO UNALLOCATED FUNDS; REVIEW INCOME AND OPENING BALANCES IN ACTUAL"
                            : "FUNDING // UNALLOCATED FUNDS AVAILABLE FOR CATEGORY PLANNING"
                        textFormat: Text.PlainText
                        font.pixelSize: 9
                        color: financeBudget.snapshot && financeBudget.snapshot.toBudgetCents > 0
                               ? Colors.cyan : Colors.orange
                        wrapMode: Text.WordWrap
                    }

                    // Account summary comes from the same verified read-only
                    // response as the list, never an independent bank guess.
                    GohuText {
                        visible: financeBudget.state === "ready"
                        text: "ACCOUNTS "
                              + (financeBudget.snapshot
                                 ? financeBudget.snapshot.accounts.length : 0)
                              + "  /  TOTAL " + root.moneyText(root.accountTotalCents())
                        width: parent.width
                        font.pixelSize: 11
                        color: Colors.omnitrix
                        elide: Text.ElideRight
                    }

                    GohuText {
                        visible: financeBudget.state === "ready"
                                 && financeBudget.healthStatus === "offline"
                        text: "SOURCE OFFLINE // LAST READ " + financeBudget.lastReadAt
                        width: parent.width
                        font.pixelSize: 9
                        color: Colors.red
                        elide: Text.ElideRight
                    }

                    GohuText {
                        visible: financeBudget.state !== "ready"
                        text: financeBudget.message
                        textFormat: Text.PlainText
                        font.pixelSize: 11
                        color: Colors.white
                        width: parent.width
                        wrapMode: Text.WordWrap
                    }

                    Flickable {
                        id: budgetScroll
                        width: parent.width
                        height: Math.max(0, actualBudgetPage.height - y - 4)
                        visible: financeBudget.state === "ready"
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        contentHeight: budgetList.implicitHeight

                        Column {
                            id: budgetList
                            // Reserve the bar/gutter without changing scroll viewport sizing.
                            width: Math.max(0, budgetScroll.width - 22)
                            spacing: 7

                            Row {
    id: budgetExperienceSelector
    objectName: "budgetExperienceSelector"
    width: parent.width
    spacing: 5
    ActionButton {
        objectName: "budgetSimpleModeAction"
        width: (parent.width-5)/2
        height: 30
        label: "SIMPLE"
        labelPixelSize: 10
        accentColor: Colors.magenta
        selected: root.budgetExperienceMode==="simple"
        available: !root.budgetExperienceSwitchBlocked
        keyboardActivationSignal: "leftClicked"
        trackLabelGlowLocally: true
        onLeftClicked: root.selectBudgetExperience("simple")
    }
    ActionButton {
        objectName: "budgetAdvancedModeAction"
        width: (parent.width-5)/2
        height: 30
        label: "ADVANCED"
        labelPixelSize: 10
        accentColor: Colors.cyan
        selected: root.budgetExperienceMode==="advanced"
        available: !root.budgetExperienceSwitchBlocked
        keyboardActivationSignal: "leftClicked"
        trackLabelGlowLocally: true
        onLeftClicked: root.selectBudgetExperience("advanced")
    }
}
GohuText {
    width: parent.width
    font.pixelSize: 9
    textFormat: Text.PlainText
    color: Colors.cyan
    text: root.advancedOpen
        ? "ADVANCED // ADDITIONAL FUNDING REVIEW"
        : "SIMPLE // ENVELOPE BALANCES + EVERYDAY ACTIONS"
}
GohuText {
    width: parent.width
    font.pixelSize: 9
    textFormat: Text.PlainText
    color: Colors.orange
    visible: root.budgetExperienceSwitchBlocked
    text: "FINISH OR CLOSE ACTIVE EDITORS BEFORE SWITCHING MODES"
}
                            Grid {
    id: budgetSectionTabs
    width: parent.width
    columns: 2
    spacing: 5
    Repeater {
        model: [
            {key:"budget",label:"BUDGET"},
            {key:"transactions",label:"TRANSACTIONS"},
            {key:"accounts",label:"ACCOUNTS"},
            {key:"categories",label:"CATEGORIES"}
        ]
        delegate: ActionButton {
            required property var modelData
            width: (budgetSectionTabs.width-5)/2
            height: 28
            label: modelData.label
            labelPixelSize: 9
            keyboardActivationSignal: "leftClicked"
            accentColor: root.budgetSection===modelData.key
                ? Colors.magenta : Colors.cyan
            trackLabelGlowLocally: true
            available: !transactionDraftPane.open
                || root.budgetSection!=="transactions"
                || modelData.key==="transactions"
            onLeftClicked: root.selectBudgetSection(modelData.key)
        }
    }
}
Column {
    id: budgetSectionContent
    width: parent.width
    spacing: 7
    visible: root.budgetSection==="budget"
ActionButton {
    id: quickAddMoney
    width: parent.width
    height: 30
    label: quickAddPane.open ? "HIDE ADD MONEY" : "+ ADD MONEY"
    labelPixelSize: 11
    accentColor: Colors.orange
    trackLabelGlowLocally: true
    available: financeBudget.state==="ready" && !!financeBudget.snapshot
        && !envelopeMovePreviewPane.open
        && financeFundingWrite.state!=="pending"
        && financeFundingWrite.state!=="uncertain"
    onLeftClicked: {
        if(quickAddPane.open)quickAddPane.clear();
        else quickAddPane.begin();
    }
}
FinanceQuickAddPane {
    id: quickAddPane
    width: parent.width
    snapshot: financeBudget.snapshot
    writeState: financeFundingWrite.state
    writeMessage: financeFundingWrite.message
    onSaveRequested: function(payload) {
        if(financeBudget.state==="ready" && financeBudget.snapshot
                && payload && payload.mode==="income"
                && payload.sourceKey===financeBudget.snapshot.sourceKey
                && payload.month===financeBudget.snapshot.month
                && financeFundingWrite.state!=="pending"
                && financeFundingWrite.state!=="uncertain")
            financeFundingWrite.submit(payload);
    }
}
ActionButton {
    id: moveEnvelopePreviewAction
    objectName: "moveEnvelopePreviewAction"
    width: parent.width
    height: 30
    visible: root.budgetExperienceMode==="simple"
    label: envelopeMovePreviewPane.open
        ? "HIDE MOVE MONEY PREVIEW" : "MOVE MONEY // PREVIEW"
    labelPixelSize: 10
    accentColor: Colors.cyan
    trackLabelGlowLocally: true
    keyboardActivationSignal: "leftClicked"
    available: envelopeMovePreviewPane.open || root.envelopeMoveLaunchReady
    onLeftClicked: {
        if(envelopeMovePreviewPane.open)
            envelopeMovePreviewPane.clear();
        else if(root.envelopeMoveLaunchReady)
            envelopeMovePreviewPane.begin();
    }
}
FinanceEnvelopeMovePreviewPane {
    id: envelopeMovePreviewPane
    objectName: "financeBudgetEnvelopeMovePreview"
    width: parent.width
    snapshot: financeBudget.snapshot
}
FinanceBudgetGrid {
    id: financeBudgetGrid
    width: parent.width
    snapshot: financeBudget.snapshot
    writeState: financeAllocationWrite.state
    writeMessage: financeAllocationWrite.message
    onSaveRequested: function(payload) {
        if(financeBudget.state==="ready" && financeBudget.snapshot
                && payload
                && payload.sourceKey===financeBudget.snapshot.sourceKey
                && payload.month===financeBudget.snapshot.month
                && financeAllocationWrite.state!=="pending"
                && financeAllocationWrite.state!=="uncertain")
            financeAllocationWrite.submit(payload);
    }
}
Column {
    id: advancedBudgetDetails
    width: parent.width
    spacing: 7
    visible: root.advancedOpen
ActionButton {
                                id: reviewFunding
                                width: parent.width
                                height: 28
                                trackLabelGlowLocally: true
                                label: root.fundingReviewOpen ? "HIDE FUNDING REVIEW" : "REVIEW FUNDING"
                                labelPixelSize: 10
                                accentColor: Colors.cyan
                                available: financeBudget.state === "ready"
                                           && !!financeBudget.snapshot
                                           && !!financeBudget.snapshot.funding
                                onLeftClicked: root.fundingReviewOpen = !root.fundingReviewOpen
                            }
                            Column {
                                width: parent.width
                                spacing: 5
                                visible: root.fundingReviewOpen && financeBudget.state === "ready"
                                         && !!financeBudget.snapshot
                                         && !!financeBudget.snapshot.funding
                                GohuText {
                                    width: parent.width
                                    text: "FUNDING REVIEW // " + financeBudget.selectedMonth
                                    color: Colors.cyan
                                    font.pixelSize: 11
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                }
                                GohuText {
                                    width: parent.width
                                    text: "INCOME CATEGORY ACTIVITY // "
                                          + (financeBudget.snapshot
                                             && financeBudget.snapshot.funding.incomeCategoryActivityCents !== null
                                             ? root.moneyText(financeBudget.snapshot.funding.incomeCategoryActivityCents)
                                             : "NOT REPORTED BY ACTUAL")
                                    color: Colors.white
                                    font.pixelSize: 9
                                    textFormat: Text.PlainText
                                    wrapMode: Text.WordWrap
                                }
                                GohuText {
                                    width: parent.width
                                    text: "MONTHLY INCOME (ACTUAL) // "
                                          + (financeBudget.snapshot
                                             && financeBudget.snapshot.funding.reportedIncomeCents !== null
                                             ? root.moneyText(financeBudget.snapshot.funding.reportedIncomeCents)
                                             : "NOT REPORTED")
                                    color: Colors.white
                                    font.pixelSize: 9
                                    textFormat: Text.PlainText
                                    wrapMode: Text.WordWrap
                                }
                                GohuText {
                                    width: parent.width
                                    text: "INCOME CATEGORIES // "
                                          + (financeBudget.snapshot
                                             ? financeBudget.snapshot.funding.incomeCategoryCount : 0)
                                    color: Colors.cyan
                                    font.pixelSize: 9
                                    textFormat: Text.PlainText
                                }
                                GohuText {
                                    width: parent.width
                                    text: "POSITIVE UNCATEGORIZED // "
                                          + (financeBudget.snapshot
                                             ? financeBudget.snapshot.funding.positiveUncategorizedCount : 0)
                                          + " ITEMS / "
                                          + root.moneyText(financeBudget.snapshot
                                              ? financeBudget.snapshot.funding.positiveUncategorizedCents : null)
                                    color: Colors.orange
                                    font.pixelSize: 9
                                    textFormat: Text.PlainText
                                    wrapMode: Text.WordWrap
                                }
                                GohuText {
                                    width: parent.width
                                    text: "REVIEW POSITIVE UNCATEGORIZED ITEMS IN ACTUAL. "
                                          + "THEY MAY BE REFUNDS OR TRANSFERS, NOT INCOME."
                                    color: Colors.orange
                                    font.pixelSize: 9
                                    textFormat: Text.PlainText
                                    wrapMode: Text.WordWrap
                                }
                                GohuText {
                                    width: parent.width
                                    text: "OPENING BALANCES // NOT VERIFIED FROM THIS MONTH"
                                    color: Colors.orange
                                    font.pixelSize: 9
                                    textFormat: Text.PlainText
                                    wrapMode: Text.WordWrap
                                }
                                ActionButton {
                                    id: guidedFundingSetup
                                    width: parent.width
                                    height: 28
                                    label: guidedFundingPane.expanded
                                           ? "HIDE FUNDING SETUP" : "GUIDED FUNDING SETUP"
                                    labelPixelSize: 9
                                    accentColor: Colors.cyan
                                    trackLabelGlowLocally: true
                                    available: financeBudget.state === "ready"
                                               && !!financeBudget.snapshot
                                    onLeftClicked: {
                                        if(guidedFundingPane.expanded)
                                            guidedFundingPane.clear();
                                        else
                                            guidedFundingPane.begin();
                                    }
                                }
                                FinanceFundingSetupPane {
                                    id: guidedFundingPane
                                    width: parent.width
                                    snapshot: financeBudget.snapshot
                                    writeState: financeFundingWrite.state
                                    writeMessage: financeFundingWrite.message
                                    onSaveRequested: function(payload) {
                                        if(financeBudget.state === "ready"
                                                && financeBudget.snapshot
                                                && payload && payload.mode === "income"
                                                && payload.sourceKey === financeBudget.snapshot.sourceKey
                                                && payload.month === financeBudget.snapshot.month
                                                && financeFundingWrite.state !== "pending"
                                                && financeFundingWrite.state !== "uncertain")
                                            financeFundingWrite.submit(payload);
                                    }
                                }
                                ActionButton {
                                    id: reviewIncoming
                                    width: parent.width
                                    height: 28
                                    label: incomeCategoryPane.expanded
                                          ? "HIDE INCOME PREVIEW" : "REVIEW INCOMING"
                                    labelPixelSize: 9
                                    accentColor: Colors.cyan
                                    trackLabelGlowLocally: true
                                    available: financeBudget.state === "ready"
                                               && !!financeBudget.snapshot
                                               && !!financeBudget.snapshot.incomeReview
                                    onLeftClicked: {
                                        if (incomeCategoryPane.expanded)
                                            incomeCategoryPane.clear();
                                        else
                                            incomeCategoryPane.openReview();
                                    }
                                }
                                FinanceIncomeCategorizationPane {
                                    id: incomeCategoryPane
                                    width: parent.width
                                    snapshot: financeBudget.snapshot
                                }
                                ActionButton {
                                    id: inspectOpeningBalances
                                    width: parent.width
                                    height: 28
                                    trackLabelGlowLocally: true
                                    label: "INSPECT OPENING BALANCES"
                                    labelPixelSize: 9
                                    accentColor: Colors.cyan
                                    available: financeBudget.state === "ready"
                                        && !!financeBudget.snapshot
                                        && openingHistory.state !== "reading"
                                    onLeftClicked: openingHistory.scan()
                                }
                                GohuText {
                                    width: parent.width
                                    text: openingHistory.message
                                    textFormat: Text.PlainText
                                    font.pixelSize: 9
                                    color: openingHistory.state === "ready"
                                        ? Colors.cyan : Colors.orange
                                    wrapMode: Text.WordWrap
                                }
                                GohuText {
                                    width: parent.width
                                    visible: openingHistory.state === "ready"
                                    text: "RECORDS INSPECTED // " + openingHistory.recordsInspected
                                    textFormat: Text.PlainText
                                    font.pixelSize: 9
                                    color: Colors.cyan
                                }
                                Repeater {
                                    model: openingHistory.state === "ready"
                                        ? openingHistory.accounts : []
                                    delegate: Rectangle {
                                        required property var modelData
                                        width: budgetList.width
                                        height: historyColumn.implicitHeight + 12
                                        color: Colors.black
                                        border.color: Colors.cyan
                                        Column {
                                            id: historyColumn
                                            x: 6
                                            y: 6
                                            width: parent.width - 12
                                            spacing: 4
                                            GohuText {
                                                width: parent.width
                                                text: modelData.accountName
                                                textFormat: Text.PlainText
                                                font.pixelSize: 10
                                                color: Colors.white
                                                elide: Text.ElideRight
                                            }
                                            GohuText {
                                                width: parent.width
                                                text: "FIRST RECORDED // "
                                                      + (modelData.firstRecordedDate || "NO TRANSACTIONS")
                                                textFormat: Text.PlainText
                                                font.pixelSize: 9
                                                color: Colors.cyan
                                                wrapMode: Text.WordWrap
                                            }
                                            GohuText {
                                                width: parent.width
                                                text: "FIRST AMOUNT // "
                                                      + root.moneyText(modelData.firstRecordedAmountCents)
                                                textFormat: Text.PlainText
                                                font.pixelSize: 9
                                                color: Colors.cyan
                                            }
                                            GohuText {
                                                width: parent.width
                                                text: "STARTING BALANCE CANDIDATES // "
                                                      + modelData.startingBalanceCandidateCount
                                                      + " / " + root.moneyText(modelData.startingBalanceCandidateCents)
                                                textFormat: Text.PlainText
                                                font.pixelSize: 9
                                                color: Colors.orange
                                                wrapMode: Text.WordWrap
                                            }
                                            GohuText {
                                                width: parent.width
                                                text: "NOT VERIFIED // CHECK BANK OPENING RECORD"
                                                textFormat: Text.PlainText
                                                font.pixelSize: 9
                                                color: Colors.orange
                                                wrapMode: Text.WordWrap
                                            }
                                        }
                                    }
                                }
                                GohuText {
                                    width: parent.width
                                    text: "ACCOUNT BALANCE IS NOT THE SAME AS TO BUDGET. "
                                          + "REVIEW STARTING BALANCES AND INCOME IN ACTUAL."
                                    color: Colors.cyan
                                    font.pixelSize: 9
                                    textFormat: Text.PlainText
                                    wrapMode: Text.WordWrap
                                }
                            }
                            GohuText {
                                text: "ACCOUNTS"
                                font.pixelSize: 12
                                color: Colors.omnitrix
                            }
                            Repeater {
                                model: financeBudget.snapshot
                                       ? financeBudget.snapshot.accounts : []
                                delegate: Rectangle {
                                    required property var modelData
                                    width: budgetList.width
                                    height: 42
                                    color: Colors.black
                                    border.color: Colors.omnitrix
                                    GohuText {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.margins: 5
                                        text: modelData.name
                                        textFormat: Text.PlainText
                                        font.pixelSize: 10
                                        color: Colors.white
                                        elide: Text.ElideRight
                                    }
                                    GohuText {
                                        anchors.left: parent.left
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 5
                                        text: root.moneyText(modelData.balanceCents)
                                        font.pixelSize: 11
                                        color: Colors.omnitrix
                                    }
                                }
                            }

                            GohuText {
                                text: "CATEGORIES"
                                font.pixelSize: 12
                                color: Colors.cyan
                            }
                            ActionButton {
                                id: checkAllocationLock
                                width: parent.width
                                height: 28
                                trackLabelGlowLocally: true
                                label: "CHECK WRITE LOCK"
                                labelPixelSize: 10
                                accentColor: Colors.cyan
                                available: allocationGateCheck.state !== "checking"
                                onLeftClicked: allocationGateCheck.check()
                            }
                            GohuText {
                                width: parent.width
                                text: allocationGateCheck.message
                                textFormat: Text.PlainText
                                font.pixelSize: 9
                                color: allocationGateCheck.state === "locked"
                                       ? Colors.cyan : Colors.orange
                                wrapMode: Text.WordWrap
                            }
                            FinanceCategoryAllocationPane {
                                id: allocationPreviewPane
                                width: parent.width
                                snapshot: financeBudget.snapshot
                                writeState: financeAllocationWrite.state
                                writeMessage: financeAllocationWrite.message
                                onSaveRequested: function(payload) {
                                    financeAllocationWrite.submit(payload);
                                }
                            }
                            GohuText {
                                width: parent.width
                                text: financeAllocationWrite.message
                                textFormat: Text.PlainText
                                font.pixelSize: 9
                                color: financeAllocationWrite.state === "committed"
                                       ? Colors.omnitrix : Colors.orange
                                wrapMode: Text.WordWrap
                            }
                            Repeater {
                                model: financeBudget.snapshot
                                       ? financeBudget.snapshot.categories : []
                                delegate: Rectangle {
                                    required property var modelData
                                    width: budgetList.width
                                    height: 76
                                    color: Colors.black
                                    border.color: modelData.availableCents < 0
                                                  ? Colors.magenta : Colors.cyan
                                    readonly property real usageRatio:
                                        modelData.budgetedCents > 0
                                        ? Math.max(0, Math.min(1,
                                            Math.max(0, -modelData.spentCents)
                                            / modelData.budgetedCents))
                                        : 0

                                    ActionButton {
                                        id: allocationButton
                                        anchors.top: parent.top
                                        anchors.topMargin: 4
                                        anchors.right: parent.right
                                        anchors.rightMargin: 5
                                        width: 78
                                        height: 24
                                        trackLabelGlowLocally: true
                                        label: "ALLOCATE"
                                        labelPixelSize: 9
                                        accentColor: Colors.cyan
                                        available: financeBudget.state === "ready"
                                                   && !!financeBudget.snapshot
                                                   && financeAllocationWrite.state !== "pending"
                                                   && financeAllocationWrite.state !== "uncertain"
                                        onLeftClicked: allocationPreviewPane.begin(modelData)
                                    }
                                    GohuText {
                                        anchors.top: parent.top
                                        anchors.left: parent.left
                                        anchors.right: allocationButton.left
                                        anchors.margins: 5
                                        text: modelData.name
                                        textFormat: Text.PlainText
                                        font.pixelSize: 10
                                        color: Colors.white
                                        elide: Text.ElideRight
                                    }
                                    GohuText {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.topMargin: 24
                                        anchors.leftMargin: 5
                                        text: "SET " + root.moneyText(modelData.budgetedCents)
                                              + "  NET SPENT " + root.moneyText(modelData.spentCents)
                                        textFormat: Text.PlainText
                                        font.pixelSize: 9
                                        color: Colors.cyan
                                    }
                                    GohuText {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.topMargin: 42
                                        anchors.leftMargin: 5
                                        text: "LEFT " + root.moneyText(modelData.availableCents)
                                              + (modelData.availableCents < 0
                                                 ? "  // OVERSPENT" : "")
                                        textFormat: Text.PlainText
                                        font.pixelSize: 9
                                        color: modelData.availableCents < 0
                                               ? Colors.magenta : Colors.omnitrix
                                    }
                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 5
                                        height: 3
                                        color: Colors.dark
                                        Rectangle {
                                            width: parent.width * usageRatio
                                            height: parent.height
                                            color: modelData.availableCents < 0
                                                   ? Colors.magenta : Colors.cyan
                                        }
                                    }
                                }
                            }

                            }
}
FinanceAccountsPane {
    id: financeAccountsPane
    width: parent.width
    visible: root.budgetSection==="accounts"
    snapshot: financeBudget.snapshot
    onNewTransactionRequested: {
        root.selectBudgetSection("transactions");
        if(financeAccountsPane.selectedAccountId)
            transactionDraftPane.beginForAccount(financeAccountsPane.selectedAccountId);
        else
            transactionDraftPane.begin();
    }
}
FinanceCategoriesPane {
    id: financeCategoriesPane
    width: parent.width
    visible: root.budgetSection==="categories"
    snapshot: financeBudget.snapshot
    writeState: financeCategoryWrite.state
    writeMessage: financeCategoryWrite.message
    groupWriteState: financeCategoryGroupWrite.state
    groupWriteMessage: financeCategoryGroupWrite.message
    externalWriteBusy: financeWrite.state==="pending"
        || financeWrite.state==="uncertain"
        || financeAllocationWrite.state==="pending"
        || financeAllocationWrite.state==="uncertain"
        || financeFundingWrite.state==="pending"
        || financeFundingWrite.state==="uncertain"
    onGroupSaveRequested: function(payload) {
        if(financeBudget.state==="ready" && financeBudget.snapshot
                && payload
                && payload.sourceKey===financeBudget.snapshot.sourceKey
                && payload.month===financeBudget.snapshot.month
                && financeCategoryGroupWrite.state!=="pending"
                && financeCategoryGroupWrite.state!=="uncertain"
                && financeCategoryWrite.state!=="pending"
                && financeCategoryWrite.state!=="uncertain"
                && financeWrite.state!=="pending"
                && financeWrite.state!=="uncertain"
                && financeAllocationWrite.state!=="pending"
                && financeAllocationWrite.state!=="uncertain"
                && financeFundingWrite.state!=="pending"
                && financeFundingWrite.state!=="uncertain")
            financeCategoryGroupWrite.submit(payload);
    }
    onSaveRequested: function(payload) {
        if(financeBudget.state==="ready" && financeBudget.snapshot
                && payload
                && payload.sourceKey===financeBudget.snapshot.sourceKey
                && payload.month===financeBudget.snapshot.month
                && financeCategoryWrite.state!=="pending"
                && financeCategoryWrite.state!=="uncertain"
                && financeCategoryGroupWrite.state!=="pending"
                && financeCategoryGroupWrite.state!=="uncertain"
                && financeWrite.state!=="pending"
                && financeWrite.state!=="uncertain"
                && financeAllocationWrite.state!=="pending"
                && financeAllocationWrite.state!=="uncertain"
                && financeFundingWrite.state!=="pending"
                && financeFundingWrite.state!=="uncertain")
            financeCategoryWrite.submit(payload);
    }
    onEditBudgetRequested: function(category) {
        root.selectBudgetSection("budget");
        financeBudgetGrid.choose(category);
    }
}
Column {
    id: transactionsSectionContent
    width: parent.width
    spacing: 7
    visible: root.budgetSection==="transactions"
Row {
                                width: parent.width
                                spacing: 7
                                GohuText {
                                    width: parent.width - newTransactionDraft.width - 7
                                    height: 30
                                    verticalAlignment: Text.AlignVCenter
                                    text: "TRANSACTIONS // "
                                          + (financeBudget.snapshot
                                             ? financeBudget.snapshot.transactionsCount : 0)
                                    textFormat: Text.PlainText
                                    font.pixelSize: 11
                                    color: Colors.cyan
                                    elide: Text.ElideRight
                                }
                                ActionButton {
                                    id: newTransactionDraft
                                    // Same reactive label/glow tracking as the
                                    // four actions within the staged draft.
                                    trackLabelGlowLocally: true
                                    width: 84
                                    height: 30
                                    label: "NEW DRAFT"
                                    labelPixelSize: 9
                                    accentColor: Colors.omnitrix
                                    available: financeBudget.state === "ready"
                                               && financeBudget.snapshot
                                               && financeBudget.snapshot.accounts.length > 0
                                               && financeWrite.state !== "pending"
                                    onLeftClicked: transactionDraftPane.begin()
                                }
                            }

                            FinanceTransactionDraftPane {
                                id: transactionDraftPane
                                width: parent.width
                                accounts: financeBudget.snapshot
                                          ? financeBudget.snapshot.accounts : []
                                selectedMonth: financeBudget.selectedMonth
                                sourceKey: financeBudget.snapshot
                                           ? financeBudget.snapshot.sourceKey : ""
                                saveState: financeWrite.state
                                saveMessage: financeWrite.message
                                allowCategoryPreview: root.budgetExperienceMode==="simple"
                                draftStoreState: financeDrafts.state
                                draftStoreMessage: financeDrafts.message
                                onDraftSaveRequested: function(payload) {
                                    financeDrafts.upsert(payload);
                                }
                                onCategoryPreviewRequested: function(candidate) {
                                    if(root.menuOpen && root.selectedMainMode==="budget"
                                            && root.selectedBudgetSubMode==="budget"
                                            && root.budgetExperienceMode==="simple"
                                            && root.budgetSection==="transactions"
                                            && financeBudget.state==="ready"
                                            && !financeBudget.loading
                                            && financeBudget.snapshot
                                            && financeWrite.state!=="pending"
                                            && financeWrite.state!=="uncertain"
                                            && !transactionDraftPane.editing
                                            && candidate
                                            && candidate.sourceKey===financeBudget.snapshot.sourceKey
                                            && candidate.month===financeBudget.snapshot.month
                                            && expenseCategoryPreviewPane.begin(candidate)) {
                                        transactionDraftPane.categoryPreviewArmed=true;
                                    }
                                }
                                onSaveRequested: function(payload) {
                                    // M3c is UI ONLY: never silently drop a
                                    // previewed category into the old D9 writer.
                                    if(!transactionDraftPane.categoryPreviewArmed)
                                        financeWrite.submit(payload);
                                }
                            }

                            FinanceExpenseCategoryPreviewPane {
                                id: expenseCategoryPreviewPane
                                objectName: "financeBudgetExpenseCategoryPreview"
                                width: parent.width
                                snapshot: financeBudget.snapshot
                            }
                            Connections {
                                target: transactionDraftPane
                                function onDateTextChanged() { expenseCategoryPreviewPane.clear(); }
                                function onPayeeTextChanged() { expenseCategoryPreviewPane.clear(); }
                                function onAmountTextChanged() { expenseCategoryPreviewPane.clear(); }
                                function onDirectionChanged() { expenseCategoryPreviewPane.clear(); }
                                function onAccountIndexChanged() { expenseCategoryPreviewPane.clear(); }
                                function onEditingChanged() { expenseCategoryPreviewPane.clear(); }
                                function onOpenChanged() {
                                    if(!transactionDraftPane.open)expenseCategoryPreviewPane.clear();
                                }
                                function onCategoryPreviewArmedChanged() {
                                    if(!transactionDraftPane.categoryPreviewArmed)
                                        expenseCategoryPreviewPane.clear();
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 7
                                GohuText {
                                    width: parent.width - reloadDrafts.width - 7
                                    height: 28
                                    verticalAlignment: Text.AlignVCenter
                                    text: "SAVED DRAFTS // " + financeDrafts.drafts.length
                                    font.pixelSize: 10
                                    textFormat: Text.PlainText
                                    color: Colors.cyan
                                    elide: Text.ElideRight
                                }
                                ActionButton {
                                    id: reloadDrafts
                                    trackLabelGlowLocally: true
                                    width: 66
                                    height: 28
                                    repeatArtwork: true; label: "RELOAD"
                                    repeatLifecycle: ({phase:financeDrafts.readbackPhase,progress:-1})
                                    labelPixelSize: 9
                                    accentColor: Colors.cyan
                                    available: financeDrafts.state !== "pending"
                                    onLeftClicked: financeDrafts.refresh(true)
                                }
                            }
                            GohuText {
                                width: parent.width
                                visible: financeDrafts.state === "failed"
                                text: financeDrafts.message
                                textFormat: Text.PlainText
                                font.pixelSize: 9
                                color: Colors.orange
                                wrapMode: Text.WordWrap
                            }
                            Repeater {
                                model: financeDrafts.drafts
                                delegate: Rectangle {
                                    required property var modelData
                                    property bool deleteArmed: false
                                    width: budgetList.width
                                    height: 62
                                    color: Colors.black
                                    border.width: 1
                                    border.color: Colors.cyan
                                    GohuText {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.leftMargin: 5
                                        anchors.topMargin: 5
                                        width: parent.width - 10
                                        text: (modelData.payeeText || "UNTITLED")
                                              + " // " + (modelData.dateText || "NO DATE")
                                        textFormat: Text.PlainText
                                        font.pixelSize: 9
                                        color: Colors.white
                                        elide: Text.ElideRight
                                    }
                                    GohuText {
                                        anchors.left: parent.left
                                        anchors.bottom: parent.bottom
                                        anchors.leftMargin: 5
                                        anchors.bottomMargin: 8
                                        text: "LOCAL ONLY"
                                        font.pixelSize: 9
                                        color: Colors.cyan
                                    }
                                    OpenButton {
                                        anchors.bottom: parent.bottom
                                        anchors.right: deleteLocalDraft.left
                                        anchors.rightMargin: 7
                                        anchors.bottomMargin: 4
                                        width: 50
                                        height: 25
                                        trackLabelGlowLocally: true
                                        label: "OPEN"
                                        labelPixelSize: 9
                                        available: !transactionDraftPane.open
                                            && financeDrafts.state === "ready"
                                            && financeBudget.snapshot
                                            && financeBudget.snapshot.accounts.some(
                                                function(a) {return a.id === modelData.accountId;})
                                        onLeftClicked: transactionDraftPane.beginStored(modelData)
                                    }
                                    ActionButton {
                                        id: deleteLocalDraft
                                        anchors.right: parent.right
                                        anchors.rightMargin: 4
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 4
                                        width: 65
                                        height: 25
                                        trackLabelGlowLocally: true
                                        label: deleteArmed ? "CONFIRM" : "DELETE"
                                        labelPixelSize: 9
                                        accentColor: deleteArmed ? Colors.red : Colors.orange
                                        available: financeDrafts.state === "ready"
                                            && !transactionDraftPane.open
                                        onLeftClicked: {
                                            if (!deleteArmed) {
                                                deleteArmed = true;
                                            } else {
                                                financeDrafts.remove(modelData.id);
                                            }
                                        }
                                    }
                                }
                            }

                            GohuText {
                                width: parent.width
                                visible: financeBudget.snapshot
                                         && financeBudget.snapshot.transactionsCount === 0
                                text: "NO TRANSACTIONS IN SELECTED MONTH"
                                textFormat: Text.PlainText
                                font.pixelSize: 9
                                color: Colors.white
                            }

                            Repeater {
                                model: financeBudget.snapshot
                                       ? financeBudget.snapshot.transactions : []
                                delegate: Rectangle {
                                    required property var modelData
                                    width: budgetList.width
                                    height: 54
                                    color: Colors.black
                                    border.width: 1
                                    border.color: Colors.cyan
                                    GohuText {
                                        anchors.left: parent.left
                                        anchors.right: editTransaction.left
                                        anchors.top: parent.top
                                        anchors.margins: 5
                                        text: modelData.date + "  " + modelData.description
                                        textFormat: Text.PlainText
                                        color: Colors.white
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                    }
                                    GohuText {
                                        anchors.left: parent.left
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 5
                                        text: modelData.account
                                        textFormat: Text.PlainText
                                        color: Colors.cyan
                                        font.pixelSize: 9
                                        elide: Text.ElideRight
                                    }
                                    GohuText {
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 5
                                        text: root.moneyText(modelData.amountCents)
                                        textFormat: Text.PlainText
                                        color: modelData.amountCents < 0
                                               ? Colors.orange : Colors.omnitrix
                                        font.pixelSize: 11
                                    }
                                    ActionButton {
                                        id: editTransaction
                                        anchors.top: parent.top
                                        anchors.topMargin: 4
                                        anchors.right: parent.right
                                        anchors.rightMargin: 5
                                        width: 46
                                        height: 24
                                        trackLabelGlowLocally: true
                                        label: "EDIT"
                                        labelPixelSize: 9
                                        accentColor: Colors.cyan
                                        available: modelData.editable === true
                                                   && financeWrite.state !== "pending"
                                                   && financeWrite.state !== "uncertain"
                                        onLeftClicked: transactionDraftPane.beginEdit(modelData)
                                    }

                                }
                            }

                            GohuText {
                                width: parent.width
                                visible: financeBudget.snapshot
                                         && financeBudget.snapshot.transactionsCount > 24
                                text: "LATEST 24 SHOWN // READ ONLY"
                                textFormat: Text.PlainText
                                font.pixelSize: 9
                                color: Colors.orange
                            }
                            }
                        }
                    }
                }

                // A reactive overlay follows the real Budget viewport rather
                // than caching a mapToItem() coordinate through the Column.
                // It stays outside the Column so no extra layout row appears.
                FinanceBudgetScrollRail {
                    id: budgetScrollBar
                    scrollTarget: budgetScroll
                    layoutHost: actualBudgetPage
                }

                // Non-Budget pages reserve a stable local host. Future
                // adapters stay mounted across chassis size transitions.
                FinanceToolHost {
                    id: financeToolHost
                    anchors.fill: parent
                    visible: !actualBudgetPage.visible
                             && root.selectedMainMode !== "research"
                             && root.selectedMainMode !== "strategies"
                             && root.selectedMainMode !== "banking"
                    // Component persists while navigating/resizing, not just while Market is selected.
                    embeddedComponent: marketPaneComponent
                    showEmbedded: root.selectedMainMode === "market"
                    domainTitle: root.selectedMainMode === "budget"
                                 ? root.selectedBudgetSubMode.toUpperCase()
                                 : root.mainModeName().toUpperCase()
                }

                // Owner-scoped Banking page: manual CSV review + provider-native
                // instructions. No financial writer or protected connection route.
                FinanceBankingPane {
                    anchors.fill: parent
                    visible: root.selectedMainMode === "banking"
                    active: root.menuOpen && root.selectedMainMode === "banking"
                }

                // Independent simulation-only Strategies pane.
                FinanceHouseholdPlanningPane {
                    anchors.fill: parent
                    visible: root.selectedMainMode === "strategies"
                    active: root.menuOpen && root.selectedMainMode==="strategies"
                }

                // Research tools share an in-place surface; the crawl and SEC
                // readers remain independent and no new PanelWindow is added.
                Item {
                    id: researchTools
                    anchors.fill: parent
                    visible: root.selectedMainMode === "research"

                    Row {
                        id: researchToolStrip
                        anchors.top: parent.top
                        anchors.topMargin: 4
                        anchors.left: parent.left
                        width: parent.width
                        height: 32
                        spacing: 6
                        readonly property real tabAvailableWidth:
                            Math.max(0, width - spacing * 2)
                        ActionButton {
                            width: Math.min(120, Math.floor(
                                researchToolStrip.tabAvailableWidth * 0.37))
                            height: 28
                            label: "SOURCE CRAWL"
                            labelPixelSize: 9
                            accentColor: Colors.cyan
                            selected: root.researchTool === "crawl"
                            onLeftClicked: root.researchTool = "crawl"
                        }
                        ActionButton {
                            width: Math.min(92, Math.floor(
                                researchToolStrip.tabAvailableWidth * 0.28))
                            height: 28
                            label: "SEC EDGAR"
                            labelPixelSize: 9
                            accentColor: Colors.orange
                            selected: root.researchTool === "sec"
                            onLeftClicked: root.researchTool = "sec"
                        }
                        ActionButton {
                            width: Math.min(109, Math.floor(
                                researchToolStrip.tabAvailableWidth * 0.34))
                            height: 28
                            label: "CANDIDATES"
                            labelPixelSize: 9
                            accentColor: Colors.magenta
                            selected: root.researchTool === "candidates"
                            onLeftClicked: root.researchTool = "candidates"
                        }
                    }
                    FinanceResearchCrawlPane {
                        id: crawlPane
                        anchors.top: researchToolStrip.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        visible: root.researchTool === "crawl"
                        crawlFeed: crawlService
                    }
                    FinanceSecFilingsPane {
                        id: secPane
                        anchors.top: researchToolStrip.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        visible: root.researchTool === "sec"
                        secFeed: secService
                        documentFeed: secDocumentService
                        priceFeed: secPriceService
                    }
                    // M8 exposes M7 using existing owner snapshots only.
                    // No new SEC/Crawl process and no Research write route.
                    FinanceResearchEvidenceCandidatePreviewHost {
                        id: candidateHost
                        anchors.top: researchToolStrip.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        visible: root.researchTool === "candidates"
                        active: root.menuOpen
                            && root.selectedMainMode === "research"
                            && root.researchTool === "candidates"
                        secFeed: secService
                        crawlFeed: crawlService
                    }
                }

                // The diagnostic popup is a modal inspector, not a
                // transparent decoration over live Budget editors. Dim and
                // intercept the entire work area before it reaches underlying
                // controls, even when the pointer is outside the pane.
                Rectangle {
                    id: financeDiagnosticsBackdrop
                    anchors.fill: parent
                    z: 89
                    visible: root.menuOpen && root.diagnosticsOpen
                    color: Qt.rgba(Colors.black.r, Colors.black.g,
                                   Colors.black.b, 0.90)
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.AllButtons
                        preventStealing: true
                        onPressed: function(mouse) { mouse.accepted = true; }
                        onWheel: function(wheel) { wheel.accepted = true; }
                    }
                }

                // Weather's actual in-widget diagnostics popup, generalized.
                // This overlays the active work area; it cannot launch a
                // provider, create a new PanelWindow, or submit a finance write.
                DiagnosticsServicePopup {
                    id: financeDiagnosticsPane
                    z: 90
                    visible: root.menuOpen && root.diagnosticsOpen
                    enabled: visible
                    width: Math.max(0, Math.min(478, parent.width - 16))
                    height: Math.max(0, Math.min(460, parent.height - 16))
                    // Anchor to the live header button, not an assumed
                    // content corner. Keep the popup inside this work-area
                    // if the chassis is resized or space is constrained.
                    readonly property point dropFromButton:
                        financeDiagnosticsButton.mapToItem(parent,
                            financeDiagnosticsButton.width - width,
                            financeDiagnosticsButton.height + 8)
                    x: Math.max(8, Math.min(
                           Math.max(8, parent.width - width - 8),
                           dropFromButton.x))
                    y: Math.max(8, Math.min(
                           Math.max(8, parent.height - height - 8),
                           dropFromButton.y))

                    heading: "FINANCE HEALTH // DIAGNOSTICS"
                    displayedState: root.feedStatus
                    providerLabel: "FINANCE // " + root.mainModeName().toUpperCase()
                    currentAge: "--"
                    showLocation: false
                    serviceRows: root.diagnosticServiceRows
                    ageHeading: "LAST PROVIDER SUCCESS // "
                    reasonHeading: "REASON // SERVICE OWNERS"
                    reason: "EACH ROW READS THE EXISTING SERVICE INSTANCE. "
                            + "IDLE MEANS ITS MODE IS NOT ACTIVE; "
                            + "SNAPSHOT IS NOT A VERIFIED BANK CONNECTION."
                    footnote: "READ ONLY // NO EXTRA FETCHES. "
                              + "NO ACCOUNT LINKING, PERMITS, OR WRITES "
                              + "FROM THIS DIAGNOSTIC POPUP."
                    onCloseRequested: root.diagnosticsOpen = false
                }
            }
        }
        }
    }
}
