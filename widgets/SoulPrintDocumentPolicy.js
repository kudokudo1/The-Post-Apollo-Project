// Print working document: one immutable ICC-separated image, optional
// independent straight alpha and verified RGB/RGBA proof. No other RGB
// paint/layer mutation is admitted until native CMYK composition exists.
function mark(board){if(!board||!board.layers)return null;for(let i=0;i<board.layers.length;i++){const list=board.layers[i].content??[];for(let j=0;j<list.length;j++){const item=list[j];if(item&&item.kind==="image"&&item.cmyk)return item;}}return null;}
function receipt(m){
    const q=m?.cmyk;if(!q||m.kind!=="image"||!Number.isInteger(m.width)||!Number.isInteger(m.height)||m.width<8||m.height<8||m.width>8192||m.height>8192||m.width*m.height>(q.version===3?16000000:4194304)||!/^[0-9a-f]{64}$/.test(m.sha256))return false;
    if(!/^[0-9a-f]{64}$/.test(q.sourceSha256)||!/^[0-9a-f]{64}$/.test(q.profileSha256)||!Number.isInteger(q.dpi)||q.dpi<1||q.dpi>2400||typeof q.profileName!=="string"||!q.profileName.length||q.profileName.length>96)return false;
    const fields=Object.keys(q).sort().join(",");
    if(q.version===1)return fields==="dpi,profileName,profileSha256,sourceSha256,version";
    if(q.version===2)return fields==="alphaSha256,dpi,profileName,profileSha256,sourceSha256,version"&&/^[0-9a-f]{64}$/.test(q.alphaSha256);
    if(q.version!==3||!(fields==="dpi,profileName,profileSha256,sourceSha256,tileProofs,version"||fields==="dpi,profileName,profileSha256,sourceSha256,stackSha256,tileProofs,version"&&/^[0-9a-f]{64}$/.test(q.stackSha256))||m.sha256!==q.sourceSha256||!Array.isArray(q.tileProofs))return false;
    const cols=Math.ceil(m.width/256),rows=Math.ceil(m.height/256);
    return q.tileProofs.length===cols*rows&&q.tileProofs.every((t,i)=>{const x=i%cols*256,y=Math.floor(i/cols)*256;return /^[0-9a-f]{64}$/.test(t.sha256)&&t.x===x&&t.y===y&&t.width===Math.min(256,m.width-x)&&t.height===Math.min(256,m.height-y);});
}
function proofSources(mark,source){
    if(!receipt(mark))return false;
    if(mark.cmyk.version!==3)return typeof source==="string"&&source.startsWith("file:");
    return !!source&&typeof source==="object"&&mark.cmyk.tileProofs.every(t=>typeof source[t.sha256]==="string"&&source[t.sha256].startsWith("file:"));
}
function sameProfile(a,b){return receipt(a)&&receipt(b)&&a.width===b.width&&a.height===b.height&&a.cmyk.profileSha256===b.cmyk.profileSha256&&a.cmyk.dpi===b.cmyk.dpi&&a.cmyk.profileName===b.cmyk.profileName;}
function active(board){return board?.layers?.find(l=>l.id===board.selectedLayerId)?.content?.[0]?.cmyk?board.layers.find(l=>l.id===board.selectedLayerId).content[0]:null;}
function rows(board){return board?.layers?.map(l=>({id:l.id,image:l.content[0],visible:l.visible,opacity:l.opacity}))??[];}
function valid(board){
    const m=mark(board);if(!m)return !board?.printComposite;
    const ls=board.layers,c=board.printComposite;
    if(!receipt(m)||board.metadata?.colorExpression!=="CMYK"||board.metadata?.dpi!==m.cmyk.dpi||board.metadata?.paperColor!==null||board.width!==m.width||board.height!==m.height||board.layerFolders?.length||board.timelapse)return false;
    if(c){const tiled=m.cmyk.version===3;if(!sameProfile(m,c)||c.cmyk.version!==(tiled?3:2)||tiled&&!c.cmyk.stackSha256||ls.length>8||m.width*m.height*ls.length>(tiled?64000000:8388608))return false;}
    else if(ls.length!==1||!ls[0].visible||ls[0].opacity!==100||m.cmyk.stackSha256)return false;
    return ls.every(l=>l.content.length===1&&sameProfile(m,l.content[0])&&(m.cmyk.version===3?l.content[0].cmyk.version===3&&!l.content[0].cmyk.stackSha256:l.content[0].cmyk.version!==3)&&typeof l.visible==="boolean"&&Number.isInteger(l.opacity)&&l.opacity>=0&&l.opacity<=100&&(l.blendMode??"normal")==="normal"&&!["folderId","storageType","clipBaseId","mask","coverageTint","protectAlpha","linkGroupId","layerStyle","adjustment","halftoneRecipe"].some(k=>k in l)&&!l.referenceLayer&&!l.draftLayer);
}
function compatible(a,b){return receipt(a)&&receipt(b)&&a.width===b.width&&a.height===b.height&&a.cmyk.version===b.cmyk.version&&a.cmyk.profileSha256===b.cmyk.profileSha256&&a.cmyk.profileName===b.cmyk.profileName&&a.cmyk.dpi===b.cmyk.dpi;}
function inkValid(value){return Array.isArray(value)&&value.length===4&&value.every(v=>Number.isInteger(v)&&v>=0&&v<=255);}
function encodeCoverage(rgba,w,h){
    if(!Number.isInteger(w)||!Number.isInteger(h)||w<1||h<1||w>512||h>512||!rgba||rgba.length!==w*h*4)return null;
    const n=w*h,chars="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let out="",hasInk=false;
    for(let i=0;i<n;i+=3){
        const a=rgba[i*4+3],b=i+1<n?rgba[(i+1)*4+3]:0,c=i+2<n?rgba[(i+2)*4+3]:0;
        if(![a,b,c].every(v=>Number.isInteger(v)&&v>=0&&v<=255))return null;
        if(a||b||c)hasInk=true;const v=(a<<16)|(b<<8)|c;
        out+=chars[(v>>18)&63]+chars[(v>>12)&63]+(i+1<n?chars[(v>>6)&63]:"=")+(i+2<n?chars[v&63]:"=");
    }
    return {coverage:out,hasInk:hasInk};
}
if(typeof module!=="undefined")module.exports={mark,active,rows,sameProfile,proofSources,receipt,valid,compatible,inkValid,encodeCoverage};
