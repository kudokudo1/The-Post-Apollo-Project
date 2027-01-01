.pragma library

// Only installed DesktopEntry identities. A duplicate is not a launch target.
function validId(id) {
    return typeof id==="string" && id.length<=128 && /^[A-Za-z][A-Za-z0-9._+-]*$/.test(id);
}
function build(applications,favoriteKeys,presentationForEntry) {
    const entries=Array.from(applications??[]), favorites=new Set(favoriteKeys??[]);
    const counts=new Map();
    for(const e of entries)if(e&&!e._hiddenCommand&&validId(e.id))counts.set(e.id,(counts.get(e.id)??0)+1);
    const rows=[];
    for(const e of entries){
        if(!e||e._hiddenCommand||counts.get(e.id)!==1)continue;
        const rawName=String(e.name??"").trim(), favorite=favorites.has(e.id);
        if(!rawName)continue;
        const presentation=typeof presentationForEntry==="function"?presentationForEntry(e):null;
        const name=String(presentation?.name||rawName).trim();
        if(!name)continue;
        const hay=[name,rawName,presentation?.searchAlias??"",e.genericName??"",e.comment??"",e.keywords??""].join(" ").toLowerCase();
        rows.push({id:e.id,name,favorite,hay});
    }
    rows.sort((a,b)=>(Number(b.favorite)-Number(a.favorite))||a.name.localeCompare(b.name)||a.id.localeCompare(b.id));
    return rows;
}
function filter(catalog,mode,query) {
    const q=String(query??"").trim().toLowerCase();
    return catalog.filter(row=>(mode!=="FAVORITES"||row.favorite)&&(!q||row.hay.includes(q)));
}
function exactIndex(id,rows) {
    if(!validId(id))return -1;
    let found=-1;
    for(let i=0;i<rows.length;i++)if(rows[i]?.id===id){if(found>=0)return -1;found=i;}
    return found;
}
