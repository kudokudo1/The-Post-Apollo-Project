.pragma library

// Session-local per-shape presentation only. No global widget or look-store
// authority; absent format means the actual unmodified renderer defaults.
function defaults() {
    return {version:2,borderWidth:1,borderSwatchId:null,borderColor:null,
        headerPlacement:"off",dividerVisible:false,headerSize:16,headerInset:12,headerGap:6,dividerThickness:1,dividerLength:100,dividerPattern:"solid",repeatCount:8,markSize:55,endpoint:"none",dividerGlow:false};
}
function normalize(value) {
    if(!value || typeof value!=="object")return null;
    const legacy="borderColor,borderSwatchId,borderWidth,dividerVisible,headerPlacement,version";
    if(value.version===1 && Object.keys(value).sort().join(",")===legacy)
        value=Object.assign(defaults(),value,{version:2});
    if(value.version!==2 || Object.keys(value).sort().join(",")!==Object.keys(defaults()).sort().join(",")
            || !["off","top","bottom"].includes(value.headerPlacement)
            || typeof value.dividerVisible!=="boolean" || typeof value.dividerGlow!=="boolean"
            || !["solid","dash","dot","wave","star","double","zigzag"].includes(value.dividerPattern)
            || !["none","diamond","star","cap"].includes(value.endpoint))return null;
    const bounds={borderWidth:[0,12],headerSize:[8,36],headerInset:[0,36],headerGap:[0,36],
        dividerThickness:[1,8],dividerLength:[10,100],repeatCount:[2,24],markSize:[15,90]};
    for(const key of Object.keys(bounds))if(!Number.isInteger(value[key])
        || value[key]<bounds[key][0] || value[key]>bounds[key][1])return null;
    const id=value.borderSwatchId, hex=value.borderColor;
    if (!(id===null && hex===null)
            && !(typeof id==="string" && /^[a-z][a-z0-9-]{0,63}$/.test(id)
                 && typeof hex==="string" && /^#[0-9A-Fa-f]{6}$/.test(hex)))return null;
    return Object.assign(defaults(),value,{borderColor:hex===null?null:hex.toUpperCase()});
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
