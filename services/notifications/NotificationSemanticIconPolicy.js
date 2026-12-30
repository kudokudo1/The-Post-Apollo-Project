.pragma library
.import "StartupNotificationPolicy.js" as Startup
.import "WeatherNotificationPresentation.js" as Weather

// Semantic roles are computed only from the existing admitted internal event
// shapes. Never trust a caller's arbitrary iconRole or map arbitrary titles.
// Provider avatar/photo data remains separate from current fallback artwork.
function roleFor(record){
    const r=record||{},c=r.context||{};
    if(Startup.isStartup(r))return "apollo-reload";
    if(r.sourceId==="weather-brief"&&r.category==="internal"&&c.eventType==="weather-daily-report"
        &&/^\d{4}-\d{2}-\d{2}$/.test(String(c.localDay||""))&&r.id==="apollo-weather-report-"+c.localDay
        &&Weather.describe(r.sourceId,r.category,c,r.metrics)?.kind==="weather")return "weather-condition";
    if(r.messagePresentation===true||["im.received","message"].includes(String(r.category||"").toLowerCase()))return "message-signal";
    return "";
}
function internalRole(role){return role==="apollo-reload"||role==="weather-condition";}
