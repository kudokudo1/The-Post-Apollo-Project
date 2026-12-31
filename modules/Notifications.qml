import QtQuick
import "../services/notifications/YouTubeNotificationMedia.js" as YouTubeMedia
import "../services/notifications/NotificationAttachmentPreview.js" as AttachmentPreview
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../components"
import "../components/NotificationTimeInk.js" as TimeInk
import qs.services.notifications
import qs.services.time
import qs.services.diagnostics
import "../services/diagnostics/CpuPlusDiagnosticsPolicy.js" as DiagnosticPolicy
import "../services/notifications/NotificationFacets.js" as NotificationFacets
import "../services/notifications/NotificationNativeIcon.js" as NotificationNativeIcon
import "../services/notifications/NotificationGroupMedia.js" as GroupMedia
import "../services/notifications/BrowserSiteIdentity.js" as BrowserSiteIdentity
import "../services/notifications/NotificationPopupInteraction.js" as PopupInteraction
import "../services/notifications/WeatherNotificationPresentation.js" as WeatherPresentation
import "../services/notifications/SystemNotificationPresentation.js" as SystemPresentation

PanelWindow {
    id: notificationsWindow
    property bool weatherUse24Hour:false

    function localSiteArtwork(host) {
        const kind = BrowserSiteIdentity.iconKindFor(host);
        if (kind === "youtube")
            return Qt.resolvedUrl("../assets/notifications/youtube.svg");
        if (kind === "proton-mail")
            return Qt.resolvedUrl("../assets/notifications/proton-mail.svg");
        return "";
    }

    // Display the latest activity time for a continuing event; ordinary
    // notifications display their receipt time. Qt formats in local time.
    function eventTimestamp(createdAt, updatedAt) {
        return TimeInk.eventLabel(createdAt,updatedAt,weatherUse24Hour);
    }

    // ===== WINDOW ===============================================

    // The visible card remains 420x150. The native window is slightly larger
    // only to host the glow without clipping it.
    implicitWidth: 444
    implicitHeight: 164 + (topHasPreview ? 40 : 0) + weatherExtraHeight + systemExtraHeight + replyExtraHeight

    anchors {
        top: true
        bottom: false
        left: false
        right: true
    }

    margins {
        // Visible card top = 2px window margin + 2px internal offset:
        // 4px from the screen top, 2px lower than the previous position.
        top: 2
        bottom: 0
        left: 0

        // 3px window margin + 12px internal glow gutter places the visible
        // card 15px from the screen right edge: 2px farther right.
        right: 3
    }

    exclusiveZone: 0

    // Never acquire keyboard focus merely by receiving a notification.
    // A deliberate click on the current live reply field owns it briefly;
    // Send, Cancel, Escape, replacement or the bounded hold releases it.
    property string replyKeyboardId:""
    focusable: replyKeyboardId!=="" 
    WlrLayershell.keyboardFocus: focusable ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    readonly property int replyExtraHeight: {
        if(NotificationsService.externalActionsRevision<0||NotificationsService.notificationsRevision<0||NotificationsService.activeNotifications.count===0)return 0;
        const e=NotificationsService.activeNotifications.get(NotificationsService.activeNotifications.count-1);
        return NotificationsService.inlineReplyCapability(e.id)||e.inlineReplyReceipt||NotificationsService.inlineReplyUnavailable(e.id)?34:0;
    }

    color: "transparent"

    surfaceFormat.opaque: false

    visible: NotificationsService.activeNotifications.count > 0

    readonly property bool topHasPreview: NotificationsService.notificationsRevision>=0&&NotificationsService.activeNotifications.count>0&&(!!AttachmentPreview.parse(NotificationsService.activeNotifications.get(NotificationsService.activeNotifications.count-1).attachmentPreviewJson,"im.received")||!!YouTubeMedia.parse(NotificationsService.activeNotifications.get(NotificationsService.activeNotifications.count-1).youtubeMediaJson,NotificationsService.activeNotifications.get(NotificationsService.activeNotifications.count-1).websiteHost)?.videoThumbnailPng)

    readonly property var topWeather: {
        if(NotificationsService.notificationsRevision<0||NotificationsService.activeNotifications.count===0)return null;
        const e=NotificationsService.activeNotifications.get(NotificationsService.activeNotifications.count-1);
        return WeatherPresentation.describe(e.sourceId,e.category,e.context,e.metrics);
    }
    readonly property var topSystem: {
        if(NotificationsService.notificationsRevision<0||NotificationsService.activeNotifications.count===0)return null;
        const e=NotificationsService.activeNotifications.get(NotificationsService.activeNotifications.count-1);
        return SystemPresentation.describe(e.sourceId,e.category,e.context,e.metrics);
    }
    readonly property int systemExtraHeight:SystemPresentation.popupExtraHeight(topSystem)
    readonly property int weatherExtraHeight: topWeather?.kind==="weather"?340+(topWeather.forecasts.length>0?164+(topWeather.forecasts.some(r=>r.rainChance!==null&&r.rainChance!==undefined)?11:0):0):topWeather?.kind==="aqi"?80:0

    // New popups are pointer-click-through for their first 750ms, avoiding
    // immediate interception of a click in progress beneath their position.
    // After the grace period the card receives deliberate pointer input.
    // Glow gutters remain click-through at all times.
    property bool popupPointerReady: false
    readonly property string displayedNotificationId:
        NotificationsService.notificationsRevision >= 0
        && NotificationsService.activeNotifications.count > 0
        ? String(NotificationsService.activeNotifications.get(
            NotificationsService.activeNotifications.count - 1).id || "")
        : ""

    mask: Region {
        x: notificationContainer.x
        y: notificationContainer.y
        width: notificationsWindow.popupPointerReady ? notificationContainer.width : 0
        height: notificationsWindow.popupPointerReady ? notificationContainer.height : 0
    }

    Timer {
        id: popupPointerGraceTimer
        interval: 750
        repeat: false
        onTriggered: notificationsWindow.popupPointerReady = true
    }

    onDisplayedNotificationIdChanged: {
        replyKeyboardId="";
        popupPointerReady = false;
        popupPointerGraceTimer.stop();
        if (displayedNotificationId !== "")
            popupPointerGraceTimer.start();
    }

    //Component.onCompleted: {
    //  NotificationsService.push("TEST", "META APOLLO", "The notification frontend is connected.");
    //`` }

    // ===== CONTENT ==============================================

    Timer {
        interval: 1500
        running: true
        repeat: false

        onTriggered: {
            NotificationsService.pushRich({
                // Each launch is a new occurrence, not an update to one
                // permanent test ID. NotificationsService assigns a unique ID.
                "source": "META APOLLO",
                "title": "STRUCTURED DATA TEST",
                "message": "Testing rich history data.",
                "category": "resource",
                "severity": "warning",
                "tags": ["cpu", "memory", "test"],
                "metrics": {
                    "cpuPercent": 47,
                    "ramMb": 3821,
                    "uptimeSeconds": 19420
                },
                "context": {
                    "app": "brave",
                    "pid": 12345
                },
                "actions": [
                    {
                        "id": "open-resource",
                        "label": "OPEN"
                    },
                    {
                        "id": "kill-resource",
                        "label": "KILL"
                    }
                ]
            });
        }
    }

    Item {
        id: notificationContainer

        anchors {
            top: parent.top
            left: parent.left
            right: parent.right

            topMargin: 2
            leftMargin: 12
            rightMargin: 12
        }

        height: 150 + (notificationsWindow.topHasPreview ? 40 : 0) + notificationsWindow.weatherExtraHeight + notificationsWindow.systemExtraHeight + notificationsWindow.replyExtraHeight

        Repeater {
            model: NotificationsService.activeNotifications

            WindowPanelFrame {
                id: notificationCard

                required property int index
                required property string notificationId
                required property int eventRevision
                required property string inlineReplyReceipt
                readonly property var replyCapability:NotificationsService.externalActionsRevision>=0?NotificationsService.inlineReplyCapability(notificationId):null
                readonly property int replyEpoch:replyCapability?.epoch??-1
                readonly property string replyUnavailable:NotificationsService.externalActionsRevision>=0?NotificationsService.inlineReplyUnavailable(notificationId):""
                readonly property bool replyEditing:notificationsWindow.replyKeyboardId===notificationId&&replyEpoch>=0&&visible
                property int heldReplyEpoch:-1
                function beginPopupReply(){
                    if(!visible||!notificationsWindow.popupPointerReady||!replyCapability||notificationsWindow.displayedNotificationId!==notificationId)return false;
                    if(!NotificationsService.beginReplyFocusHold(notificationId,replyEpoch))return false;
                    heldReplyEpoch=replyEpoch;
                    notificationsWindow.replyKeyboardId=notificationId;
                    popupReplyDeadline.restart();
                    Qt.callLater(()=>{if(replyEditing)popupReplyField.forceActiveFocus()});
                    syncPopupHover();
                    return true;
                }
                function endPopupReply(clear=true){
                    popupReplyDeadline.stop();
                    if(heldReplyEpoch>=0)NotificationsService.endReplyFocusHold(notificationId,heldReplyEpoch);
                    heldReplyEpoch=-1;
                    if(notificationsWindow.replyKeyboardId===notificationId)notificationsWindow.replyKeyboardId="";
                    if(clear)popupReplyField.text="";
                    syncPopupHover();
                }
                onReplyEpochChanged:if(heldReplyEpoch>=0&&replyEpoch!==heldReplyEpoch)endPopupReply();
                onReplyEditingChanged:if(!replyEditing&&heldReplyEpoch>=0)endPopupReply();
                Timer{id:popupReplyDeadline;interval:NotificationsService.maxReplyFocusHoldMs;repeat:false;onTriggered:notificationCard.endPopupReply()}
                Connections{target:NotificationsService;function onReplyFocusHoldChanged(){if(notificationCard.heldReplyEpoch>=0&&NotificationsService.replyFocusHold?.id!==notificationCard.notificationId)notificationCard.endPopupReply()}}

                required property string source
                required property string sourceId
                required property string title
                required property string message
                required property string appIcon
                required property string iconRole
                readonly property bool internalIcon:iconRole==="apollo-reload"||iconRole==="weather-condition"
                required property string image
                required property string attachmentPreviewJson
                required property string youtubeMediaJson
                readonly property var youtubeMedia:YouTubeMedia.parse(youtubeMediaJson,websiteHost)
                readonly property bool photoOnly:AttachmentPreview.imageOnly(attachmentPreviewJson,message)
                required property string groupMediaJson
                readonly property var groupInfo:BrowserSiteIdentity.iconKindFor(websiteHost)==="youtube"?null:GroupMedia.describe(context?.notificationScope,groupMediaJson)
                required property bool messagePresentation
                required property bool messageAvatarProvided
                required property string website
                required property string websiteHost
                required property string websiteIcon
                required property string category
                required property string severity
                required property double createdAt
                required property double updatedAt
                required property var context
                required property var metrics
                readonly property var weatherSnapshot:WeatherPresentation.describe(sourceId,category,context,metrics)
                readonly property var systemSnapshot:SystemPresentation.describe(sourceId,category,context,metrics)

                // The card body and other destination actions still arm a
                // matching second click. Explicit OPEN buttons don't.
                property string pendingOpenIntent: ""
                property double pendingOpenAtMs: 0
                property string lastExplicitOpenKey: ""
                property double lastExplicitOpenAtMs: 0

                function allowPopupButtonOpen(intent, explicitOpen) {
                    if (!explicitOpen)
                        return confirmOpenIntent(intent);
                    const key = JSON.stringify([notificationId, intent]);
                    const now = Date.now();
                    if (!PopupInteraction.allowExplicitOpen(
                            lastExplicitOpenKey, lastExplicitOpenAtMs, key, now))
                        return false;
                    // Record before dispatch; native actions may be resident
                    // and leave the popup visible after invoking.
                    lastExplicitOpenKey = key;
                    lastExplicitOpenAtMs = now;
                    clearOpenIntent();
                    return true;
                }

                function clearOpenIntent() {
                    pendingOpenIntent = "";
                    pendingOpenAtMs = 0;
                    popupOpenIntentTimer.stop();
                }

                function confirmOpenIntent(intent) {
                    const result = PopupInteraction.nextOpenIntent(
                        pendingOpenIntent, pendingOpenAtMs, intent, Date.now(), 3000);
                    pendingOpenIntent = result.pendingIntent;
                    pendingOpenAtMs = result.armedAtMs;
                    if (result.confirmed) {
                        popupOpenIntentTimer.stop();
                        return true;
                    }
                    if (pendingOpenIntent !== "")
                        popupOpenIntentTimer.restart();
                    return false;
                }

                Timer {
                    id: popupOpenIntentTimer
                    interval: 3000
                    repeat: false
                    onTriggered: notificationCard.clearOpenIntent()
                }

                property string heldHoverId:""
                function syncPopupHover(){
                    const wants=visible&&notificationsWindow.popupPointerReady&&(popupHover.hovered||replyEditing);
                    if(heldHoverId&&(!wants||heldHoverId!==notificationId)){
                        NotificationsService.resumePopupExpiration(heldHoverId);
                        heldHoverId="";
                    }
                    if(wants&&!heldHoverId&&NotificationsService.pausePopupExpiration(notificationId))
                        heldHoverId=notificationId;
                }
                HoverHandler {
                    id:popupHover
                    objectName:"popupExpirationHover"
                    enabled:notificationCard.visible&&notificationsWindow.popupPointerReady
                    acceptedDevices:PointerDevice.Mouse|PointerDevice.TouchPad
                    onHoveredChanged:notificationCard.syncPopupHover()
                }
                Connections{
                    target:notificationsWindow
                    function onPopupPointerReadyChanged(){notificationCard.syncPopupHover();}
                }
                Component.onDestruction:{if(heldReplyEpoch>=0)NotificationsService.endReplyFocusHold(notificationId,heldReplyEpoch);if(heldHoverId)NotificationsService.resumePopupExpiration(heldHoverId)}
                onVisibleChanged: {
                    if (!visible)
                        clearOpenIntent();
                    syncPopupHover();
                }
                onEventRevisionChanged:Qt.callLater(notificationCard.clearOpenIntent)
                onNotificationIdChanged:{
                    Qt.callLater(notificationCard.clearOpenIntent);
                    syncPopupHover();
                }

                // The popup chassis reflects the originating organization,
                // not a mutually exclusive domain or warning severity.
                // One Apollo SYSTEM warning is still an orange Apollo popup.
                readonly property var organizationFacets: NotificationFacets.facetsFor({
                    "source": notificationCard.source,
                    "sourceId": notificationCard.sourceId,
                    "category": notificationCard.category,
                    "severity": notificationCard.severity,
                    "context": notificationCard.context
                })
                readonly property color organizationColor:
                    organizationFacets.origin === "apollo" ? Colors.orange
                    : organizationFacets.domain === "social" ? Colors.omnitrix
                    : organizationFacets.domain === "system" ? Colors.white
                    : Colors.cyan

                // Source-backed actions are displayed only while their
                // originating native notification remains callable.
                readonly property var externalActions: NotificationsService.externalActionsRevision >= 0
                    ? NotificationsService.externalActionsFor(notificationCard.notificationId) : []
                // Transient STOP/SNOOZE controls require a current, exact
                // Clock alarm ring; never persist callable action metadata.
                readonly property var clockAlarmActions:
                    AlarmManagerService.nowMs > 0
                    && NotificationsService.notificationsRevision >= 0
                    ? ClockAlarmNotificationActions.optionsFor(notificationCard.notificationId)
                    : []
                readonly property var diagnosticReference: DiagnosticPolicy.referenceFor({
                    id: notificationCard.notificationId, sourceId: notificationCard.sourceId,
                    context: notificationCard.context
                })
                readonly property var diagnosticReport: {
                    const revision = CpuPlusDiagnostics.reports;
                    const ref = diagnosticReference;
                    return ref ? CpuPlusDiagnostics.reportFor(ref.kind, ref.id) : null;
                }
                property string copiedReportId: ""
                readonly property var diagnosticActions: {
                    if (!diagnosticReport) return [];
                    const actions = [{identifier: "open-diag", label: "OPEN DIAG"}];
                    if (diagnosticReport.text.length > 0)
                        actions.push({identifier: "copy-diag", label:
                            copiedReportId === diagnosticReport.id ? "COPY REQUESTED" : "COPY REPORT"});
                    return actions;
                }
                readonly property var popupActions:
                    diagnosticReference ? diagnosticActions
                    : clockAlarmActions.length > 0 ? clockAlarmActions : externalActions

                // TextEdit copies via Qt's clipboard without focusing/opening
                // CPU++. No shell command or persisted raw report is needed.
                TextEdit {
                    id: diagnosticClipboard
                    visible: false
                    readOnly: true
                    textFormat: TextEdit.PlainText
                }

                function exactActiveDiagnostic() {
                    const model = NotificationsService.activeNotifications;
                    for (let i = 0; i < model.count; ++i) {
                        const entry = model.get(i);
                        if (String(entry.id) !== notificationCard.notificationId) continue;
                        const ref = DiagnosticPolicy.referenceFor(entry);
                        if (!ref) return null;
                        const report = CpuPlusDiagnostics.reportFor(ref.kind, ref.id);
                        return report ? {ref: ref, report: report} : null;
                    }
                    return null;
                }

                anchors.fill: parent

                visible: notificationCard.index === NotificationsService.activeNotifications.count - 1

                fillColor: Colors.black

                borderWidth: 1
                borderColor: notificationCard.organizationColor

                glowColor: notificationCard.organizationColor
                closeGlowSpread: 4
                closeGlowOpacity: 0.55
                wideGlowSpread: 12
                wideGlowOpacity: 0.14

                // Native default actions take priority. Apollo's own events
                // use the same event-ID based shell destination routing as
                // history cards; explicit native buttons remain independent.
                MouseArea {
                    id: nativeDefaultClickArea
                    anchors.fill: parent
                    z: 0
                    hoverEnabled: enabled
                    enabled: (NotificationsService.externalActionsRevision >= 0
                        && NotificationsService.hasExternalDefaultAction(notificationCard.notificationId))
                        || (NotificationsService.notificationsRevision >= 0
                            && (NotificationsService.hasApolloDestination(notificationCard.notificationId)||NotificationsService.hasYoutubeVideoDestination(notificationCard.notificationId)))
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        if (!notificationCard.confirmOpenIntent("destination"))
                            return;
                        if (!NotificationsService.invokeExternalDefaultAction(
                                notificationCard.notificationId)&&!NotificationsService.requestYoutubeVideoDestination(notificationCard.notificationId))
                            NotificationsService.requestApolloDestination(
                                notificationCard.notificationId);
                    }
                }

                // Show the armed state without changing the 420x150 geometry
                // or obscuring the notification's original timestamp.
                GohuText {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.rightMargin: 15
                    anchors.topMargin: 8
                    text: "CLICK AGAIN TO OPEN"
                    font.pixelSize: 10
                    color: Colors.magenta
                    visible: notificationCard.pendingOpenIntent !== ""
                    z: 5
                }

                // ===== APP ICON ================================

                Rectangle {
                    anchors {
                        left: parent.left
                        top: parent.top
                    }
                    anchors.leftMargin: 15
                    anchors.topMargin: 15
                    width: 42
                    height: 42
                    radius: 4
                    color: Colors.black
                    visible: notificationCard.website !== ""
                }

                Image {
                    id: notificationIcon
                    objectName:"notificationPopupArtwork"

                    width: 42
                    height: 42

                    anchors.left: parent.left
                    anchors.top: parent.top

                    anchors.leftMargin: 15
                    anchors.topMargin: 15

                    readonly property string nativeImageSource: notificationCard.messagePresentation&&!notificationCard.messageAvatarProvided
                        ? "" : NotificationNativeIcon.popupImage(notificationCard.website, notificationCard.image)

                    // Website artwork is local and deterministic, never the
                    // notification.image payload (which may be an attachment).
                    // Nonwebsite app notifications retain the original media.
                    property bool youtubeAvatarFailed:false
                    source: notificationCard.internalIcon||notificationCard.groupInfo?"":notificationCard.youtubeMedia?.creatorAvatarPng&&!youtubeAvatarFailed?"data:image/png;base64,"+notificationCard.youtubeMedia.creatorAvatarPng
                        : notificationCard.website !== ""
                        ? notificationsWindow.localSiteArtwork(notificationCard.websiteHost)
                        : nativeImageSource !== "" ? nativeImageSource
                        : notificationCard.messagePresentation ? ""
                        : notificationCard.appIcon !== "" ? Quickshell.iconPath(notificationCard.appIcon, true) : ""

                    property bool archiveAttempted: false
                    onStatusChanged:{if(status===Image.Ready)Qt.callLater(archiveVisibleArtwork);else if(status===Image.Error&&notificationCard.youtubeMedia?.creatorAvatarPng)youtubeAvatarFailed=true;}
                    Connections{target:notificationCard;function onYoutubeMediaJsonChanged(){notificationIcon.youtubeAvatarFailed=false;}}
                    function archiveVisibleArtwork() {
                        const ns = nativeImageSource;
                        const id = notificationCard.notificationId;
                        const runtime = Quickshell.env("XDG_RUNTIME_DIR");
                        if (archiveAttempted || !visible || status !== Image.Ready
                                || !NotificationsService.historyEnabled
                                || !NotificationsService.liveExternalNotifications[id]
                                || !/^apollo-[0-9]{10,15}-[0-9]{1,12}$/.test(id)
                                || !runtime.startsWith("/") || String(source) !== String(Qt.resolvedUrl(ns))
                                || !NotificationNativeIcon.allowedCapture(ns)) return;
                        archiveAttempted = true;
                        const token = id + "-" + Math.floor(Math.random() * 0x100000000)
                            .toString(16).padStart(8, "0");
                        const target = runtime + "/post-apollo-notification-" + token + ".png";
                        grabToImage(result => {
                            if (!result || !result.saveToFile(target)) return;
                            thumbImporter.archiveId = id;
                            thumbImporter.archiveSource = ns;
                            thumbImporter.exec(["/usr/bin/python3", "-B",
                                Quickshell.shellPath("scripts/notification_history_thumbnail.py"), token]);
                        }, Qt.size(40, 40));
                    }
                    Process {
                        id: thumbImporter
                        property string archiveId: ""
                        property string archiveSource: ""
                        stdout: StdioCollector { id: thumbnailResult }
                        onExited: code => {
                            if (code === 0)
                                NotificationsService.saveNativeImagePreview(
                                    archiveId, archiveSource, thumbnailResult.text.trim());
                        }
                    }

                    // Preserve the exact site image pixels. Some opaque
                    // favicon/image payloads became solid magenta/black tiles
                    // when passed through a separate Colorize shader.
                    fillMode: Image.PreserveAspectFit
                }

                NotificationSemanticIcon {
                    objectName:"popupSemanticIcon"
                    anchors.fill:notificationIcon;role:notificationCard.iconRole;weatherSnapshot:notificationCard.weatherSnapshot
                    visible:notificationCard.visible&&notificationCard.internalIcon
                }
                NotificationGroupAvatar {objectName:"popupGroupAvatar";anchors.fill:notificationIcon;visible:!!notificationCard.groupInfo;groupInfo:notificationCard.groupInfo}
                NetworkSatelliteIcon{
                    objectName:"popupMessageSignalFallback"
                    anchors.centerIn:notificationIcon
                    width:implicitWidth;height:implicitHeight
                    stateName:"medium"
                    coreGlyph:"✦"
                    coreOutlineStar:true
                    glyphSize:9
                    coreGlyphSize:18
                    markSpacing:1
                    slotSize:26
                    visible:!notificationCard.internalIcon&&!notificationCard.groupInfo&&notificationCard.messagePresentation&&notificationIcon.status!==Image.Ready
                }
                GohuText {
                    anchors.centerIn: notificationIcon
                    visible: !notificationCard.groupInfo&&notificationCard.website !== ""
                        && notificationIcon.status !== Image.Ready
                    text: BrowserSiteIdentity.initialsFor(notificationCard.website,
                                                          notificationCard.websiteHost)
                    font.pixelSize: 18
                    color: Colors.magenta
                }

                NotificationAttachmentStack {
                    id:popupAttachments
                    objectName:"popupAttachmentStack"
                    anchors.left:popupTextColumn.left
                    y:popupTextColumn.y+popupTitle.y+popupTitle.height+6
                    anchors.rightMargin:12
                    eventKey:notificationCard.notificationId
                    previewJson:notificationCard.attachmentPreviewJson
                    videoPng:notificationCard.youtubeMedia?.videoThumbnailPng||""
                    accentColor:notificationCard.organizationColor
                    z:4
                }

                // ===== TEXT ====================================

                Column {
                    id:popupTextColumn
                    anchors.left: notificationIcon.source.toString() !== ""||notificationCard.messagePresentation||notificationCard.internalIcon ? notificationIcon.right : parent.left

                    anchors.right: parent.right
                    anchors.top: parent.top

                    anchors.leftMargin: 15
                    anchors.rightMargin: 15
                    anchors.topMargin: 8
                    anchors.bottom: externalActionRow.visible ? externalActionRow.top : popupReplyRow.visible ? popupReplyRow.top : undefined
                    anchors.bottomMargin: externalActionRow.visible||popupReplyRow.visible ? 4 : 0
                    clip: externalActionRow.visible||popupReplyRow.visible

                    spacing: 4

                    NotificationTimeText {
                        objectName:"popupNotificationTimestamp";width: parent.width;use24Hour:notificationsWindow.weatherUse24Hour

                        rawText: notificationsWindow.eventTimestamp(notificationCard.createdAt, notificationCard.updatedAt)
                        color: Colors.cyan
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width

                        text: notificationCard.website !== ""
                            ? notificationCard.source + " // " + notificationCard.website
                            : NotificationNativeIcon.displaySource(notificationCard.source)!==notificationCard.source
                            ? NotificationNativeIcon.displaySource(notificationCard.source)
                            : notificationCard.sourceId !== ""
                            ? notificationCard.source + "  [" + notificationCard.sourceId + "]"
                            : notificationCard.source
                        textFormat: Text.PlainText

                        color: Colors.cyan

                        font.pixelSize: 13

                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width

                        id:popupTitle
                        objectName:"notificationPopupTitle"
                        text: GroupMedia.titleFor(notificationCard.groupInfo,YouTubeMedia.titleFor(notificationCard.youtubeMediaJson,notificationCard.websiteHost,notificationCard.title))
                        textFormat: Text.PlainText

                        color: Colors.orange

                        font.pixelSize: 18

                        wrapMode: Text.Wrap
                    }

                    Loader {
                        id:popupWeather;objectName:"popupWeatherDeck";active:!!notificationCard.weatherSnapshot
                        visible:active;width:parent.width
                        sourceComponent:WeatherNotificationDeck{snapshot:notificationCard.weatherSnapshot;compact:true;use24Hour:notificationsWindow.weatherUse24Hour}
                    }

                    Loader {
                        id:popupSystem;objectName:"popupSystemDeck";active:!!notificationCard.systemSnapshot
                        visible:active;width:parent.width
                        sourceComponent:SystemNotificationDeck{snapshot:notificationCard.systemSnapshot;compact:true;use24Hour:notificationsWindow.weatherUse24Hour}
                    }

                    Text {
                        x:popupAttachments.visible?popupAttachments.width+8:0
                        width:parent.width-x

                        objectName:"popupNotificationMessage"
                        text: notificationCard.message
                        visible:!notificationCard.photoOnly&&!popupWeather.active&&!popupSystem.active
                        textFormat: Text.PlainText

                        color: Colors.white

                        font.pixelSize: 14

                        wrapMode: Text.Wrap

                        maximumLineCount: externalActionRow.visible ? 2 : 3

                        elide: Text.ElideRight
                    }

                    Text {
                        x:popupAttachments.visible?popupAttachments.width+8:0
                        width:parent.width-x

                        visible: !externalActionRow.visible&&!notificationCard.photoOnly
                        text: "CATEGORY: " + notificationCard.category + "    SEVERITY: " + notificationCard.severity

                        color: Colors.cyan

                        font.pixelSize: 10
                    }
                }

                Row {
                    id:popupReplyRow;objectName:"notificationPopupInlineReply"
                    anchors{left:parent.left;right:parent.right;bottom:parent.bottom;leftMargin:13;rightMargin:13;bottomMargin:7}
                    height:28;spacing:4;z:6
                    visible:!!notificationCard.replyCapability||notificationCard.inlineReplyReceipt!==""||notificationCard.replyUnavailable!==""
                    Rectangle{
                        visible:!!notificationCard.replyCapability
                        width:Math.max(0,popupReplyRow.width-56-32-8);height:28
                        color:Colors.black;border.color:Colors.cyan;border.width:1
                        TextInput{
                            id:popupReplyField;objectName:"notificationPopupReplyField"
                            anchors.fill:parent;anchors.margins:5
                            enabled:notificationCard.replyEditing
                            color:Colors.white;maximumLength:4096;selectByMouse:true;clip:true;font.pixelSize:12
                            Accessible.name:"Reply text"
                            Keys.onEscapePressed:notificationCard.endPopupReply()
                        }
                        GohuText{anchors.fill:popupReplyField;color:Colors.cyan;font.pixelSize:10;visible:!popupReplyField.text&&!popupReplyField.activeFocus;text:notificationCard.replyCapability?.placeholder||"TYPE A REPLY";elide:Text.ElideRight}
                        MouseArea{
                            anchors.fill:parent;visible:!notificationCard.replyEditing
                            cursorShape:Qt.IBeamCursor
                            onClicked:notificationCard.beginPopupReply()
                        }
                    }
                    ActionButton{
                        id:popupReplySend;objectName:"notificationPopupReplySend"
                        width:56;height:28;label:"SEND";labelPixelSize:9
                        visible:!!notificationCard.replyCapability
                        available:notificationCard.replyEditing&&popupReplyField.text.trim()!==""
                        acceptedButtons:Qt.LeftButton
                        onTriggered:{
                            const draft=popupReplyField.text,epoch=notificationCard.replyEpoch;
                            NotificationsService.dispatchInlineReply(notificationCard.notificationId,epoch,draft);
                            notificationCard.endPopupReply();
                        }
                    }
                    ActionButton{
                        objectName:"notificationPopupReplyCancel";width:32;height:28;label:"X";accentColor:Colors.red
                        visible:!!notificationCard.replyCapability;available:notificationCard.replyEditing
                        acceptedButtons:Qt.LeftButton;Accessible.name:"Cancel reply"
                        onTriggered:notificationCard.endPopupReply()
                    }
                    GohuText{
                        objectName:"notificationPopupReplyStatus";width:parent.width;height:28
                        visible:!notificationCard.replyCapability&&(notificationCard.inlineReplyReceipt!==""||notificationCard.replyUnavailable!=="")
                        color:Colors.cyan;font.pixelSize:10;elide:Text.ElideRight;verticalAlignment:Text.AlignVCenter
                        text:notificationCard.inlineReplyReceipt==="handed-to-source"?"REPLY HANDED TO SOURCE":notificationCard.inlineReplyReceipt==="outcome-unknown"?"REPLY OUTCOME UNKNOWN • NO RETRY":notificationCard.replyUnavailable
                    }
                }

                // Native sender actions or current Clock alarm controls.
                // Never reconstruct callable actions from saved history.
                Row {
                    id: externalActionRow
                    anchors {
                        bottom: parent.bottom
                        right: parent.right
                    }
                    anchors.bottomMargin: 9+(popupReplyRow.visible?34:0)
                    anchors.rightMargin: 13
                    spacing: 6
                    visible: notificationCard.popupActions.length > 0
                    z: 3

                    Repeater {
                        model: notificationCard.popupActions
                        delegate: Rectangle {
                            id: nativeActionButton
                            objectName:"notificationNativeActionButton"
                            required property var modelData
                            readonly property bool explicitOpen:
                                PopupInteraction.isExplicitOpenLabel(modelData.label)
                            readonly property bool isClockStop:
                                notificationCard.clockAlarmActions.length > 0
                                && modelData.identifier === "stop"
                            readonly property bool isClockSnooze:
                                notificationCard.clockAlarmActions.length > 0
                                && modelData.identifier === "snooze"
                            readonly property color actionAccent:
                                isClockStop ? Colors.red
                                : isClockSnooze ? Colors.yellow : Colors.cyan

                            width: Math.min(106, Math.max(60, nativeActionLabel.implicitWidth + 16))
                            height: 25
                            radius: 2
                            color: nativeActionMouse.containsMouse ? nativeActionButton.actionAccent : Colors.black
                            border.width: 1
                            border.color: nativeActionButton.actionAccent

                            GohuText {
                                id: nativeActionLabel
                                anchors.fill: parent
                                anchors.margins: 3
                                text: nativeActionButton.modelData.label
                                color: nativeActionMouse.containsMouse ? Colors.black
                                    : nativeActionButton.actionAccent
                                font.pixelSize: 10
                                elide: Text.ElideRight
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }

                            MouseArea {
                                id: nativeActionMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onDoubleClicked: mouse => {
                                    // Qt suppresses the second onClicked only
                                    // when this double-click stays accepted.
                                    mouse.accepted = nativeActionButton.explicitOpen;
                                }
                                onClicked: {
                                    const identifier = String(nativeActionButton.modelData.identifier || "");
                                    const label = String(nativeActionButton.modelData.label || "");
                                    if (notificationCard.diagnosticReference) {
                                        const exact = notificationCard.exactActiveDiagnostic();
                                        if (!exact) return;
                                        if (identifier === "copy-diag" && exact.report.text.length > 0) {
                                            notificationCard.clearOpenIntent();
                                            diagnosticClipboard.text = exact.report.text;
                                            diagnosticClipboard.selectAll();
                                            diagnosticClipboard.copy();
                                            diagnosticClipboard.deselect();
                                            diagnosticClipboard.text = "";
                                            notificationCard.copiedReportId = exact.report.id;
                                        } else if (identifier === "open-diag"
                                                && notificationCard.allowPopupButtonOpen(
                                                    "destination", nativeActionButton.explicitOpen)) {
                                            NotificationsService.requestApolloDestination(notificationCard.notificationId);
                                        }
                                        return;
                                    }
                                    if (notificationCard.clockAlarmActions.length > 0) {
                                        // Direct one-click action on the exact
                                        // live occurrence, never an old alert.
                                        notificationCard.clearOpenIntent();
                                        ClockAlarmNotificationActions.dispatch(
                                            notificationCard.notificationId, identifier);
                                        return;
                                    }
                                    if (PopupInteraction.opensDestination(identifier, label)) {
                                        const intent = identifier === "default"
                                            ? "destination" : "native:" + identifier;
                                        if (!notificationCard.allowPopupButtonOpen(intent, nativeActionButton.explicitOpen))
                                            return;
                                    } else {
                                        notificationCard.clearOpenIntent();
                                    }
                                    NotificationsService.invokeExternalAction(
                                        notificationCard.notificationId, identifier
                                    );
                                }
                            }
                        }
                    }
                }

                // Always-on right-click dismissal over the entire card,
                // including native action buttons. Left-click events pass to
                // the existing button/default handlers below.
                MouseArea {
                    anchors.fill: parent
                    z: 20
                    acceptedButtons: Qt.RightButton
                    onClicked: {
                        notificationCard.clearOpenIntent();
                        NotificationsService.dismissPopup(notificationCard.notificationId);
                    }
                }

            }
        }
    }
}
