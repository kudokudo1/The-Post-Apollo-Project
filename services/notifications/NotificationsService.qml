pragma Singleton

import QtQuick
import "NotificationSemanticIconPolicy.js" as SemanticIcon
import "NotificationRollingPolicy.js" as RollingPolicy
import "GitHubFeedPolicy.js" as GitHubFeed
import "YouTubeNotificationMedia.js" as YouTubeMedia
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "." as NotificationsBackend
import "BrowserSiteIdentity.js" as BrowserSiteIdentity
import "../camera/ZoomIdentityPolicy.js" as ZoomIdentity
import "NotificationNativeIcon.js" as NativeIcon
import "NotificationGroupMedia.js" as GroupMedia
import "NotificationAttachmentPreview.js" as AttachmentPreview
import "ApolloNotificationRoute.js" as ApolloNotificationRoute
import "EmailNotificationActions.js" as EmailNotificationActions
import "NotificationScopePolicy.js" as NotificationScopePolicy
import "StartupNotificationPolicy.js" as StartupPolicy
import "NotificationRetentionPolicy.js" as RetentionPolicy
import "mail/ProtonNativeDeliveryAudit.js" as ProtonNativeDeliveryAudit

Singleton {
    id: root

    property ListModel notifications: ListModel {}
    property ListModel activeNotifications: ListModel {}
    // Delivered by shell.qml to the single, already-mounted widget instance.
    // This signal carries allowlisted view coordinates, never code/commands.
    signal apolloNavigationRequested(var destination)
    // Native notification/action objects must NEVER enter a ListModel or the
    // persistent JSON history. They exist only while the sender is live.
    property var liveExternalNotifications: ({})
    property int externalActionsRevision: 0
    property int nativeReplyEpoch: 0
    property var rollingDismissedIds:[]
    // Optional, metadata-presence-only feasibility check. Off by default;
    // never serialized, never an authenticated mailbox binding.
    readonly property bool protonNativeAuditEnabled:
        String(Quickshell.env("POST_APOLLO_PROTON_DELIVERY_AUDIT") || "") === "1"
    property int protonNativeAuditSamples: 0
    // One-shot startup history copy measurement; off by default and never
    // reports stored message content, IDs, source names, or raw file text.
    readonly property bool arrayCopyProbeEnabled:
        String(Quickshell.env("POST_APOLLO_ARRAY_COPY_PROBE") || "").trim() === "1"
    property double protonNativeAuditLastMs: 0
    property ListModel sourcePolicies: ListModel {}
    // New deliveries are held only while the policy file loads. Historical
    // records are still stored and the native popup service stays mounted.
    property var pendingPolicyDeliveryIds: []
    // While policy storage loads, keep a small memory-only intake queue.
    // Unlike DND, BLOCK must decide BEFORE any entry touches history.
    property var pendingPolicyIntakeEntries: []
    // Independent from DND/snooze: starring a source never suppresses it.
    property ListModel favoriteSources: ListModel {}

    property int normalTimeoutMs: 5000
    property int extendedTimeoutMs: 10000
    property int startupPopupSeconds: 60
    readonly property int startupPopupMinimumSeconds: StartupPolicy.minimumSeconds()
    readonly property int startupPopupMaximumSeconds: StartupPolicy.maximumSeconds()
    // Existing daily producers remain enabled for old/absent settings.
    // Explicit user edits persist with the notification policy owner.
    property bool weatherReportAuto:true
    property bool solarReportAuto:true
    property bool systemReportAuto:true
    property bool githubFeedEnabled:false
    property var githubFeedReceipt:GitHubFeed.receipt(null)
    function acceptGitHubFeed(result){
        if(!githubFeedEnabled||!historyReady||!policyReady||["parse-error","load-error"].includes(policyStatus))return false
        const accepted=GitHubFeed.accept(githubFeedReceipt,result,Date.now())
        if(!accepted)return false
        // Advance the durable observed revision even when a local Block
        // policy suppresses it or a user has removed its history card.
        for(const event of accepted.events)
            if(indexOfNotification(notifications,event.id)<0)appendNotification(event)
        githubFeedReceipt=accepted.receipt;policyRevision++;schedulePolicySave();return true
    }
    function reserveGitHubFeedPoll(){
        if(!githubFeedEnabled||!policyReady)return false
        const r=GitHubFeed.receipt(githubFeedReceipt)
        r.nextAt=Math.max(r.nextAt,Date.now()+60000)
        githubFeedReceipt=r;policyRevision++;schedulePolicySave();return true
    }
    function setGitHubFeed(value){
        if(!policyReady||["parse-error","load-error"].includes(policyStatus)||typeof value!=="boolean")return false
        if(githubFeedEnabled===value)return true
        if(!value)githubFeedReceipt=GitHubFeed.receipt(Object.assign({},githubFeedReceipt,{account:"",modified:"",nextAt:Math.max(githubFeedReceipt.nextAt,Date.now()+60000)}))
        githubFeedEnabled=value;policyRevision++;schedulePolicySave();return true
    }
    function setReportAutomatic(kind,value){
        if(!policyReady||["parse-error","load-error"].includes(policyStatus)||typeof value!=="boolean")return false;
        if(kind==="weather"){if(weatherReportAuto===value)return true;weatherReportAuto=value;}
        else if(kind==="solar"){if(solarReportAuto===value)return true;solarReportAuto=value;}
        else if(kind==="github")return setGitHubFeed(value);
        else if(kind==="system"){if(systemReportAuto===value)return true;systemReportAuto=value;}
        else return false;
        policyRevision++;schedulePolicySave();return true;
    }
    function setStartupPopupSeconds(value) {
        if(!policyReady||["parse-error","load-error"].includes(policyStatus)||StartupPolicy.timeout(value)!==value)return false;
        if(startupPopupSeconds===value)return true;startupPopupSeconds=value;policyRevision++;schedulePolicySave();return true;
    }
    // Only the actually displayed transient popup can hold expiration.
    // Its deadline is runtime-only, never part of saved notification history.
    property var popupExpirationHold:null
    readonly property double popupHeldDeadline:Number.MAX_SAFE_INTEGER
    // Native reply focus may suspend only an admitted, unexpired sender
    // callback, cumulatively at most two minutes; the popup's visual timeout
    // remains independent. These two holders transfer the one native budget.
    property var replyFocusHold:null
    readonly property int maxReplyFocusHoldMs:120000
    // Native reply callbacks have a bounded live lease independent of popup visibility.
    readonly property int nativeReplyHistoryLeaseMs:900000
    readonly property int maxRetainedNativeReplies:32
    function beginReplyFocusHold(eventId,epoch){
        const id=String(eventId||""),cap=inlineReplyCapability(id);
        if(!cap||cap.epoch!==epoch)return false;
        if(replyFocusHold?.id===id&&replyFocusHold.epoch===epoch)return true;
        if(replyFocusHold)endReplyFocusHold(replyFocusHold.id,replyFocusHold.epoch);
        const live=liveExternalNotifications[id],now=Date.now();
        const budget=Math.min(maxReplyFocusHoldMs,Number(live.replyFocusBudgetMs??maxReplyFocusHoldMs));
        if(budget<=0)return false;
        const popupOwns=popupExpirationHold?.id===id&&popupExpirationHold.nativeRemaining>0;
        const remaining=popupOwns?popupExpirationHold.nativeRemaining:Number(live.expiresAt)-now;
        if(remaining<=0||remaining>=popupHeldDeadline-now)return false;
        if(popupOwns)popupExpirationHold=Object.assign({},popupExpirationHold,{nativeRemaining:0});
        replyFocusHold={id:id,epoch:epoch,remaining:remaining,started:now,budget:budget};
        const next=Object.assign({},liveExternalNotifications);
        next[id]=Object.assign({},live,{expiresAt:popupHeldDeadline});liveExternalNotifications=next;
        return true;
    }
    function endReplyFocusHold(eventId,epoch){
        const hold=replyFocusHold;
        if(!hold||hold.id!==String(eventId||"")||hold.epoch!==epoch)return false;
        replyFocusHold=null;
        const now=Date.now(),live=liveExternalNotifications[hold.id];
        if(!live||live.replyEpoch!==hold.epoch||live.expiresAt!==popupHeldDeadline)return false;
        const popupOwns=popupExpirationHold?.id===hold.id;
        if(popupOwns)popupExpirationHold=Object.assign({},popupExpirationHold,{nativeRemaining:hold.remaining});
        const next=Object.assign({},liveExternalNotifications);
        next[hold.id]=Object.assign({},live,{expiresAt:popupOwns?popupHeldDeadline:now+hold.remaining,
            replyFocusBudgetMs:Math.max(0,hold.budget-(now-hold.started))});
        liveExternalNotifications=next;return true;
    }
    function syncReplyFocusHold(){
        const hold=replyFocusHold;
        if(!hold)return;
        const live=liveExternalNotifications[hold.id];
        if(!live||live.replyEpoch!==hold.epoch){replyFocusHold=null;return;}
        if(live.replyDisabled||indexOfNotification(notifications,hold.id)<0||Date.now()-hold.started>=hold.budget)
            endReplyFocusHold(hold.id,hold.epoch);
    }
    function topPopupId(){
        return activeNotifications.count?String(activeNotifications.get(activeNotifications.count-1).id||""):"";
    }
    function pausePopupExpiration(eventId){
        const id=String(eventId||"");
        if(!id||id!==topPopupId())return false;
        if(popupExpirationHold?.id===id)return true;
        if(popupExpirationHold)resumePopupExpiration(popupExpirationHold.id);
        const i=indexOfNotification(activeNotifications,id),now=Date.now();
        if(i<0)return false;
        const remaining=Number(activeNotifications.get(i).expiresAt||0)-now;
        if(remaining<=0)return false;
        const live=liveExternalNotifications[id];
        const nativeRemaining=live&&replyFocusHold?.id!==id?Math.max(0,Number(live.expiresAt||0)-now):0;
        popupExpirationHold={id:id,remaining:remaining,nativeRemaining:nativeRemaining};
        activeNotifications.setProperty(i,"expiresAt",popupHeldDeadline);
        if(live&&nativeRemaining>0){
            const next=Object.assign({},liveExternalNotifications);
            next[id]=Object.assign({},live,{expiresAt:popupHeldDeadline});
            liveExternalNotifications=next;
        }
        return true;
    }
    function resumePopupExpiration(eventId){
        const hold=popupExpirationHold;
        if(!hold||hold.id!==String(eventId||""))return false;
        popupExpirationHold=null;
        const now=Date.now(),i=indexOfNotification(activeNotifications,hold.id);
        if(i>=0&&Number(activeNotifications.get(i).expiresAt)===popupHeldDeadline)
            activeNotifications.setProperty(i,"expiresAt",now+hold.remaining);
        const live=liveExternalNotifications[hold.id];
        if(live&&hold.nativeRemaining>0&&Number(live.expiresAt)===popupHeldDeadline){
            const next=Object.assign({},liveExternalNotifications);
            next[hold.id]=Object.assign({},live,{expiresAt:now+hold.nativeRemaining});
            liveExternalNotifications=next;
        }
        return true;
    }
    function syncPopupExpirationHold(){
        const hold=popupExpirationHold;
        if(!hold)return;
        if(hold.id!==topPopupId()){resumePopupExpiration(hold.id);return;}
        const i=indexOfNotification(activeNotifications,hold.id);
        if(i<0){resumePopupExpiration(hold.id);return;}
        // Existing same-ID updates reset the ordinary deadline. Freeze
        // that fresh remaining budget rather than allowing it to expire.
        const expiry=Number(activeNotifications.get(i).expiresAt||0);
        if(expiry!==popupHeldDeadline){
            const remaining=expiry-Date.now();
            if(remaining<=0){resumePopupExpiration(hold.id);return;}
            popupExpirationHold={id:hold.id,remaining:remaining,nativeRemaining:hold.nativeRemaining};
            activeNotifications.setProperty(i,"expiresAt",popupHeldDeadline);
        }
    }
    Connections{
        target:root.activeNotifications
        function onCountChanged(){root.syncPopupExpirationHold();}
    }

    property int notificationSerial: 0

    property int historyVersion: 1
    property bool historyReady: false
    property bool historyEnabled: true
    property string historyStatus: "loading"
    // Capacity receipt follows the actual FileView acknowledgement; an
    // in-memory Apply is not yet a durable saved identity.
    property int historyCapacityPersisted: -1
    property int historyCapacityWriting: -1

    // Bound persistent history so rendering/search/filter cost cannot
    // grow forever over the lifetime of the desktop session.
    // Durable retention preference. Default preserves the accepted 300-item
    // behavior; deliberate user changes may retain up to 5,000 records.
    property int maxHistoryEntries: 300
    readonly property int maxHistoryImagePreviews: 128
    readonly property int maxHistoryAttachmentPreviewChars: 2097152
    property bool historyCapacityLocked: false
    property int notificationsRevision: 0

    // Time retention is separate from the count cap. The default and every
    // legacy policy are OFF / NEVER. Changing duration or enabling only
    // admits newly created/revised history; existing history needs review.
    property var historyRetention: RetentionPolicy.policy(null)
    readonly property bool historyRetentionActive: RetentionPolicy.active(historyRetention)
    property double historyRetentionLastCheck: 0
    property bool historyRetentionClockHold: false
    property var historyRetentionReview: null
    property var historyRetentionWrite: null
    property bool historyRetentionSaveDeferred: false
    property bool historyRetentionClearDeferred: false
    readonly property bool historyRetentionReady: policyReady&&historyReady&&historyEnabled
        && ["ready","saved"].includes(policyStatus)&&!policySaveTimer.running&&["ready","saved"].includes(historyStatus)
        && (!historyRetention.keepFavorites||(favoritesReady&&["ready","saved"].includes(favoritesStatus)))
    function setHistoryRetention(days,enabled,keepFavorites) {
        if(!policyReady||["parse-error","load-error","save-error"].includes(policyStatus)
                ||RetentionPolicy.days(days)!==days||typeof enabled!=="boolean"||typeof keepFavorites!=="boolean")return false;
        const current=historyRetention;
        if(current.days===days&&current.enabled===enabled&&current.keepFavorites===keepFavorites&&!historyRetentionClockHold)return true;
        const now=Date.now();
        historyRetention=RetentionPolicy.policy({days:days,enabled:enabled,keepFavorites:keepFavorites,since:now});
        historyRetentionLastCheck=now;historyRetentionClockHold=false;historyRetentionReview=null;
        policyRevision++;schedulePolicySave();return true;
    }
    function retentionCandidates(policy,now,includeExisting) {
        const result=[];
        const activeIds=new Set();
        for(let i=0;i<activeNotifications.count;i++)activeIds.add(String(activeNotifications.get(i).id));
        for(let i=0;i<notifications.count;i++){
            const entry=notifications.get(i),id=String(entry.id);
            const held=activeIds.has(id)||Object.prototype.hasOwnProperty.call(liveExternalNotifications,id);
            if(RetentionPolicy.eligible(entry,policy,now,held,policy.keepFavorites&&isFavoriteForNotification(entry),includeExisting))
                result.push({id:id,stamp:RetentionPolicy.ageStamp(entry),revision:Number(entry.eventRevision||0)});
        }
        return result;
    }
    function cancelExistingRetentionReview(){historyRetentionReview=null;}
    function previewExistingRetention() {
        if(!historyRetentionReady||!historyRetentionActive||historyRetentionClockHold||historyRetentionWrite)return false;
        const now=Date.now(),rows=retentionCandidates(historyRetention,now,true);
        historyRetentionReview={policy:JSON.stringify(historyRetention),rows:rows,at:now};return true;
    }
    function applyExistingRetention() {
        const review=historyRetentionReview,now=Date.now();
        if(!review||!historyRetentionReady||historyRetentionClockHold||historyRetentionWrite)return false;
        if(now<review.at||now-review.at>60000||review.policy!==JSON.stringify(historyRetention)){
            historyRetentionReview=null;return false;
        }
        const rows=retentionCandidates(historyRetention,now,true);
        if(JSON.stringify(rows)!==JSON.stringify(review.rows)){
            historyRetentionReview={policy:JSON.stringify(historyRetention),rows:rows,at:now};return false;
        }
        historyRetention=RetentionPolicy.policy(Object.assign({},historyRetention,{since:1}));
        historyRetentionReview=null;policyRevision++;schedulePolicySave();return true;
    }
    function checkHistoryRetention(now=Date.now()) {
        if(!historyRetentionActive||historyRetentionClockHold)return false;
        if(RetentionPolicy.clockDiscontinuity(historyRetentionLastCheck,now)){
            historyRetentionClockHold=true;historyRetentionReview=null;return false;
        }
        historyRetentionLastCheck=now;
        if(!historyRetentionReady||historyRetentionWrite||historySaveTimer.running)return false;
        const rows=retentionCandidates(historyRetention,now,false);
        if(!rows.length)return false;
        // Write the exact filtered snapshot through the existing atomic
        // history writer first. A failed write leaves the model untouched.
        const ids=new Set(rows.map(x=>x.id)),rolling=[];
        for(let i=0;i<notifications.count;i++){
            const entry=notifications.get(i);
            if(ids.has(String(entry.id))&&RollingPolicy.weatherTopic(entry))rolling.push(String(entry.id));
        }
        historyRetentionWrite={rows:rows,policy:JSON.stringify(historyRetention),rolling:rolling};
        historyStatus="saving";historyCapacityWriting=maxHistoryEntries;
        const document=historyDocument();
        document.notifications=document.notifications.filter(entry=>!ids.has(String(entry.id)));
        document.rollingDismissedIds=RollingPolicy.tombstones(rollingDismissedIds.concat(rolling));
        historyFile.setText(JSON.stringify(document)+"\n");
        return true;
    }
    function finishHistoryRetention(ok) {
        const receipt=historyRetentionWrite;if(!receipt)return;
        historyRetentionWrite=null;
        let needsSave=historyRetentionSaveDeferred;
        historyRetentionSaveDeferred=false;
        if(ok){
            const current=new Map(retentionCandidates(historyRetention,Date.now(),false).map(x=>[x.id,x]));
            const exactPolicy=receipt.policy===JSON.stringify(historyRetention)&&!historyRetentionClockHold
                && (!historyRetention.keepFavorites||(favoritesReady&&["ready","saved"].includes(favoritesStatus)));
            const eligible=new Set(receipt.rows.filter(row=>exactPolicy&&JSON.stringify(current.get(row.id))===JSON.stringify(row)).map(row=>row.id));
            for(let i=notifications.count-1;i>=0;i--){
                const entry=notifications.get(i);
                if(eligible.has(String(entry.id))){rememberRollingDismissal(entry);notifications.remove(i);}
            }
            if(eligible.size)markNotificationsChanged();
            needsSave=needsSave||eligible.size!==receipt.rows.length;
        }
        if(historyRetentionClearDeferred){historyRetentionClearDeferred=false;clearHistory();return;}
        if(needsSave)scheduleHistorySave();
    }
    Timer {
        interval:60000;repeat:true;running:root.historyRetentionActive&&!root.historyRetentionClockHold
        onRunningChanged: if(running)root.historyRetentionLastCheck=Date.now()
        onTriggered: root.checkHistoryRetention()
    }

    // Persistent source-wide notification policy.
    property int policyVersion: 1
    property bool policyReady: false
    property string policyStatus: "loading"
    property int policyRevision: 0
    property int defaultSnoozeDurationMs: 24 * 60 * 60 * 1000

    // Control Bay viewport preference, independent of notification history,
    // Favorites and DND/ZZ policy files. Locked means no slider edits;
    // it never disables scrolling itself.
    property real scrollSpeedMultiplier: 1.0
    property bool scrollSpeedLocked: false
    property bool scrollSettingsReady: false

    property int favoriteVersion: 1
    property bool favoritesReady: false
    property string favoritesStatus: "loading"
    property int favoritesRevision: 0

    function markNotificationsChanged() {
        notificationsRevision += 1;
    }

    function sourceKey(sourceId, source) {
        const sourceIdText = String(sourceId || "").trim().toLowerCase();
        const sourceText = String(source || "").trim().toLowerCase();

        if (sourceIdText !== "")
            return sourceIdText;

        if (sourceText !== "")
            return sourceText;

        return "unknown";
    }

    // Optional child of the existing app/source policy key. Stable hostname
    // identity comes from the browser origin metadata, never message mentions.
    // Encode the parent so arbitrary app IDs cannot collide with child keys.
    function websiteKey(sourceId, source, websiteHost) {
        const host = BrowserSiteIdentity.hostnameFor(websiteHost);
        if (host === "")
            return "";
        const site = host === "youtu.be" || host === "youtube.com"
            || host.endsWith(".youtube.com") ? "youtube.com"
            : host.startsWith("www.") ? host.substring(4) : host;
        // Match the lowercase persistence contract for URL-escaped app IDs.
        return "website:" + encodeURIComponent(sourceKey(sourceId, source)).toLowerCase() + "::" + site;
    }

    // Favorites are source-wide, just like the card star, but are persisted
    // separately from suppression policies and notification history.
    function favoriteIndex(appKey) {
        const key = String(appKey || "").trim().toLowerCase();
        if (key === "")
            return -1;
        for (let i = 0; i < favoriteSources.count; i++) {
            if (String(favoriteSources.get(i).appKey || "") === key)
                return i;
        }
        return -1;
    }

    function isFavorite(appKey) {
        return favoriteIndex(appKey) !== -1;
    }

    function scopeOptionsFor(entry) {
        const e = entry || {};
        return NotificationScopePolicy.scopeOptionsFor(
            e, sourceKey(e.sourceId, e.source),
            websiteKey(e.sourceId, e.source, e.websiteHost));
    }

    function isFavoriteForNotification(entry) {
        const options = scopeOptionsFor(entry);
        for (let i = 0; i < options.length; i++) {
            if (isFavorite(options[i].key))
                return true;
        }
        return false;
    }

    function setFavorite(appKey, sourceId, source, enabled) {
        // Never make a preference change which an in-flight file load might
        // overwrite, or overwrite a malformed favorites file on accident.
        if (!favoritesReady || favoritesStatus === "parse-error"
                || favoritesStatus === "load-error")
            return false;
        const key = String(appKey || sourceKey(sourceId, source)).trim().toLowerCase();
        if (key === "")
            return;
        const index = favoriteIndex(key);
        if (enabled === true) {
            if (index === -1) {
                favoriteSources.append({
                    "appKey": key,
                    "source": String(source || ""),
                    "sourceId": String(sourceId || "")
                });
            } else {
                // Preserve useful names for the Manager even when a newer
                // notification updates an app's displayed identity.
                const existing = favoriteSources.get(index);
                const name = String(source || "");
                const desktop = String(sourceId || "");
                if (name === "" && desktop === "")
                    return;
                if (name !== "" && name !== String(existing.source || ""))
                    favoriteSources.setProperty(index, "source", name);
                if (desktop !== "" && desktop !== String(existing.sourceId || ""))
                    favoriteSources.setProperty(index, "sourceId", desktop);
                // No model change needed if identity is unchanged.
            }
        } else {
            if (index === -1)
                return;
            favoriteSources.remove(index);
        }
        favoritesRevision += 1;
        scheduleFavoritesSave();
    }

    function toggleFavorite(appKey, sourceId, source) {
        setFavorite(appKey, sourceId, source, !isFavorite(appKey));
    }

    function policyIndex(appKey) {
        const key = String(appKey || "").trim().toLowerCase();

        for (let i = 0; i < sourcePolicies.count; i++) {
            if (String(sourcePolicies.get(i).appKey || "") === key)
                return i;
        }

        return -1;
    }

    function policyFor(appKey) {
        const index = policyIndex(appKey);

        if (index === -1) {
            return {
                "appKey": String(appKey || ""),
                "source": "",
                "sourceId": "",
                "dnd": false,
                "snoozeUntil": 0,
                "blocked": false
            };
        }

        const policy = sourcePolicies.get(index);

        return {
            "appKey": String(policy.appKey || ""),
            "source": String(policy.source || ""),
            "sourceId": String(policy.sourceId || ""),
            "dnd": policy.dnd === true,
            "snoozeUntil": Number(policy.snoozeUntil || 0),
            "blocked": policy.blocked === true
        };
    }

    function isBlocked(appKey) {
        return policyFor(appKey).blocked === true;
    }

    // BLOCK is stronger than DND/ZZ: no new history entry or popup.
    // Evaluate APP, WEBSITE, and every structured/exact scope in one place.
    function shouldBlockNotification(entry) {
        const options = scopeOptionsFor(entry);
        for (let i = 0; i < options.length; i++) {
            if (isBlocked(options[i].key))
                return true;
        }
        return false;
    }

    function inheritedBlockOwnerKey(entry, selectedKey) {
        const options = scopeOptionsFor(entry);
        const key = String(selectedKey || "");
        const selected = options.find(function(option) { return option.key === key; });
        if (!selected || selected.kind === "app" || isBlocked(key))
            return "";
        const parents = selected.kind === "channel"
                ? ["server", "sender", "account", "app"]
            : selected.kind === "sender"
                ? ["group", "thread", "conversation", "channel", "server", "account", "app"]
            : selected.kind === "group" || selected.kind === "thread"
                || selected.kind === "conversation"
                ? ["sender", "account", "app"]
            : selected.kind === "server" || selected.kind === "account"
                ? ["account", "app"]
            : selected.kind === "resourceEvent" ? ["resource", "event", "app"]
            : selected.kind === "resource" ? ["event", "app"]
            : selected.kind === "event" ? ["resource", "app"]
            : selected.kind === "title"
                ? ["group", "thread", "conversation", "channel",
                   "server", "sender", "account", "resourceEvent",
                   "resource", "event", "website", "app"]
            : ["app"];
        for (let k = 0; k < parents.length; k++) {
            for (let i = 0; i < options.length; i++) {
                if (options[i].kind === parents[k] && isBlocked(options[i].key))
                    return options[i].key;
            }
        }
        return "";
    }

    function isDnd(appKey) {
        return policyFor(appKey).dnd === true;
    }

    function isSnoozed(appKey) {
        return Number(policyFor(appKey).snoozeUntil || 0) > Date.now();
    }

    // Card indicators must include overlapping resource/event rules, not
    // only APP-wide state. These are read-only policy projections.
    function isDndForNotification(entry) {
        const options = scopeOptionsFor(entry);
        for (let i = 0; i < options.length; i++) {
            if (isDnd(options[i].key))
                return true;
        }
        return false;
    }

    function isSnoozedForNotification(entry) {
        const options = scopeOptionsFor(entry);
        for (let i = 0; i < options.length; i++) {
            if (isSnoozed(options[i].key))
                return true;
        }
        return false;
    }

    function shouldSuppress(sourceId, source, websiteHost) {
        const parent = policyFor(sourceKey(sourceId, source));
        if (parent.dnd === true || Number(parent.snoozeUntil || 0) > Date.now())
            return true; // Existing app-wide policies always affect child sites.
        const childKey = websiteKey(sourceId, source, websiteHost);
        if (childKey === "")
            return false;
        const child = policyFor(childKey);
        return child.dnd === true || Number(child.snoozeUntil || 0) > Date.now();
    }

    function shouldSuppressScoped(entry) {
        const options = scopeOptionsFor(entry);
        const now = Date.now();
        for (let i = 0; i < options.length; i++) {
            const p = policyFor(options[i].key);
            if (p.dnd === true || Number(p.snoozeUntil || 0) > now)
                return true;
        }
        return false;
    }

    // A source-wide, website, or server rule can cause a child to appear
    // muted. Return the *actual blocking parent's* key so card buttons can
    // route the operator to that existing rule before changing anything.
    // Never silently clear an APP rule from a TITLE, DM, or CHANNEL card.
    function inheritedPolicyOwnerKey(entry, selectedKey) {
        const options = scopeOptionsFor(entry);
        const key = String(selectedKey || "");
        const selected = options.find(function(option) { return option.key === key; });
        if (!selected || selected.kind === "app"
                || isDnd(key) || isSnoozed(key))
            return "";
        const parents = selected.kind === "channel"
                ? ["server", "sender", "account", "app"]
            : selected.kind === "sender"
                ? ["group", "thread", "conversation", "channel", "server", "account", "app"]
            : selected.kind === "group" || selected.kind === "thread"
                || selected.kind === "conversation"
                ? ["sender", "account", "app"]
            : selected.kind === "server" || selected.kind === "account"
                ? ["account", "app"]
            : selected.kind === "resourceEvent" ? ["resource", "event", "app"]
            : selected.kind === "resource" ? ["event", "app"]
            : selected.kind === "event" ? ["resource", "app"]
            : selected.kind === "title"
                ? ["group", "thread", "conversation", "channel",
                   "server", "sender", "account", "resourceEvent",
                   "resource", "event", "website", "app"]
            : ["app"];
        const now = Date.now();
        for (let k = 0; k < parents.length; k++) {
            for (let i = 0; i < options.length; i++) {
                if (options[i].kind !== parents[k])
                    continue;
                const p = policyFor(options[i].key);
                if (p.dnd === true || Number(p.snoozeUntil || 0) > now)
                    return options[i].key;
            }
        }
        return "";
    }

    function inheritedSuppressionFor(entry, selectedKey) {
        return inheritedPolicyOwnerKey(entry, selectedKey) !== "";
    }

    function ensurePolicy(appKey, sourceId, source) {
        const key = String(appKey || sourceKey(sourceId, source)).trim().toLowerCase();
        let index = policyIndex(key);

        if (index === -1) {
            sourcePolicies.append({
                "appKey": key,
                "source": String(source || ""),
                "sourceId": String(sourceId || ""),
                "dnd": false,
                "snoozeUntil": 0,
                "blocked": false
            });

            return sourcePolicies.count - 1;
        }

        if (String(source || "") !== "")
            sourcePolicies.setProperty(index, "source", String(source));

        if (String(sourceId || "") !== "")
            sourcePolicies.setProperty(index, "sourceId", String(sourceId));

        return index;
    }

    function markPoliciesChanged() {
        policyRevision += 1;
        schedulePolicySave();
    }

    function suppressActiveForKey(appKey) {
        const key = String(appKey || "").trim().toLowerCase();

        for (let i = activeNotifications.count - 1; i >= 0; i--) {
            const entry = activeNotifications.get(i);

            if (sourceKey(entry.sourceId, entry.source) === key
                    || websiteKey(entry.sourceId, entry.source, entry.websiteHost) === key
                    || scopeOptionsFor(entry).some(function(option) {
                        return option.key === key;
                    }))
                activeNotifications.remove(i);
        }
    }

    // Saved policies may load after native delivery. Never display a popup
    // until the policy gate has reached a known-good state. On success,
    // re-check only the bounded events delivered during startup.
    function reconcilePendingPolicyDeliveries() {
        const pending = pendingPolicyDeliveryIds;
        pendingPolicyDeliveryIds = [];
        if (!policyReady || policyStatus === "parse-error"
                || policyStatus === "load-error") {
            // Unknown/corrupt policy must never admit queued history or popups.
            pendingPolicyIntakeEntries = [];
            activeNotifications.clear();
            return;
        }
        // Flush only after verified policy load so a saved BLOCK cannot
        // leak into history during startup. Queue is bounded to 32 entries.
        const intake = pendingPolicyIntakeEntries;
        pendingPolicyIntakeEntries = [];
        for (let i = 0; i < intake.length; i++)
            appendNotification(intake[i]);
        for (let i = activeNotifications.count - 1; i >= 0; i--) {
            const active = activeNotifications.get(i);
            if (shouldSuppress(active.sourceId, active.source, active.websiteHost)
                    || shouldSuppressScoped(active))
                activeNotifications.remove(i);
        }
        const now = Date.now();
        for (let i = 0; i < pending.length; i++) {
            const index = indexOfNotification(notifications, pending[i]);
            if (index < 0)
                continue;
            const entry = notifications.get(index);
            if (Number(entry.expiresAt || 0) <= now
                    || shouldSuppress(entry.sourceId, entry.source, entry.websiteHost)
                    || shouldSuppressScoped(entry))
                continue;
            if (indexOfNotification(activeNotifications, entry.id) === -1)
                activeNotifications.append(entry);
        }
    }

    function compactPolicy(index) {
        if (index < 0 || index >= sourcePolicies.count)
            return;

        const policy = sourcePolicies.get(index);

        if (policy.blocked !== true && policy.dnd !== true
                && Number(policy.snoozeUntil || 0) <= Date.now())
            sourcePolicies.remove(index);
    }

    function setBlocked(appKey, sourceId, source, enabled) {
        if (!policyReady || policyStatus === "parse-error"
                || policyStatus === "load-error")
            return false;
        const key = String(appKey || sourceKey(sourceId, source)).trim().toLowerCase();
        if (key === "")
            return false;
        if (isBlocked(key) === (enabled === true))
            return false;
        const index = ensurePolicy(key, sourceId, source);
        sourcePolicies.setProperty(index, "blocked", enabled === true);
        if (enabled === true)
            suppressActiveForKey(key);
        else
            compactPolicy(index);
        markPoliciesChanged();
        return true;
    }

    function toggleBlocked(appKey, sourceId, source) {
        return setBlocked(appKey, sourceId, source, !isBlocked(appKey));
    }

    function setDnd(appKey, sourceId, source, enabled) {
        if (!policyReady || policyStatus === "parse-error"
                || policyStatus === "load-error")
            return false;
        const index = ensurePolicy(appKey, sourceId, source);

        sourcePolicies.setProperty(index, "dnd", enabled === true);

        if (enabled === true) {
            // DND is indefinite and supersedes a timed snooze.
            sourcePolicies.setProperty(index, "snoozeUntil", 0);
            suppressActiveForKey(String(sourcePolicies.get(index).appKey || ""));
        } else {
            compactPolicy(index);
        }

        markPoliciesChanged();
    }

    function toggleDnd(appKey, sourceId, source) {
        setDnd(appKey, sourceId, source, !isDnd(appKey));
    }

    function snoozeApp(appKey, sourceId, source) {
        if (!policyReady || policyStatus === "parse-error"
                || policyStatus === "load-error")
            return false;
        const index = ensurePolicy(appKey, sourceId, source);
        const until = Date.now() + Math.max(60000, Number(defaultSnoozeDurationMs || 0));

        // Snooze is timed and replaces indefinite DND for this source.
        sourcePolicies.setProperty(index, "dnd", false);
        sourcePolicies.setProperty(index, "snoozeUntil", until);

        suppressActiveForKey(String(sourcePolicies.get(index).appKey || ""));
        markPoliciesChanged();
    }

    function clearSnooze(appKey) {
        if (!policyReady || policyStatus === "parse-error"
                || policyStatus === "load-error")
            return false;
        const index = policyIndex(appKey);

        if (index === -1)
            return;

        sourcePolicies.setProperty(index, "snoozeUntil", 0);
        compactPolicy(index);
        markPoliciesChanged();
    }

    function setDefaultSnoozeDurationMs(durationMs) {
        if (!policyReady || policyStatus === "parse-error"
                || policyStatus === "load-error")
            return false;
        const minimum = 60 * 1000;
        const maximum = 30 * 24 * 60 * 60 * 1000;
        const next = Math.max(minimum, Math.min(maximum, Number(durationMs || 0)));

        if (next === defaultSnoozeDurationMs)
            return;

        defaultSnoozeDurationMs = next;
        markPoliciesChanged();
    }

    function expireSnoozes() {
        const now = Date.now();
        let changed = false;

        for (let i = sourcePolicies.count - 1; i >= 0; i--) {
            const policy = sourcePolicies.get(i);
            const until = Number(policy.snoozeUntil || 0);

            if (until > 0 && until <= now) {
                sourcePolicies.setProperty(i, "snoozeUntil", 0);

                // An expired ZZ can never delete a persistent BLOCK rule.
                if (policy.blocked !== true && policy.dnd !== true)
                    sourcePolicies.remove(i);

                changed = true;
            }
        }

        if (changed)
            markPoliciesChanged();
    }

    // Opt-in browser notification provenance audit, NOT an action gateway.
    // The helper yields a fixed-format line of booleans and capped counts.
    // No titles, bodies, IDs, hints, URLs or account data ever reach logs.
    function auditProtonNativeDelivery(notification) {
        if (!protonNativeAuditEnabled || protonNativeAuditSamples >= 12)
            return;
        const nowMs = Date.now();
        if (nowMs - protonNativeAuditLastMs < 1000)
            return;
        const observed = ProtonNativeDeliveryAudit.collect(notification);
        const line = ProtonNativeDeliveryAudit.safeLine(observed);
        if (line === "")
            return;
        protonNativeAuditSamples += 1;
        protonNativeAuditLastMs = nowMs;
        console.info(line);
    }

    // A provider-emitted profile selector is presentation-only. Resolve only
    // the exact paired profile through the existing local PHONE owner. One
    // asynchronous process, bounded queue, no polling, no message content.
    property var phoneIdentityQueue: []
    property var phoneIdentityRequest: null
    function requestPhoneIdentity(converted, id, revision) {
        const profile=String(converted.phoneProfileHint||"");
        if(!profile||phoneIdentityQueue.length>=8)return;
        phoneIdentityQueue=phoneIdentityQueue.concat([{id:String(id),revision:Number(revision),profile:profile}]);
        startPhoneIdentity();
    }
    function startPhoneIdentity() {
        if(phoneIdentityRequest||phoneIdentityProcess.running||!phoneIdentityQueue.length)return;
        phoneIdentityRequest=phoneIdentityQueue[0];
        phoneIdentityQueue=phoneIdentityQueue.slice(1);
        phoneIdentityProcess.command=["/usr/bin/python3",Quickshell.shellPath("services/phone/PhoneNotificationIdentity.py"),phoneIdentityRequest.profile];
        phoneIdentityProcess.running=true;
    }
    function applyPhoneIdentity(request,result) {
        if(!request||liveExternalNotifications[request.id]?.updateQueued||!result||result.schema!=="post-apollo.phone.notification-label.v1"||result.profileId!==request.profile
            ||result.state!=="MATCHED"||NativeIcon.displaySource("BlueFerry",result.name)==="Phone")return false;
        const pending=pendingPolicyIntakeEntries.findIndex(e=>String(e.id)===request.id&&Number(e.eventRevision)===request.revision&&String(e.source).toLowerCase()==="blueferry");
        if(pending>=0){
            const q=pendingPolicyIntakeEntries.slice();
            q[pending]=Object.assign({},q[pending],{context:Object.assign({},recordMap(q[pending].context),{phoneDeviceName:result.name})});
            pendingPolicyIntakeEntries=q;
        }
        let historyChanged=false;
        for(const model of [notifications,activeNotifications]){
            const i=indexOfNotification(model,request.id);
            if(i<0)continue;
            const row=model.get(i);
            if(Number(row.eventRevision)!==request.revision||String(row.source).toLowerCase()!=="blueferry")continue;
            // Do not invent a new event time or mutate category/action scope.
            model.set(i,{context:Object.assign({},recordMap(row.context),{phoneDeviceName:result.name})});
            if(model===notifications)historyChanged=true;
        }
        if(historyChanged){markNotificationsChanged();scheduleHistorySave();}
        return historyChanged||pending>=0;
    }
    Process {
        id: phoneIdentityProcess
        stdout: StdioCollector {
            id: phoneIdentityOutput
        }
        onExited: function(code) {
            const request=root.phoneIdentityRequest;
            root.phoneIdentityRequest=null;
            if(code===0)try{root.applyPhoneIdentity(request,JSON.parse(String(phoneIdentityOutput.text||"")));}catch(error){}
            Qt.callLater(root.startPhoneIdentity);
        }
    }

    // ===== EXTERNAL NOTIFICATIONS ===============================

    NotificationServer {
        id: notificationServer

        keepOnReload: false
        // Chromium requires the standard body + actions capabilities to
        // select the desktop-native notifications backend.
        bodySupported: true
        actionsSupported: true
        inlineReplySupported: true
        // Post-Apollo stores notification history even after popups expire,
        // and its popup supports images supplied by native applications.
        persistenceSupported: true
        imageSupported: true
        // We do NOT advertise markup support; client text must remain text.
        bodyMarkupSupported: false

        onNotification: function (notification) {
            root.auditProtonNativeDelivery(notification);
            notification.tracked = true;

            // Each native delivery gets an independent history ID. The live
            // QObject remains exclusively in this service's transient map.
            const eventId = root.makeNotificationId();
            const converted = NotificationsBackend.NotificationsConverter.convert(notification);
            converted.id = eventId;
            converted.logicalSource=String(converted.sourceId||converted.source||"");
            converted.logicalKey=eventId;converted.rollingKind="native-live";converted.eventRevision=1;
            root.pushConverted(converted);
            root.trackExternalNotification(eventId, notification, converted);
            root.requestPhoneIdentity(converted,eventId,1);
        }
    }

    // ===== NATIVE ACTIONS =======================================
    // Quickshell's NotificationAction.invoke() signals the originating
    // application. Never serialize a QML/QObject callback into history.
    // A saved or expired event MUST NOT be able to trigger an action.

    function trackExternalNotification(eventId, nativeNotification, converted) {
        const id = String(eventId || "");
        if (id === "")
            return;

        const next = Object.assign({}, liveExternalNotifications);
        // Replaced native object: old history may remain but it has no reply capability.
        for(const previousId of Object.keys(next))if(next[previousId].notification===nativeNotification){
            // Same native object has a new event ID: retire the old map entry
            // without expiring the object that the new event now owns.
            delete next[previousId];
            const oldPopup=indexOfNotification(activeNotifications,previousId);if(oldPopup>=0)activeNotifications.remove(oldPopup);
        }
        // Only a currently offered native reply may outlive its popup. Never
        // recreate a QObject on reload or extend unsupported/phone senders.
        const eligible=historyEnabled&&nativeNotification.hasInlineReply===true&&inlineReplyProvider(converted)!=="phone";
        const held=Object.keys(next).filter(k=>next[k].retainedReply===true);
        const retained=eligible&&held.length<maxRetainedNativeReplies;
        next[id] = {
            "retainedReply":retained,
            "replySpent":false,
            "replyEpoch":++nativeReplyEpoch,
            "sourcePin":RollingPolicy.nativeScope(converted),
            "routeDisabled":false,
            "updateQueued":false,
            "replyDisabled":false,
            "replyFocusBudgetMs":maxReplyFocusHoldMs,
            "notification": nativeNotification,
            "expiresAt": Date.now() + Math.max(timeoutFor(normalize(converted)),retained?nativeReplyHistoryLeaseMs:0)
        };
        liveExternalNotifications = next;
        externalActionsRevision += 1;

        // A live sender can edit or replace the underlying notification.
        // Invalidate the token and any draft rather than handing it to a
        // changed destination. Never bind the route using a display name.
        function nativeChanged(){root.queueNativeRevision(id);}
        if(nativeNotification.hasInlineReplyChanged)nativeNotification.hasInlineReplyChanged.connect(nativeChanged);
        if(nativeNotification.summaryChanged)nativeNotification.summaryChanged.connect(nativeChanged);
        if(nativeNotification.bodyChanged)nativeNotification.bodyChanged.connect(nativeChanged);
        if(nativeNotification.actionsChanged)nativeNotification.actionsChanged.connect(nativeChanged);
        if(nativeNotification.appIconChanged)nativeNotification.appIconChanged.connect(nativeChanged);
        if(nativeNotification.appNameChanged)nativeNotification.appNameChanged.connect(nativeChanged);
        if(nativeNotification.desktopEntryChanged)nativeNotification.desktopEntryChanged.connect(nativeChanged);
        if(nativeNotification.imageChanged)nativeNotification.imageChanged.connect(()=>root.queueNativeRevision(id,true));
        if(nativeNotification.urgencyChanged)nativeNotification.urgencyChanged.connect(nativeChanged);
        if(nativeNotification.hintsChanged)nativeNotification.hintsChanged.connect(nativeChanged);

        // Release native objects before Qt destroys them. No destroyed
        // QObject reference is ever retained for saved history.
        nativeNotification.closed.connect(function(reason) {
            root.releaseExternalNotification(id);
        });
    }

    // Native Notify(replacesId) mutates the existing tracked QObject. Qt
    // emits several property changes for one update, so coalesce one tick.
    function queueNativeRevision(id,mediaChanged){
        const live=liveExternalNotifications[id];if(!live||live.routeDisabled)return;
        const next=Object.assign({},liveExternalNotifications);
        next[id]=Object.assign({},live,{replyDisabled:true,updateQueued:true,mediaChanged:live.mediaChanged===true||mediaChanged===true});liveExternalNotifications=next;
        externalActionsRevision++;syncReplyFocusHold();
        if(!live.updateQueued)Qt.callLater(()=>root.applyNativeRevision(id));
    }
    function applyNativeRevision(id){
        const live=liveExternalNotifications[id];if(!live||live.routeDisabled||!live.updateQueued||live.expiresAt<=Date.now())return false;
        const next=Object.assign({},liveExternalNotifications);next[id]=Object.assign({},live,{updateQueued:false,mediaChanged:false});liveExternalNotifications=next;
        const converted=NotificationsBackend.NotificationsConverter.convert(live.notification);
        if(RollingPolicy.nativeScope(converted)!==live.sourcePin){
            const changed=Object.assign({},liveExternalNotifications);
            changed[id]=Object.assign({},changed[id],{routeDisabled:true,replyDisabled:true});liveExternalNotifications=changed;
            const a=indexOfNotification(activeNotifications,id);if(a>=0)activeNotifications.remove(a);
            pendingPolicyIntakeEntries=pendingPolicyIntakeEntries.filter(e=>String(e.id)!==id);
            pendingPolicyDeliveryIds=pendingPolicyDeliveryIds.filter(e=>String(e)!==id);
            externalActionsRevision++;return false;
        }
        const h=indexOfNotification(notifications,id),a=indexOfNotification(activeNotifications,id);
        const pending=pendingPolicyIntakeEntries.findIndex(e=>String(e.id)===id);
        if(h<0&&a<0&&pending<0)return false; // dismissed, cleared or no longer retained
        const prior=h>=0?notifications.get(h):a>=0?activeNotifications.get(a):pendingPolicyIntakeEntries[pending];
        const incoming=normalize(Object.assign({},converted,{id:id}));
        const update=RollingPolicy.nativeRevision(prior,incoming,Date.now());if(!update)return false;
        if(live.mediaChanged===true)update.imagePreview="";
        if(!policyReady&&pending>=0){const q=pendingPolicyIntakeEntries.slice();q[pending]=update;pendingPolicyIntakeEntries=q;if(converted.phoneProfileHint)requestPhoneIdentity(converted,id,update.eventRevision);return true;}
        if(!policyReady||policyStatus==="parse-error"||policyStatus==="load-error"||shouldBlockNotification(update)){if(a>=0)activeNotifications.remove(a);return false;}
        // Keep current popup deadline, including any hover hold. Never
        // resurrect an expired/dismissed popup or write a cleared history row.
        if(h>=0)replaceModelEntry(notifications,h,update);
        if(a>=0){if(shouldSuppress(update.sourceId,update.source,update.websiteHost)||shouldSuppressScoped(update))activeNotifications.remove(a);else replaceModelEntry(activeNotifications,a,Object.assign({},update,{expiresAt:activeNotifications.get(a).expiresAt}));}
        // Same exact source pin, successfully admitted current revision: issue
        // a new token. The old draft/epoch is already invalidated. Never
        // reopen a spent/ambiguous reply or a sender-removed reply capability.
        const current=liveExternalNotifications[id];
        if(current&&!current.replySpent&&!update.inlineReplyReceipt&&live.notification.hasInlineReply===true){
            const fresh=Object.assign({},liveExternalNotifications);
            const canRetain=!current.retainedReply&&historyEnabled&&inlineReplyProvider(update)!=="phone"
                &&Object.keys(fresh).filter(k=>fresh[k].retainedReply===true).length<maxRetainedNativeReplies;
            fresh[id]=Object.assign({},current,{replyDisabled:false,replyEpoch:++nativeReplyEpoch,
                retainedReply:current.retainedReply||canRetain,
                expiresAt:canRetain?Math.max(Number(current.expiresAt),Date.now()+nativeReplyHistoryLeaseMs):current.expiresAt});
            liveExternalNotifications=fresh;externalActionsRevision++;
        }
        if(converted.phoneProfileHint)requestPhoneIdentity(converted,id,update.eventRevision);
        pruneHistoryAttachmentPreviews();markNotificationsChanged();scheduleHistorySave();return true;
    }

    function releaseExternalNotification(eventId) {
        const id = String(eventId || "");
        // The native sender may close a delivery while policy storage is
        // still loading. Never replay that closed event as a new popup.
        if (pendingPolicyDeliveryIds.length > 0)
            pendingPolicyDeliveryIds = pendingPolicyDeliveryIds.filter(function(pendingId) {
                return pendingId !== id;
            });
        if (pendingPolicyIntakeEntries.length > 0)
            pendingPolicyIntakeEntries = pendingPolicyIntakeEntries.filter(function(entry) {
                return String(entry.id || "") !== id;
            });
        if (!Object.prototype.hasOwnProperty.call(liveExternalNotifications, id))
            return;
        const next = Object.assign({}, liveExternalNotifications);
        delete next[id];
        if(replyFocusHold?.id===id)replyFocusHold=null;
        liveExternalNotifications = next;
        externalActionsRevision += 1;

        // A sender-closed event should no longer have an active popup.
        const activeIndex = indexOfNotification(activeNotifications, id);
        if (activeIndex !== -1)
            activeNotifications.remove(activeIndex);
        // Do not remove the retained history item.
    }

    // User-explicit dismissal of a transient popup. Preserve the retained
    // history entry and do not invoke any native default or mailbox action.
    // For live native senders, dismiss() sends the proper user-closed
    // acknowledgement rather than lying that the timeout elapsed.
    function dismissPopup(eventId) {
        const id = String(eventId || "");
        const activeIndex = indexOfNotification(activeNotifications, id);
        if (id === "" || activeIndex === -1)
            return false;

        const live = liveExternalNotifications[id];
        if (live && live.notification) {
            // Forget sender-owned Qt objects first. The synchronous closed
            // signal may call releaseExternalNotification a second time.
            releaseExternalNotification(id);
            live.notification.dismiss();
        } else {
            activeNotifications.remove(activeIndex);
        }
        return true;
    }

    // Identify known message sources using only supplied provenance, never
    // a title/body or cached contact address. The source classification is
    // presentation only; it cannot create a callable reply capability.
    function inlineReplyProvider(entry){
        const tokens=(String(entry?.source||"")+" "+String(entry?.sourceId||"")).toLowerCase().split(/[^a-z0-9]+/);
        const host=String(entry?.websiteHost||"").toLowerCase();
        if(tokens.includes("blueferry"))return "phone";
        if(tokens.some(x=>["discord","vesktop","equibop"].includes(x))||host==="discord.com"||host.endsWith(".discord.com"))return "discord";
        if(tokens.includes("chatgpt")||host==="chatgpt.com"||host==="chat.openai.com")return "chatgpt";
        return "";
    }
    function inlineReplyUnavailable(eventId){
        const id=String(eventId||""),i=indexOfNotification(notifications,id);
        if(i<0||inlineReplyCapability(id))return "";
        const entry=notifications.get(i),provider=inlineReplyProvider(entry);
        if(!provider||entry.inlineReplyReceipt)return "";
        if(provider==="phone")return "PHONE REPLY ACCESS NOT GRANTED";
        const live=liveExternalNotifications[id];
        if(live?.updateQueued)return "";
        if(!live||live.replyDisabled||live.expiresAt<=Date.now())return entry.inlineReplyOffered===true?"INLINE REPLY NO LONGER AVAILABLE // OPEN APP":"";
        return "SOURCE DOES NOT OFFER INLINE REPLY // OPEN APP";
    }
    function inlineReplyCapability(eventId){
        const id=String(eventId||""),live=liveExternalNotifications[id];
        const i=indexOfNotification(notifications,id);
        if(i<0||!live||live.replyDisabled||live.expiresAt<=Date.now()
                ||!live.notification||live.notification.hasInlineReply!==true)return null;
        const entry=notifications.get(i);
        // BlueFerry's phone messages have their own separately scoped owner.
        // Do not reinterpret its native action or display sender as a thread.
        if(inlineReplyProvider(entry)==="phone")return null;
        return {epoch:live.replyEpoch,placeholder:String(live.notification.inlineReplyPlaceholder||"").slice(0,120)};
    }
    function dispatchInlineReply(eventId,epoch,text){
        const id=String(eventId||""),cap=inlineReplyCapability(id);
        if(!cap||cap.epoch!==epoch||typeof text!=="string"||!text.trim()||text.length>4096)return false;
        if(replyFocusHold?.id===id)endReplyFocusHold(id,epoch);
        const live=liveExternalNotifications[id],next=Object.assign({},liveExternalNotifications);
        // Reserve before calling the sender; synchronous close, reentry, or
        // ambiguous outcome must never create an automatic duplicate.
        next[id]=Object.assign({},live,{replyDisabled:true,replySpent:true});
        liveExternalNotifications=next;externalActionsRevision++;
        const receipt=(status)=>{
            const i=indexOfNotification(notifications,id);
            if(i>=0){notifications.setProperty(i,"inlineReplyReceipt",status);const activeIndex=indexOfNotification(activeNotifications,id);if(activeIndex>=0)activeNotifications.setProperty(activeIndex,"inlineReplyReceipt",status);markNotificationsChanged();scheduleHistorySave();}
        };
        receipt("outcome-unknown");
        try{live.notification.sendInlineReply(text);receipt("handed-to-source");return true;}
        catch(_){return false;}
    }

    function externalActionsFor(eventId) {
        const live = liveExternalNotifications[String(eventId || "")];
        if (!live || live.routeDisabled || live.updateQueued || live.expiresAt <= Date.now())
            return [];
        const nativeActions = live.notification.actions || [];
        const result = [];
        // Bound the popup control surface; no action ever fires by index.
        for (let i = 0; i < nativeActions.length && result.length < 3; i++) {
            const action = nativeActions[i];
            if (!action)
                continue;
            const identifier = String(action.identifier || "");
            if (identifier === "")
                continue;
            result.push({
                "identifier": identifier,
                "label": String(action.text || (identifier === "default" ? "OPEN" : "ACTION"))
            });
        }
        return result;
    }

    function invokeExternalAction(eventId, actionIdentifier) {
        const id = String(eventId || "");
        const identifier = String(actionIdentifier || "");
        const live = liveExternalNotifications[id];
        if (!live || live.routeDisabled || live.updateQueued || live.expiresAt <= Date.now() || identifier === "")
            return false;

        const nativeActions = live.notification.actions || [];
        for (let i = 0; i < nativeActions.length; i++) {
            const action = nativeActions[i];
            if (action && String(action.identifier || "") === identifier) {
                // BlueFerry's default callback has no Social navigation
                // authority. Open the local owner instead, without invoking
                // the native action as well (it may acknowledge/dismiss).
                if (identifier === "default") {
                    const row = indexOfNotification(notifications, id);
                    const destination = row < 0 ? null
                        : ApolloNotificationRoute.socialRouteFor(notifications.get(row));
                    if (destination && destination.view === "phone") {
                        apolloNavigationRequested(destination);
                        return true;
                    }
                }
                action.invoke();
                // Quickshell closes nonresident native notifications itself.
                return true;
            }
        }
        return false;
    }

    // Sender-advertised EMAIL actions only. The desktop notification does not
    // carry an authenticated mailbox message ID, so a saved notification or
    // an expired native callback MUST NOT mutate mail. A successful return
    // means only "dispatched to the original sender", not mailbox confirmed.
    function emailActionsFor(eventId) {
        const id = String(eventId || "");
        const index = indexOfNotification(notifications, id);
        if (index < 0)
            return [];
        const live = liveExternalNotifications[id];
        if (!live || Number(live.expiresAt || 0) <= Date.now())
            return [];
        return EmailNotificationActions.availableActions(
            notifications.get(index), live.notification.actions || []);
    }

    function hasEmailAction(eventId, operation) {
        const requested = String(operation || "");
        const actions = emailActionsFor(eventId);
        for (let i = 0; i < actions.length; i++) {
            if (actions[i].kind === requested)
                return true;
        }
        return false;
    }

    function dispatchEmailAction(eventId, operation) {
        const requested = String(operation || "");
        const actions = emailActionsFor(eventId);
        for (let i = 0; i < actions.length; i++) {
            if (actions[i].kind === requested)
                return invokeExternalAction(eventId, actions[i].identifier);
        }
        return false;
    }

    // Native desktop clients use the "default" action for opening a
    // notification's destination (e.g. Chromium's original web push click).
    // This is only available while the native QObject is tracked and live.
    // It must NEVER be reconstructed from saved history or inferred from text.
    function hasExternalDefaultAction(eventId) {
        const live = liveExternalNotifications[String(eventId || "")];
        if (!live || live.routeDisabled || live.updateQueued || live.expiresAt <= Date.now())
            return false;
        const actions = live.notification.actions || [];
        for (let i = 0; i < actions.length; i++) {
            if (actions[i] && String(actions[i].identifier || "") === "default")
                return true;
        }
        return false;
    }

    function invokeExternalDefaultAction(eventId) {
        if (!hasExternalDefaultAction(eventId))
            return false;
        return invokeExternalAction(eventId, "default");
    }

    function youtubeVideoDestinationFor(eventId){
        const i=indexOfNotification(notifications,String(eventId||""));if(i<0)return "";
        const entry=notifications.get(i);return YouTubeMedia.parse(entry.youtubeMediaJson,entry.websiteHost)?.videoUrl||"";
    }
    function hasYoutubeVideoDestination(eventId){return youtubeVideoDestinationFor(eventId)!=="";}
    function requestYoutubeVideoDestination(eventId){
        const live=liveExternalNotifications[String(eventId||"")];if(live?.updateQueued)return false;
        const url=youtubeVideoDestinationFor(eventId);if(!url)return false;
        Quickshell.execDetached(["xdg-open",url]);return true;
    }

    function expireExternalNotifications() {
        const now = Date.now();
        const ids = Object.keys(liveExternalNotifications);
        for (let i = 0; i < ids.length; i++) {
            const id = ids[i];
            const live = liveExternalNotifications[id];
            if(!live)continue;
            const retainedUnavailable=live.retainedReply===true&&indexOfNotification(notifications,id)<0
                &&indexOfNotification(activeNotifications,id)<0&&!pendingPolicyIntakeEntries.some(e=>String(e.id)===id);
            if(!retainedUnavailable&&Number(live.expiresAt||0)>now)continue;
            // Forget first so a synchronous Qt close signal is harmless.
            releaseExternalNotification(id);
            live.notification.expire();
        }
    }

    // ===== NORMALIZE ============================================

    function makeNotificationId() {
        notificationSerial += 1;

        return "apollo-" + Date.now() + "-" + notificationSerial;
    }

    function normalize(notification) {
        const now = Date.now();

        const createdAt = notification.createdAt !== undefined ? Number(notification.createdAt) : now;
        const eventId = notification.id || makeNotificationId();
        const iconRole=SemanticIcon.roleFor(notification),internalIcon=SemanticIcon.internalRole(iconRole);

        return {
            // Identity
            "id": eventId,
            // Alias for Repeater delegates where QML reserves the id keyword.
            "notificationId": String(eventId),
            "logicalSource":String(notification.logicalSource||""),
            "logicalKey":String(notification.logicalKey||""),
            "rollingKind":["native-live","trusted-topic"].includes(notification.rollingKind)?notification.rollingKind:"",
            "eventRevision":Math.max(0,Math.floor(Number(notification.eventRevision)||0)),

            // Source
            "source": notification.source || "",
            "sourceId": notification.sourceId || "",
            "website": notification.website || "",
            "websiteHost": notification.websiteHost || "",
            "websiteIcon": notification.websiteIcon || "",

            // Content
            "title": notification.title || "",
            "message": notification.message || "",
            "originalTitle": notification.originalTitle !== undefined ? notification.originalTitle : notification.title || "",
            "originalMessage": notification.originalMessage !== undefined ? notification.originalMessage : notification.message || "",

            // Media
            "iconRole":iconRole,
            "appIcon": internalIcon?"":notification.appIcon || "",
            "image": internalIcon?"":notification.image || "",
            "imagePreview": internalIcon?"":NativeIcon.thumbnail(notification.imagePreview),
            "attachmentPreviewJson": AttachmentPreview.normalize(notification.attachmentPreviewJson,notification.category),
            "youtubeMediaJson":YouTubeMedia.normalize(notification.youtubeMediaJson,notification.websiteHost),
            "messagePresentation":notification.messagePresentation===true||NativeIcon.isMessageDelivery(notification.category,notification.source,"",[])||!!GroupMedia.group(notification.context?.notificationScope),
            "groupMediaJson":GroupMedia.normalize(notification.groupMediaJson,notification.context?.notificationScope),
            "messageAvatarProvided":notification.messageAvatarProvided===true,
            "nativeBodyMedia":!internalIcon&&notification.nativeBodyMedia===true,
            "inlineReplyOffered":notification.inlineReplyOffered===true,
            "inlineReplyReceipt": ["handed-to-source","outcome-unknown"].includes(notification.inlineReplyReceipt)?notification.inlineReplyReceipt:"",

            // Classification
            "category": NativeIcon.historicalCategory(notification),
            "severity": notification.severity || "normal",
            "tags": normalizeTags(notification.tags),

            // Lifecycle
            "state": notification.state || "active",
            "createdAt": createdAt,
            "updatedAt": notification.updatedAt !== undefined ? Number(notification.updatedAt) : createdAt,
            "resolvedAt": notification.resolvedAt !== undefined ? Number(notification.resolvedAt) : 0,
            "dismissedAt": notification.dismissedAt !== undefined ? Number(notification.dismissedAt) : 0,

            // Rich / live presentation
            "presentation": notification.presentation || "auto",
            "live": notification.live === true,
            "liveSource": notification.liveSource || "",
            "liveKey": notification.liveKey || "",

            // Searchable event snapshot
            "metrics": recordMap(notification.metrics),

            // Actions / subsystem information
            "context": recordMap(notification.context),
            "actions": notification.actions || [],

            // Runtime-only popup lifetime
            "expiresAt": notification.expiresAt !== undefined ? Number(notification.expiresAt) : 0
        };
    }

    function normalizeTags(tags) {
        if (!tags)
            return [];

        const result = [];

        for (let i = 0; i < tags.length; i++) {
            const tag = tags[i];

            if (typeof tag === "string")
                result.push({
                    "name": tag
                });
            else if (tag && tag.name !== undefined)
                result.push({
                    "name": String(tag.name)
                });
        }

        return result;
    }

    function tagsToStrings(tags) {
        const result = [];

        if (!tags)
            return result;

        // Normal JavaScript array
        if (Array.isArray(tags)) {
            for (let i = 0; i < tags.length; i++) {
                const tag = tags[i];

                if (typeof tag === "string")
                    result.push(tag);
                else if (tag && tag.name !== undefined)
                    result.push(String(tag.name));
            }

            return result;
        }

        // QML ListModel-style nested list
        if (typeof tags.count === "number" && typeof tags.get === "function") {
            for (let i = 0; i < tags.count; i++) {
                const tag = tags.get(i);

                if (tag && tag.name !== undefined)
                    result.push(String(tag.name));
            }
        }

        return result;
    }

    // ===== LIFETIME =============================================

    function timeoutFor(notification) {
        if(StartupPolicy.isStartup(notification))return StartupPolicy.timeout(startupPopupSeconds)*1000;
        const severity = String(notification.severity || "normal").toLowerCase();

        const tags = notification.tags || [];

        const tagNames = tagsToStrings(tags);

        const isFavorite = tagNames.indexOf("favorite") !== -1;

        if (isFavorite || severity === "warning" || severity === "critical")
            return extendedTimeoutMs;

        return normalTimeoutMs;
    }

    function normalizeHistoryCapacity(value) {
        const candidate = Number(value);
        if (!Number.isFinite(candidate))
            return 300;
        return Math.max(300, Math.min(5000, Math.round(candidate / 100) * 100));
    }

    function setMaxHistoryEntries(value) {
        // Never overwrite a retained preference before history is loaded, and
        // never prune stored records from a locked capacity control.
        if (!historyReady || historyCapacityLocked)
            return false;
        const next = normalizeHistoryCapacity(value);
        if (maxHistoryEntries === next)
            return false;
        const oldCount = notifications.count;
        maxHistoryEntries = next;
        pruneHistory();
        if (notifications.count !== oldCount)
            markNotificationsChanged();
        scheduleHistorySave();
        return true;
    }

    function toggleHistoryCapacityLock() {
        if (!historyReady)
            return false;
        historyCapacityLocked = !historyCapacityLocked;
        scheduleHistorySave();
        return true;
    }

    function pruneHistory() {
        const surplus = notifications.count - maxHistoryEntries;
        if (surplus > 0){
            for(let i=0;i<surplus;i++)rememberRollingDismissal(notifications.get(i));
            notifications.remove(0, surplus);
        }
    }

    function appendNotification(notification) {
        const entry = normalize(notification);

        // Policy-load gate runs BEFORE the first history mutation.
        // Do not discard ordinary startup events: hold at most 32 in memory.
        // A corrupt/unreadable policy fails closed, not into saved history.
        if (!policyReady) {
            const pending = pendingPolicyIntakeEntries.slice();
            pending.push(entry);
            pendingPolicyIntakeEntries = pending.slice(-32);
            return false;
        }
        if (policyStatus === "parse-error" || policyStatus === "load-error"
                || shouldBlockNotification(entry)) {
            const blockedActive = indexOfNotification(activeNotifications, entry.id);
            if (blockedActive !== -1)
                activeNotifications.remove(blockedActive);
            return false;
        }

        const historyIndex = indexOfNotification(notifications, entry.id);

        const activeIndex = indexOfNotification(activeNotifications, entry.id);

        // Same ID = same event.
        // Update it instead of creating another history entry.
        if (historyIndex !== -1) {
            const existing = notifications.get(historyIndex);

            entry.createdAt = Number(existing.createdAt || entry.createdAt);

            entry.updatedAt = Date.now();
        }

        entry.expiresAt = Date.now() + timeoutFor(entry);

        if (historyIndex === -1) {
            notifications.append(entry);
        } else {
            replaceModelEntry(notifications, historyIndex, entry);
        }

        pruneHistory();
        if(entry.attachmentPreviewJson||entry.youtubeMediaJson||entry.groupMediaJson)pruneHistoryAttachmentPreviews();

        // Missing/invalid policies must never accidentally admit a popup.
        // Keep the history entry, then evaluate pending deliveries once the
        // saved policy file is ready. Fail closed if policy JSON is corrupt.
        const suppressed = !policyReady
            || policyStatus === "parse-error" || policyStatus === "load-error"
            || shouldSuppress(entry.sourceId, entry.source, entry.websiteHost)
            || shouldSuppressScoped(entry);
        if (!policyReady) {
            const queued = pendingPolicyDeliveryIds.slice();
            queued.push(String(entry.id));
            pendingPolicyDeliveryIds = queued.slice(-32);
        }

        if (suppressed) {
            if (activeIndex !== -1)
                activeNotifications.remove(activeIndex);
        } else if (activeIndex === -1) {
            activeNotifications.append(entry);
        } else {
            replaceModelEntry(activeNotifications, activeIndex, entry);
        }

        markNotificationsChanged();
        scheduleHistorySave();
    }

    // ===== UPDATE ===============================================

    function replaceModelEntry(model, index, entry) {
        for (const key in entry) {
            // Qt's setProperty() treats a JS map as a List role on this
            // static model even when the incoming map is otherwise valid.
            if(key==="metrics"||key==="context")
                model.set(index,{[key]:recordMap(entry[key])});
            else model.setProperty(index, key, entry[key]);
        }
    }

    function indexOfNotification(model, notificationId) {
        for (let i = 0; i < model.count; i++) {
            if (model.get(i).id === notificationId)
                return i;
        }

        return -1;
    }

    function updateModelNotification(model, notificationId, changes) {
        const index = indexOfNotification(model, notificationId);

        if (index === -1)
            return false;

        for (const key in changes) {
            if(key==="youtubeMediaJson")
                model.setProperty(index,key,YouTubeMedia.normalize(changes[key],changes.websiteHost||model.get(index).websiteHost));
            else if(key==="groupMediaJson")
                model.setProperty(index,key,GroupMedia.normalize(changes[key],(changes.context||model.get(index).context)?.notificationScope));
            else if(key==="attachmentPreviewJson")
                model.setProperty(index,key,AttachmentPreview.normalize(changes[key],changes.category||model.get(index).category));
            else if(key==="metrics"||key==="context")
                model.set(index,{[key]:recordMap(changes[key])});
            else model.setProperty(index,key,changes[key]);
        }
        if(changes.category!==undefined&&String(changes.category).toLowerCase()!=="im.received"
                &&model.get(index).attachmentPreviewJson)
            model.setProperty(index,"attachmentPreviewJson","");

        model.setProperty(index, "updatedAt", Date.now());

        return true;
    }

    function updateNotification(notificationId, changes) {
        // A blocked event must not write future updates to saved history.
        const priorIndex = indexOfNotification(notifications, notificationId);
        if (priorIndex !== -1) {
            const candidate = Object.assign({}, notifications.get(priorIndex), changes || {});
            if (!policyReady || policyStatus === "parse-error"
                    || policyStatus === "load-error" || shouldBlockNotification(candidate)) {
                const activeIndex = indexOfNotification(activeNotifications, notificationId);
                if (activeIndex !== -1)
                    activeNotifications.remove(activeIndex);
                return false;
            }
        }
        const historyUpdated = updateModelNotification(notifications, notificationId, changes);

        const activeUpdated = updateModelNotification(activeNotifications, notificationId, changes);
        if (activeUpdated) {
            const index = indexOfNotification(activeNotifications, notificationId);
            if (index !== -1) {
                const active = activeNotifications.get(index);
                if (shouldSuppress(active.sourceId, active.source, active.websiteHost)
                        || shouldSuppressScoped(active))
                    activeNotifications.remove(index);
            }
        }

        if (historyUpdated) {
            if(changes.attachmentPreviewJson||changes.youtubeMediaJson||changes.groupMediaJson)pruneHistoryAttachmentPreviews();
            markNotificationsChanged();
            scheduleHistorySave();
        }

        return historyUpdated || activeUpdated;
    }

    // Trusted internal daily Weather producer only; its existing exact
    // source/day key is an admitted topic, not a text dedup heuristic.
    function rememberRollingDismissal(entry){
        if(RollingPolicy.weatherTopic(entry))rollingDismissedIds=RollingPolicy.tombstones(rollingDismissedIds.concat([String(entry.id)]));
    }
    function upsertWeatherReport(record){
        if(!weatherReportAuto||!historyReady||!policyReady||policyStatus==="parse-error"||policyStatus==="load-error"||!RollingPolicy.weatherTopic(record)||rollingDismissedIds.includes(record.id))return false;
        const h=indexOfNotification(notifications,record.id),a=indexOfNotification(activeNotifications,record.id);
        const prior=h>=0?notifications.get(h):a>=0?activeNotifications.get(a):null;
        const update=RollingPolicy.weatherRevision(prior,record,Date.now());if(!update||shouldBlockNotification(update))return false;
        if(!prior){appendNotification(update);return true;}
        const entry=normalize(update);if(h>=0)replaceModelEntry(notifications,h,entry);
        if(a>=0){if(shouldSuppress(entry.sourceId,entry.source,entry.websiteHost)||shouldSuppressScoped(entry))activeNotifications.remove(a);else replaceModelEntry(activeNotifications,a,Object.assign({},entry,{expiresAt:activeNotifications.get(a).expiresAt}));}
        markNotificationsChanged();scheduleHistorySave();return true;
    }

    function clearNotificationsForSource(appKey) {
        const key = String(appKey || "").trim().toLowerCase();

        if (key === "")
            return 0;

        let removed = 0;

        for (let i = notifications.count - 1; i >= 0; i--) {
            const entry = notifications.get(i);

            if (sourceKey(entry.sourceId, entry.source) === key) {
                rememberRollingDismissal(entry);
                notifications.remove(i);
                removed += 1;
            }
        }

        for (let i = activeNotifications.count - 1; i >= 0; i--) {
            const entry = activeNotifications.get(i);

            if (sourceKey(entry.sourceId, entry.source) === key)
                activeNotifications.remove(i);
        }

        if (removed > 0) {
            markNotificationsChanged();
            scheduleHistorySave();
        }

        return removed;
    }

    // ===== HISTORY SERIALIZE ====================================

    function toPlainValue(value) {
        if (value === undefined || value === null)
            return null;

        const valueType = typeof value;

        if (valueType === "string" || valueType === "number" || valueType === "boolean")
            return value;

        if (Array.isArray(value)) {
            const array = [];

            for (let i = 0; i < value.length; i++)
                array.push(toPlainValue(value[i]));

            return array;
        }

        // Nested ListModel / QML list
        if (valueType === "object" && typeof value.count === "number" && typeof value.get === "function") {
            const array = [];

            for (let i = 0; i < value.count; i++)
                array.push(toPlainValue(value.get(i)));

            return array;
        }

        if (valueType === "object") {
            const object = {};

            for (const key in value) {
                if (typeof value[key] !== "function")
                    object[key] = toPlainValue(value[key]);
            }

            return object;
        }

        return String(value);
    }

    // Static ListModel roles retain the type established by their first
    // assignment. Legacy files can contain [] for absent metrics/context;
    // never let that turn these map roles into a nested ListModel. Preserve
    // nested arrays/maps inside a valid structured record.
    function recordMap(value) {
        const plain = toPlainValue(value);
        return plain && typeof plain==="object" && !Array.isArray(plain)
            ? plain : {};
    }

    function historySnapshot(notification) {
        const iconRole=SemanticIcon.roleFor(notification),internalIcon=SemanticIcon.internalRole(iconRole);
        return {
            // Identity
            "id": String(notification.id || ""),
            "logicalSource":String(notification.logicalSource||""),
            "logicalKey":String(notification.logicalKey||""),
            "rollingKind":["native-live","trusted-topic"].includes(notification.rollingKind)?notification.rollingKind:"",
            "eventRevision":Math.max(0,Math.floor(Number(notification.eventRevision)||0)),

            // Source
            "source": String(notification.source || ""),
            "sourceId": String(notification.sourceId || ""),
            "website": String(notification.website || ""),
            "websiteHost": String(notification.websiteHost || ""),
            "websiteIcon": String(notification.websiteIcon || ""),

            // Content
            "title": String(notification.title || ""),
            "message": String(notification.message || ""),
            "originalTitle": String(notification.originalTitle || ""),
            "originalMessage": String(notification.originalMessage || ""),

            // Media
            "iconRole":iconRole,
            "appIcon": internalIcon?"":String(notification.appIcon || ""),
            "image": "",
            "imagePreview": internalIcon?"":NativeIcon.thumbnail(notification.imagePreview),
            "attachmentPreviewJson": AttachmentPreview.normalize(notification.attachmentPreviewJson,notification.category),
            "youtubeMediaJson":YouTubeMedia.normalize(notification.youtubeMediaJson,notification.websiteHost),
            "messagePresentation":notification.messagePresentation===true||NativeIcon.isMessageDelivery(notification.category,notification.source,"",[])||!!GroupMedia.group(notification.context?.notificationScope),
            "groupMediaJson":GroupMedia.normalize(notification.groupMediaJson,notification.context?.notificationScope),
            "messageAvatarProvided":notification.messageAvatarProvided===true,
            "nativeBodyMedia":!internalIcon&&notification.nativeBodyMedia===true,
            "inlineReplyOffered":notification.inlineReplyOffered===true,
            "inlineReplyReceipt": ["handed-to-source","outcome-unknown"].includes(notification.inlineReplyReceipt)?notification.inlineReplyReceipt:"",

            // Classification
            "category": NativeIcon.historicalCategory(notification),
            "severity": String(notification.severity || "normal"),
            "tags": tagsToStrings(notification.tags),

            // Lifecycle
            "state": String(notification.state || "active"),
            "createdAt": Number(notification.createdAt || 0),
            "updatedAt": Number(notification.updatedAt || 0),
            "resolvedAt": Number(notification.resolvedAt || 0),
            "dismissedAt": Number(notification.dismissedAt || 0),

            // Rich / live presentation
            "presentation": String(notification.presentation || "auto"),
            "live": notification.live === true,
            "liveSource": String(notification.liveSource || ""),
            "liveKey": String(notification.liveKey || ""),

            // Structured searchable data
            "metrics": recordMap(notification.metrics),

            // Actions / subsystem information
            "context": recordMap(notification.context),
            "actions": toPlainValue(notification.actions) || []
        };
    }

    function saveNativeImagePreview(notificationId, displayedSource, payload, revision) {
        if (!historyEnabled || !liveExternalNotifications[notificationId]) return false;
        const index = indexOfNotification(notifications, notificationId);
        if (index < 0) return false;
        const entry = notifications.get(index);
        if(Number(entry.eventRevision)!==revision)return false;
        const thumb = NativeIcon.thumbnail(payload);
        if (!thumb || entry.imagePreview || !NativeIcon.allowedCapture(displayedSource)
                || (entry.nativeBodyMedia===true?NativeIcon.bodyMediaSource(true,entry.image,true,""):NativeIcon.popupImage(entry.website,entry.image))!==displayedSource) return false;
        notifications.setProperty(index, "imagePreview", thumb);
        pruneHistoryImagePreviews();
        markNotificationsChanged();
        scheduleHistorySave();
        return true;
    }

    function pruneHistoryImagePreviews() {
        let count = 0;
        for (let i = notifications.count - 1; i >= 0; i--) {
            if (notifications.get(i).imagePreview && ++count > maxHistoryImagePreviews)
                notifications.setProperty(i, "imagePreview", "");
        }
    }

    function pruneHistoryAttachmentPreviews(){
        let retained=0;
        for(let i=notifications.count-1;i>=0;i--){
            const entry=notifications.get(i),value=String(entry.attachmentPreviewJson||""),youtube=String(entry.youtubeMediaJson||"");
            if(youtube){if(retained+youtube.length>maxHistoryAttachmentPreviewChars)notifications.setProperty(i,"youtubeMediaJson",YouTubeMedia.metadataOnly(youtube,entry.websiteHost));else retained+=youtube.length;}
            const group=String(entry.groupMediaJson||"");
            if(group){if(retained+group.length>maxHistoryAttachmentPreviewChars)notifications.setProperty(i,"groupMediaJson",GroupMedia.metadataOnly(group,entry.context?.notificationScope));else retained+=group.length;}
            if(!value)continue;
            if(retained+value.length>maxHistoryAttachmentPreviewChars)
                notifications.setProperty(i,"attachmentPreviewJson",AttachmentPreview.countOnly(value,entry.category));
            else retained+=value.length;
        }
    }

    function historyDocument() {
        const entries = [];

        for (let i = 0; i < notifications.count; i++) {
            entries.push(historySnapshot(notifications.get(i)));
        }

        return {
            "version": historyVersion,
            "maxHistoryEntries": maxHistoryEntries,
            "historyCapacityLocked": historyCapacityLocked,
            "rollingDismissedIds":RollingPolicy.tombstones(rollingDismissedIds),
            "savedAt": Date.now(),
            "notifications": entries
        };
    }

    function historyToJson() {
        // Compact JSON avoids thousands of unnecessary indentation/newline
        // bytes as the retention limit grows. The schema remains unchanged.
        return JSON.stringify(historyDocument()) + "\n";
    }

    // ===== HISTORY STORAGE ======================================

    function scheduleHistorySave() {
        if (!historyReady || !historyEnabled)
            return;

        historySaveTimer.restart();
    }

    function saveHistory() {
        if(historyRetentionWrite){historyRetentionSaveDeferred=true;return;}
        if (!historyReady || !historyEnabled)
            return;

        historyStatus = "saving";
        historyCapacityWriting=maxHistoryEntries;

        historyFile.setText(historyToJson());
    }

    function clearHistory() {
        if(historyRetentionWrite){historyRetentionClearDeferred=true;return;}
        historySaveTimer.stop();

        for(let i=0;i<notifications.count;i++)rememberRollingDismissal(notifications.get(i));
        notifications.clear();
        markNotificationsChanged();

        historyStatus = "clearing";
        historyCapacityWriting=maxHistoryEntries;

        historyFile.setText(JSON.stringify({
            "version": historyVersion,
            "maxHistoryEntries": maxHistoryEntries,
            "historyCapacityLocked": historyCapacityLocked,
            "rollingDismissedIds":RollingPolicy.tombstones(rollingDismissedIds),
            "savedAt": Date.now(),
            "notifications": []
        }, null, 4) + "\n");
    }

    function setHistoryEnabled(enabled) {
        historyEnabled = enabled;

        if (historyEnabled && historyReady)
            saveHistory();
    }

    function loadHistory() {
        const probeStartMs = arrayCopyProbeEnabled ? Date.now() : 0;
        const raw = historyFile.text().trim();

        if (raw === "")
            return false;

        let document;

        try {
            document = JSON.parse(raw);
        } catch (error) {
            historyStatus = "parse-error";
            return false;
        }

        // Read the limit from the SAME durable file before pruning. An
        // independent async settings file could otherwise load too late and
        // silently delete records above the temporary 300-item default.
        if (document && !Array.isArray(document)) {
            if (document.maxHistoryEntries !== undefined)
                maxHistoryEntries = normalizeHistoryCapacity(document.maxHistoryEntries);
            // Legacy files without this setting default to unlocked.
            historyCapacityLocked = document.historyCapacityLocked === true;
            rollingDismissedIds=RollingPolicy.tombstones(document.rollingDismissedIds);
        }

        // Allows an old raw-array history file too.
        const entries = Array.isArray(document) ? document : Array.isArray(document.notifications) ? document.notifications : [];

        // Work only with the newest retained slice. This prevents a very
        // large legacy history file from inflating the live QML model before
        // pruning can happen.
        const copyStartMs = probeStartMs ? Date.now() : 0;
        const retainedEntries = entries.slice();
        const copyMs = copyStartMs ? Date.now() - copyStartMs : 0;

        retainedEntries.sort(function (a, b) {
            const aTime = Number((a && (a.updatedAt || a.createdAt)) || 0);
            const bTime = Number((b && (b.updatedAt || b.createdAt)) || 0);

            return aTime - bTime;
        });

        const firstRetainedIndex = Math.max(0, retainedEntries.length - maxHistoryEntries);

        for (let i = firstRetainedIndex; i < retainedEntries.length; i++) {
            const entry = normalize(retainedEntries[i]);

            // Old history should not reopen as a popup.
            entry.expiresAt = 0;

            const existingIndex = indexOfNotification(notifications, entry.id);

            if (existingIndex === -1) {
                notifications.append(entry);
            } else {
                const existing = notifications.get(existingIndex);

                const existingTime = Number(existing.updatedAt || existing.createdAt || 0);

                const incomingTime = Number(entry.updatedAt || entry.createdAt || 0);

                // Duplicate IDs can exist in old/corrupt history.
                // Keep the newest version.
                if (incomingTime >= existingTime) {
                    replaceModelEntry(notifications, existingIndex, entry);
                }
            }
        }

        pruneHistory();
        pruneHistoryImagePreviews();
        pruneHistoryAttachmentPreviews();
        markNotificationsChanged();

        if (probeStartMs)
            console.warn("SYNTAGMA_ARRAY_PROBE // notifications-history load"
                         + " scanned=" + entries.length
                         + " retained=" + retainedEntries.length
                         + " copyMs=" + copyMs
                         + " totalMs=" + (Date.now() - probeStartMs)
                         + " tsMs=" + Date.now());
        return entries.length > notifications.count;
    }

    FileView {
        id: historyFile

        path: Quickshell.dataPath("notifications-history.json")

        atomicWrites: true
        printErrors: true

        onLoaded: {
            const historyWasTrimmed = root.loadHistory();

            root.historyReady = true;
            if(root.historyStatus!=="parse-error"){root.historyCapacityPersisted=root.maxHistoryEntries;root.historyStatus = "ready";}

            if (historyWasTrimmed && root.historyEnabled && root.historyStatus!=="parse-error")
                root.saveHistory();
        }

        onLoadFailed: function (error) {
            root.historyReady = true;

            if (error === FileViewError.FileNotFound) {
                root.historyStatus = "new";

                root.saveHistory();
                return;
            }

            root.historyStatus = "load-error";
        }

        onSaved: {
            root.historyCapacityPersisted=root.historyCapacityWriting;
            root.historyStatus = "saved";
            root.finishHistoryRetention(true);
        }

        onSaveFailed: function (error) {
            root.historyStatus = "save-error";
            root.finishHistoryRetention(false);
        }
    }

    Timer {
        id: historySaveTimer

        interval: 1000
        repeat: false

        onTriggered: {
            root.saveHistory();
        }
    }

    // ===== FAVORITES STORAGE ====================================
    // Keep favorite identities without storing message bodies, and do not
    // mix preference state into DND/snooze policy records.

    function favoriteDocument() {
        const entries = [];
        for (let i = 0; i < favoriteSources.count; i++) {
            const entry = favoriteSources.get(i);
            entries.push({
                "appKey": String(entry.appKey || ""),
                "source": String(entry.source || ""),
                "sourceId": String(entry.sourceId || "")
            });
        }
        return {
            "version": favoriteVersion,
            "savedAt": Date.now(),
            "favorites": entries
        };
    }

    function scheduleFavoritesSave() {
        if (favoritesReady)
            favoritesSaveTimer.restart();
    }

    function saveFavorites() {
        if (!favoritesReady)
            return;
        favoritesStatus = "saving";
        favoritesFile.setText(JSON.stringify(favoriteDocument(), null, 4) + "\n");
    }

    function loadFavorites() {
        const raw = favoritesFile.text().trim();
        if (raw === "")
            return;
        let document;
        try {
            document = JSON.parse(raw);
        } catch (error) {
            favoritesStatus = "parse-error";
            return;
        }
        const entries = Array.isArray(document.favorites) ? document.favorites : [];
        favoriteSources.clear();
        for (let i = 0; i < entries.length; i++) {
            const row = entries[i] || {};
            const key = String(row.appKey || sourceKey(row.sourceId, row.source)).trim().toLowerCase();
            if (key === "" || favoriteIndex(key) !== -1)
                continue;
            favoriteSources.append({
                "appKey": key,
                "source": String(row.source || ""),
                "sourceId": String(row.sourceId || "")
            });
        }
        favoritesRevision += 1;
    }

    FileView {
        id: favoritesFile
        path: Quickshell.dataPath("notification-favorites.json")
        atomicWrites: true
        printErrors: true

        onLoaded: {
            root.loadFavorites();
            root.favoritesReady = true;
            if (root.favoritesStatus !== "parse-error")
                root.favoritesStatus = "ready";
        }

        onLoadFailed: function(error) {
            root.favoritesReady = true;
            if (error === FileViewError.FileNotFound) {
                root.favoritesStatus = "new";
                root.saveFavorites();
            } else {
                root.favoritesStatus = "load-error";
            }
        }

        onSaved: root.favoritesStatus = "saved"
        onSaveFailed: function(error) { root.favoritesStatus = "save-error"; }
    }

    Timer {
        id: favoritesSaveTimer
        interval: 250
        repeat: false
        onTriggered: root.saveFavorites()
    }

    // ===== POLICY STORAGE ======================================

    function policyDocument() {
        const policies = [];

        for (let i = 0; i < sourcePolicies.count; i++) {
            const policy = sourcePolicies.get(i);

            policies.push({
                "appKey": String(policy.appKey || ""),
                "source": String(policy.source || ""),
                "sourceId": String(policy.sourceId || ""),
                "dnd": policy.dnd === true,
                "snoozeUntil": Number(policy.snoozeUntil || 0),
                "blocked": policy.blocked === true
            });
        }

        return {
            "version": policyVersion,
            "savedAt": Date.now(),
            "defaultSnoozeDurationMs": Number(defaultSnoozeDurationMs),
            "startupPopupSeconds": StartupPolicy.timeout(startupPopupSeconds),
            "historyRetention": RetentionPolicy.policy(historyRetention),
            "reportAutomatic": {"weather":weatherReportAuto,"solar":solarReportAuto,"system":systemReportAuto},
            "githubFeed":{"enabled":githubFeedEnabled,"receipt":GitHubFeed.receipt(githubFeedReceipt)},
            "policies": policies
        };
    }

    function policyToJson() {
        return JSON.stringify(policyDocument(), null, 4) + "\n";
    }

    function schedulePolicySave() {
        if (!policyReady)
            return;

        policySaveTimer.restart();
    }

    function savePolicies() {
        if (!policyReady)
            return;

        policyStatus = "saving";
        policyFile.setText(policyToJson());
    }

    function loadPolicies() {
        const raw = policyFile.text().trim();

        if (raw === "")
            return false;

        let document;

        try {
            document = JSON.parse(raw);
        } catch (error) {
            policyStatus = "parse-error";
            return false;
        }

        startupPopupSeconds=StartupPolicy.timeout(document.startupPopupSeconds);
        historyRetention=RetentionPolicy.policy(document.historyRetention);
        githubFeedReceipt=GitHubFeed.receipt(document.githubFeed?.receipt);
        githubFeedEnabled=document.githubFeed?.enabled===true;
        const reportAuto=document.reportAutomatic;
        weatherReportAuto=reportAuto===undefined?true:reportAuto?.weather===true;
        solarReportAuto=reportAuto===undefined?true:reportAuto?.solar===true;
        // Older documents with Weather/Solar controls retain System auto-on.
        systemReportAuto=reportAuto?.system===undefined?true:reportAuto.system===true;
        const loadedDuration = Number(document.defaultSnoozeDurationMs || 24 * 60 * 60 * 1000);
        defaultSnoozeDurationMs = Math.max(60 * 1000, Math.min(30 * 24 * 60 * 60 * 1000, loadedDuration));

        const policies = Array.isArray(document.policies) ? document.policies : [];
        const now = Date.now();
        let pruned = false;

        sourcePolicies.clear();

        for (let i = 0; i < policies.length; i++) {
            const incoming = policies[i] || {};
            const key = String(incoming.appKey || sourceKey(incoming.sourceId, incoming.source)).trim().toLowerCase();
            const dnd = incoming.dnd === true;
            const blocked = incoming.blocked === true;
            const snoozeUntil = Number(incoming.snoozeUntil || 0);

            if (!blocked && !dnd && snoozeUntil <= now) {
                pruned = true;
                continue;
            }

            sourcePolicies.append({
                "appKey": key,
                "source": String(incoming.source || ""),
                "sourceId": String(incoming.sourceId || ""),
                "dnd": dnd,
                "snoozeUntil": dnd ? 0 : snoozeUntil,
                "blocked": blocked
            });
        }

        policyRevision += 1;

        return pruned;
    }

    FileView {
        id: policyFile

        path: Quickshell.dataPath("notification-policies.json")

        atomicWrites: true
        printErrors: true

        onLoaded: {
            const policyWasPruned = root.loadPolicies();

            root.policyReady = true;

            if (root.policyStatus !== "parse-error")
                root.policyStatus = "ready";

            root.reconcilePendingPolicyDeliveries();
            if (policyWasPruned && root.policyStatus !== "parse-error")
                root.savePolicies();
        }

        onLoadFailed: function (error) {
            root.policyReady = true;

            if (error === FileViewError.FileNotFound) {
                root.policyStatus = "new";
                root.savePolicies();
                root.reconcilePendingPolicyDeliveries();
                return;
            }

            root.policyStatus = "load-error";
            root.reconcilePendingPolicyDeliveries();
        }

        onSaved: {
            root.policyStatus = "saved";
        }

        onSaveFailed: function (error) {
            root.policyStatus = "save-error";
        }
    }

    Timer {
        id: policySaveTimer

        interval: 250
        repeat: false

        onTriggered: {
            root.savePolicies();
        }
    }

    Timer {
        interval: 60000
        repeat: true
        running: root.sourcePolicies.count > 0

        onTriggered: {
            root.expireSnoozes();
        }
    }

    // ===== SIMPLE PATH ==========================================

    function push(source, title, message) {
        appendNotification({
            "source": source,
            "title": title,
            "message": message
        });
    }

    // ===== RICH PATH ============================================

    function pushRich(notification) {
        appendNotification(notification);
    }

    // ===== EXTERNAL / CONVERTED PATH ============================

    function pushConverted(notification) {
        appendNotification(notification);
    }

    // ===== ACTIONS ==============================================

    function triggerAction(actionId, context) {
        NotificationsBackend.NotificationsActionRouter.route(actionId, context);
    }

    // ===== APOLLO DESTINATION ===================================
    // Route from the actual historical record. A caller supplies only the
    // event ID, not arbitrary destination fields, and saved events remain
    // navigable without storing native action objects.
    function apolloDestinationFor(eventId) {
        const id = String(eventId || "");
        if (id === "")
            return null;
        const index = indexOfNotification(notifications, id);
        if (index < 0)
            return null;
        const entry=notifications.get(index);
        const zoomSurface=ZoomIdentity.notificationSurface(entry,BrowserSiteIdentity);
        if (zoomSurface) return {widget:"camera",view:"zoom",surface:zoomSurface};
        return ApolloNotificationRoute.routeFor(entry);
    }

    // Explicit Bring Here on a Social-owned source enters the resident
    // owner instead of independently starting the desktop application.
    function requestSocialDestination(eventId) {
        const index = indexOfNotification(notifications, String(eventId || ""));
        if (index < 0) return false;
        const destination = ApolloNotificationRoute.socialRouteFor(notifications.get(index));
        if (!destination) return false;
        apolloNavigationRequested(destination);
        return true;
    }

    function hasApolloDestination(eventId) {
        return githubFeedDestination(eventId)!==""||apolloDestinationFor(eventId) !== null;
    }

    function githubFeedDestination(eventId) {
        const i=indexOfNotification(notifications,String(eventId||""));
        return i<0?"":GitHubFeed.destination(notifications.get(i));
    }
    function requestApolloDestination(eventId) {
        const githubUrl=githubFeedDestination(eventId);
        if(githubUrl!==""){Quickshell.execDetached(["xdg-open",githubUrl]);return true;}
        const destination = apolloDestinationFor(eventId);
        if (!destination)
            return false;
        apolloNavigationRequested(destination);
        return true;
    }

    // ===== SCROLL SPEED SETTINGS ================================
    function normalizeScrollSpeed(value) {
        const number = Number(value);
        if (!Number.isFinite(number))
            return 1.0;
        return Math.round(Math.max(0.5, Math.min(7.0, number)) * 10) / 10;
    }

    function setScrollSpeed(value) {
        if (scrollSpeedLocked)
            return false;
        const next = normalizeScrollSpeed(value);
        if (next === scrollSpeedMultiplier)
            return false;
        scrollSpeedMultiplier = next;
        scheduleScrollSettingsSave();
        return true;
    }

    function toggleScrollSpeedLock() {
        scrollSpeedLocked = !scrollSpeedLocked;
        scheduleScrollSettingsSave();
    }

    function scheduleScrollSettingsSave() {
        if (scrollSettingsReady)
            scrollSettingsSaveTimer.restart();
    }

    function saveScrollSettings() {
        if (!scrollSettingsReady)
            return;
        scrollSettingsFile.setText(JSON.stringify({
            "version": 1,
            "scrollSpeedMultiplier": scrollSpeedMultiplier,
            "scrollSpeedLocked": scrollSpeedLocked
        }, null, 2) + "\n");
    }

    function loadScrollSettings() {
        const raw = scrollSettingsFile.text().trim();
        if (raw === "")
            return;
        try {
            const document = JSON.parse(raw);
            if (!document || typeof document !== "object" || Array.isArray(document))
                return;
            if (document.scrollSpeedMultiplier !== undefined)
                scrollSpeedMultiplier = normalizeScrollSpeed(document.scrollSpeedMultiplier);
            scrollSpeedLocked = document.scrollSpeedLocked === true;
        } catch (error) {
            console.warn("Notifications scroll settings: invalid preferences; defaults retained");
        }
    }

    FileView {
        id: scrollSettingsFile
        path: Quickshell.dataPath("notification-scroll-settings.json")
        atomicWrites: true
        printErrors: true
        onLoaded: {
            root.loadScrollSettings();
            root.scrollSettingsReady = true;
        }
        onLoadFailed: function(error) {
            root.scrollSettingsReady = true;
            if (error !== FileViewError.FileNotFound)
                console.warn("Notifications scroll settings: could not load preferences");
        }
    }

    Timer {
        id: scrollSettingsSaveTimer
        interval: 250
        repeat: false
        onTriggered: root.saveScrollSettings()
    }

    // ===== EXPIRATION ===========================================

    function expireActiveNotifications() {
        // Close expired native notifications as well as fading the UI.
        // A displaced/suppressed popup cannot retain a native action forever.
        syncPopupExpirationHold();
        syncReplyFocusHold();
        expireExternalNotifications();
        const now = Date.now();

        for (let i = activeNotifications.count - 1; i >= 0; i--) {
            const entry = activeNotifications.get(i);

            if (Number(entry.expiresAt || 0) <= now)
                activeNotifications.remove(i);
        }
    }

    Timer {
        id: expiryTimer

        interval: 250
        repeat: true

        running: root.activeNotifications.count > 0
            || Object.keys(root.liveExternalNotifications).length > 0

        onTriggered: {
            root.expireActiveNotifications();
        }
    }
}
