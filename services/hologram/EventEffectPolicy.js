// Typed data only. Scope is the real presentation owner, not a widget label.
// Keep source payloads independent, with no executable code or arbitrary file.
function keys(value, expected) {
    if (value === null || typeof value !== "object" || Array.isArray(value)) return false;
    const actual = Object.keys(value);
    return actual.length === expected.length && expected.every(k=>Object.prototype.hasOwnProperty.call(value,k));
}
function validId(value) {
    return typeof value === "string" && /^[a-z][a-z0-9-]{0,47}$/.test(value);
}
function capability(scope, event, effect) {
    return scope === "action-button" && (event === "hover" || event === "press")
        && (effect === "glow" || effect === "sound");
}
function normalize(value) {
    if (!keys(value, ["version","target","effects"]) || value.version !== 1
            || !keys(value.target, ["scope","id"]) || !validId(value.target.id)
            || value.target.scope !== "action-button" || !Array.isArray(value.effects)
            || value.effects.length > 4) return null;
    const out = [], seen = {};
    for (const assignment of value.effects) {
        if (!keys(assignment, ["event","effect","recipe"])
                || !capability(value.target.scope, assignment.event, assignment.effect)) return null;
        const key = assignment.event + ":" + assignment.effect;
        if (seen[key]) return null;
        seen[key] = true;
        const r = assignment.recipe;
        let recipe;
        if (assignment.effect === "glow") {
            if (!keys(r, ["color","opacity"]) || typeof r.color !== "string"
                    || !/^#[0-9a-fA-F]{6}$/.test(r.color) || !Number.isFinite(r.opacity)
                    || r.opacity < 0 || r.opacity > 1) return null;
            recipe = {color:r.color.toUpperCase(), opacity:r.opacity};
        } else {
            if (!keys(r, ["kind"]) || r.kind !== "semantic-interface-feedback") return null;
            recipe = {kind:r.kind};
        }
        out.push({event:assignment.event,effect:assignment.effect,recipe:Object.freeze(recipe)});
    }
    return Object.freeze({version:1,target:Object.freeze({scope:value.target.scope,id:value.target.id}),
        effects:Object.freeze(out.map(a=>Object.freeze(a)))});
}
function recipe(record,event,effect) {
    if (!record) return null;
    const item=record.effects.find(a=>a.event===event && a.effect===effect);
    return item ? item.recipe : null;
}
if (typeof module !== "undefined") module.exports={normalize,capability,recipe};
