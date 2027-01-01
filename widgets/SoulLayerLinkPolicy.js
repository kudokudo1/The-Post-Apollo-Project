.pragma library
.import "SoulHalftonePolicy.js" as Tone
// A stable token denotes a group on this board. A singleton is inactive,
// but retains its token so undoing deletion can restore the original group.
function validBoard(layers,next){if(!Array.isArray(layers))return false;if(next!==undefined&&(!Number.isInteger(next)||next<1||next>1000000000))return false;return layers.every(l=>!("linkGroupId" in l)||typeof l.linkGroupId==="string"&&/^link-[1-9][0-9]{0,8}$/.test(l.linkGroupId)&&Number.isInteger(next)&&Number(l.linkGroupId.slice(5))<next);}
function members(layers,layer){return layer?.linkGroupId?layers.filter(l=>l.linkGroupId===layer.linkGroupId):[];}
function clone(v){return JSON.parse(JSON.stringify(v));}
function shiftPoint(p,dx,dy,w,h){const x=p[0]+dx,y=p[1]+dy;return Number.isFinite(x)&&Number.isFinite(y)&&x>=0&&y>=0&&x<=w&&y<=h?[x,y]:null;}
function shiftRuns(runs,dx,dy,w,h){const out=[];for(const r of runs){const x=r.x+dx,y=r.y+dy;if(!Number.isInteger(x)||!Number.isInteger(y)||x<0||y<0||x+r.w>w||y>=h)return null;out.push({x:x,y:y,w:r.w});}return out;}
function mark(m,dx,dy,w,h){let n=clone(m);
 if(m.kind==="image")return null; // image record is anchored to page, not movable yet
 if(m.kind==="raster-patch"){n.x+=dx;n.y+=dy;if(n.x<0||n.y<0||n.x+n.width>w||n.y+n.height>h)return null;}
 else if(["raster-cut","raster-keep","region-fill"].includes(m.kind)){n.runs=shiftRuns(m.runs,dx,dy,w,h);if(!n.runs)return null;if(n.paint?.kind==="gradient"){n.paint.start=shiftPoint(m.paint.start,dx,dy,w,h);n.paint.end=shiftPoint(m.paint.end,dx,dy,w,h);if(!n.paint.start||!n.paint.end)return null;}}
 else if(m.kind==="stroke"){n.points=m.points.map(p=>shiftPoint(p,dx,dy,w,h));if(n.points.some(p=>!p))return null;if(m.clip){n.clip.runs=shiftRuns(m.clip.runs,dx,dy,w,h);if(!n.clip.runs)return null;}}
 else if(m.kind==="text"){n.x+=dx;n.y+=dy;if(n.x<0||n.y<0||n.x+n.width>w||n.y+n.height>h)return null;}
 else return null;
 return n;
}
function snapshot(layer){const v={id:layer.id,content:clone(layer.content),mask:layer.mask?clone(layer.mask):null};if(layer.storageType==="halftone")v.halftoneRecipe=clone(layer.halftoneRecipe);return v;}
function move(layers,dx,dy,w,h){
 if(!Array.isArray(layers)||layers.length<2||layers.length>128||!Number.isSafeInteger(dx)||!Number.isSafeInteger(dy)||!Number.isInteger(w)||!Number.isInteger(h)||w<1||h<1)return {ok:false,reason:"INVALID LINKED MOVE"};
 const records=[];for(const l of layers){const n=snapshot(l);n.content=l.content.map(m=>mark(m,dx,dy,w,h));if(n.content.some(m=>!m))return {ok:false,reason:"LINKED MOVE OUTSIDE PAGE OR UNSUPPORTED LAYER CONTENT"};
 if(n.mask){if(n.mask.region){n.mask.region.runs=shiftRuns(n.mask.region.runs,dx,dy,w,h);if(!n.mask.region.runs)return {ok:false,reason:"LINKED MASK SELECTION OUTSIDE PAGE"};n.mask.region.width=w;n.mask.region.height=h;}n.mask.content=l.mask.content.map(m=>mark(m,dx,dy,w,h));if(n.mask.content.some(m=>!m))return {ok:false,reason:"LINKED MASK OUTSIDE PAGE"};}if(n.halftoneRecipe){n.halftoneRecipe=Tone.shifted(n.halftoneRecipe,dx,dy);if(!n.halftoneRecipe)return {ok:false,reason:"HALFTONE ORIGIN LIMIT"};}records.push(n);}
 return {ok:true,records:records};
}
function apply(layer,record){let out=Object.assign({},layer,{content:clone(record.content)});if(record.mask)out.mask=clone(record.mask);else delete out.mask;if(record.halftoneRecipe)out.halftoneRecipe=clone(record.halftoneRecipe);return out;}
