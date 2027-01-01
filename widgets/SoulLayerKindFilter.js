.pragma library

// View-only classification of the document owner's actual layer type. Mixed
// Artwork, Empty and guide/3D rows are not quietly recast as pixel or vector.
const choices=[
    {id:"pixel",label:"Image / pixel layers",detail:"Raster, image, coverage, halftone, fill and CMYK print"},
    {id:"adjustment",label:"Adjustment layers",detail:"Actual editable adjustment layers"},
    {id:"text",label:"Text layers",detail:"Dedicated editable text layers"},
    {id:"vector",label:"Vector layers",detail:"Actual editable vector paths and shapes"},
    {id:"file",label:"File Object layers",detail:"Retained-source File Objects (Soul's smart-object equivalent)"}
];
function categoryForType(type){
    if(["Raster","Tiled Raster","Image","8-bit","1-bit","Halftone","Fill","CMYK Print"].includes(type))return "pixel";
    if(type==="Adjustment")return "adjustment";
    if(type==="Text")return "text";
    if(type==="Vector")return "vector";
    if(/^File Object R[1-9]\d*$/.test(type))return "file";
    return "";
}
function toggle(filters,id){
    if(id==="all")return [];
    if(!choices.some(c=>c.id===id))return filters;
    return filters.includes(id)?filters.filter(x=>x!==id):filters.concat([id]);
}
function project(rows,layers,folders,typeFor,filters,selected){
    if(!filters.length)return {rows:rows,context:[],matchCount:layers.length};
    const matched=new Set(layers.filter(l=>filters.includes(categoryForType(typeFor(l)))).map(l=>l.id));
    const kept=new Set(),matchesAndParents=new Set();
    const byLayer=new Map(layers.map(l=>[l.id,l])),byFolder=new Map(folders.map(f=>[f.id,f]));
    function include(set,id){
        const seen=new Set();
        while(id&&!seen.has(id)&&seen.size<=8){
            const l=byLayer.get(id),f=byFolder.get(id);if(!l&&!f)break;
            set.add(id);seen.add(id);id=l?l.folderId??"":f.parentId??"";
        }
    }
    for(const id of matched)include(matchesAndParents,id);
    for(const id of matchesAndParents)kept.add(id);
    // Active and additive selection remain actionable; keep their exact row
    // and ancestors as labelled context rather than conceal a mutation target.
    for(const id of selected)include(kept,id);
    return {rows:rows.filter(r=>kept.has(r.id)),context:[...kept].filter(id=>!matchesAndParents.has(id)),matchCount:matched.size};
}
