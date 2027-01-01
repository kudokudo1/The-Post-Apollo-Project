import QtQuick
import Quickshell
import qs.services.input
import "../../components"
import "../../services/input/MouseHardwareBuckets.js" as Buckets

// Three-bay Mouse & Touchpad view for CPU++ SETTINGS.
// Currently only guarded, real Sway scroll_factor controls are activated.
// This component can be mounted without modifying any shared scrollbar code.
Item {
    id: mousePane
    property string area: "devices" // devices | factor | apply
    property bool panelVisible: visible
    property bool cursorControlsOpen: false
    property bool buttonControlsOpen:false
    property bool buttonControlsLoaded:false
    property Item buttonsControlHost:null
    property Item buttonsProfileHost:null
    property Item buttonsProfileActionsHost:null
    readonly property alias buttonActionsHost:splitProfileActionsHost
    readonly property alias buttonControlsHost:splitButtonHost
    readonly property alias buttonOwner:buttonLoader.item
    function openButtons(){
        if(!panelVisible||area!=="devices")return false;
        buttonControlsLoaded=true;cursorControlsOpen=false;buttonControlsOpen=true;return true;
    }
    function closeButtons(){
        if(!buttonControlsOpen)return true;
        if(buttonLoader.item&&!buttonLoader.item.canLeave())return false;
        buttonControlsOpen=false;return true;
    }
    property var expandedBuckets: ({})
    readonly property var hardwareBuckets: Buckets.buckets(HardwareInventory.groups, SwayScrollSettings.devices, HardwareInventory.status)
    function toggleBucket(key) {
        const next = Object.assign({}, expandedBuckets);
        next[key] = !next[key];
        expandedBuckets = next;
    }

    readonly property bool filtersAvailable: !SwayScrollSettings.busy
        && !ScrollModeSettings.busy && !KittyScrollSettings.busy
        && !ZellijScrollSettings.active

    function selectFilter(filter) {
        if (area !== "devices" || !panelVisible || !filtersAvailable
                || ["cursor", "middle", "kitty"].indexOf(filter) < 0) return;
        if (!closeButtons()) return;
        if (filter !== "middle" && ScrollModeSettings.modePage
                && !ScrollModeSettings.closeModePage()) return;
        if (filter !== "kitty" && KittyScrollSettings.terminalMode
                && !KittyScrollSettings.chooseMode(false)) return;
        if (filter === "cursor") {
            cursorControlsOpen = !cursorControlsOpen;
        } else {
            cursorControlsOpen = false;
            if (filter === "middle") {
                if (ScrollModeSettings.modePage) ScrollModeSettings.closeModePage();
                else ScrollModeSettings.openModePage();
            } else if (filter === "kitty") {
                if (KittyScrollSettings.terminalMode) KittyScrollSettings.chooseMode(false);
                else KittyScrollSettings.chooseMode(true);
            }
        }
    }

    component MouseFilterButton: ActionButton {
        width: Math.max(0, (filterRow.width - 2 * filterRow.spacing) / 3)
        height: filterRow.height
        labelPixelSize: 10
        labelMinimumPixelSize: 7
        labelFontSizeMode: Text.HorizontalFit
        available: mousePane.filtersAvailable
        keyboardActivationSignal: "leftClicked"
        keyboardSelected: activeFocus
        activeFocusOnTab: mousePane.panelVisible && available
        Accessible.role: Accessible.Button
        Accessible.onPressAction: if (available) leftClicked(null)
        Keys.onReturnPressed: event => {
            if (available && !event.isAutoRepeat) leftClicked(null);
        }
        Keys.onSpacePressed: event => {
            if (available && !event.isAutoRepeat) leftClicked(null);
        }
    }

    onPanelVisibleChanged: {
        if (!panelVisible && area === "devices") cursorControlsOpen = false;
        if (panelVisible && area === "devices"
                && !KittyScrollSettings.terminalMode) {
            HardwareInventory.refresh();
            SwayScrollSettings.refresh();
        }
    }

    Flickable {
        id: scroll
        visible: !KittyScrollSettings.terminalMode
                 && !ScrollModeSettings.modePage
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: mousePane.area === "devices" ? filterRow.top
                        : mousePane.area === "apply" && mousePane.buttonControlsOpen ? splitProfileActionsHost.top : parent.bottom
        anchors.bottomMargin: mousePane.area === "devices" ? 5 : 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: Math.max(height, body.implicitHeight + 18)
        Column {
            id: body
            x: 5
            y: 8
            width: Math.max(0, scroll.width - 17)
            spacing: 11

            Loader {
                id:buttonLoader
                width:parent.width
                active:mousePane.area==="devices"&&mousePane.buttonControlsLoaded
                visible:active&&mousePane.buttonControlsOpen
                sourceComponent:CpuPlusMouseButtonPane{
                    width:parent.width
                    panelVisible:mousePane.panelVisible&&mousePane.buttonControlsOpen
                    controlsHost:mousePane.buttonsControlHost
                    profileHost:mousePane.buttonsProfileHost
                    profileActionsHost:mousePane.buttonsProfileActionsHost
                    onBackRequested:mousePane.buttonControlsOpen=false
                }
            }
            Item {
                id:splitButtonHost
                objectName:"cpuMouseButtonSideHost"
                width:parent.width
                visible:mousePane.area!=="devices"&&mousePane.buttonControlsOpen
                height:childrenRect.height
            }
            Column {
                visible: mousePane.area === "devices"&&!mousePane.buttonControlsOpen
                width: parent.width
                spacing: 10

                GohuText {
                    width: parent.width
                    text: "HARDWARE"
                    font.pixelSize: 12
                    color: Colors.cyan
                    wrapMode: Text.WordWrap
                }
                GohuText {
                    width: parent.width
                    text: "Expand a hardware group to select its exact scrolling interface."
                    font.pixelSize: 9
                    color: Colors.white
                    wrapMode: Text.WordWrap
                }
                ActionButton {
                    objectName:"cpuMouseButtonsOpen";width:parent.width;height:32;label:"BUTTONS / PROFILES";accentColor:Colors.cyan
                    onLeftClicked:mousePane.openButtons()
                }
                Repeater {
                    model: mousePane.hardwareBuckets
                    delegate: Column {
                        id: bucketRow
                        required property var modelData
                        width: body.width
                        spacing: 4
                        ActionButton {
                            width: parent.width
                            height: 38
                            label: (mousePane.expandedBuckets[bucketRow.modelData.id] ? "− " : "+ ")
                                   + bucketRow.modelData.name
                            labelPixelSize: 10
                            labelMinimumPixelSize: 7
                            onLeftClicked: mousePane.toggleBucket(bucketRow.modelData.id)
                        }
                        Column {
                            visible: !!mousePane.expandedBuckets[bucketRow.modelData.id]
                            width: parent.width
                            spacing: 4
                            GohuText {
                                width: parent.width
                                color: Colors.white
                                font.pixelSize: 9
                                wrapMode: Text.WordWrap
                                text: bucketRow.modelData.id
                                    ? bucketRow.modelData.endpoints.length + " input endpoints"
                                    : "Physical association unverified"
                            }
                            Repeater {
                                model: bucketRow.modelData.devices
                                delegate: Column {
                                    id: itemRow
                                    required property var modelData
                                    width: bucketRow.width
                                    spacing: 4
                                    ActionButton {
                                        width: parent.width
                                        height: 38
                                        label: itemRow.modelData.name
                                        labelPixelSize: 10
                                        labelMinimumPixelSize: 7
                                        selected: SwayScrollSettings.selectedId === itemRow.modelData.identifier
                                        available: !SwayScrollSettings.busy
                                        onLeftClicked: {
                                            mousePane.cursorControlsOpen = false;
                                            SwayScrollSettings.selectDevice(itemRow.modelData.identifier);
                                        }
                                    }
                                    GohuText {
                                        width: parent.width
                                        text: "CURRENT // " + Number(itemRow.modelData.factor).toFixed(2) + "×"
                                        font.pixelSize: 9
                                        color: Colors.white
                                    }
                                }
                            }
            
                            Repeater {
                                model: bucketRow.modelData.endpoints
                                delegate: GohuText {
                                    required property var modelData
                                    width: bucketRow.width
                                    color: Colors.white
                                    font.pixelSize: 9
                                    wrapMode: Text.WordWrap
                                    text: modelData.event + " // " + modelData.name
                                }
                            }
                        }
                    }
                }
                GohuText {
                    visible: SwayScrollSettings.devices.length === 0
                    width: parent.width
                    text: "NO SUPPORTED POINTERS // " + SwayScrollSettings.hostError
                    color: Colors.orange
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
                }

            }

            Loader {
                width: parent.width
                active: mousePane.panelVisible && mousePane.area === "factor"
                        && mousePane.cursorControlsOpen && !mousePane.buttonControlsOpen
                visible: active
                sourceComponent: CursorSettingsPane { width: parent.width }
            }
            Column {
                visible: mousePane.area === "factor" && !mousePane.cursorControlsOpen && !mousePane.buttonControlsOpen
                width: parent.width
                spacing: 11
                GohuText {
                    width: parent.width
                    text: "SCROLL SENSITIVITY // SWAY"
                    color: Colors.cyan
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                }
                ActionButton {
                    width: parent.width
                    height: 32
                    label: SwayScrollSettings.querying ? "READING DEVICES" : "REFRESH SWAY INPUTS"
                    labelPixelSize: 10
                    accentColor: Colors.yellow
                    available: !SwayScrollSettings.busy
                    onLeftClicked: {
                        HardwareInventory.refresh();
                        SwayScrollSettings.refresh();
                    }
                }
                GohuText {
                    width: parent.width
                    text: SwayScrollSettings.selectedDevice
                          ? String(SwayScrollSettings.selectedDevice.name)
                          : "SELECT A POINTER DEVICE"
                    color: Colors.white
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                }
                GohuText {
                    width: parent.width
                    text: "LIVE // " + (SwayScrollSettings.selectedDevice
                          ? Number(SwayScrollSettings.selectedDevice.factor).toFixed(2)
                          : "?") + "×"
                    font.pixelSize: 15
                    color: Colors.cyan
                }
                GohuText {
                    width: parent.width
                    text: "SELECTED // " + SwayScrollSettings.stagedFactor.toFixed(2) + "×"
                    font.pixelSize: 15
                    color: Colors.yellow
                }
                GohuText {
                    width: parent.width
                    text: "Drag or enter a multiplier. Apply in the right panel."
                    color: Colors.white
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
                Item {
                    width: parent.width
                    height: 40
                    SelectorSlider {
                        id: factorSlider
                        objectName: "mouseScrollFactorSlider"
                        anchors.centerIn: parent
                        width: parent.height
                        height: parent.width
                        rotation: 90
                        selectorProfile: "step"
                        horizontalStepPresentation: true
                        responsiveHardware: true
                        minimumValue: 0.25
                        maximumValue: 6
                        valueStep: 0.01
                        valueDecimals: 2
                        currentValue: SwayScrollSettings.stagedFactor
                        enabledSlider: SwayScrollSettings.selectedDevice !== null && !SwayScrollSettings.busy
                        onValueRequested: function(value) { SwayScrollSettings.stageFactor(value); }
                    }
                }
                Row {
                    width: parent.width
                    GohuText { width: parent.width / 2; text: "0.25×"; color: Colors.white; font.pixelSize: 10 }
                    GohuText { width: parent.width / 2; horizontalAlignment: Text.AlignRight; text: "6.00×"; color: Colors.white; font.pixelSize: 10 }
                }
                Row {
                    width: parent.width
                    spacing: 6
                    Rectangle {
                        width: Math.max(0, parent.width - multiplierSuffix.implicitWidth - parent.spacing)
                        height: 32
                        color: Colors.black
                        border.color: factorInput.activeFocus ? Colors.magenta : Colors.cyan
                        TextInput {
                            id: factorInput
                            objectName: "mouseScrollFactorInput"
                            anchors.fill: parent
                            anchors.margins: 4
                            color: Colors.white
                            font.family: "GohuFont 11 Nerd Font Mono"
                            font.pixelSize: 14
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            selectByMouse: true
                            clip: true
                            enabled: factorSlider.enabledSlider
                            maximumLength: 4
                            inputMethodHints: Qt.ImhFormattedNumbersOnly
                            property bool dirty: false
                            property string editDevice: ""
                            function syncValue() {
                                dirty = false;
                                text = SwayScrollSettings.stagedFactor.toFixed(2);
                            }
                            function commitValue() {
                                if (dirty && enabled && editDevice === SwayScrollSettings.selectedId
                                        && /^[0-9](\.[0-9]{1,2})?$/.test(text))
                                    SwayScrollSettings.stageFactor(Number(text));
                                syncValue();
                            }
                            Component.onCompleted: syncValue()
                            onTextEdited: {
                                if (!dirty) editDevice = SwayScrollSettings.selectedId;
                                dirty = true;
                            }
                            onAccepted: commitValue()
                            onActiveFocusChanged: if (!activeFocus && dirty) commitValue()
                            onEnabledChanged: if (!enabled) syncValue()
                            Keys.onEscapePressed: syncValue()
                            Connections {
                                target: SwayScrollSettings
                                function onStagedFactorChanged() { factorInput.syncValue(); }
                                function onSelectedIdChanged() { factorInput.syncValue(); }
                            }
                        }
                    }
                    GohuText {
                        id: multiplierSuffix
                        anchors.verticalCenter: parent.verticalCenter
                        text: "×"
                        color: Colors.cyan
                        font.pixelSize: 15
                    }
                }
                GohuText {
                    width: parent.width
                    text: "NORMAL // 1.00×. START BY TRYING 1.50× OR 2.00×."
                    color: Colors.white
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
            }

            GohuText {
                visible: mousePane.area === "apply" && mousePane.cursorControlsOpen && !mousePane.buttonControlsOpen
                width: parent.width
                text: "DESKTOP CURSOR // " + CursorSettings.liveLabel
                color: Colors.cyan
                wrapMode: Text.WordWrap
            }
            Column {
                visible: mousePane.area === "apply" && !mousePane.cursorControlsOpen && !mousePane.buttonControlsOpen
                width: parent.width
                spacing: 12
                GohuText {
                    width: parent.width
                    text: "SWAY // REAL INPUT CONTROL"
                    font.pixelSize: 12
                    color: Colors.cyan
                }
                GohuText {
                    width: parent.width
                    text: "VERIFY // " + SwayScrollSettings.hostStatus.toUpperCase()
                    font.pixelSize: 10
                    color: SwayScrollSettings.hostError.length
                           ? Colors.orange : Colors.white
                    wrapMode: Text.WordWrap
                }
                GohuText {
                    width: parent.width
                    text: SwayScrollSettings.savedFactor === null
                          ? "SAVED DEVICE PROFILE // NONE"
                          : "SAVED PROFILE // "
                            + Number(SwayScrollSettings.savedFactor).toFixed(2) + "×"
                    font.pixelSize: 10
                    color: Colors.white
                    wrapMode: Text.WordWrap
                }
                ActionButton {
                    visible: SwayScrollSettings.savedFactor !== null
                    width: parent.width
                    height: visible ? 32 : 0
                    label: "STAGE SAVED PROFILE"
                    labelPixelSize: 10
                    accentColor: Colors.green
                    available: !SwayScrollSettings.busy
                    onLeftClicked: SwayScrollSettings.stageSavedFactor()
                }
                ActionButton {
                    visible: SwayScrollSettings.canRestore
                    width: parent.width
                    height: visible ? 32 : 0
                    label: "STAGE PREVIOUS VALUE"
                    labelPixelSize: 10
                    available: !SwayScrollSettings.busy
                    onLeftClicked: SwayScrollSettings.stageRestore()
                }
                ActionButton {
                    width: parent.width
                    height: 34
                    label: "PREPARE LIVE SCROLL"
                    labelPixelSize: 10
                    accentColor: Colors.yellow
                    selected: SwayScrollSettings.confirmationRequired
                    available: SwayScrollSettings.canApply
                    onLeftClicked: SwayScrollSettings.prepareApply()
                }
                ActionButton {
                    visible: SwayScrollSettings.confirmationRequired
                    width: parent.width
                    height: visible ? 35 : 0
                    label: "CONFIRM APPLY TO SWAY"
                    labelPixelSize: 10
                    accentColor: Colors.orange
                    available: !SwayScrollSettings.busy
                    onLeftClicked: SwayScrollSettings.confirmApply()
                }
                ActionButton {
                    visible: SwayScrollSettings.confirmationRequired
                    width: parent.width
                    height: visible ? 32 : 0
                    label: "CANCEL"
                    labelPixelSize: 10
                    accentColor: Colors.red
                    redDismissPress: true
                    onLeftClicked: SwayScrollSettings.cancelApply()
                }
                GohuText {
                    width: parent.width
                    text: SwayScrollSettings.feedback
                    font.pixelSize: 10
                    color: SwayScrollSettings.hostError.length
                           ? Colors.orange : Colors.white
                    wrapMode: Text.WordWrap
                }
                GohuText {
                    width: parent.width
                    visible: SwayScrollSettings.hostError.length > 0
                    text: "ERROR // " + SwayScrollSettings.hostError
                    color: Colors.orange
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
                GohuText {
                    width: parent.width
                    text: "LIVE SWAY ONLY. SAVED PREFERENCES ARE NOT AUTOMATICALLY APPLIED AFTER REBOOT YET."
                    color: Colors.orange
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
                GohuText {
                    width: parent.width
                    text: "KITTY / ZELLIJ-SPECIFIC SCROLLING IS A SEPARATE NEXT CONTROL."
                    color: Colors.white
                    font.pixelSize: 9
                    wrapMode: Text.WordWrap
                }
            }
        }
    }
    // These mutually exclusive views used to instantiate all their controls
    // and effects three times even while the Console was showing Overview.
    // Their configuration/confirmation state stays in the existing services.
    Loader {
        objectName: "cpuPlusKittyScrollPageLoader"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: scroll.bottom
        active: KittyScrollSettings.terminalMode && !ScrollModeSettings.modePage
        visible: KittyScrollSettings.terminalMode && !ScrollModeSettings.modePage
        sourceComponent: CpuPlusSettingsKittyScrollPane { area: mousePane.area }
    }
    Loader {
        objectName: "cpuPlusScrollModePageLoader"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: scroll.bottom
        active: ScrollModeSettings.modePage
        visible: ScrollModeSettings.modePage
        sourceComponent: CpuPlusSettingsScrollModePane { area: mousePane.area }
    }
    // Same fixed workspace-action/footer pattern as Kill's resource console.
    Item {
        id:splitProfileActionsHost
        objectName:"cpuMouseButtonProfileFooter"
        visible:mousePane.area==="apply"&&mousePane.buttonControlsOpen
        anchors.left:parent.left;anchors.right:parent.right
        anchors.leftMargin:5;anchors.rightMargin:12
        anchors.bottom:parent.bottom
        height:visible?childrenRect.height:0
    }
    Row {
        id: filterRow
        objectName: "cpuPlusMouseFilterFooter"
        visible: mousePane.area === "devices"
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 5
        anchors.rightMargin: 5
        anchors.bottom: parent.bottom
        spacing: 4
        height: mousePane.height >= 80 ? 32 : Math.min(26, mousePane.height)

        MouseFilterButton {
            objectName: "cpuPlusCursorSettingsButton"
            label: "CURSOR"
            Accessible.name: "CURSOR // APPEARANCE"
            accentColor: Colors.orange
            selected: mousePane.cursorControlsOpen
            onLeftClicked: mousePane.selectFilter("cursor")
        }
        MouseFilterButton {
            objectName: "cpuPlusMiddleClickFilter"
            label: "MIDDLE-CLICK"
            Accessible.name: "MIDDLE-CLICK // SCROLL MODES"
            selected: ScrollModeSettings.modePage
            onLeftClicked: mousePane.selectFilter("middle")
        }
        MouseFilterButton {
            objectName: "cpuPlusKittyScrollFilter"
            label: "KITTY SCROLL"
            Accessible.name: "KITTY // TERMINAL SCROLL"
            selected: KittyScrollSettings.terminalMode
            onLeftClicked: mousePane.selectFilter("kitty")
        }
    }
    NeonScrollBar {
        objectName: "cpuPlusMouseSettingsRail"
        flickable: scroll
        gutterContent: body
        visible: mousePane.panelVisible
                 && !KittyScrollSettings.terminalMode
                 && !ScrollModeSettings.modePage && scrollable
    }
}
