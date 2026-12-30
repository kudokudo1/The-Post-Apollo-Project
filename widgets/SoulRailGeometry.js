.pragma library
// The actual rail and the prospective drop use identical axial geometry.
function railInset(cross){return Math.max(0,Math.min(5,Math.floor((cross-16)/2)));}
function railGeometry(horizontal,width,height,tools,panes,hasSpecial,toolLookup){
    const inset=railInset(horizontal?height:width);
    const contentExtent=Math.max(0,horizontal?tools.reduce((sum,id)=>sum+(toolLookup(id).glyph?28:64)+2,0)-2:tools.length*26-2);
    const desired=contentExtent+2*inset+2;
    const axis=horizontal?width:height;
    const toolLength=tools.length===0?0:(panes.length||hasSpecial)?Math.min(desired,axis*.45):axis;
    const separation=(panes.length||hasSpecial)&&toolLength>0?3:0;
    const specialStart=toolLength+separation;
    const specialLength=hasSpecial?Math.max(0,Math.min(240,(height-specialStart)*(panes.length?.32:1))):0;
    const paneStart=specialStart+specialLength+(panes.length&&specialLength>0?3:0);
    return {desired,contentExtent,inset,toolLength,separation,specialStart,specialLength,paneStart};
}
function paneGeometry(ids,length,fixed,weight){
    const usableLength=Math.max(0,length-Math.max(0,ids.length-1)*5);
    const fixedIds=ids.filter(id=>fixed(id)!==null),autoIds=ids.filter(id=>fixed(id)===null);
    const fixedTotal=fixedIds.reduce((sum,id)=>sum+fixed(id),0);
    const autoWeight=autoIds.reduce((sum,id)=>sum+weight(id),0);
    const fixedFactor=Math.min(1,Math.max(0,usableLength-Math.min(usableLength,autoIds.length*12))/Math.max(1,fixedTotal));
    const autoLength=Math.max(0,usableLength-fixedTotal*fixedFactor);
    let start=0;
    const sizes=ids.map(id=>{const f=fixed(id);return f===null?(autoWeight?autoLength*weight(id)/autoWeight:0):f*fixedFactor;});
    const starts=sizes.map(size=>{const x=start;start+=size+5;return x;});
    return {usableLength,sizes,starts,fixedTotal,autoWeight,fixedFactor,autoLength};
}
