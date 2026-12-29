.pragma library

// Session-local per-shape presentation only. No global widget or look-store
// authority; absent format means the actual unmodified renderer defaults.
function defaults() {
    return {version:2,borderWidth:1,borderSwatchId:null,borderColor:null,
        headerPlacement:"off",dividerVisible:false,headerSize:16,headerInset:12,headerGap:6,dividerThickness:1,dividerLength:100,dividerPattern:"solid",repeatCount:8,markSize:55,endpoint:"none",dividerGlow:false};
}
function validTitle(title) {
    if(typeof title!=="string" || title.length<1 || title.length>64 || !title.trim().length
        || /[\x00-\x1f\x7f-\x9f\u2028\u2029]/.test(title))return false;
    // JSON/native owner requires actual Unicode scalars, never isolated
    // surrogate halves. Units match the compact Qt TextInput length.
    for(let i=0;i<title.length;i++){
        const code=title.charCodeAt(i);
        if(code>=0xD800&&code<=0xDBFF){
            const next=title.charCodeAt(++i);if(!(next>=0xDC00&&next<=0xDFFF))return false;
        }else if(code>=0xDC00&&code<=0xDFFF)return false;
    }
    return true;
}
function normalizeSubheaders(list) {
    if(!Array.isArray(list)||list.length<1||list.length>6)return null;
    const seen=new Set(), result=[];
    for(const row of list) {
        if(!row||typeof row!=="object"||Object.keys(row).sort().join(",")!=="divider,gap,id,placement,size,title"
            ||typeof row.id!=="string"||!/^subheader-[1-6]$/.test(row.id)||seen.has(row.id)
            ||!validTitle(row.title)||!["top","bottom"].includes(row.placement)
            ||!Number.isInteger(row.size)||row.size<8||row.size>28
            ||!Number.isInteger(row.gap)||row.gap<0||row.gap>24||typeof row.divider!=="boolean")return null;
        seen.add(row.id);result.push({id:row.id,title:row.title,placement:row.placement,size:row.size,gap:row.gap,divider:row.divider});
    }
    return result;
}
function normalize(value) {
    if(!value || typeof value!=="object")return null;
    const legacy="borderColor,borderSwatchId,borderWidth,dividerVisible,headerPlacement,version";
    if(value.version===1 && Object.keys(value).sort().join(",")===legacy)
        value=Object.assign(defaults(),value,{version:2});
    const v3=value.version===3;
    const fields=Object.keys(defaults()).concat(v3?["subheaders"]:[]).sort().join(",");
    const subheaders=v3?normalizeSubheaders(value.subheaders):null;
    if((value.version!==2&&!v3)||(v3&&!subheaders)||Object.keys(value).sort().join(",")!==fields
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
    const out=Object.assign(defaults(),value,{borderColor:hex===null?null:hex.toUpperCase()});
    if(v3)out.subheaders=subheaders;
    return out;
}
function isDefault(value) {
    const record=normalize(value);
    return !!record && JSON.stringify(record)===JSON.stringify(defaults());
}
function edited(current,changes) {
    const next=Object.assign({},normalize(current)||defaults(),changes);
    if(Object.prototype.hasOwnProperty.call(changes,"subheaders")){
        if(Array.isArray(changes.subheaders)&&changes.subheaders.length===0){
            delete next.subheaders;next.version=2;
        }else next.version=3;
    }
    return normalize(next);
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
    return !!value && (value.headerPlacement!=="off" || value.dividerVisible || !!value.subheaders?.length);
}


// Inward rows are positioned independently from immutable main header
// and divider geometry. Never overlap main chrome or opposite stack.
// A shape too small to contain all rows hides overflowing rows without
// deleting their draft records; growth restores the same titles.
function subheaderLayout(format,height,scale,safeY,headerTop,headerHeight,dividerY,dividerHeight) {
    const rows=format?.subheaders||[];
    let top=safeY,bottom=height-safeY,topEnd=bottom,bottomStart=top;
    const gap=(format?.headerGap??6)*scale;
    if(format?.headerPlacement==="top")top=Math.max(top,headerTop+headerHeight+gap);
    if(format?.headerPlacement==="bottom")bottom=Math.min(bottom,headerTop-gap);
    if(format?.dividerVisible){
        if(format.headerPlacement==="top")top=Math.max(top,dividerY+dividerHeight+gap);
        else if(format.headerPlacement==="bottom")bottom=Math.min(bottom,dividerY-gap);
        else {topEnd=Math.min(topEnd,dividerY-gap);bottomStart=Math.max(bottomStart,dividerY+dividerHeight+gap);}
    }
    topEnd=Math.min(topEnd,bottom);bottomStart=Math.max(bottomStart,top);
    if(rows.some(r=>r.placement==="top")&&rows.some(r=>r.placement==="bottom")){
        const mid=(top+bottom)/2;topEnd=Math.min(topEnd,mid);bottomStart=Math.max(bottomStart,mid);
    }
    const result=[];
    for(const row of rows){
        const rowHeight=Math.max(1,(row.size+6)*scale);
        const offset=row.gap*scale;
        const line=row.divider?Math.max(1,scale):0;
        const h=rowHeight+line;
        let y,show;
        if(row.placement==="top"){
            y=top+offset;show=y+h<=topEnd; if(show)top=y+h;
        }else{
            y=bottom-offset-h;show=y>=bottomStart;if(show)bottom=y;
        }
        result.push({row:row,y:y,height:h,rowHeight:rowHeight,line:line,visible:show});
    }
    return result;
}
