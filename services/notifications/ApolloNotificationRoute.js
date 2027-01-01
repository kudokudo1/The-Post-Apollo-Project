.pragma library

// Pure, allowlisted destination resolver. An Apollo notification may choose
// a known UI surface from structured producer metadata only. Never execute
// a title, body, repository slug, Room ID, URL, or arbitrary action string.
function text(value) {
    return String(value === undefined || value === null ? "" : value).trim();
}

// Local navigation only. Exact native desktop IDs (or BlueFerry's actual
// no-desktop-entry sender signature) can select a fixed Social surface.
// A sender label or declared scope is NOT permission to read/send or choose
// a conversation. Browser notifications retain their original callbacks.
function socialRouteFor(entry) {
    if (!entry || text(entry.websiteHost) !== "") return null;
    const id = text(entry.sourceId).toLowerCase().replace(/\.desktop$/, "");
    const source = text(entry.source).toLowerCase();
    // Explicit installed identity, or BlueFerry's actual desktop-ID-less
    // freedesktop producer signatures. All routes remain navigation only.
    if (id === "blueferry" || (id === "" && source === "blueferry"
            && ["phone-symbolic","call-missed-symbolic","call-start","battery-caution"].includes(text(entry.appIcon))))
        return {widget: "social", view: "phone"};
    if (["vesktop", "dev.vencord.vesktop", "discord", "com.discordapp.discord"].includes(id))
        return {widget: "social", view: "discord"};
    return null;
}

function routeFor(entry) {
    if (!entry)
        return null;
    const social = socialRouteFor(entry);
    if (social) return social;
    const id = text(entry.sourceId);
    const ctx = entry.context && typeof entry.context === "object"
        ? entry.context : {};
    const event = text(ctx.eventType);

    // Clock alarms use the stored resource ID and occurrence witness, not
    // the user-editable title. An old notification can only open a still-
    // existing saved alarm; TimeW itself checks that identity again.
    if (id === "clock-alarm" && event === "alarm-rang") {
        const alarmId = ctx.alarmId;
        const startedMs = ctx.ringStartedAtMs;
        if (Number.isSafeInteger(alarmId) && alarmId > 0
                && alarmId <= 2147483647
                && Number.isSafeInteger(startedMs) && startedMs > 0
                && text(ctx.resourceId) === "alarm-" + alarmId
                && text(ctx.origin) === "apollo"
                && text(ctx.domain) === "system"
                && text(entry.id) === "apollo-clock-alarm-" + alarmId
                                     + "-" + startedMs)
            return { widget: "time", view: "alarm", alarmId: alarmId };
        return null;
    }

    if (id === "cpu-plus-diagnostics" && event === "diagnostic-result") {
        const reportId = ctx.reportId;
        if (["memory", "inventory", "threads", "census", "storage", "appcontrol", "hostcpu", "gpu", "diskio", "swapio", "netio"].indexOf(ctx.reportKind) >= 0
                && typeof reportId === "string" && reportId.length <= 128
                && /^[a-z0-9]+-[a-z0-9]+-[a-z0-9]+-[1-9][0-9]*$/.test(reportId)
                && ctx.origin === "apollo" && ctx.domain === "system"
                && entry.id === "apollo-cpu-diag-" + reportId)
            return {widget: "cpu", view: "diagnostics", reportKind: ctx.reportKind,
                    reportId: reportId};
        return null;
    }

    if (id === "cpu-plus" && event === "hardware-thermal-limit")
        return { widget: "cpu", mode: "thermal", subMode: "temp" };
    if (id === "cpu-plus-fan-health"
            && (event === "fan-rpm-recovered" || event.startsWith("fan-rpm-")))
        return { widget: "cpu", mode: "thermal", subMode: "fan" };
    if (id === "cpu-plus-system" && event === "system-observation-report")
        return { widget: "cpu", mode: "system", subMode: "ALL" };
    if (id === "cpu-plus-telemetry-health"
            && (event === "cpu-monitor-unavailable" || event === "cpu-monitor-restored"))
        return { widget: "cpu", mode: "system", subMode: "ALL" };
    if (id === "cpu-plus-app-support"
            && ["app-support-timeout","app-support-pending-cleared"].includes(event)
            && ctx.origin === "apollo" && ctx.domain === "system"
            && ctx.resourceId === "gtk-file-picker"
            && ctx.serviceUnit === "xdg-desktop-portal-gtk.service")
        return event==="app-support-timeout"
            ? {widget:"cpu",mode:"kill",appSupportService:"gtk-file-picker"}
            : {widget:"cpu",mode:"kill"}; // navigation only, never a restart
    if (id === "cpu-plus-resource-pressure" && event.startsWith("resource-pressure-")) {
        const metric = text(ctx.metric).toLowerCase();
        const subMode = metric === "memory" ? "MEMORY"
            : metric === "storage" ? "STORAGE"
            : metric === "swap" ? "SWAP" : "ALL";
        return { widget: "cpu", mode: "system", subMode: subMode };
    }

    if (id === "weather-brief" && event === "weather-daily-report")
        return { widget: "weather", view: "ground" };
    if (id === "weather-station" && event === "aqi-unhealthy-transition")
        return { widget: "weather", view: "ground" };
    if (id === "weather-station-nws" && event.startsWith("nws-"))
        return { widget: "weather", view: "ground" };
    if (id === "weather-space" && event === "solar-daily-report")
        return { widget: "weather", view: "space" };
    if (id === "weather-space-storm" && event.startsWith("geomagnetic-storm-"))
        return { widget: "weather", view: "space" };

    if (id === "hospital" && event === "room-reports-newly-listed") {
        const team = text(ctx.roomId);
        // Filter only; never rebind the live Room/Patient based on a stale
        // notification. The established Hospital-wide Reports view handles it.
        return { widget: "hospital", view: "reports",
                 team: team.length <= 128 ? team : "" };
    }
    if (id === "hospital" && event !== "")
        return { widget: "hospital", view: "reception" };

    if (id === "git-local-journal" && event.startsWith("git-journal-"))
        return { widget: "git", view: "operations" };
    if (id === "github" && event === "github-notification-feed") return null;
    if (id === "github" && event !== "") {
        const slug = text(ctx.repository);
        const number = Number(ctx.pullRequestNumber || 0);
        if (/^[a-zA-Z0-9_.-]+\/[a-zA-Z0-9_.-]+$/.test(slug)
                && Number.isSafeInteger(number) && number > 0)
            return { widget: "git", view: "pull", repository: slug, number: number };
        if (Number(ctx.issueNumber || 0) > 0)
            return { widget: "git", view: "issues" };
        return { widget: "git", view: "github" };
    }

    if (id === "notifications-storage-health"
            && event.startsWith("notification-"))
        return { widget: "notifications", view: "system" };

    return null;
}
