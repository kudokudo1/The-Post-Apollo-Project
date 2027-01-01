pragma Singleton

import QtQuick
import "YouTubeNotificationMedia.js" as YouTubeMedia
import Quickshell
import Quickshell.Services.Notifications
import "BrowserSiteIdentity.js" as BrowserSiteIdentity
import "NotificationScopePolicy.js" as NotificationScopePolicy
import "NotificationAttachmentPreview.js" as AttachmentPreview
import "NotificationNativeIcon.js" as NativeIcon
import "NotificationGroupMedia.js" as GroupMedia

Singleton {
    id: root

    // Freedesktop clients MAY provide a category hint. Keep the original
    // standard category (email.arrived, im.received, network.error, etc.)
    // so the hub can classify without guessing from message text.
    function categoryFor(notification) {
        const hints = notification.hints || {};
        const category = hints["category"];

        const original=typeof category === "string" && category.trim() !== "" ? category : "generic";
        return NativeIcon.effectiveCategory(original,notification.appName,notification.appIcon,notification.actions);
    }

    // The QsNotification exposes the freedesktop urgency level as an enum.
    // Critical belongs in the Warning severity view regardless of its source.
    function severityFor(notification) {
        if (notification.urgency === NotificationUrgency.Critical)
            return "critical";

        if (notification.urgency === NotificationUrgency.Low)
            return "low";

        return "normal";
    }

    function convert(notification) {
        const website = BrowserSiteIdentity.fromNotification(notification);
        // Namespaced, sender-declared structured hints only. Vesktop and
        // other apps may omit these; never infer a server/person from body.
        const scope = NotificationScopePolicy.scopeFromHints(notification.hints || {});
        const source=String(notification.appName||notification.desktopEntry||"UNKNOWN APP");
        const messageDelivery=NativeIcon.isMessageDelivery(root.categoryFor(notification),source,notification.appIcon,notification.actions);
        const youtube=YouTubeMedia.normalize((notification.hints||{})["x-post-apollo-youtube-media-v1"],website.host);
        const attachment=AttachmentPreview.normalize((notification.hints||{})["x-post-apollo-attachment-previews-v1"],root.categoryFor(notification));
        const avatar=NativeIcon.blueFerryContactAvatar(source,messageDelivery,notification.hints||{},notification.image);
        const message=messageDelivery||notification.hasInlineReply===true||!!GroupMedia.group(scope);
        return {
            // A missing desktop entry is legitimate, especially for browsers.
            // Keep the sender's actual app name; policy keys continue to use
            // the original desktopEntry when one was provided.
            "source": String(notification.appName || notification.desktopEntry || "UNKNOWN APP"),
            "sourceId": String(notification.desktopEntry || ""),
            // Website identity is optional display metadata, not the policy
            // key or category. No title/message parsing outside Chromium's
            // explicit origin context prefix.
            "website": website.label,
            "websiteHost": website.host,
            "websiteIcon": website.icon,
            "youtubeMediaJson": youtube,
            "context": { "notificationScope": scope },
            // Ephemeral selector only, never persisted or used as reply authority.
            "phoneProfileHint": NativeIcon.blueFerryProfileHint(source,notification.appIcon,notification.hints||{}),
            "title": notification.summary,
            "message": notification.body,
            "originalTitle": notification.summary,
            "originalMessage": notification.body,
            "appIcon": notification.appIcon,
            "image": notification.image,
            "messagePresentation":message,
            "groupMediaJson":GroupMedia.normalize((notification.hints||{})["x-post-apollo-group-media-v1"],scope),
            "messageAvatarProvided":avatar,
            "nativeBodyMedia":NativeIcon.bodyMedia(website.host,message,avatar,notification.image,!!attachment,!!YouTubeMedia.parse(youtube,website.host)?.videoThumbnailPng),
            "inlineReplyOffered":notification.hasInlineReply===true,
            // Sender must explicitly provide the typed message thumbnail
            // envelope; notification.image may be a contact avatar.
            "attachmentPreviewJson": attachment,
            "category": root.categoryFor(notification),
            "severity": root.severityFor(notification)
        };
    }
}
