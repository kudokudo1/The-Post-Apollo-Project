import QtQuick
import "../components"
import "../services/forest/ForestResidencyPolicy.js" as ResidencyPolicy
import "../services/forest/ForestInventoryPolicy.js" as InventoryPolicy
import "../services/forest/ForestModelLoadingPolicy.js" as LoadingPolicy
import "../services/forest/ForestModelFormPolicy.js" as ModelFormPolicy

// Complete original Forest model selector. The mount owns presentation
// geometry and supplies an explicit owner plus read-only evidence sources.
// No new inventory process, preference store, or execution authority.
ForestModelMenu {
    id: modelPopup
    required property var owner
    required property var localInventory
    required property var modelResidency
    required property var preferenceStore
    scanPhase: LoadingPolicy.phase(localInventory,modelResidency)
    scanProgress: LoadingPolicy.progress(localInventory,modelResidency)
    property string inventoryObjectName: "forestModelInventory"
    property string equipmentObjectName: "forestModelEquipmentSlots"
    property bool formAllowed: !preferenceStore.busy
    property bool equipSmallAllowed: !localInventory.scanning
    property bool equipBigAllowed: !localInventory.scanning
    property bool clearOffered: true
    property bool clearAllowed: !preferenceStore.busy
    property bool individualScanAllowed: !localInventory.scanning && !modelResidency.scanning
    // Optional opaque recipient captures. Full Forest keeps its existing
    // Tree-index ownership; compact never calls Full Forest's selected Tree.
    property var capturePreferenceContext: null
    property var commitPreferenceContext: null
    property var preferenceEpoch: null
    onPreferenceEpochChanged: {
        if(modelFormRow) modelFormRow.invalidateGestures();
        if(modelFormSlider) modelFormSlider.cancelIndexPreview();
    }

    // Per-instance submenu navigation, never shared with another mount.
    property bool autoPreviewOpen: false
    property bool benchmarkReportsOpen: false
    onAutoPreviewOpenChanged: if (autoPreviewOpen) benchmarkReportsOpen = false
    onBenchmarkReportsOpenChanged: if (benchmarkReportsOpen) autoPreviewOpen = false
    onVisibleChanged: {
        if (!visible) {
            autoPreviewOpen = false;
            benchmarkReportsOpen = false;
            if(modelList) modelList.positionViewAtBeginning();
        }
    }

    GohuText {
        id: popupProviderStatus
        anchors.top: modelPopup.headerItem.bottom
        anchors.left: parent.left
        anchors.leftMargin: 9
        anchors.right: parent.right
        anchors.rightMargin: 9
        height: 19
        font.pixelSize: 9
        elide: Text.ElideRight
        color: modelResidency.status === "STALE" ? Colors.orange
            : localInventory.status === "REACHABLE" ? Colors.green : Colors.orange
        text: modelResidency.status === "STALE"
                ? "P0 STALE // SCAN AGAIN (LAST " + modelResidency.lastObservedLocalTime + ")"
            : modelResidency.status === "OBSERVED"
                ? "P0 CHECKED " + modelResidency.lastObservedLocalTime
                    + " // OLLAMA " + localInventory.modelCount + " DISCOVERED"
            : localInventory.scanning || modelResidency.scanning
                ? "OLLAMA // SCANNING"
            : localInventory.status === "REACHABLE"
                ? "OLLAMA // " + localInventory.modelCount + " DISCOVERED"
            : localInventory.status === "NOT_CHECKED"
                ? "OLLAMA // NOT CHECKED"
            : "OLLAMA // NOT CONNECTED"
    }

    // Local equipment and Model Form, deliberately independent
    // of the Coffee Bar, P0 residency and actual model execution.
    Rectangle {
        id: modelEquipmentPanel
        anchors.top: popupProviderStatus.bottom
        anchors.topMargin: 2
        anchors.left: parent.left
        anchors.leftMargin: 7
        anchors.right: parent.right
        anchors.rightMargin: 7
        height: modelPopup.height >= 190 ? 62 : 24
        color: Colors.dark
        border.width: 1
        border.color: Colors.magenta

        ForestModelFormRow {
            id: modelFormRow
            objectName: "forestModelFormRow"
            anchors.top: parent.top
            anchors.topMargin: 2
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 3
            anchors.rightMargin: 3
            selectedForm: modelPopup.owner.selectedModelForm
            targetKey: modelPopup.owner.menuOpen && modelPopup.owner.visible && modelPopup.owner.modelPopupOpen
                && modelPopup.formAllowed && modelPopup.owner.selectedTreeIndex >= 0
                && modelPopup.owner.selectedTreeIndex < modelPopup.owner.selectedTreeEquipment.length
                ? "tree-" + modelPopup.owner.selectedTreeIndex : ""
            captureContext: () => modelPopup.capturePreferenceContext ? modelPopup.capturePreferenceContext() : modelFormRow.targetKey
            commitContext: (context, form) => modelPopup.commitPreferenceContext
                ? modelPopup.commitPreferenceContext(context,"FORM",form)
                : context === modelFormRow.targetKey && modelPopup.owner.chooseModelForm(form)
            Connections {
                target: modelPopup.owner
                function onSelectedTreeIndexChanged() { modelFormRow.invalidateGestures(); }
                function onSelectedTreeEquipmentChanged() { modelFormRow.invalidateGestures(); }
                function onSelectedTreeReasoningStepsChanged() { modelFormRow.invalidateGestures(); }
                function onMenuOpenChanged() { modelFormRow.invalidateGestures(); }
                function onModelPopupOpenChanged() { modelFormRow.invalidateGestures(); }
                function onVisibleChanged() { modelFormRow.invalidateGestures(); }
            }
            Connections {
                target: preferenceStore
                function onBusyChanged() { modelFormRow.invalidateGestures(); }
                function onCommittedChanged() { modelFormRow.invalidateGestures(); }
            }
        }
        ForestModelEquipmentSlots {
            objectName: modelPopup.equipmentObjectName
            anchors.top: modelFormRow.bottom
            anchors.topMargin: 1
            anchors.left: modelFormRow.left
            anchors.right: modelFormRow.right
            visible: modelEquipmentPanel.height >= 62
            equipment: modelPopup.owner.selectedEquipment
            smallLabel: ModelFormPolicy.slotLabel(modelPopup.owner.selectedEquipment, "small",
                localInventory.status, localInventory.models)
            bigLabel: ModelFormPolicy.slotLabel(modelPopup.owner.selectedEquipment, "big",
                localInventory.status, localInventory.models)
            clearOffered: modelPopup.clearOffered
            clearEnabled: modelPopup.owner.menuOpen && modelPopup.owner.modelPopupOpen && modelPopup.clearAllowed
            onClearRequested: slot => modelPopup.owner.clearLocalModel(slot)
        }
    }

    // Read-only profile from the SAME P0 observation as the
    // header LOAD/IDLE badge; never perform a second model probe.
    // Compact popup stages reserve list height over decoration.
    Rectangle {
        id: selectedModelProfilePanel
        anchors.top: modelEquipmentPanel.bottom
        anchors.topMargin: 2
        anchors.left: parent.left
        anchors.leftMargin: 7
        anchors.right: parent.right
        anchors.rightMargin: modelFormSlider.visible ? 53 : 7
        height: modelPopup.height >= 340 ? 48 : 0
        visible: height > 0
        color: Colors.dark
        border.width: 1
        border.color: Colors.cyan
        Accessible.name: "Last observed Ollama P0 model profile, not verified GPU execution or permission"
        GohuText {
            anchors.top: parent.top
            anchors.topMargin: 7
            anchors.left: parent.left
            anchors.leftMargin: 7
            anchors.right: parent.right
            anchors.rightMargin: 7
            text: modelPopup.owner.selectedLocalModel
                ? "PROFILE // " + modelPopup.owner.selectedLocalModel
                : modelPopup.owner.selectedModelForm === "AUTO"
                    ? "PROFILE // AUTO ROUTER NOT CONNECTED"
                    : "PROFILE // NO DISCOVERED " + modelPopup.owner.selectedModelForm + " MODEL"
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Colors.magenta
            font.pixelSize: 10
        }
        GohuText {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 7
            anchors.left: parent.left
            anchors.leftMargin: 7
            anchors.right: parent.right
            anchors.rightMargin: 7
            text: modelPopup.owner.selectedModelProfile.state === "LOADED"
                ? ("SIZE " + modelPopup.owner.selectedModelProfile.sizeMiB
                    + " MiB / VRAM REP " + modelPopup.owner.selectedModelProfile.vramMiB
                    + " MiB / CTX REP " + modelPopup.owner.selectedModelProfile.context)
                : modelPopup.owner.selectedModelProfile.state === "NOT_LOADED"
                    ? "NOT LOADED // NO RESIDENT METRICS"
                    : "P0 STATUS UNKNOWN // SCAN TO UPDATE"
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.pixelSize: 9
            color: Colors.cyan
        }
    }

    ListView {
        id: modelList
        objectName: modelPopup.inventoryObjectName
        visible: !modelPopup.autoPreviewOpen && !modelPopup.benchmarkReportsOpen
        anchors.top: selectedModelProfilePanel.bottom
        anchors.topMargin: selectedModelProfilePanel.visible ? 3 : 2
        anchors.bottom: popupFoot.top
        anchors.bottomMargin: 3
        anchors.left: parent.left
        anchors.leftMargin: 7
        anchors.right: parent.right
        anchors.rightMargin: modelFormSlider.visible ? 53 : 7
        clip: true
        spacing: 5
        boundsBehavior: Flickable.StopAtBounds
        model: localInventory.status === "REACHABLE"
            ? localInventory.models : []
        delegate: ForestModelInventoryCard {
            id: modelEntry
            required property var modelData
            modelName: String(modelData.name || "")
            width: Math.max(1, modelList.width - modelInventoryRail.reservedExtent)
            selectedModelName: modelPopup.owner.selectedLocalModel
            equipment: modelPopup.owner.selectedEquipment
            diskProfile: InventoryPolicy.diskProfile(modelPopup.owner.modelDiskComparison, modelName)
            contextProfile: ResidencyPolicy.modelProfile(
                modelResidency.status, modelResidency.records, modelName)
            observedState: ResidencyPolicy.modelState(
                modelResidency.status, modelResidency.models, modelName)
            canEquipSmall: modelPopup.equipSmallAllowed
            canEquipBig: modelPopup.equipBigAllowed
            scanOffered: true
            scanEnabled: modelPopup.individualScanAllowed
            captureContext: () => modelPopup.capturePreferenceContext ? modelPopup.capturePreferenceContext() : modelPopup.owner.selectedTreeIndex
            onEquipRequested: (slot, name, context) => {
                if (modelPopup.commitPreferenceContext)
                    modelPopup.commitPreferenceContext(context,slot.toUpperCase(),name);
                else if (context === modelPopup.owner.selectedTreeIndex)
                    modelPopup.owner.equipLocalModel(slot, name);
            }
            onScanRequested: name => modelPopup.owner.scanModel(name)
            Connections {
                target: modelPopup.owner
                function onSelectedTreeIndexChanged() { modelEntry.invalidateGestures(); }
                function onSelectedTreeEquipmentChanged() { modelEntry.invalidateGestures(); }
                function onMenuOpenChanged() { modelEntry.invalidateGestures(); }
                function onModelPopupOpenChanged() { modelEntry.invalidateGestures(); }
                function onVisibleChanged() { modelEntry.invalidateGestures(); }
            }
            Connections {
                target: preferenceStore
                function onBusyChanged() { modelEntry.invalidateGestures(); }
                function onCommittedChanged() { modelEntry.invalidateGestures(); }
            }
        }
    }

    // Inventory scrolling and the independent FORM selector use separate lanes.
    NeonScrollBar {
        id: modelInventoryRail
        flickable: modelList
        handleStyle: "star"
        geometryMode: "viewport"
        accountForContentOrigin: true
        visible: modelList.visible && scrollable
        Accessible.ignored: !visible
    }

    // The standard vertical SelectorSlider shares the existing
    // Model Form preference with the direct buttons above. Keep
    // those buttons available when the compact panel hides the rail.
    SelectorSlider {
        id: modelFormSlider
        objectName: "forestModelFormSlider"
        anchors.right: parent.right
        anchors.rightMargin: 7
        anchors.top: modelEquipmentPanel.bottom
        anchors.topMargin: 2
        anchors.bottom: popupFoot.top
        anchors.bottomMargin: 3
        width: 40
        // The shared 52px thumb needs genuine travel after its
        // fixed 38px top and 26px bottom ruler insets.
        visible: modelPopup.owner.modelPopupOpen && modelPopup.width >= 320
            && modelPopup.height >= 320
        selectorProfile: "index"
        indexInteraction: "preview-release"
        count: 3
        optionLabels: ["BIG", "AUTO", "SMALL"]
        currentIndex: modelPopup.owner.selectedModelForm === "BIG" ? 0
            : modelPopup.owner.selectedModelForm === "SMALL" ? 2 : 1
        showIndexReadout: false
        accentColor: modelPopup.owner.activeTree.identityColor
        handleColor: modelPopup.owner.activeTree.identityColor
        handleGradientEnabled: true
        handleGradientBaseColor: modelPopup.owner.activeTree.identityColor
        handleGradientAccentColor: modelPopup.owner.activeTree.gradientAccentColor
        handleGradientTopRight: modelPopup.owner.activeTree.gradientTopRight
        handleGlowColor: modelPopup.owner.activeTree.spiritualIdleGlowColor
        activityGlowColor: modelPopup.owner.activeTree.iconIdleGlowColor
        enabledSlider: modelPopup.owner.menuOpen && modelPopup.owner.modelPopupOpen && visible
            && modelPopup.owner.visible && modelPopup.formAllowed
        Accessible.name: "Forest model form, Big, Auto or Small"
        Accessible.description: "Local model selection only. Auto routing is not connected."
        onVisibleChanged: {
            if (!visible)
                cancelIndexPreview();
        }
        // Existing preview-release cancellation seam. Observe
        // withdrawal immediately even if the same index returns.
        // Do not cancel on our own synchronous equipment echo;
        // same-index external equipment replacement still needs
        // the coordinated gesture-origin / owner revision seam.
        onEnabledSliderChanged: {
            if (!enabledSlider)
                cancelIndexPreview();
        }
        Connections {
            target: modelPopup.owner
            function onSelectedTreeIndexChanged() { modelFormSlider.cancelIndexPreview(); }
            function onMenuOpenChanged() { modelFormSlider.cancelIndexPreview(); }
            function onModelPopupOpenChanged() { modelFormSlider.cancelIndexPreview(); }
            function onVisibleChanged() { modelFormSlider.cancelIndexPreview(); }
        }
        Connections {
            target: preferenceStore
            function onBusyChanged() { modelFormSlider.cancelIndexPreview(); }
            function onCommittedChanged() { modelFormSlider.cancelIndexPreview(); }
        }
        onIndexRequested: function(index) {
            if (enabledSlider && Number.isInteger(index) && index >= 0 && index < 3)
                modelPopup.owner.chooseModelForm(optionLabels[index]);
        }
        GohuText {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 8
            text: "FORM"
            font.pixelSize: 8
            color: modelFormSlider.accentColor
        }
        GohuText {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 8
            text: modelPopup.owner.selectedModelForm
            font.pixelSize: 9
            color: modelFormSlider.accentColor
        }
    }

    GohuText {
        visible: !modelPopup.autoPreviewOpen && !modelPopup.benchmarkReportsOpen && localInventory.modelCount === 0
        anchors.centerIn: modelList
        width: modelList.width - 12
        text: modelPopup.owner.fixtureOnly ? "FIXTURE // NO MODEL SCAN"
            : localInventory.scanning ? "SCANNING INVENTORY"
            : localInventory.status === "NOT_CHECKED" ? "PRESS SCAN ALL"
            : localInventory.status === "REACHABLE" ? "NO MODELS FOUND"
            : "OLLAMA NOT CONNECTED"
        color: Colors.orange
        font.pixelSize: 10
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
    }

    ForestAutoPolicyPreview {
        id: autoPreview
        visible: modelPopup.owner.modelPopupOpen && modelPopup.autoPreviewOpen && !modelPopup.owner.fixtureOnly
        anchors.fill: modelList
        equipment: modelPopup.owner.selectedEquipment
        inventoryStatus: localInventory.status
        inventoryModels: localInventory.models
    }
    Rectangle {
        id: autoPreviewButton
        enabled: !modelPopup.owner.fixtureOnly
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 4
        width: 88
        height: 17
        color: modelPopup.autoPreviewOpen ? Colors.yellow : Colors.dark
        border.width: 1
        border.color: Colors.magenta
        Accessible.name: "Toggle offline AUTO policy example preview"
        GohuText {
            anchors.centerIn: parent
            text: modelPopup.autoPreviewOpen ? "MODELS" : "AUTO PREVIEW"
            color: Colors.magenta
            font.pixelSize: 8
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: modelPopup.autoPreviewOpen = !modelPopup.autoPreviewOpen
        }
    }
    ForestBenchmarkReportView {
        id: benchmarkReportView
        visible: modelPopup.owner.modelPopupOpen && modelPopup.benchmarkReportsOpen && !modelPopup.owner.fixtureOnly
        anchors.fill: modelList
    }
    Rectangle {
        id: benchmarkReportsButton
        enabled: !modelPopup.owner.fixtureOnly
        anchors.right: autoPreviewButton.left
        anchors.rightMargin: 4
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 4
        width: 55
        height: 17
        color: modelPopup.benchmarkReportsOpen ? Colors.yellow : Colors.dark
        border.width: 1
        border.color: Colors.cyan
        Accessible.name: "Toggle imported benchmark report comparison"
        GohuText {
            anchors.centerIn: parent
            text: modelPopup.benchmarkReportsOpen ? "MODELS" : "BENCH"
            color: modelPopup.benchmarkReportsOpen ? Colors.magenta : Colors.cyan
            font.pixelSize: 8
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: modelPopup.benchmarkReportsOpen = !modelPopup.benchmarkReportsOpen
        }
    }
    GohuText {
        id: popupFoot
        anchors.left: parent.left
        anchors.leftMargin: 8
        anchors.right: benchmarkReportsButton.left
        anchors.rightMargin: 4
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 4
        height: 17
        color: modelPopup.owner.lastScannedModel ? Colors.cyan : Colors.orange
        font.pixelSize: 9
        elide: Text.ElideRight
        text: modelPopup.benchmarkReportsOpen ? "IMPORTED REPORTS // UNVERIFIED"
            : modelPopup.autoPreviewOpen ? "EXAMPLE ONLY // NOT ROUTED"
            : modelPopup.owner.lastScannedModel
                ? "SCAN // " + modelPopup.owner.lastScannedModel + " // " + modelPopup.owner.lastModelScanResult
                : "SCAN = OLLAMA INVENTORY + P0 RESIDENCY // ACCESS UNVERIFIED"
    }
}
