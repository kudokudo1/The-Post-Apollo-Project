.pragma library

// Session-local per-shape presentation only. No global widget or look-store
// authority; absent format means the actual unmodified renderer defaults.
function defaults() {
    return {version:1,borderWidth:1,borderSwatchId:null,borderColor:null,
        headerPlacement:"off",dividerVisible:false};
}
function normalize(value) {
    if(!value || typeof value!=="object" || value.version!==1
            || Object.keys(value).sort().join(",")!=="borderColor,borderSwatchId,borderWidth,dividerVisible,headerPlacement,version"
            || !Number.isInteger(value.borderWidth) || value.borderWidth<0 || value.borderWidth>12
            || !["off","top","bottom"].includes(value.headerPlacement)
            || typeof value.dividerVisible!=="boolean")return null;
    const id=value.borderSwatchId, hex=value.borderColor;
    if (!(id===null && hex===null)
            && !(typeof id==="string" && /^[a-z][a-z0-9-]{0,63}$/.test(id)
                 && typeof hex==="string" && /^#[0-9A-Fa-f]{6}$/.test(hex)))return null;
    return {version:1,borderWidth:value.borderWidth,borderSwatchId:id,
        borderColor:hex===null?null:hex.toUpperCase(),
        headerPlacement:value.headerPlacement,dividerVisible:value.dividerVisible};
}
function isDefault(value) {
    const record=normalize(value);
    return !!record && JSON.stringify(record)===JSON.stringify(defaults());
}
function edited(current,changes) {
    return normalize(Object.assign({},normalize(current)||defaults(),changes));
}
function borderWidth(shape,scale,fallback) {
    const value=normalize(shape?.format);
    if(!value)return fallback;
    return value.borderWidth===0?0:Math.max(1,value.borderWidth*Math.max(0,scale));
}
function borderColor(shape,fallback) {
    return normalize(shape?.format)?.borderColor ?? fallback;
}

function hasDecoration(shape) {
    const value=normalize(shape?.format);
    return !!value && (value.headerPlacement!=="off" || value.dividerVisible);
}
