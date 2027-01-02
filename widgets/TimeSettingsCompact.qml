import QtQuick
import Quickshell
import qs.services.time
import "../components"

// Clock-only condensed view. The existing full TimeSettingsPane remains the
// CPU++ fallback; both views call the same TimeSettings singleton.
// The two primary pages have fixed geometry and no page Flickable.
Item {
    id: compact
    property bool textHashGlowActive: false
    property string settingsSection: "visual"
    property string calibratedPreview: "--:--:--//--"
    property bool dock24Hour: false
    property bool dockFormatAvailable: false
    property bool zoneOpen: false
    property bool detailsOpen: false
    readonly property bool zoneSearchFocused: compactZonePicker.searchFocused
    // The 457px compact controls preserve their original gaps. Larger TimeW
    // viewports spread the same controls vertically instead of leaving a
    // postage-stamp form against a fullscreen blank background. CPU++ uses
    // the separate settingsSection="all" path, which stays unchanged.
    readonly property int verticalGrowth: Math.max(0, height - 457)
    readonly property int visualGap:
        Math.min(52, 5 + Math.floor(verticalGrowth / 14))
    readonly property int syncGap:
        Math.min(40, 1 + Math.floor(verticalGrowth / 20))
    signal dockFormatRequested(bool use24)

    onSettingsSectionChanged: {
        zoneOpen = false;
        detailsOpen = false;
    }
    onVisibleChanged: {
        if (!visible) {
            zoneOpen = false;
            detailsOpen = false;
        }
    }

    Column {
        id: visual
        visible: compact.settingsSection === "visual"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 3
        spacing: compact.visualGap

        TimeHashText {

            glowActive: compact.textHashGlowActive
            width: parent.width
            height: 20
            verticalAlignment: Text.AlignVCenter
            text: "OFFSET // " + TimeSettings.displayOffsetLabel
            font.pixelSize: 11
            color: TimeSettings.displayOffsetMs === 0 ? Colors.white : Colors.orange
            elide: Text.ElideRight
        }
        TimeHashText {
            glowActive: compact.textHashGlowActive
            width: parent.width
            height: 28
            verticalAlignment: Text.AlignVCenter
            text: "PREVIEW // " + compact.calibratedPreview
            font.pixelSize: 16
            color: Colors.cyan
            elide: Text.ElideRight
        }
        Row {
            width: parent.width
            height: 32
            spacing: 6
            TimeHashText {
                glowActive: compact.textHashGlowActive
                width: Math.max(0, parent.width - 140 - 2 * parent.spacing)
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: "DOCK // FORMAT"
                color: Colors.cyan
                font.pixelSize: 11
            }
            TimeActionButton {
                width: 70
                height: 31
                actionRole: "time"
                label: "12H"
                labelPixelSize: 11
                selected: !compact.dock24Hour
                available: compact.dockFormatAvailable
                idleForegroundColor: Colors.cyan
                hoverForegroundColor: Colors.cyan
                idleBorderColor: Colors.cyan
                hoverBorderColor: Colors.cyan
                idleContentGlowColor: Colors.cyan
                idleSoftGlowColor: Colors.cyan
                onLeftClicked: compact.dockFormatRequested(false)
            }
            TimeActionButton {
                width: 70
                height: 31
                actionRole: "time"
                label: "24H"
                labelPixelSize: 11
                selected: compact.dock24Hour
                available: compact.dockFormatAvailable
                idleForegroundColor: Colors.orange
                hoverForegroundColor: Colors.orange
                idleBorderColor: Colors.orange
                hoverBorderColor: Colors.orange
                idleContentGlowColor: Colors.orange
                idleSoftGlowColor: Colors.orange
                onLeftClicked: compact.dockFormatRequested(true)
            }
        }
        Row {
            id: offsetControls
            width: parent.width
            height: 31
            spacing: 4
            Repeater {
                model: [
                    { label: "-1H", delta: -3600000 },
                    { label: "-1M", delta: -60000 },
                    { label: "-1S", delta: -1000 },
                    { label: "RESET", reset: true },
                    { label: "+1S", delta: 1000 },
                    { label: "+1M", delta: 60000 },
                    { label: "+1H", delta: 3600000 }
                ]
                TimeActionButton {
                    required property var modelData
                    actionRole: modelData.reset ? "cancel" : "time"
                    resetArtwork: modelData.reset === true
                    calibrationResetFace: modelData.reset === true
                    objectName: modelData.reset ? "timeCalibrationCompactReset" : "timeCalibrationCompact" + modelData.label
                    width: (offsetControls.width - 6 * offsetControls.spacing) / 7
                    height: 30
                    label: modelData.label
                    labelPixelSize: 10
                    contentPadding: 2
                    available: TimeSettings.canEdit
                    onLeftClicked: {
                        if (modelData.reset)
                            TimeSettings.resetDisplay();
                        else
                            TimeSettings.adjustDisplayMs(modelData.delta);
                    }
                }
            }
        }
        TimeHashText {
            glowActive: compact.textHashGlowActive
            width: parent.width
            height: 15
            text: "DISPLAY STORE // " + TimeSettings.storageState.toUpperCase()
                  + (TimeSettings.errorCode ? " // " + TimeSettings.errorCode : "")
            color: TimeSettings.errorCode ? Colors.orange : Colors.white
            font.pixelSize: 10
            elide: Text.ElideRight
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Colors.cyan
        }
        Row {
            width: parent.width
            height: 28
            spacing: 6
            TimeHashText {
                glowActive: compact.textHashGlowActive
                width: Math.max(0, parent.width - 79 - parent.spacing)
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: "HOST // TIMEZONE + DST"
                color: Colors.cyan
                font.pixelSize: 11
            }
            TimeActionButton {
                width: 79
                height: 27
                resetArtwork: true; label: "REFRESH"
                actionRole: "sync"
                labelPixelSize: 10
                objectName: "timeHostRefreshCompact"
                repeatLifecycle: TimeSettings.hostReadLifecycle
                available: !TimeSettings.hostRefreshing
                onLeftClicked: TimeSettings.refreshHostStatus()
            }
        }
        Row {
            id: compactPresets
            width: parent.width
            height: 29
            spacing: 5
            Repeater {
                model: [
                    { label: "UTC", zone: "UTC" },
                    { label: "NYC", zone: "America/New_York" },
                    { label: "LON", zone: "Europe/London" },
                    { label: "TOK", zone: "Asia/Tokyo" }
                ]
                TimeActionButton {
                    required property var modelData
                    width: (compactPresets.width - 3 * compactPresets.spacing) / 4
                    height: 28
                    label: modelData.label
                    labelPixelSize: 10
                    selected: TimeSettings.timezoneConfirmRequired
                              ? TimeSettings.zoneChoice === modelData.zone
                              : TimeSettings.hostInfo.timezone === modelData.zone
                    available: !TimeSettings.authSessionActive
                    onLeftClicked: {
                        compact.zoneOpen = false;
                        TimeSettings.prepareTimezone(modelData.zone);
                    }
                }
            }
        }
        // Search results float above the lower status rows rather than growing
        // the page. The popup keeps its own internal ListView for long catalogs.
        Item {
            id: compactZoneHost
            width: parent.width
            height: 34
            z: 30
            TimeZonePicker {
                id: compactZonePicker
                textHashGlowActive: compact.textHashGlowActive
                width: parent.width
                height: 34
                expanded: compact.zoneOpen
                selectedZone: TimeSettings.zoneChoice !== ""
                              ? TimeSettings.zoneChoice
                              : String(TimeSettings.hostInfo.timezone || "UTC")
                openSelectedZone: true
                zoneAccentColor: Colors.white
                catalog: TimeSettings.zoneCatalog
                countryIndex: TimeSettings.zoneCountryIndex
                catalogLoading: TimeSettings.zoneCatalogLoading
                catalogFailed: TimeSettings.zoneCatalogFailed
                onOpenRequested: {
                    TimeSettings.loadZoneCatalog();
                    compact.zoneOpen = true;
                }
                onToggleRequested: {
                    if (!compact.zoneOpen)
                        TimeSettings.loadZoneCatalog();
                    compact.zoneOpen = !compact.zoneOpen;
                }
                onZoneChosen: function(zoneId) {
                    compact.zoneOpen = false;
                    TimeSettings.prepareTimezone(zoneId);
                }
            }
        }
        Row {
            width: parent.width
            height: TimeSettings.timezoneConfirmRequired ? 31 : 0
            visible: TimeSettings.timezoneConfirmRequired
            spacing: 5
            TimeActionButton {
                width: (parent.width - parent.spacing) / 2
                height: 30
                label: "APPLY ZONE"
                labelPixelSize: 10
                onLeftClicked: TimeSettings.requestTimezone()
            }
            CancelButton { keyboardActivationSignal:"leftClicked";
                width: (parent.width - parent.spacing) / 2
                height: 30

                label: "CANCEL"
                labelPixelSize: 10
                onLeftClicked: TimeSettings.cancelTimezone()
            }
        }
        TimeHashText {
            glowActive: compact.textHashGlowActive
            width: parent.width
            height: 18
            font.pixelSize: 10
            text: "ZONE // " + String(TimeSettings.hostInfo.timezone || "UNKNOWN")
                  + " // " + String(TimeSettings.hostInfo.utcOffset || "UNKNOWN")
            color: Colors.white
            elide: Text.ElideRight
        }
        TimeHashText {
            glowActive: compact.textHashGlowActive
            width: parent.width
            height: 18
            font.pixelSize: 10
            text: "DST // " + (TimeSettings.hostInfo.status !== "ready" ? "UNKNOWN"
                   : TimeSettings.hostInfo.dstActive ? "ACTIVE" : "INACTIVE")
                  + " // ZONE // " + TimeSettings.timezoneStatus.toUpperCase()
            color: Colors.orange
            elide: Text.ElideRight
        }
        TimeHashText {
            glowActive: compact.textHashGlowActive
            width: parent.width
            height: 20
            font.pixelSize: 10
            text: "RESULT // " + (TimeSettings.timezoneErrorCode
                  ? TimeSettings.timezoneErrorCode : TimeSettings.timezoneMessage)
            color: TimeSettings.timezoneErrorCode ? Colors.orange : Colors.cyan
            elide: Text.ElideRight
        }
        TimeHashText {
            glowActive: compact.textHashGlowActive
            width: parent.width
            height: 29
            wrapMode: Text.WordWrap
            text: "OFFSET IS DISPLAY-ONLY. APPLY ZONE CHANGES SYSTEM LOCAL TIME WITH CONFIRMATION; UTC INSTANT STAYS THE SAME."
            font.pixelSize: 9
            color: Colors.white
        }
    }

    Column {
        id: sync
        objectName: "timeSyncSettingsContent"
        visible: compact.settingsSection === "sync"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 3
        // Extra trigger controls fit without a page scroller, including
        // a visible manual RESYNC confirmation row.
        spacing: compact.syncGap
        TimeHashText {
            glowActive: compact.textHashGlowActive
            width: parent.width
            height: 16
            text: "NTP // " + String(TimeSettings.hostInfo.ntpEnabled || "UNKNOWN").toUpperCase()
                  + " // SYNC // "
                  + String(TimeSettings.hostInfo.ntpSynchronized || "UNKNOWN").toUpperCase()
            font.pixelSize: 10
            color: Colors.white
            elide: Text.ElideRight
        }
        TimeHashText {
            glowActive: compact.textHashGlowActive
            width: parent.width
            height: 17
            text: "AUTO // REFERENCE CHECK INTERVAL"
            font.pixelSize: 11
            color: Colors.cyan
        }
        Row {
            width: parent.width
            height: 155
            spacing: 6
            SelectorDial {
                id: syncIntervalDial
                readoutGlowEnabled: compact.textHashGlowActive && visible && interactive
                width: 136
                height: 150
                labelText: "INTERVAL"
                selectorMode: "continuous"
                minimumValue: 1
                maximumValue: 168
                valueStep: 1
                valueDecimals: 0
                snapContinuousToStep: true
                numericDetentInterval: 6
                numericDetentOrigin: 0
                showNumericDetentTicks: true
                options: ["1H", "1D", "2D", "3D", "4D", "5D", "6D", "7D"]
                numericReferenceValues: [1, 24, 48, 72, 96, 120, 144, 168]
                currentValue: TimeSettings.autoCheckIntervalHours
                readoutText: Math.round(previewNumericValue) + "H"
                accentColor: Colors.cyan
                markerColor: Colors.orange
                interactive: TimeSettings.autoCheckCanEdit
                onValueRequested: function(hours) {
                    TimeSettings.setAutoCheckIntervalHours(Math.round(hours));
                }
            }
            Column {
                width: Math.max(0, parent.width - syncIntervalDial.width - parent.spacing)
                spacing: 7
                TimeHashText {
                    glowActive: compact.textHashGlowActive
                    width: parent.width
                    height: 18
                    text: "EVERY // " + TimeSettings.autoCheckIntervalHours + " HOURS"
                    font.pixelSize: 11
                    color: Colors.yellow
                    elide: Text.ElideRight
                }
                TimeHashText {
                    glowActive: compact.textHashGlowActive
                    width: parent.width
                    height: 15
                    text: "MAX // 168H // 7 DAYS"
                    font.pixelSize: 9
                    color: Colors.white
                }
                Row {
                    width: parent.width
                    height: 34
                    spacing: 5
                    TimeActionButton {
                        width: (parent.width - parent.spacing) / 2
                        height: 32
                        actionRole: "sync"
                        label: TimeSettings.autoCheckEnabled ? "AUTO ON" : "AUTO OFF"
                        selected: TimeSettings.autoCheckEnabled
                        labelPixelSize: 10
                        available: TimeSettings.autoCheckCanEdit
                        onLeftClicked: TimeSettings.setAutoCheckEnabled(!TimeSettings.autoCheckEnabled)
                    }
                    TimeActionButton {
                        width: (parent.width - parent.spacing) / 2
                        height: 32
                        actionRole: "sync"
                        objectName: "timeCompactResyncPrepare"
                        resetArtwork: true
                        label: "RESYNC"
                        labelPixelSize: 10
                        available: TimeSettings.resyncStatus !== "working"
                                   && !TimeSettings.resyncAuthPending
                        onLeftClicked: TimeSettings.prepareResync()
                    }
                }
                Row {
                    width: parent.width
                    height: 34
                    spacing: 5
                    TimeActionButton {
                        width: (parent.width - parent.spacing) / 2
                        height: 32
                        actionRole: "sync"
                        label: "DIAGNOSE"
                        labelPixelSize: 9
                        available: !TimeSettings.diagnosticBusy
                        onLeftClicked: TimeSettings.diagnoseResync()
                    }
                    TimeActionButton {
                        width: (parent.width - parent.spacing) / 2
                        height: 32
                        actionRole: "sync"
                        label: "CHECK TIME"
                        labelPixelSize: 9
                        available: !TimeSettings.referenceChecking
                                   && !TimeSettings.authSessionActive
                        onLeftClicked: TimeSettings.checkTimeAccuracy()
                    }
                }
                TimeHashText {
                    glowActive: compact.textHashGlowActive
                    width: parent.width
                    height: 15
                    text: "6H STOPS // NO WRAP"
                    font.pixelSize: 9
                    color: Colors.cyan
                }
            }
        }
        Row {
            width: parent.width
            height: 30
            spacing: 4
            visible: true
            TimeActionButton {
                objectName: "timeLoginSyncToggle"
                width: (parent.width - (TimeSettings.ntpConfirmRequired ? 2 : 1) * parent.spacing) / (TimeSettings.ntpConfirmRequired ? 3 : 2)
                height: 29
                label: TimeSettings.loginSyncEnabled ? "LOGIN SYNC ON" : "LOGIN SYNC OFF"
                selected: TimeSettings.loginSyncEnabled
                labelPixelSize: 9
                actionRole: "sync"
                available: TimeSettings.loginSyncCanEdit
                onLeftClicked: TimeSettings.setLoginSync(!TimeSettings.loginSyncEnabled)
            }
            TimeActionButton {
                objectName: "timeEnableSystemNtp"
                width: (parent.width - (TimeSettings.ntpConfirmRequired ? 2 : 1) * parent.spacing) / (TimeSettings.ntpConfirmRequired ? 3 : 2)
                height: 29
                label: TimeSettings.ntpConfirmRequired ? "CONFIRM NTP" : TimeSettings.hostInfo.ntpEnabled === "yes" ? "SYSTEM NTP ON" : "ENABLE SYSTEM NTP"
                labelPixelSize: 9
                actionRole: "sync"
                available: TimeSettings.hostInfo.ntpEnabled === "no" && !TimeSettings.referenceChecking && !TimeSettings.authSessionActive && !TimeSettings.externalSystemAuthBusy
                onLeftClicked: if (TimeSettings.ntpConfirmRequired) TimeSettings.requestEnableNtp(); else TimeSettings.prepareEnableNtp();
            }
            CancelButton { keyboardActivationSignal:"leftClicked";
                visible: TimeSettings.ntpConfirmRequired
                width: (parent.width - 2 * parent.spacing) / 3
                height: 29
                label: "CANCEL"
                labelPixelSize: 9

                onLeftClicked: TimeSettings.cancelEnableNtp()
            }
        }
        TimeHashText {
            objectName: "timeLoginSyncStatus"
            width: parent.width
            visible: true
            height: 17
            text: "LOGIN // " + (TimeSettings.ntpMessage || TimeSettings.loginSyncMessage)
            font.pixelSize: 9
            color: Colors.cyan
            elide: Text.ElideRight
        }
        Row {
            id: autoEventTriggers
            width: parent.width
            height: 30
            spacing: 6
            TimeActionButton {
                width: (parent.width - parent.spacing) / 2
                height: 29
                actionRole: "sync"
                label: TimeSettings.autoCheckOnReload
                       ? "RELOAD ON" : "RELOAD OFF"
                labelPixelSize: 10
                selected: TimeSettings.autoCheckOnReload
                available: TimeSettings.autoCheckCanEdit
                onLeftClicked: TimeSettings.setAutoCheckTrigger(
                    "checkOnReload", !TimeSettings.autoCheckOnReload)
            }
            TimeActionButton {
                width: (parent.width - parent.spacing) / 2
                height: 29
                actionRole: "sync"
                label: TimeSettings.autoCheckOnClockOpen
                       ? "CLOCK OPEN ON" : "CLOCK OPEN OFF"
                labelPixelSize: 9
                selected: TimeSettings.autoCheckOnClockOpen
                available: TimeSettings.autoCheckCanEdit
                onLeftClicked: TimeSettings.setAutoCheckTrigger(
                    "checkOnClockOpen", !TimeSettings.autoCheckOnClockOpen)
            }
        }
        Row {
            width: parent.width
            height: 18
            spacing: 6
            TimeHashText {
                glowActive: compact.textHashGlowActive
                width: (parent.width - parent.spacing) / 2
                height: 18
                text: "LAST // " + (TimeSettings.autoCheckLastAttemptAtMs > 0
                      ? Qt.formatDateTime(new Date(TimeSettings.autoCheckLastAttemptAtMs),
                                          "MM-dd HH:mm") : "NEVER")
                color: Colors.white
                font.pixelSize: 10
                elide: Text.ElideRight
            }
            TimeHashText {
                glowActive: compact.textHashGlowActive
                width: (parent.width - parent.spacing) / 2
                height: 18
                text: "NEXT // " + (!TimeSettings.autoCheckEnabled ? "OFF"
                     : TimeSettings.autoCheckNextDueAtMs > 0
                     ? Qt.formatDateTime(new Date(TimeSettings.autoCheckNextDueAtMs),
                                         "MM-dd HH:mm") : "DUE")
                color: Colors.white
                font.pixelSize: 10
                elide: Text.ElideRight
            }
        }
        TimeHashText {
            glowActive: compact.textHashGlowActive
            width: parent.width
            height: 20
            text: "AUTO // " + TimeSettings.autoCheckResult
                  + (TimeSettings.autoCheckErrorCode
                     ? " // " + TimeSettings.autoCheckErrorCode : "")
            font.pixelSize: 10
            color: Colors.yellow
            elide: Text.ElideRight
        }
        Row {
            width: parent.width
            height: TimeSettings.resyncConfirmRequired ? 32 : 0
            visible: TimeSettings.resyncConfirmRequired
            spacing: 6
            TimeActionButton {
                width: (parent.width - parent.spacing) / 2
                height: 31
                objectName: "timeCompactResyncConfirm"
                label: "CONFIRM RESYNC"
                actionRole: "sync"
                labelPixelSize: 10
                onLeftClicked: TimeSettings.requestResync()
            }
            CancelButton { keyboardActivationSignal:"leftClicked";
                width: (parent.width - parent.spacing) / 2
                height: 31
                objectName: "timeCompactResyncCancel"
                label: "CANCEL"

                labelPixelSize: 10
                onLeftClicked: TimeSettings.cancelResync()
            }
        }
        TimeHashText {
            glowActive: compact.textHashGlowActive
            width: parent.width
            height: 20
            text: "RESYNC // " + TimeSettings.resyncMessage
            font.pixelSize: 10
            color: Colors.yellow
            elide: Text.ElideRight
        }
        TimeHashText {
            glowActive: compact.textHashGlowActive
            width: parent.width
            height: 20
            text: "CHECK // " + TimeSettings.referenceStatus.toUpperCase()
                  + " // " + TimeSettings.referenceMessage
            font.pixelSize: 10
            color: Colors.cyan
            elide: Text.ElideRight
        }
        TimeHashText {
            glowActive: compact.textHashGlowActive
            width: parent.width
            height: 20
            text: "DIAG // " + (TimeSettings.resyncErrorCode
                  ? TimeSettings.resyncErrorCode : TimeSettings.diagnosticMessage)
            font.pixelSize: 10
            color: TimeSettings.resyncErrorCode ? Colors.orange : Colors.white
            elide: Text.ElideRight
        }
        TimeHashText {
            glowActive: compact.textHashGlowActive
            width: parent.width
            height: 29
            font.pixelSize: 9
            wrapMode: Text.WordWrap
            color: Colors.orange
            text: TimeSettings.resyncConfirmRequired
                  ? "CONFIRMATION MAY CONTACT NTP SERVERS (IP VISIBLE) AND CHANGE LOG / FILE TIMES. POLKIT MAY PROMPT."
                  : "AUTO CHECK NEVER SETS TIME. LOGIN SYNC REQUESTS CORRECTION ONCE PER LOGIN. SYSTEM NTP MAINTAINS TIME AUTOMATICALLY."
        }
    }
    // The ordinary pages never scroll. Full error/authorization messages are
    // still available on demand rather than being silently truncated.
    TimeActionButton {
        id: compactDetailsButton
        objectName: "timeSyncDetailsButton"
        width: 86
        height: 27
        x: compact.width - width - 4
        y: compact.height - height - 3
        label: "DETAILS"
        labelPixelSize: 10
        actionRole: "time"
        visible: !compact.detailsOpen
        onLeftClicked: compact.detailsOpen = true
    }

    Rectangle {
        id: detailsOverlay
        anchors.fill: parent
        anchors.margins: 4
        z: 100
        visible: compact.detailsOpen
        color: Colors.black
        border.width: 1
        border.color: Colors.magenta

        Column {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 7
            Row {
                width: parent.width
                height: 30
                spacing: 6
                TimeHashText {
                    glowActive: compact.textHashGlowActive
                    width: parent.width - detailsClose.width - parent.spacing
                    height: 30
                    verticalAlignment: Text.AlignVCenter
                    text: compact.settingsSection === "sync"
                          ? "SYNC // DIAGNOSTICS" : "VISUAL // DETAILS"
                    color: Colors.cyan
                    font.pixelSize: 12
                }
                TimeActionButton {
                    id: detailsClose
                    width: 72
                    height: 28
                    actionRole: "cancel"
                    label: "CLOSE"
                    labelPixelSize: 10
                    onLeftClicked: compact.detailsOpen = false
                }
            }
            Flickable {
                id: detailsScroll
                width: parent.width
                height: Math.max(0, parent.height - 37)
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                contentWidth: width
                contentHeight: detailRows.implicitHeight + 8
                Column {
                    id: detailRows
                    x: 2
                    y: 2
                    width: Math.max(0, detailsScroll.width - 4)
                    spacing: 10
                    Repeater {
                        model: compact.settingsSection === "sync" ? [
                            { label: "NTP", value: String(TimeSettings.hostInfo.ntpEnabled || "unknown")
                                       + " // " + String(TimeSettings.hostInfo.ntpSynchronized || "unknown") },
                            { label: "RTC LOCAL", value: String(TimeSettings.hostInfo.rtcLocal || "unknown") },
                            { label: "AUTO CHECK", value: TimeSettings.autoCheckResult },
                            { label: "ON RELOAD", value: TimeSettings.autoCheckOnReload ? "ON" : "OFF" },
                            { label: "ON CLOCK OPEN", value: TimeSettings.autoCheckOnClockOpen ? "ON" : "OFF" },
                            { label: "AUTO STORAGE", value: TimeSettings.autoCheckErrorCode },
                            { label: "REFERENCE", value: TimeSettings.referenceMessage },
                            { label: "REFERENCE SOURCE", value: TimeSettings.referenceSource },
                            { label: "RESYNC", value: TimeSettings.resyncMessage },
                            { label: "LOGIN SYNC", value: TimeSettings.loginSyncMessage },
                            { label: "SYSTEM NTP", value: TimeSettings.ntpMessage },
                            { label: "RESYNC ERROR", value: TimeSettings.resyncErrorCode },
                            { label: "AUTH PATH", value: TimeSettings.resyncAuthPath },
                            { label: "POLKIT", value: TimeSettings.authFlowStage
                                      + " // " + TimeSettings.authActionId },
                            { label: "DIAGNOSE", value: TimeSettings.diagnosticMessage },
                            { label: "DIAG DETAILS", value: TimeSettings.diagnosticDetail },
                            { label: "SAFETY", value: "CHECK TIME CONTACTS CONFIGURED NTP SOURCES (YOUR IP MAY BE VISIBLE). IT NEVER SETS THE CLOCK. RESYNC MAY CHANGE SYSTEM / FILE TIMES ONLY AFTER CONFIRMATION AND OS AUTHORIZATION." }
                        ] : [
                            { label: "VISUAL OFFSET", value: TimeSettings.displayOffsetLabel },
                            { label: "DISPLAY STORE", value: TimeSettings.storageState
                                      + " // " + TimeSettings.errorCode },
                            { label: "ZONE", value: String(TimeSettings.hostInfo.timezone || "unknown") },
                            { label: "UTC OFFSET", value: String(TimeSettings.hostInfo.utcOffset || "unknown") },
                            { label: "DST", value: TimeSettings.hostInfo.status === "ready"
                                      ? (TimeSettings.hostInfo.dstActive ? "ACTIVE" : "INACTIVE") : "UNKNOWN" },
                            { label: "DIRECTORY", value: TimeSettings.zoneCatalogLoading ? "LOADING"
                                      : TimeSettings.zoneCatalogFailed ? "UNAVAILABLE"
                                      : String(TimeSettings.zoneCatalog.length) + " ZONES" },
                            { label: "ZONE RESULT", value: TimeSettings.timezoneMessage },
                            { label: "ZONE ERROR", value: TimeSettings.timezoneErrorCode },
                            { label: "HOST", value: TimeSettings.hostError },
                            { label: "AUTH", value: TimeSettings.authFlowStage },
                            { label: "SAFETY", value: "VISUAL OFFSET NEVER MODIFIES HOST TIME. APPLY ZONE CHANGES SYSTEM LOCAL TIME WITH CONFIRMATION; UTC INSTANT IS UNCHANGED. RTC LOCAL CAN AFFECT HARDWARE CLOCK UPDATES." }
                        ]
                        TimeHashText {
                            glowActive: compact.textHashGlowActive
                            required property var modelData
                            width: detailRows.width
                            wrapMode: Text.WordWrap
                            text: modelData.label + " // " + String(modelData.value || "NONE")
                            color: modelData.label === "SAFETY" ? Colors.orange : Colors.white
                            font.pixelSize: 10
                        }
                    }
                }
            }
        }
    }

}
