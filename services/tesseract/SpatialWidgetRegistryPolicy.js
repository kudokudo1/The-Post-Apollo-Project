.pragma library

// Registration identity is a shell-local UI key, not native authority.
function validId(value) {
    return typeof value === "string" && /^[a-z][a-z0-9-]{0,63}$/.test(value);
}
function unique(entries, id) {
    if (!validId(id)) return null;
    var matches = entries.filter(function(e) { return e && e.widgetId === id; });
    return matches.length === 1 ? matches[0] : null;
}
function number(v) { return typeof v === "number" && Number.isFinite(v); }
function rect(x, y, width, height) {
    if (![x,y,width,height].every(number) || width <= 0 || height <= 0) return null;
    return {x:Math.round(x), y:Math.round(y), width:Math.round(width), height:Math.round(height)};
}

// These are the owner's current requested layer-shell coordinates, NOT an
// authoritative native placement receipt. Do not infer them for proxy windows.
function layerRect(w) {
    if (!w || !w.screen || !w.anchors || !w.margins) return null;
    var s=w.screen, a=w.anchors, m=w.margins;
    var width=w.width, height=w.height;
    if (![s.x,s.y,s.width,s.height,width,height,m.left,m.right,m.top,m.bottom].every(number)
            || s.width<=0 || s.height<=0) return null;
    var x=a.left ? s.x+m.left : a.right ? s.x+s.width-width-m.right : s.x+(s.width-width)/2;
    var y=a.top ? s.y+m.top : a.bottom ? s.y+s.height-height-m.bottom : s.y+(s.height-height)/2;
    return rect(x,y,width,height);
}
function observe(id, name, owner, mode) {
    var open=!!owner && owner.menuOpen===true;
    var visible=open && owner.visible===true;
    var box=null, source="unavailable";
    if (visible && mode==="layer") {
        box=layerRect(owner);
        if (box) source="requested";
    } else if (visible && mode==="social" && owner.sharedPositionReady===true) {
        box=rect(owner.sharedPanelX,owner.sharedPanelY,owner.sharedPanelWidth,owner.sharedPanelHeight);
        if (box) source="owner-reported";
    }
    return {id:id,name:name,open:open,visible:visible,
            output:mode==="layer" && owner && owner.screen ? String(owner.screen.name) : "",
            outputRect:mode==="layer" && owner && owner.screen
                ? rect(owner.screen.x,owner.screen.y,owner.screen.width,owner.screen.height) : null,
            rect:box,source:source};
}
function rows(entries) {
    return entries.filter(function(e){return e && validId(e.widgetId);}).map(function(e){
        if (!unique(entries,e.widgetId))
            return {id:e.widgetId,name:e.displayName,open:false,visible:false,
                    output:"",outputRect:null,rect:null,source:"ambiguous"};
        return e.observation;
    });
}
