import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import QtQuick.Effects
import Qt5Compat.GraphicalEffects
import "../../components"
import "../../components/SystemHelpPolicy.js" as SystemHelp
import "../../components/MemoryProcessLabel.js" as MemoryLabel
                    Column {
            id: systemMonitorBody

required property var controller
            required property var psuTelemetry
            property bool psuActive: false
            readonly property bool psuEditingText: !!(psuDetailLoader.item && psuDetailLoader.item.editingText)
            readonly property string psuDemandToken: pinnedInstrument ? "cpuplus-system-psu" : "appcontrol-system-psu"
            readonly property bool psuDemandActive: psuActive && visible && categoryName === "PSU"
            property string heldPsuToken: ""
            function settlePsuDemand() {
                if (!psuTelemetry) return;
                const next = psuDemandActive ? psuDemandToken : "";
                if (next === heldPsuToken) return;
                if (heldPsuToken) psuTelemetry.releasePsuDemand(heldPsuToken);
                heldPsuToken = next;
                if (next) psuTelemetry.acquirePsuDemand(next);
            }
            onPsuDemandActiveChanged: settlePsuDemand()
            onPsuDemandTokenChanged: settlePsuDemand()
            Component.onCompleted: settlePsuDemand()
            Component.onDestruction: {
                closeContributorReview();
                if (heldPsuToken && psuTelemetry) psuTelemetry.releasePsuDemand(heldPsuToken);
            }

            width: parent.width
            spacing: pinnedInstrument ? 5 : 12
            // CPU++ owns a finite viewport; legacy hosts retain full-height flow.
            property bool pinnedInstrument: false
            // AppControl keeps its parent detail scroll, but contributors
            // occupy one real bounded nested viewport instead of mounting
            // every contributor into the scene on each observation.
            property real legacyViewportHeight: -1
            readonly property bool boundedContributorViewport: pinnedInstrument || legacyViewportHeight >= 0
            property bool detailSubscriptionControl: false
            property bool detailSubscribed: true
            property bool detailSettled: true
            signal detailSubscriptionRequested()
            // CPU++ opts in to read-only selected-process thread observation.
            // AppControl and memory destination controls retain their owners.
            property bool threadInspectionEnabled:false
            property var inspectedThreadTarget:null
            signal threadInspectRequested(var entry)

            readonly property bool detailControllable: detailSubscriptionControl
                && ["CPU","MEMORY","SWAP","STORAGE","GPU"].includes(categoryName)
            readonly property bool detailAvailable: !detailSubscriptionControl
                || (detailSubscribed && detailSettled)
            onDetailAvailableChanged: if (!detailAvailable) {
                closeContributorReview();
                expandedMemoryFolder = "";
                memoryGotoFeedback = "";
                if (memoryWindowPicker) memoryWindowPicker.close();
            }
            // Optional CPU++ structure. The button mount must be a direct
            // child of the overlay host so both share one coordinate space.
            property Item soulButtonMount: null
            property Item soulOverlayHost: null
            readonly property bool floatingSoul: !!soulButtonMount && !!soulOverlayHost
                && soulButtonMount.parent === soulOverlayHost
            readonly property bool soulAvailable: psuActive && visible && !!currentComponent
                && (!floatingSoul || soulButtonMount.visible)
            readonly property string contributorSourceId: String(safeComponent.id || "")
            property string expandedMemoryFolder: ""
            function toggleMemoryFolder(key, sourceId) {
                if (!visible || !compactMemoryReading || contributorSourceId !== sourceId)
                    return;
                closeContributorReview();
                expandedMemoryFolder = expandedMemoryFolder === key ? "" : key;
            }
            onContributorSourceIdChanged: {
                resetContributorScroll();
                closeContributorReview();
                expandedMemoryFolder = "";
                memoryGotoFeedback = "";
                if (memoryWindowPicker) memoryWindowPicker.close();
            }
            onVisibleChanged: if (!visible) {
                resetContributorScroll();
                closeContributorReview();
                expandedMemoryFolder = "";
            }
            onPsuActiveChanged: if (!psuActive) { closeContributorReview(); memoryWindowPicker.close(); }
            property var contributorTermReceipt: null
            property string contributorTermFeedback: ""
            readonly property var contributorTermGate: controller.systemContributorTermGate || null
            readonly property bool contributorTermPending: !!contributorTermReceipt
                && !!contributorTermGate && contributorTermGate.pending === contributorTermReceipt
            function closeContributorReview() {
                if (contributorTermPending)
                    controller.cancelSystemContributorTerm(contributorTermReceipt);
                contributorTermReceipt = null;
                contributorTermFeedback = "";
            }
            property string memoryGotoFeedback: ""
            readonly property bool memoryWindowPickerVisible: memoryWindowPicker.visible
            function selectMemoryWindow(containerId) {
                if (!memoryWindowPicker.visible
                        || !memoryWindowPicker.choices.some(window => window.id === containerId)) return;
                const entry = memoryWindowPicker.target;
                const appOwner = memoryWindowPicker.appOwner;
                memoryWindowPicker.close();
                focusMemoryDestination(entry, containerId, appOwner);
            }
            function openMemoryDestination(entry) {
                if (!visible || !psuActive || !compactMemoryReading || !controller.memoryWindowsFor
                        || !entry || entry._memoryGroupHeader) return;
                let windows = controller.memoryWindowsFor(entry);
                let appOwner = null;
                if (windows.length === 0 && controller.memoryAppRootFor) {
                    appOwner = controller.memoryAppRootFor(entry, contributorScroll.rawRows);
                    if (appOwner) windows = controller.memoryWindowsFor(appOwner);
                }
                memoryGotoFeedback = "";
                if (windows.length === 0)
                    memoryGotoFeedback = "GO TO UNAVAILABLE // NO VERIFIED WINDOW FOR THIS PID";
                else if (windows.length === 1)
                    focusMemoryDestination(entry, windows[0].id, appOwner);
                else {
                    memoryWindowPicker.target = {pid:entry.pid, comm:entry.comm, startTicks:entry.startTicks};
                    memoryWindowPicker.appOwner = appOwner
                        ? {pid:appOwner.pid, comm:appOwner.comm, startTicks:appOwner.startTicks} : null;
                    memoryWindowPicker.choices = windows;
                    memoryWindowPicker.open();
                }
            }
            function focusMemoryDestination(entry, containerId, appOwner) {
                if (!visible || !psuActive || !compactMemoryReading || !controller.focusMemoryWindow) return;
                const routed = controller.focusMemoryWindow(entry, containerId, contributorScroll.rawRows, appOwner);
                if (!routed) memoryGotoFeedback = "GO TO UNAVAILABLE // WINDOW OR APP OWNERSHIP CHANGED";
                else if (appOwner) memoryGotoFeedback = "GO TO // APP WINDOW REQUESTED, NOT A TAB";
            }
            Controls.Popup {
                id: memoryWindowPicker
                objectName: "systemMonitorMemoryWindowPicker"
                parent: systemMonitorBody
                anchors.centerIn: parent
                width: Math.min(360, Math.max(0, systemMonitorBody.width - 16))
                property var target: null
                property var choices: []
                property var appOwner: null
                focus: true
                closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutside
                onClosed: { target = null; appOwner = null; choices = []; }
                background: Rectangle { color: Colors.black; border.color: systemMonitorBody.accent }
                contentItem: ColumnLayout {
                    GohuText { text: memoryWindowPicker.appOwner ? "OPEN APP WINDOW // CHOOSE WINDOW" : "GO TO // CHOOSE WINDOW"; color: Colors.white; font.pixelSize: 11 }
                    ListView {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.min(180, count * 33)
                        clip: true
                        model: memoryWindowPicker.choices
                        delegate: ActionButton {
                            required property var modelData
                            width: ListView.view.width
                            height: 32
                            label: "WINDOW " + modelData.id + (modelData.workspace ? " // " + modelData.workspace : "")
                                + (modelData.name ? " // " + modelData.name : "")
                            labelTextFormatter: SystemHelp.slashInk
                            labelFontSizeMode: Text.HorizontalFit
                            labelMinimumPixelSize: 8
                            activeFocusOnTab: visible
                            keyboardSelected: activeFocus
                            Accessible.role: Accessible.Button
                            Accessible.name: label
                            Accessible.onPressAction: leftClicked(null)
                            Keys.onReturnPressed: leftClicked(null)
                            Keys.onSpacePressed: leftClicked(null)
                            onLeftClicked: systemMonitorBody.selectMemoryWindow(modelData.id)
                        }
                    }
                }
            }
            function beginContributorReview(entry) {
                if (!psuActive || !visible || contributorTermReceipt) return;
                const result = controller.beginSystemContributorTermReview(entry);
                contributorTermReceipt = result.receipt;
                contributorTermFeedback = result.message;
            }
            Connections {
                target: systemMonitorBody.contributorTermGate
                function onPendingChanged() {
                    const receipt = systemMonitorBody.contributorTermReceipt;
                    if (!receipt) return;
                    // The gate publishes its result after clearing pending. Do not
                    // read the derived QML pending binding inside this signal.
                    Qt.callLater(function() {
                        const gate = systemMonitorBody.contributorTermGate;
                        if (!gate || systemMonitorBody.contributorTermReceipt !== receipt
                                || gate.pending === receipt) return;
                        systemMonitorBody.contributorTermFeedback = gate.pending
                            ? "TERM REVIEW CLOSED // RESULT UNAVAILABLE" : gate.feedback;
                        systemMonitorBody.contributorTermReceipt = null;
                    });
                }
            }
            function resetContributorScroll() { if (contributorScroll) contributorScroll.positionViewAtBeginning(); }

            visible:
                controller.selectedResultIsSystemComponent()
                && controller.selectedResult() !== null

            property var selectedRecord:
                controller.selectedResult()
            property var currentComponent:
                controller.favoriteSourceItem(selectedRecord)
                || selectedRecord
            readonly property var safeComponent:
                currentComponent || ({})
            property color accent:
                controller.systemAccent(currentComponent)
            readonly property string categoryName:
                String(safeComponent.category || "").toUpperCase()
            readonly property bool categoryTextAccent:
                categoryName === "NETWORK" || categoryName === "STORAGE"
            readonly property bool pinnedPsuInstrument: pinnedInstrument && categoryName === "PSU"
            readonly property var psuCardReading: pinnedPsuInstrument && psuTelemetry
                ? psuTelemetry.psuReading || ({}) : ({})
            readonly property bool psuHasAc: validPsuWatts(psuCardReading.measuredAcWatts)
            readonly property bool psuHasDc: validPsuWatts(psuCardReading.measuredDcWatts)
            function validPsuWatts(value) {
                return typeof value === "number" && Number.isFinite(value) && value >= 0;
            }
            function psuWatts(value) { return value.toFixed(1) + " W"; }
            readonly property string psuMeasuredLabel: psuHasAc ? "MEASURED AC"
                : psuHasDc ? "MEASURED DC" : "MEASURED AC / DC"
            readonly property string psuMeasuredValue: psuHasAc ? psuWatts(psuCardReading.measuredAcWatts)
                : psuHasDc ? psuWatts(psuCardReading.measuredDcWatts) : "NOT REPORTED"
            readonly property string psuEstimatedValue:
                psuCardReading.estimateState === "estimated" && validPsuWatts(psuCardReading.estimatedAcWatts)
                ? psuWatts(psuCardReading.estimatedAcWatts)
                : psuCardReading.estimateState === "out_of_range" ? "OUTSIDE RANGE"
                : psuCardReading.estimateState === "missing_basis" ? "BASIS UNAVAILABLE"
                : "NOT CALIBRATED"
            readonly property bool pinnedMemoryInk: pinnedInstrument && categoryName === "MEMORY"
            readonly property bool compactMemoryReading: pinnedInstrument && categoryName === "MEMORY"
                && String(safeComponent.detail || "").startsWith("AVAILABLE ")
                && String(safeComponent.secondary || "").length > 0

            Item {
                id: systemSoulStrip
                objectName: "systemMonitorSoulStrip"
                width: systemMonitorBody.width
                visible: systemMonitorBody.soulAvailable && !systemMonitorBody.floatingSoul
                height: visible ? systemSoulButton.height
                    + (systemSoulReader.active ? systemSoulReader.height + 4 : 0) : 0
                readonly property var page: SystemHelp.page(systemMonitorBody.categoryName)

                SoulButton {
                    id: systemSoulButton
                    objectName: "systemMonitorSoulButton"
                    parent: systemMonitorBody.floatingSoul
                        ? systemMonitorBody.soulButtonMount : systemSoulStrip
                    anchors.right: parent.right
                    anchors.rightMargin: systemMonitorBody.floatingSoul ? 0
                        : systemMonitorBody.pinnedInstrument ? 4 : 7
                    y: systemMonitorBody.floatingSoul ? Math.max(0, (parent.height - height) / 2) : 0
                    width: 26
                    height: 26
                    visible: systemMonitorBody.soulAvailable
                    available: visible
                    contextId: "system:" + systemMonitorBody.contributorSourceId
                    Accessible.name: "Soul information for " + systemSoulStrip.page[0]
                }
                Loader {
                    id: systemSoulReader
                    parent: systemMonitorBody.floatingSoul
                        ? systemMonitorBody.soulOverlayHost : systemSoulStrip
                    active: systemMonitorBody.soulAvailable && systemSoulButton.informationOpen
                    z: systemMonitorBody.floatingSoul ? 1600 : 0
                    readonly property real inset: systemMonitorBody.floatingSoul ? 8
                        : systemSoulButton.anchors.rightMargin
                    readonly property real buttonRight: systemSoulButton.x + systemSoulButton.width
                        + (systemMonitorBody.floatingSoul ? systemMonitorBody.soulButtonMount.x : 0)
                    readonly property real buttonBottom: systemSoulButton.y + systemSoulButton.height
                        + (systemMonitorBody.floatingSoul ? systemMonitorBody.soulButtonMount.y : 0)
                    width: Math.max(0, Math.min(350, parent.width - 2 * inset))
                    x: Math.max(inset, Math.min(buttonRight - width, parent.width - inset - width))
                    y: buttonBottom + 4
                    height: item ? item.height : 0
                    readonly property real heightBudget: systemMonitorBody.floatingSoul
                        ? Math.max(0, Math.min(250, parent.height - y - inset))
                        : systemMonitorBody.pinnedInstrument
                          ? Math.max(105, Math.min(158, Math.floor(systemMonitorBody.height * 0.36))) : 158
                    sourceComponent: SoulPopup {
                        id: systemSoulPopup
                        objectName: "systemMonitorSoulPopup"
                        open: systemSoulReader.active
                        width: systemSoulReader.width
                        maximumHeight: systemSoulReader.heightBudget
                        sizeLevel: 2
                        title: SystemHelp.slashInk(systemSoulStrip.page[0] + " // SOUL")
                        titleFormat: Text.StyledText
                        titleColor: systemMonitorBody.accent
                        prismContextLabel: systemSoulStrip.page[0] + " SYSTEM"
                        prismContextExplanation: systemSoulStrip.page[2]
                        onCloseRequested: systemSoulButton.dismissInformation()

                        NeonScrollPaneV2 {
                            width: parent.width
                            availableExtent: Math.max(0, systemSoulPopup.height
                                - systemSoulPopup.minimumReadableHeight)
                            contentExtent: explanation.implicitHeight
                            Column {
                                id: explanation
                                width: Math.max(0, parent.width - 18)
                                spacing: 5
                                Repeater {
                                    model: [
                                        ["WHAT IT DOES", systemSoulStrip.page[1]],
                                        ["WHAT YOU’RE SEEING", systemSoulStrip.page[2]],
                                        ["WHAT YOU CAN CHANGE", systemSoulStrip.page[3]]
                                    ]
                                    delegate: Column {
                                        required property var modelData
                                        width: explanation.width
                                        spacing: 2
                                        SoulPopupText {
                                            width: parent.width
                                            text: modelData[0]
                                            color: systemMonitorBody.accent
                                        }
                                        SoulPopupText {
                                            width: parent.width
                                            text: modelData[1]
                                            font.pixelSize: 10
                                            color: Colors.white
                                            glowColor: Colors.cyan
                                            wrapMode: Text.Wrap
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            readonly property real pinnedDetailsHeight:
                Math.max(0, height - fixedInstrument.height - spacing
                    - (systemSoulStrip.visible ? systemSoulStrip.height + spacing : 0))

            Column {
                id: fixedInstrument
                visible: systemMonitorBody.categoryName !== "PSU" || systemMonitorBody.pinnedPsuInstrument
                objectName: "systemMonitorFixedInstrument"
                width: systemMonitorBody.width
                spacing: systemMonitorBody.spacing
                Row {
                    width: parent.width
                    height: systemMonitorBody.pinnedInstrument ? 62 : 78
                    spacing: 2
                    clip: false

                    Item {
                        width: (parent.width - parent.spacing) * 0.42
                        height: parent.height
                        clip: false

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: systemMonitorBody.pinnedInstrument ? 4 : 7
                            color: Colors.black
                            border.width:
                                controller.savedSystemWatchSourceId ===
                                    String(systemMonitorBody.safeComponent.id || "")
                                && controller.savedSystemWatchBoxId === "utilization" ? 3 : 1
                            border.color:
                                controller.savedSystemWatchSourceId ===
                                    String(systemMonitorBody.safeComponent.id || "")
                                && controller.savedSystemWatchBoxId === "utilization"
                                ? Colors.magenta : systemMonitorBody.accent

                            RectangularShadow {
                                anchors.fill: parent
                                spread: 3
                                z: -1
                                opacity: 0.28
                                color: systemMonitorBody.accent
                            }

                            Column {
                                anchors.fill: parent
                                anchors.margins: systemMonitorBody.pinnedInstrument ? 5 : 8
                                spacing: 4

                                SystemSlashText {
                                    objectName: "systemMonitorUtilizationLabel"
                                    plainValue: systemMonitorBody.pinnedPsuInstrument
                                        ? systemMonitorBody.psuMeasuredLabel : "UTILIZATION"
                                    font.pixelSize: 10
                                    color: systemMonitorBody.accent

                                    layer.enabled: true
                                    layer.effect: DropShadow {
                                        radius: 6
                                        samples: 5
                                        opacity: 0.46
                                        color: systemMonitorBody.accent
                                        transparentBorder: true
                                    }
                                }

                                SystemSlashText {
                                    objectName: "systemMonitorUtilizationValue"
                                    useDataInk: systemMonitorBody.pinnedInstrument
                                    width: systemMonitorBody.pinnedPsuInstrument ? parent.width : implicitWidth
                                    fontSizeMode: systemMonitorBody.pinnedPsuInstrument ? Text.HorizontalFit : Text.FixedSize
                                    minimumPixelSize: 8
                                    elide: systemMonitorBody.pinnedPsuInstrument ? Text.ElideRight : Text.ElideNone
                                    plainValue:
                                        systemMonitorBody.pinnedPsuInstrument ? systemMonitorBody.psuMeasuredValue
                                        : systemMonitorBody.currentComponent
                                        && Number(
                                               systemMonitorBody.safeComponent.usage
                                           ) >= 0
                                        ? Number(
                                              systemMonitorBody.safeComponent.usage
                                          ).toFixed(1)
                                          + "%"
                                        : "LIVE I/O"
                                    font.pixelSize: 18
                                    color: systemMonitorBody.accent

                                    layer.enabled: true
                                    layer.effect: DropShadow {
                                        radius: 7
                                        samples: 5
                                        opacity: 0.58
                                        color: systemMonitorBody.accent
                                        transparentBorder: true
                                    }
                                }
                            }

                            Item {
                                anchors.right: parent.right
                                anchors.top: parent.top
                                width: 20
                                height: 20
                                z: 20

                                readonly property bool favorite:
                                    controller.isMonitorBoxFavorite(
                                        systemMonitorBody.currentComponent,
                                        "utilization"
                                    )

                                GohuText {
                                    anchors.centerIn: parent
                                    text: parent.favorite ? "✦" : "✧"
                                    font.pixelSize: 13
                                    color: systemMonitorBody.accent

                                    layer.enabled: parent.favorite
                                    layer.effect: DropShadow {
                                        radius: 5
                                        samples: 5
                                        opacity: 0.42
                                        color: systemMonitorBody.accent
                                        transparentBorder: true
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        controller.toggleMonitorBoxFavorite(
                                            systemMonitorBody.currentComponent,
                                            "utilization"
                                        );
                                    }
                                }
                            }
                        }
                    }

                    Item {
                        width:
                            parent.width
                            - ((parent.width - parent.spacing) * 0.42)
                            - parent.spacing
                        height: parent.height
                        clip: false

                        Rectangle {
                            objectName: "systemMonitorMetricBox"
                            anchors.fill: parent
                            anchors.margins: systemMonitorBody.pinnedInstrument ? 4 : 7
                            color: Colors.black
                            border.width:
                                controller.savedSystemWatchSourceId ===
                                    String(systemMonitorBody.safeComponent.id || "")
                                && controller.savedSystemWatchBoxId === "metric" ? 3 : 1
                            border.color:
                                controller.savedSystemWatchSourceId ===
                                    String(systemMonitorBody.safeComponent.id || "")
                                && controller.savedSystemWatchBoxId === "metric"
                                ? Colors.magenta : systemMonitorBody.accent

                            RectangularShadow {
                                anchors.fill: parent
                                spread: 3
                                z: -1
                                opacity: 0.28
                                color: systemMonitorBody.accent
                            }

                            Column {
                                anchors.fill: parent
                                anchors.margins: systemMonitorBody.pinnedInstrument ? 5 : 8
                                spacing: 4

                                GohuText {
                                    text:
                                        systemMonitorBody.pinnedPsuInstrument ? "ESTIMATED AC"
                                        : systemMonitorBody.currentComponent
                                        ? String(
                                              systemMonitorBody.safeComponent.category
                                              || "SYSTEM"
                                          )
                                        : "SYSTEM"
                                    font.pixelSize: 10
                                    color: systemMonitorBody.accent

                                    layer.enabled: true
                                    layer.effect: DropShadow {
                                        radius: 6
                                        samples: 5
                                        opacity: 0.46
                                        color: systemMonitorBody.accent
                                        transparentBorder: true
                                    }
                                }

                                Item {
                                    width: parent.width - 16
                                    height: 20

                                    SystemSlashText {
                                        objectName: "systemMonitorMetricValue"
                                        id: systemMetricValue
                                        useDataInk: systemMonitorBody.pinnedInstrument
                                        haloColor: systemMonitorBody.pinnedInstrument || systemMonitorBody.categoryTextAccent
                                            ? systemMonitorBody.accent : Colors.cyan
                                        anchors.fill: parent
                                        visible:
                                            systemMonitorBody.categoryName !== "NETWORK"
                                        plainValue:
                                            systemMonitorBody.pinnedPsuInstrument ? systemMonitorBody.psuEstimatedValue
                                            : systemMonitorBody.currentComponent
                                            ? String(
                                                  systemMonitorBody.safeComponent.metric
                                                  || ""
                                              )
                                            : ""
                                        font.pixelSize: 14
                                        fontSizeMode: Text.HorizontalFit
                                        minimumPixelSize: 8
                                        color:
                                            useDataInk || systemMonitorBody.categoryTextAccent
                                            ? systemMonitorBody.accent
                                            : Colors.white
                                        elide: Text.ElideRight

                                        layer.enabled: true
                                        layer.effect: DropShadow {
                                            radius: 6
                                            samples: 5
                                            opacity: 0.48
                                            color: systemMetricValue.haloColor
                                            transparentBorder: true
                                        }
                                    }

                                    Row {
                                        id: systemNetworkMetricRow
                                        anchors.fill: parent
                                        visible:
                                            systemMonitorBody.categoryName === "NETWORK"
                                        spacing: 4

                                        Repeater {
                                            model:
                                                controller.systemRateMetricParts(
                                                    systemMonitorBody.currentComponent
                                                )

                                            delegate: Row {
                                                required property var modelData
                                                width:
                                                    (systemNetworkMetricRow.width
                                                     - systemNetworkMetricRow.spacing
                                                       * Math.max(0,
                                                           controller.systemRateMetricParts(
                                                               systemMonitorBody.currentComponent
                                                           ).length - 1))
                                                    / Math.max(
                                                        1,
                                                        controller.systemRateMetricParts(
                                                            systemMonitorBody.currentComponent
                                                        ).length
                                                    )
                                                height: systemNetworkMetricRow.height
                                                spacing: 2

                                                GohuText {
                                                    id: networkMetricValue
                                                    width:
                                                        Math.max(
                                                            0,
                                                            parent.width
                                                            - networkMetricUnit.implicitWidth
                                                            - parent.spacing
                                                        )
                                                    height: parent.height
                                                    verticalAlignment: Text.AlignVCenter
                                                    horizontalAlignment: Text.AlignHCenter
                                                    text: String(modelData.value || "")
                                                    font.pixelSize: 12
                                                    fontSizeMode: Text.HorizontalFit
                                                    minimumPixelSize: 7
                                                    color: Colors.cyan
                                                    layer.enabled: true
                                                    layer.effect: DropShadow {
                                                        radius: 5
                                                        samples: 5
                                                        opacity: 0.42
                                                        color: Colors.cyan
                                                        transparentBorder: true
                                                    }
                                                }

                                                SystemSlashText {
                                                    id: networkMetricUnit
                                                    height: parent.height
                                                    verticalAlignment: Text.AlignVCenter
                                                    plainValue: String(modelData.unit || "")
                                                    useDataInk: systemMonitorBody.pinnedInstrument
                                                    haloColor: systemMonitorBody.pinnedInstrument ? systemMonitorBody.accent : Colors.cyan
                                                    font.pixelSize: 8
                                                    color: systemMonitorBody.pinnedInstrument ? Colors.white : Colors.cyan
                                                    opacity: 0.82
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Item {
                                anchors.right: parent.right
                                anchors.top: parent.top
                                width: 20
                                height: 20
                                z: 20

                                readonly property bool favorite:
                                    controller.isMonitorBoxFavorite(
                                        systemMonitorBody.currentComponent,
                                        "metric"
                                    )

                                GohuText {
                                    anchors.centerIn: parent
                                    text: parent.favorite ? "✦" : "✧"
                                    font.pixelSize: 13
                                    color: systemMonitorBody.accent

                                    layer.enabled: parent.favorite
                                    layer.effect: DropShadow {
                                        radius: 5
                                        samples: 5
                                        opacity: 0.42
                                        color: systemMonitorBody.accent
                                        transparentBorder: true
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        controller.toggleMonitorBoxFavorite(
                                            systemMonitorBody.currentComponent,
                                            "metric"
                                        );
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    id: utilizationGauge
                    objectName: "systemMonitorUtilizationBar"
                    readonly property var reading: {
                        const entry=systemMonitorBody.currentComponent;
                        const value=entry?.usage;
                        const known=typeof value==="number"&&Number.isFinite(value)&&value>=0;
                        return {key:String(entry?.id??""),known:known,fraction:known?value/100:0,
                            active:systemMonitorBody.pinnedInstrument&&systemMonitorBody.visible,
                            state:String(entry?.state??"observed")};
                    }
                    visible: reading.known
                    ObservedGaugeMotion {
                        id: utilizationMotion
                        observation:utilizationGauge.reading
                    }

                    width: parent.width - 10
                    height: 24
                    anchors.horizontalCenter: parent.horizontalCenter
                    color: Colors.black
                    border.width: 1
                    border.color: systemMonitorBody.accent

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.margins: 3

                        objectName: "systemMonitorUtilizationFill"
                        width: Math.max(0,parent.width-6)*utilizationMotion.displayedFraction

                        color: systemMonitorBody.accent
                        opacity: 0.58
                    }

                    RectangularShadow {
                        anchors.fill: parent
                        spread: 2
                        z: -1
                        opacity: 0.26
                        color: systemMonitorBody.accent
                    }
                }

                // Independent filesystem allocation pool, not the capacity
                // or physical I/O meter above. In the Root Filesystem overview
                // each mounted Btrfs volume is explicitly identified by mount.
                Flickable {
                    id: metadataViewport
                    objectName: "systemFilesystemMetadata"
                    visible: systemMonitorBody.categoryName === "STORAGE"
                    width: parent.width - 10
                    height: visible ? Math.min(metadataContent.implicitHeight,
                        systemMonitorBody.pinnedInstrument ? 116 : metadataContent.implicitHeight) : 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    contentWidth: width
                    contentHeight: metadataContent.implicitHeight
                    interactive: contentHeight > height
                    clip: interactive
                    boundsBehavior: Flickable.StopAtBounds
                    onVisibleChanged: if (!visible) contentY = 0
                    readonly property var volumes: Array.isArray(systemMonitorBody.safeComponent.filesystemMetadata)
                        ? systemMonitorBody.safeComponent.filesystemMetadata : []
                    Column {
                        id: metadataContent
                        width: metadataViewport.width
                        spacing: 4
                    SystemSlashText {
                        // Qt software cannot paint this styled-text layer effect.
                        // Keep the actual text readable; RHI retains its halo.
                        halo: GraphicsInfo.api !== GraphicsInfo.Software
                        width: parent.width
                        visible: metadataViewport.volumes.length === 0
                        plainValue: "FILESYSTEM METADATA // NOT REPORTED FOR THIS VOLUME"
                        font.pixelSize: 9
                        color: Colors.white
                        wrapMode: Text.Wrap
                    }
                    Repeater {
                        model: metadataViewport.visible ? metadataViewport.volumes : []
                        delegate: Column {
                            id: metadataRow
                            required property var modelData
                            width: parent.width
                            spacing: 2
                            readonly property bool available: modelData.state === "available"
                                && Number.isFinite(modelData.usedBytes) && Number.isFinite(modelData.allocatedBytes)
                                && modelData.allocatedBytes > 0 && modelData.usedBytes >= 0
                                && modelData.usedBytes <= modelData.allocatedBytes
                            readonly property real fraction: available ? modelData.usedBytes / modelData.allocatedBytes : 0
                            readonly property color metadataInk: !available ? Colors.white
                                : fraction >= 0.95 ? Colors.red : fraction >= 0.85 ? Colors.orange : Colors.resourceColor("STORAGE")
                            function bytes(value) {
                                if (!Number.isFinite(value) || value < 0) return "UNAVAILABLE"
                                const units = ["B","KiB","MiB","GiB","TiB"]
                                let i = 0
                                while (i < units.length - 1 && value >= 1024) { value /= 1024; i++ }
                                return value.toFixed(i === 0 || Number.isInteger(value) ? 0 : 2) + " " + units[i]
                            }
                            SystemSlashText {
                                objectName: "systemFilesystemMetadataHeading"
                                halo: GraphicsInfo.api !== GraphicsInfo.Software
                                width: parent.width
                                plainValue: "FILESYSTEM METADATA // BTRFS " + String(parent.modelData.mount || "")
                                color: parent.metadataInk
                                font.pixelSize: 11
                                wrapMode: Text.Wrap
                            }
                            Row {
                                width: parent.width
                                spacing: 6
                                SystemSlashText {
                                    objectName: "systemFilesystemMetadataValue"
                                    halo: GraphicsInfo.api !== GraphicsInfo.Software
                                    width: parent.width - metadataPercentage.width - parent.spacing
                                    plainValue: parent.parent.available
                                        ? parent.parent.bytes(parent.parent.modelData.usedBytes) + " / "
                                            + parent.parent.bytes(parent.parent.modelData.allocatedBytes) + " USED"
                                        : "UNAVAILABLE"
                                    color: parent.parent.metadataInk
                                    font.pixelSize: 10
                                    fontSizeMode: Text.HorizontalFit
                                    minimumPixelSize: 8
                                }
                                SystemSlashText {
                                    id: metadataPercentage
                                    plainValue: parent.parent.available ? (parent.parent.fraction * 100).toFixed(2) + "%" : ""
                                    color: parent.parent.metadataInk
                                    font.pixelSize: 10
                                }
                            }
                            // CPU++ has the same logical metadata meter in
                            // its right CAP instrument. Keep the observed
                            // mount/value text here; legacy AppControl has
                            // no peer CAP meter, so retain its own visual.
                            Loader {
                                width: parent.width
                                height: active ? 12 : 0
                                active: !systemMonitorBody.pinnedInstrument && metadataRow.available
                                visible: active
                                sourceComponent: WeatherDataMeter {
                                    objectName: "systemFilesystemMetadataBar"
                                    fillObjectName: "systemFilesystemMetadataFill"
                                    fraction: metadataRow.fraction
                                    fillColor: metadataRow.metadataInk
                                    borderColor: metadataRow.metadataInk
                                    glowColor: metadataRow.metadataInk
                                }
                            }
                            SystemSlashText {
                                objectName: "systemFilesystemUnallocated"
                                halo: GraphicsInfo.api !== GraphicsInfo.Software
                                width: parent.width
                                plainValue: "DEVICE UNALLOCATED // " + parent.bytes(parent.modelData.unallocatedBytes)
                                color: Colors.white
                                font.pixelSize: 9
                                wrapMode: Text.Wrap
                            }
                        }
                    }
                    }
                }

                Row {
                    // CPU++ identity rail already presents the role and icon.
                    visible: !systemMonitorBody.pinnedInstrument
                    width: parent.width - 14
                    height: 34
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 7
                    transform: Translate { y: -6 }

                    GohuText {
                        id: systemRoleIcon
                        height: parent.height
                        verticalAlignment: Text.AlignVCenter
                        text:
                            controller.systemIconFor(
                                systemMonitorBody.currentComponent
                            )
                        font.pixelSize:
                            systemMonitorBody.categoryName === "NETWORK"
                            ? 24 : 32
                        color: systemMonitorBody.accent

                        layer.enabled: true
                        layer.effect: DropShadow {
                            radius: 6
                            samples: 5
                            opacity: 0.44
                            color: systemMonitorBody.accent
                            transparentBorder: true
                        }
                    }

                    SystemSlashText {
                        id: systemRoleText
                        width:
                            Math.max(
                                0,
                                parent.width
                                - systemRoleIcon.implicitWidth
                                - parent.spacing
                            )
                        height: parent.height
                        verticalAlignment: Text.AlignVCenter
                        plainValue:
                            systemMonitorBody.currentComponent
                            ? String(systemMonitorBody.safeComponent.role || "")
                            : ""
                        font.pixelSize: 12
                        color: systemMonitorBody.accent
                        wrapMode: Text.Wrap

                        layer.enabled: true
                        layer.effect: DropShadow {
                            radius: 5
                            samples: 5
                            opacity: 0.36
                            color: systemMonitorBody.accent
                            transparentBorder: true
                        }
                    }
                }

                Row {
                    id: combinedMemory
                    objectName: "systemMonitorCombinedMemory"
                    visible: systemMonitorBody.compactMemoryReading
                    width: parent.width
                    height: Math.max(availableMemory.implicitHeight, usedMemory.implicitHeight)
                    spacing: 0
                    readonly property real remaining: Math.max(0, width - memoryDivider.width)
                    readonly property real naturalSum: Math.max(1, availableMemory.implicitWidth + usedMemory.implicitWidth)
                    SystemSlashText {
                        id: availableMemory
                        objectName: "systemMonitorAvailableMemory"
                        useDataInk: true
                        plainValue: String(systemMonitorBody.safeComponent.detail || "")
                        haloColor: systemMonitorBody.accent
                        width: Math.min(implicitWidth, combinedMemory.remaining * implicitWidth / combinedMemory.naturalSum)
                        color: systemMonitorBody.accent
                        font.pixelSize: 12
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 8
                        elide: Text.ElideRight
                    }
                    SystemSlashText {
                        id: memoryDivider
                        objectName: "systemMonitorMemoryDivider"
                        haloColor: systemMonitorBody.accent
                        plainValue: " // "
                        color: Colors.white
                        font.pixelSize: 12
                    }
                    SystemSlashText {
                        id: usedMemory
                        objectName: "systemMonitorUsedMemory"
                        useDataInk: true
                        haloColor: systemMonitorBody.accent
                        plainValue: String(systemMonitorBody.safeComponent.secondary || "")
                        width: Math.min(implicitWidth, combinedMemory.remaining * implicitWidth / combinedMemory.naturalSum)
                        color: systemMonitorBody.accent
                        font.pixelSize: 12
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 8
                        elide: Text.ElideRight
                    }
                }

                SystemSlashText {
                    visible: !systemMonitorBody.compactMemoryReading
                    width: parent.width
                    plainValue:
                        systemMonitorBody.currentComponent
                        ? String(
                              systemMonitorBody.safeComponent.secondary
                              || ""
                          )
                        : ""
                    font.pixelSize: 12
                    color:
                        systemMonitorBody.categoryTextAccent
                        ? systemMonitorBody.accent : Colors.white
                    wrapMode: Text.Wrap
                }

                SystemSlashText {
                    useSlashInk: systemMonitorBody.categoryName === "GPU" && plainValue.startsWith("VRAM ")
                    visible: !systemMonitorBody.compactMemoryReading
                    width: parent.width
                    plainValue:
                        systemMonitorBody.currentComponent
                        ? String(
                              systemMonitorBody.safeComponent.detail
                              || ""
                          )
                        : ""
                    font.pixelSize: 10
                    color:
                        systemMonitorBody.categoryTextAccent
                        ? systemMonitorBody.accent : Colors.white
                    opacity:
                        systemMonitorBody.categoryTextAccent ? 0.88 : 0.64
                    wrapMode: Text.Wrap
                }

                GohuText {
                    visible: systemMonitorBody.pinnedInstrument
                    width: parent.width
                    text: "SYSTEM STATE"
                    color: Colors.cyan
                    font.pixelSize: 13
                }
                Rectangle {
                    visible: systemMonitorBody.pinnedInstrument
                    width: parent.width
                    height: 1
                    color: Colors.cyan
                }
                Item {
                    width: systemMonitorBody.pinnedInstrument ? parent.width :
                        systemControlHeader.implicitWidth
                        + systemControlWarning.implicitWidth
                        + 44
                    height: systemMonitorBody.pinnedInstrument
                        ? Math.max(systemControlHeader.implicitHeight, systemControlWarning.implicitHeight) + 8
                        : systemControlHeader.implicitHeight + 16

                    GohuText {
                        id: systemControlHeader
                        anchors.left: parent.left
                        anchors.leftMargin: systemMonitorBody.pinnedInstrument ? 0 : 16
                        anchors.verticalCenter: parent.verticalCenter

                        text: "SYSTEM CONTROL"
                        font.pixelSize: 13
                        color: Colors.red

                        layer.enabled: true
                        layer.effect: DropShadow {
                            radius: 5
                            samples: 5
                            opacity: 0.34
                            color: Colors.red
                            transparentBorder: true
                        }
                    }

                    GohuText {
                        id: systemControlWarning
                        anchors.left: systemControlHeader.right
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: systemMonitorBody.pinnedInstrument
                            ? Math.max(0, parent.width - systemControlHeader.width - 10)
                            : implicitWidth
                        wrapMode: systemMonitorBody.pinnedInstrument ? Text.Wrap : Text.NoWrap

                        text:
                            controller.systemComponentWarning(
                                systemMonitorBody.currentComponent
                            )

                        font.pixelSize: 9
                        color: Colors.yellow

                        layer.enabled: text.length > 0
                        layer.effect: DropShadow {
                            radius: 4
                            samples: 5
                            opacity: 0.32
                            color: Colors.yellow
                            transparentBorder: true
                        }
                    }
                }

                Row {
                    objectName: "systemMonitorFixedActions"
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: [
                            {
                                label: "DISCONNECT",
                                action: "disconnect",
                                accent: Colors.red,
                                available:
                                    systemMonitorBody.currentComponent
                                    && systemMonitorBody.safeComponent.canDisconnect
                            },
                            {
                                label: "RECONNECT",
                                action: "reconnect",
                                accent: Colors.omnitrix,
                                available:
                                    systemMonitorBody.currentComponent
                                    && systemMonitorBody.safeComponent.canReconnect
                            },
                            {
                                label:
                                    controller.systemRebootArmed
                                    ? "CONFIRM REBOOT"
                                    : "REBOOT PC",
                                action: "reboot",
                                accent: Colors.orange,
                                available:
                                    systemMonitorBody.currentComponent
                                    && systemMonitorBody.safeComponent.canReboot
                            }
                        ]

                        ActionButton {
                            id: systemControlActionButton

                            required property var modelData

                            width: (systemMonitorBody.width - 12) / 3
                            height: 34

                            property bool canRun:
                                !!modelData.available
                            property bool isRebootAction:
                                modelData.action === "reboot"

                            available: canRun
                            label: modelData.label
                            labelPixelSize: 9
                            unavailableOpacity: 0.32
                            unavailableContentOpacity: 0.42

                            idleFillColor: Colors.black
                            hoverFillColor:
                                isRebootAction ? Colors.red : Colors.yellow
                            pressedFillColor: Colors.magenta

                            idleForegroundColor:
                                available ? modelData.accent : Colors.white
                            hoverForegroundColor:
                                isRebootAction ? Colors.black : Colors.orange
                            pressedForegroundColor: Colors.black

                            idleBorderColor:
                                available ? modelData.accent : Colors.white
                            hoverBorderColor:
                                available ? modelData.accent : Colors.white
                            pressedBorderColor:
                                available ? modelData.accent : Colors.white

                            contentGlowEnabled: available
                            idleContentGlowColor: modelData.accent
                            hoverContentGlowColor:
                                isRebootAction ? Colors.red : modelData.accent
                            pressedContentGlowColor:
                                isRebootAction ? Colors.red : modelData.accent
                            contentGlowIdleOpacity: 0.34
                            contentGlowHoverOpacity: 0.34
                            contentGlowPressedOpacity: 0.34
                            contentGlowRadius: 5
                            contentGlowSamples: 5

                            softGlowEnabled: true
                            softGlowSpread: 2
                            idleSoftGlowColor: Colors.red
                            hoverSoftGlowColor: Colors.red
                            pressedSoftGlowColor: Colors.red
                            softGlowIdleOpacity: 0.0
                            softGlowHoverOpacity:
                                isRebootAction ? 0.46 : 0.0
                            softGlowPressedOpacity:
                                isRebootAction ? 0.46 : 0.0
                            wideGlowEnabled: false

                            onTriggered: {
                                controller.runSystemComponentAction(
                                    systemMonitorBody.currentComponent,
                                    modelData.action
                                );
                            }






                        }
                    }
                }

                Column {
                    width: parent.width
                    visible: systemMonitorBody.categoryName !== "PSU"
                        && (systemMonitorBody.contributorTermPending || feedback.text.length > 0)
                    spacing: 4

                    GohuText {
                        id: feedback
                        width: parent.width
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        color: Colors.yellow
                        font.pixelSize: 10
                        text: systemMonitorBody.contributorTermPending
                            ? "TERM // " + systemMonitorBody.contributorTermReceipt.name
                                + " / PID " + systemMonitorBody.contributorTermReceipt.pid
                                + "\n" + (systemMonitorBody.contributorTermFeedback === "TERM NOT SENT // CANCEL OR RETRY"
                                    ? systemMonitorBody.contributorTermFeedback : systemMonitorBody.contributorTermGate.feedback)
                            : systemMonitorBody.contributorTermFeedback
                    }
                    Row {
                        visible: systemMonitorBody.contributorTermPending
                            && !systemMonitorBody.contributorTermGate.busy
                        spacing: 6
                        CancelButton {
                            objectName: "systemContributorTermCancel"
                            width: 84
                            height: 26
                            label: "CANCEL"
                            onTriggered: controller.cancelSystemContributorTerm(systemMonitorBody.contributorTermReceipt)
                        }
                        ActionButton {
                            objectName: "systemContributorTermConfirm"
                            width: 120
                            height: 26
                            label: "CONFIRM TERM"
                            onTriggered: {
                                if (!controller.confirmSystemContributorTerm(systemMonitorBody.contributorTermReceipt)
                                        && systemMonitorBody.contributorTermPending)
                                    systemMonitorBody.contributorTermFeedback = "TERM NOT SENT // CANCEL OR RETRY";
                            }
                        }
                    }
                }

                Item {
                    width: systemMonitorBody.pinnedInstrument ? parent.width : systemContributorHeader.implicitWidth + 32
                    height: systemMonitorBody.detailControllable
                        ? Math.max(26, systemContributorHeader.implicitHeight + 8)
                        : systemContributorHeader.implicitHeight + (systemMonitorBody.pinnedInstrument ? 8 : 16)

                    SystemSlashText {
                        id: systemContributorHeader
                        anchors.left: parent.left
                        anchors.leftMargin: systemMonitorBody.pinnedInstrument ? 0 : 16
                        anchors.verticalCenter: parent.verticalCenter
                        plainValue: systemMonitorBody.pinnedPsuInstrument
                            ? "POWER DETAILS // QUICK CAL" : systemMonitorBody.detailControllable
                                ? "CONTRIBUTORS" : "PROCESS / APP CONTRIBUTORS"
                        font.pixelSize: 13
                        color: systemMonitorBody.accent
                    }

                    ActionButton {
                        objectName: "cpuPlusSystemDetailSubscription"
                        visible: systemMonitorBody.detailControllable
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 112
                        height: 24
                        label: !systemMonitorBody.detailSubscribed ? "DETAIL PAUSED"
                            : !systemMonitorBody.detailSettled || systemMonitorBody.safeComponent.contributorsObserved !== true
                                ? "DETAIL WAITING" : "DETAIL LIVE"
                        selected: systemMonitorBody.detailSubscribed
                        onTriggered: systemMonitorBody.detailSubscriptionRequested()
                    }

                    DropShadow {
                        anchors.fill: systemContributorHeader
                        source: systemContributorHeader
                        radius: 5
                        samples: 5
                        opacity: 0.34
                        color: systemMonitorBody.accent
                        transparentBorder: true
                    }
                }

            }
            Loader {
                id: psuDetailLoader
                objectName: "systemMonitorPsuDetails"
                width: systemMonitorBody.width
                height: systemMonitorBody.pinnedInstrument
                    ? systemMonitorBody.pinnedDetailsHeight
                    : (item ? item.implicitHeight : 0)
                active: systemMonitorBody.psuDemandActive
                visible: active
                sourceComponent: systemMonitorBody.pinnedInstrument ? pinnedPsu : compactPsu
            }
            Component {
                id: compactPsu
                PsuMonitorPane {
                    telemetry: systemMonitorBody.psuTelemetry
                }
            }
            Component {
                id: pinnedPsu
                NeonScrollPaneV2 {
                    availableExtent: height
                    contentExtent: psuCompact.implicitHeight + 4
                    readonly property bool editingText: psuCompact.editingText
                    PsuMonitorPane {
                        id: psuCompact
                        width: Math.max(0, parent.width - 22)
                        telemetry: systemMonitorBody.psuTelemetry
                        measuredCardsInHost: true
                    }
                }
            }

            Item {
                visible: systemMonitorBody.categoryName !== "PSU"
                width: systemMonitorBody.width
                height: systemMonitorBody.pinnedInstrument ? systemMonitorBody.pinnedDetailsHeight
                    : systemMonitorBody.legacyViewportHeight >= 0
                        ? Math.min(contributorScroll.fullFlowHeight,
                            Math.max(48, Math.min(480, systemMonitorBody.legacyViewportHeight - 30)))
                        : contributorScroll.fullFlowHeight
                ListView {
                    id: contributorScroll
                    objectName: "systemMonitorContributorScroll"
                    anchors.fill: parent
                    clip: systemMonitorBody.boundedContributorViewport
                    interactive: systemMonitorBody.boundedContributorViewport && contentHeight > height
                    boundsBehavior: Flickable.StopAtBounds
                    orientation: ListView.Vertical
                    flickableDirection: Flickable.VerticalFlick
                    contentWidth: width
                    // Reserve a real sibling gutter for both finite views.
                    readonly property real rowAreaWidth: Math.max(0, width - (systemMonitorBody.boundedContributorViewport ? 14 : 0))
                    readonly property real fullFlowHeight:
                        (headerItem ? headerItem.height : 0)
                        + count * 38 + Math.max(0, count - 1) * systemMonitorBody.spacing
                        + (footerItem ? footerItem.height : 0)
                    readonly property var rawRows: systemMonitorBody.visible && systemMonitorBody.psuActive
                        && systemMonitorBody.detailAvailable
                        ? controller.contributorRows(systemMonitorBody.currentComponent) : []
                    readonly property var memoryFolders: systemMonitorBody.visible && systemMonitorBody.psuActive
                        && systemMonitorBody.compactMemoryReading
                        ? MemoryLabel.displayFolders(rawRows, controller.memoryProcessGraph, Date.now()) : []
                    readonly property var requestedRows: systemMonitorBody.compactMemoryReading
                        ? MemoryLabel.visibleProcesses(memoryFolders, systemMonitorBody.expandedMemoryFolder)
                        : rawRows
                    // One holder per exact received process identity (or
                    // memory folder). Updating a value does not rebuild the
                    // visible rows, source effects, scroll, or pointer targets.
                    // Unattested rows remain read-only; a later identity is a
                    // new holder, never authority retroactively inherited.
                    property string requestedSource: systemMonitorBody.contributorSourceId
                    property var rowHolders: []
                    property bool holdersReady: false
                    ListModel { id: contributorModel; dynamicRoles: true }
                    Component {
                        id: contributorHolderFactory
                        QtObject {
                            property string key: ""
                            property var record: null
                            property bool retiring: false
                            property int delegateUsers: 0
                            function retain() { delegateUsers++ }
                            function release() {
                                delegateUsers=Math.max(0,delegateUsers-1);
                                if(retiring && delegateUsers===0) destroy();
                            }
                            function retire() {
                                retiring=true;
                                if(delegateUsers===0) destroy();
                            }
                        }
                    }
                    function identity(row) {
                        if(row._memoryGroupHeader)
                            return JSON.stringify([requestedSource,"folder",row.key]);
                        const attested=Number.isSafeInteger(row.startTicks)&&row.startTicks>0&&typeof row.comm==="string"&&row.comm.length>0;
                        return JSON.stringify([requestedSource,attested?"attested":"read-only",
                            row.pid,attested?row.startTicks:0,attested?row.comm:String(row.name||"")]);
                    }
                    function retireAt(index, holders) {
                        const holder=holders[index];
                        holder.retiring=true;
                        contributorModel.remove(index);
                        holders.splice(index,1);
                        holder.retire();
                    }
                    function synchronizeRows() {
                        if(!holdersReady) return;
                        const holders=rowHolders.slice(), byKey=new Map(holders.map(holder=>[holder.key,holder]));
                        const occurrences=new Map();
                        for(let i=0;i<requestedRows.length;i++) {
                            const row=requestedRows[i], base=identity(row);
                            const occurrence=occurrences.get(base)||0;
                            occurrences.set(base,occurrence+1);
                            const key=JSON.stringify([base,occurrence]);
                            let holder=byKey.get(key);
                            if(!holder) {
                                holder=contributorHolderFactory.createObject(contributorScroll,{key:key,record:row});
                                holders.splice(i,0,holder);
                                contributorModel.insert(i,{holder:holder});
                            } else {
                                if(holders[i]!==holder) {
                                    const from=holders.indexOf(holder,i);
                                    if(from<0) continue;
                                    holders.splice(from,1);
                                    holders.splice(i,0,holder);
                                    contributorModel.move(from,i,1);
                                }
                                if(holder.record!==row) holder.record=row;
                            }
                        }
                        while(holders.length>requestedRows.length)
                            retireAt(holders.length-1,holders);
                        rowHolders=holders;
                    }
                    onRequestedRowsChanged: synchronizeRows()
                    onRequestedSourceChanged: synchronizeRows()
                    Component.onCompleted: { holdersReady=true; synchronizeRows(); }
                    model: contributorModel
                    cacheBuffer: 80
                    reuseItems: false
                    currentIndex: -1
                    highlightFollowsCurrentItem: false
                    header: Item {
                        width: contributorScroll.rowAreaWidth
                        height: noteText.implicitHeight > 0
                            ? noteText.implicitHeight + systemMonitorBody.spacing : 0
                        GohuText {
                            id: noteText
                            width: parent.width
                            text: !systemMonitorBody.detailAvailable
                                ? systemMonitorBody.detailSubscribed ? "WAITING FOR A FRESH SAMPLE" : "DETAIL SUBSCRIPTION PAUSED"
                                : systemMonitorBody.memoryGotoFeedback || (systemMonitorBody.currentComponent
                                ? String(systemMonitorBody.safeComponent.contributorNote || "") : "")
                            font.pixelSize: 9
                            color: Colors.white
                            opacity: 0.58
                            wrapMode: Text.Wrap
                        }
                    }
                    delegate:
                        Item {
                            id: contributorRow
                            objectName: "systemMonitorContributorRow"
                            required property var holder
                            required property int index
                            readonly property var modelData: holder && holder.record ? holder.record : ({})
                            enabled: !!holder && !holder.retiring
                            Component.onCompleted: if(holder) holder.retain()
                            Component.onDestruction: if(holder) holder.release()
                            readonly property bool groupHeader: systemMonitorBody.compactMemoryReading
                                && !!modelData._memoryGroupHeader
                            readonly property var memoryLabel: systemMonitorBody.compactMemoryReading && !groupHeader
                                ? MemoryLabel.presentation(modelData, true) : null
                            width: contributorScroll.rowAreaWidth
                            height: 38 + (index < contributorScroll.count - 1 ? systemMonitorBody.spacing : 0)

                            Rectangle {
                                width: Math.max(0, parent.width - 8)
                                height: 38
                                anchors.horizontalCenter: parent.horizontalCenter
                                color: Colors.black
                                border.width: 1
                                border.color: systemMonitorBody.accent

                                ActionButton {
                                    objectName: "systemMonitorMemoryFolder"
                                    visible: contributorRow.groupHeader
                                    anchors.fill: parent
                                    anchors.margins: 2
                                    readonly property string folderKey: contributorRow.groupHeader
                                        ? contributorRow.modelData.key : ""
                                    selected: folderKey !== "" && systemMonitorBody.expandedMemoryFolder === folderKey
                                    label: contributorRow.groupHeader
                                        ? (selected ? "▾ " : "▸ ") + contributorRow.modelData.app
                                            + " // " + contributorRow.modelData.listed.length + " LISTED"
                                            + (contributorRow.modelData.processFamily ? " // PARENT PID " : " // PID ")
                                            + contributorRow.modelData.pid : ""
                                    accentColor: systemMonitorBody.accent
                                    labelElide: Text.ElideRight
                                    labelTextFormatter: value => MemoryLabel.processInk(value, String(Colors.magenta))
                                    labelFontSizeMode: Text.HorizontalFit
                                    labelMinimumPixelSize: 7
                                    acceptedButtons: Qt.LeftButton
                                    activeFocusOnTab: visible
                                    keyboardActivationSignal: "leftClicked"
                                    keyboardSelected: activeFocus
                                    Accessible.role: Accessible.Button
                                    Accessible.name: label
                                    Accessible.onPressAction: leftClicked(null)
                                    Keys.onReturnPressed: if (visible) leftClicked(null)
                                    Keys.onSpacePressed: if (visible) leftClicked(null)
                                    onLeftClicked: {
                                        if (!contributorRow.groupHeader || folderKey === "") return;
                                        // A folder expansion changes visible membership; defer
                                        // through its stable owner after the click finishes.
                                        Qt.callLater(systemMonitorBody.toggleMemoryFolder,
                                            folderKey, systemMonitorBody.contributorSourceId);
                                    }
                                }

                                Row {
                                    id: processControls
                                    readonly property real labelSpace: Math.max(0, width - goButton.width
                                        - termButton.width - processIcon.width - 4 * spacing)
                                    visible: !contributorRow.groupHeader
                                    anchors.fill: parent
                                    anchors.leftMargin: 7 + (systemMonitorBody.compactMemoryReading
                                        ? Math.min(3, Number(contributorRow.modelData._memoryProcessDepth || 0)) * 5 : 0)
                                    anchors.rightMargin: 7
                                    spacing: 6

                                    GohuText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        id: processIcon
                                        text: systemMonitorBody.pinnedMemoryInk ? "✦" : "⚙"
                                        font.pixelSize: 12
                                        color: systemMonitorBody.accent

                                        layer.enabled: true
                                        layer.effect: DropShadow {
                                            radius: 4
                                            samples: 5
                                            opacity: 0.34
                                            color: systemMonitorBody.accent
                                            transparentBorder: true
                                        }
                                    }

                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: goButton.visible ? processControls.labelSpace * 0.60 : parent.width * 0.40
                                        GohuText {
                                            objectName: "systemMonitorContributorLabel"
                                            width: parent.width
                                            textFormat: contributorRow.memoryLabel ? Text.StyledText : Text.PlainText
                                            text: contributorRow.memoryLabel
                                                ? MemoryLabel.processInk(contributorRow.memoryLabel.label, String(Colors.magenta))
                                                : String(contributorRow.modelData.name || "PROCESS")
                                                  + "  [" + String(contributorRow.modelData.pid || "?") + "]"
                                            color: contributorRow.memoryLabel ? systemMonitorBody.accent : Colors.white
                                            font.pixelSize: 10
                                            fontSizeMode: contributorRow.memoryLabel ? Text.HorizontalFit : Text.FixedSize
                                            minimumPixelSize: 8
                                            elide: Text.ElideRight
                                            layer.enabled: visible && width > 0 && height > 0 && contributorRow.memoryLabel !== null
                                                && contributorRow.memoryLabel.secondary === ""
                                            layer.effect: DropShadow {
                                                radius: VisualLanguage.textHashRadius
                                                samples: VisualLanguage.textHashSamples
                                                opacity: 0.32
                                                color: Colors.magenta
                                                transparentBorder: true
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                enabled: goButton.visible
                                                cursorShape: Qt.PointingHandCursor
                                                onDoubleClicked: systemMonitorBody.openMemoryDestination(contributorRow.modelData)
                                            }
                                        }
                                        GohuText {
                                            objectName: "systemMonitorContributorRolePid"
                                            visible: contributorRow.memoryLabel !== null && text.length > 0
                                            width: parent.width
                                            textFormat: Text.StyledText
                                            text: contributorRow.memoryLabel
                                                ? MemoryLabel.processInk(contributorRow.memoryLabel.secondary, String(Colors.magenta)) : ""
                                            color: Colors.white
                                            layer.enabled: visible && width > 0 && height > 0
                                            layer.effect: DropShadow {
                                                radius: VisualLanguage.textHashRadius
                                                samples: VisualLanguage.textHashSamples
                                                opacity: 0.32
                                                color: Colors.magenta
                                                transparentBorder: true
                                            }
                                            font.pixelSize: 9
                                            elide: Text.ElideRight
                                        }
                                    }

                                    GohuText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: goButton.visible ? processControls.labelSpace * 0.40 : parent.width * 0.28
                                        objectName: "systemMonitorContributorMemoryAmount"
                                        textFormat: systemMonitorBody.pinnedMemoryInk ? Text.StyledText : Text.PlainText
                                        text: systemMonitorBody.pinnedMemoryInk
                                            ? MemoryLabel.measurementInk(contributorRow.modelData.valueText, String(Colors.magenta))
                                            : String(contributorRow.modelData.valueText || "")
                                        font.pixelSize: 10
                                        color: systemMonitorBody.accent
                                        horizontalAlignment: Text.AlignRight
                                        elide: Text.ElideRight

                                        layer.enabled: true
                                        layer.effect: DropShadow {
                                            radius: 4
                                            samples: 5
                                            opacity: 0.32
                                            color: systemMonitorBody.accent
                                            transparentBorder: true
                                        }
                                    }

                                    ActionButton {
                                        id: goButton
                                        objectName: "systemMonitorContributorGoTo"
                                        readonly property bool cpuThreadInspection: systemMonitorBody.threadInspectionEnabled
                                            && systemMonitorBody.categoryName==="CPU" && !contributorRow.groupHeader
                                        readonly property bool exactThreadIdentity: cpuThreadInspection
                                            && Number.isSafeInteger(contributorRow.modelData.pid) && contributorRow.modelData.pid>1
                                            && Number.isSafeInteger(contributorRow.modelData.startTicks) && contributorRow.modelData.startTicks>0
                                            && !!contributorRow.modelData.comm
                                        visible: cpuThreadInspection || (systemMonitorBody.compactMemoryReading && !contributorRow.groupHeader)
                                        width: visible ? (cpuThreadInspection ? 54 : 39) : 0
                                        height: 26
                                        anchors.verticalCenter: parent.verticalCenter
                                        label: cpuThreadInspection ? "THREADS" : "GO TO"
                                        available: !cpuThreadInspection || exactThreadIdentity
                                        selected: cpuThreadInspection && exactThreadIdentity
                                            && systemMonitorBody.inspectedThreadTarget?.pid===contributorRow.modelData.pid
                                            && systemMonitorBody.inspectedThreadTarget?.startTicks===contributorRow.modelData.startTicks
                                        labelPixelSize: 9
                                        contentPadding: 2
                                        accentColor: Colors.cyan
                                        activeFocusOnTab: visible
                                        keyboardSelected: activeFocus
                                        Accessible.role: Accessible.Button
                                        Accessible.name: (cpuThreadInspection ? "Inspect threads for PID " : "Go to window for PID ") + contributorRow.modelData.pid
                                        Accessible.onPressAction: leftClicked(null)
                                        Keys.onReturnPressed: if (visible) leftClicked(null)
                                        Keys.onSpacePressed: if (visible) leftClicked(null)
                                        onLeftClicked: {
                                            if (cpuThreadInspection) {
                                                if (exactThreadIdentity) systemMonitorBody.threadInspectRequested(contributorRow.modelData);
                                            } else systemMonitorBody.openMemoryDestination(contributorRow.modelData);
                                        }
                                    }
                                    Rectangle {
                                        id: termButton
                                        objectName: "systemMonitorContributorTerm"
                                        width: goButton.visible ? 43 : 58
                                        height: 26
                                        anchors.verticalCenter: parent.verticalCenter

                                        property bool canKill:
                                            contributorRow.enabled && !!contributorRow.modelData.killable
                                            && Number.isSafeInteger(contributorRow.modelData.pid)
                                            && contributorRow.modelData.pid > 1
                                            && Number.isSafeInteger(contributorRow.modelData.startTicks)
                                            && contributorRow.modelData.startTicks > 0
                                            && !!contributorRow.modelData.comm
                                            && !systemMonitorBody.contributorTermReceipt

                                        color:
                                            contributorKillMouse.pressed
                                            ? Colors.red
                                            : contributorKillMouse.containsMouse
                                              && canKill
                                            ? Colors.yellow
                                            : Colors.black

                                        opacity: canKill ? 1.0 : 0.30
                                        border.width: 1
                                        border.color:
                                            !canKill ? Colors.white
                                            : contributorKillMouse.pressed ? Colors.black
                                            : Colors.red

                                        GohuText {
                                            anchors.centerIn: parent

                                            text: contributorRow.modelData.startTicks > 0 ? "TERM" : "NO ID"
                                            font.pixelSize: 9
                                            color:
                                                contributorKillMouse.pressed
                                                ? Colors.black
                                                : parent.canKill
                                                ? Colors.red
                                                : Colors.white

                                            layer.enabled: parent.canKill
                                            layer.effect: DropShadow {
                                                radius: 4
                                                samples: 5
                                                opacity: 0.34
                                                color: Colors.red
                                                transparentBorder: true
                                            }
                                        }


                                        RectangularShadow {
                                            anchors.fill: parent
                                            anchors.margins: -3
                                            spread: 3
                                            z: -1
                                            opacity: contributorKillMouse.pressed ? 0.94
                                                     : contributorKillMouse.containsMouse ? 0.78 : 0.22
                                            color: Colors.red
                                        }


                                        MouseArea {
                                            id: contributorKillMouse
                                            anchors.fill: parent
                                            enabled: parent.canKill
                                            hoverEnabled: true

                                            onClicked: {
                                                systemMonitorBody.beginContributorReview(
                                                    contributorRow.modelData
                                                );
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    footer: Item {
                        width: contributorScroll.rowAreaWidth
                        height: contributorScroll.count === 0 ? emptyText.implicitHeight : 0
                        GohuText {
                            id: emptyText
                            visible: contributorScroll.count === 0
                            width: parent.width
                            text: systemMonitorBody.currentComponent
                                ? String(systemMonitorBody.safeComponent.contributorNote
                                    || "NO PER-PROCESS ATTRIBUTION AVAILABLE") : ""
                            font.pixelSize: 10
                            color: Colors.white
                            opacity: 0.58
                            wrapMode: Text.Wrap
                        }
                    }
                }
                NeonScrollBar {
                    objectName: "systemMonitorContributorBar"
                    flickable: contributorScroll
                    gutterContent: systemMonitorBody.pinnedInstrument ? contributorScroll : null
                    gutterContentInset: contributorScroll.width - contributorScroll.rowAreaWidth
                    accountForContentOrigin: true
                    geometryMode: "viewport"
                    visible: systemMonitorBody.boundedContributorViewport && systemMonitorBody.visible && scrollable
                }
            }
        }
