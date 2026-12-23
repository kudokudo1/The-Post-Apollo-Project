.pragma library
// H7 pilot: declarative interface feedback only. No IO or sound authority.
var category = "interface-feedback";
var events = Object.freeze({
    hover: Object.freeze({asset: "interface-hover", cooldown: 250}),
    press: Object.freeze({asset: "interface-press", cooldown: 130})
});
var gainLimit = .35;

function exact(value, keys) {
    if (!value || typeof value !== "object" || Array.isArray(value)) return false;
    var a=Object.keys(value).sort(), b=keys.slice().sort();
    return a.length===b.length && a.every(function(k,i){return k===b[i];});
}
function unit(x) { return typeof x === "number" && Number.isFinite(x) && x>=0 && x<=1; }
function defaultProfile() {
    // Disabled by default; explicit preview does not change this preference.
    return {version:1, enabled:false, muted:false, gain:.18,
        categories:{"interface-feedback":{muted:false,gain:1}}};
}
function normalize(value) {
    if (!exact(value,["version","enabled","muted","gain","categories"]) || value.version!==1
        || typeof value.enabled!=="boolean" || typeof value.muted!=="boolean" || !unit(value.gain)
        || !exact(value.categories,[category])) return null;
    var c=value.categories[category];
    if (!exact(c,["muted","gain"]) || typeof c.muted!=="boolean" || !unit(c.gain)) return null;
    return Object.freeze({version:1,enabled:value.enabled,muted:value.muted,gain:value.gain,
        categories:Object.freeze({"interface-feedback":Object.freeze({muted:c.muted,gain:c.gain})})});
}
function admit(raw, event, preview, busy, cooldown) {
    var profile=normalize(raw);
    if (!profile || typeof preview!=="boolean") return {ok:false,reason:"INVALID_PROFILE"};
    // Do not infer operation success from a click or accept a path/command.
    if (typeof event!=="string" || !Object.prototype.hasOwnProperty.call(events,event))
        return {ok:false,reason:"UNSUPPORTED_EVENT"};
    if (!preview && !profile.enabled) return {ok:false,reason:"DISABLED"};
    var c=profile.categories[category], gain=Math.min(gainLimit,profile.gain*c.gain);
    if (profile.muted || c.muted || gain===0) return {ok:false,reason:"MUTED"};
    if (busy) return {ok:false,reason:"BUSY"};
    if (cooldown) return {ok:false,reason:"RATE_LIMIT"};
    return {ok:true,category:category,event:event,asset:events[event].asset,
        cooldown:events[event].cooldown,gain:gain};
}
