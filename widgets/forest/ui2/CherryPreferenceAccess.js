// Local UI preferences, not model or inference authority.
function observe(P,F,trees,committed,status,busy,inventoryStatus,models,scanning,fixtureOnly) {
    if (fixtureOnly || busy || scanning) return null;
    const checked=P.normalizeTrees(trees);
    if (!checked) return null;
    const ready=status==="READY" && !!committed
        && Number.isSafeInteger(committed.revision) && committed.revision>=0
        && !!P.normalizeTrees(committed.trees);
    // Revision zero without a receipt is a display sentinel; only LOAD allowed.
    const revision=ready?committed.revision:0;
    const names=[];
    const reachable=inventoryStatus==="REACHABLE" && Array.isArray(models) && models.length<=256;
    if (reachable) for (const row of models) {
        if (!row || !F.installed(inventoryStatus,models,row.name)
                || names.some(m=>m.name===row.name)) return null;
        names.push(Object.freeze({name:row.name}));
    }
    const actions=ready?["FORM","REASONING","SPOKEN_REPLIES","CLEAR_SMALL","CLEAR_BIG"]:["LOAD"];
    if (ready && reachable && names.length) actions.push("SMALL","BIG");
    if (ready && !P.same(checked,committed.trees)) actions.push("SAVE");
    for (const key of Object.keys(checked)) Object.freeze(checked[key]);
    return Object.freeze({revision:revision,trees:Object.freeze(checked),
        inventoryStatus:reachable?"REACHABLE":"NOT_CHECKED",
        models:Object.freeze(names),actions:Object.freeze(actions)});
}
// Read-only playback preference predicate. This is not a mutation grant,
// reply receipt, lease verification or audio authorization.
function spokenReplyCurrent(current,observation,revision,storeReady) {
    return storeReady===true && !!current && current===observation
        && Number.isSafeInteger(revision) && revision>=0 && current.revision===revision
        && !!current.trees && !!current.trees.CHERRY
        && current.trees.CHERRY.spokenReplies===true;
}
function plan(P,F,current,observation,revision,action,value) {
    if (!current || current!==observation || revision!==current.revision
            || current.actions.indexOf(action)<0) return null;
    if (action==="SAVE" || action==="LOAD")
        return value===null?{kind:action}:null;
    const next=P.normalizeTrees(current.trees);
    if (!next) return null;
    const cherry=next.CHERRY;
    if (action==="FORM" && F.validForm(value)) cherry.form=value;
    else if (action==="REASONING" && Number.isInteger(value) && value>=0 && value<=3)
        cherry.reasoning=value;
    else if (action==="SPOKEN_REPLIES" && typeof value==="boolean")
        cherry.spokenReplies=value;
    else if ((action==="CLEAR_SMALL" || action==="CLEAR_BIG") && value===null)
        cherry[action==="CLEAR_SMALL"?"small":"big"]="";
    else if ((action==="SMALL" || action==="BIG")
            && F.installed(current.inventoryStatus,current.models,value))
        cherry[action.toLowerCase()]=value;
    else return null;
    return P.same(next,current.trees)?null:{kind:"EDIT",trees:next};
}
