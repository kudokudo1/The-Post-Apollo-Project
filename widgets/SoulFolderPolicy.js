.pragma library

// Folder grouping occupies the first member's compositing position in the
// canonical layer sequence.  Collapse is a list-view preference only.
function folderPath(board, id) {
    const folders=board?.layerFolders??[], path=[], seen=[];
    while(id) {
        const f=folders.find(v=>v.id===id);
        if(!f||seen.indexOf(id)>=0||seen.length>=8)return null;
        seen.push(id);path.unshift(f);id=f.parentId??"";
    }
    return path;
}
function ancestors(board,layer){return folderPath(board,layer?.folderId??"");}
function visible(board,layer){const path=ancestors(board,layer);return !!layer?.visible&&!!path&&!path.some(f=>f.visible===false);}
function locked(board,layer){const path=ancestors(board,layer);return !layer||!!layer.locked||!path||path.some(f=>f.locked===true);}
function folderLocked(board,id){const path=folderPath(board,id);return !path||path.some(f=>f.locked===true);}
function siblings(board,parent){
    const layers=board?.layers??[],fs=board?.layerFolders??[],entries=[];
    for(let i=0;i<layers.length;i++)if((layers[i].folderId??"")===parent)entries.push({kind:"layer",rank:i,data:layers[i]});
    for(const folder of fs)if((folder.parentId??"")===parent){let rank=layers.length+fs.indexOf(folder);for(let i=0;i<layers.length;i++){const path=ancestors(board,layers[i]);if(path?.some(v=>v.id===folder.id)){rank=i;break;}}entries.push({kind:"folder",rank:rank,data:folder});}
    return entries.sort((a,b)=>a.rank-b.rank);
}
// Exact lower artwork sibling, through a contiguous valid clip chain only.
// Normal folders provide their isolated composite alpha, not the parent
// backdrop. Other group modes cannot be a clip base. Hidden/empty rows keep
// their exact position; an unavailable base never retargets to another layer.
function clipBase(board,layer){
    if(!board||!layer)return null;const list=siblings(board,layer.folderId??""),index=list.findIndex(v=>v.kind==="layer"&&v.data.id===layer.id);
    for(let i=index-1;i>=0;i--){const e=list[i],l=e.data;if(e.kind==="folder")return e;if(l.storageType==="perspective3d"||l.storageType==="ruler-frame")continue;if(l.clipBaseId)continue;return e;}
    return null;
}
function clipTarget(board,layer){
    if(!board||!layer)return null;const list=siblings(board,layer.folderId??""),index=list.findIndex(v=>v.kind==="layer"&&v.data.id===layer.id),chain=[];
    for(let i=index-1;i>=0;i--){const e=list[i],l=e.data;if(e.kind==="folder")return (l.blendMode??"normal")==="normal"&&chain.every(id=>id===l.id)?l.id:null;if(l.storageType==="perspective3d"||l.storageType==="ruler-frame")continue;if(l.storageType==="adjustment"&&!l.clipBaseId)return null;if(l.clipBaseId)chain.push(l.clipBaseId);else return chain.every(id=>id===l.id)?l.id:null;}
    return null;
}
function clipUnavailableReason(board,layer){const e=clipBase(board,layer);return e?.kind==="folder"&&(e.data.blendMode??"normal")!=="normal"?"NORMAL FOLDER REQUIRED FOR CLIPPING":"NO ELIGIBLE LOWER ARTWORK SIBLING";}
function resolvedClip(board,layer){return layer?.clipBaseId&&clipTarget(board,layer)===layer.clipBaseId?layer.clipBaseId:null;}
// Stable subset for group alpha sampling: detach only its parent junction.
// Child links, masks, opacity, corrections, and board-space source geometry
// remain in canonical order. The caller chooses which draft layers to render.
function folderScope(board,id){
    const root=(board?.layerFolders??[]).find(f=>f.id===id);if(!root||(root.blendMode??"normal")!=="normal")return null;
    const fs=board.layerFolders.filter(f=>folderPath(board,f.id)?.some(v=>v.id===id)).map(f=>f.id===id?Object.assign({},f,{parentId:""}):f);
    const ls=(board.layers??[]).filter(l=>ancestors(board,l)?.some(v=>v.id===id));
    const b=Object.assign({},board,{layers:ls,layerFolders:fs});return {board:b,layers:ls};
}
function build(board,sources,folderMasks={}){
    const tree={children:[]};
    // Rank folders from ALL canonical members, not the first visible or
    // nonempty source. Hiding an early member must never move a group
    // across an ordinary sibling. This is the same hierarchy as the list.
    const rankBoard=Object.assign({},board??{}, {layers:board?.layers??sources.map(src=>src.layer)});
    const byId=new Map(sources.map(src=>[src.layer.id,src]));
    const availableGroups=new Set();
    const available=new Set(sources.filter(src=>visible(board,src.layer)&&src.layer.opacity!==0&&(ancestors(board,src.layer)??[]).every(f=>f.opacity!==0)).map(src=>src.layer.id));
    function visit(parent,branch,depth){
        if(depth>8)return;
        for(const e of siblings(rankBoard,parent)){
            if(e.kind==="folder"){
                const f=e.data;if(f.visible===false||f.opacity===0)continue;
                const node={kind:"group",id:f.id,mode:f.blendMode??"normal",opacity:(f.opacity??100)/100,maskItem:folderMasks[f.id]??null,children:[]};
                visit(f.id,node,depth+1);if(node.children.length){branch.children.push(node);availableGroups.add(f.id);}
                continue;
            }
            const src=byId.get(e.data.id),layer=src?.layer;
            if(!src||!available.has(layer.id)||layer.storageType==="ruler-frame"||layer.storageType==="perspective3d")continue;
            const base=board&&layer.clipBaseId?resolvedClip(rankBoard,layer):null;if(board&&layer.clipBaseId&&(!base||!available.has(base)&&!availableGroups.has(base)))continue;
            if(layer.storageType==="adjustment"){branch.children.push({kind:"adjustment",id:layer.id,item:src.item,maskItem:src.maskItem??null,recipe:layer.adjustment,opacity:layer.opacity/100,clipBaseId:base});continue;}
            branch.children.push({kind:"layer",id:layer.id,item:src.item,maskItem:src.maskItem??null,mode:layer.blendMode??"normal",opacity:layer.opacity/100,clipBaseId:base});
        }
    }
    visit("",tree,0);
    const ops=[];
    function layerOp(c,overrides={}){const op={kind:"layer",item:c.item,mode:c.mode,opacity:c.opacity};if(c.maskItem)op.maskItem=c.maskItem;return Object.assign(op,overrides);}
    function flatten(node,depth){
        for(let i=0;i<node.children.length;i++){
            const child=node.children[i];
            if(child.kind==="adjustment"){if(!child.clipBaseId)ops.push(child);continue;}
            if(child.clipBaseId)continue; // never paint an orphan without its exact base
            let end=i+1;while(end<node.children.length&&["layer","adjustment"].includes(node.children[end].kind)&&node.children[end].clipBaseId===child.id)end++;
            if(end===i+1){
                if(child.kind==="layer")ops.push(layerOp(child));
                else {ops.push({kind:"begin",depth:depth+1,id:child.id,passThrough:child.mode==="pass-through"});flatten(child,depth+1);ops.push({kind:"end",id:child.id,mode:child.mode,opacity:child.opacity,maskItem:child.maskItem});}
                continue;
            }
            const id="clip:"+child.id;ops.push({kind:"begin",depth:depth+1,id:id});
            if(child.kind==="layer")ops.push(layerOp(child,{mode:"normal",opacity:1}));else {flatten(child,depth+1);if(child.maskItem)ops.push({kind:"group-mask",id:child.id,maskItem:child.maskItem});}
            for(let j=i+1;j<end;j++){const c=node.children[j];
                // Corrections stay inside the exact isolated base, whether a
                // single layer or a Normal folder. Clip cannot extend alpha.
                if(c.kind==="adjustment")ops.push(c);else ops.push(layerOp(c,{clipped:true,clipBaseId:c.clipBaseId}));
            }
            ops.push({kind:"end",id:id,mode:child.mode,opacity:child.opacity});i=end-1;
        }
    }
    flatten(tree,0);
    return ops;
}
function maxDepth(ops){let active=0,max=0;for(const op of ops){if(op.kind==="begin")max=Math.max(max,++active);if(op.kind==="end")active--;}return max;}

// A history frame stores the actual bottom-first tree order, independent
// of collapsed list preferences or hidden first members of each folder.
function renderOrder(board){const result=[];function visit(parent,depth){if(depth>8)return;for(const e of siblings(board,parent)){if(e.kind==="folder")visit(e.data.id,depth+1);else result.push(e.data);}}visit("",0);return result;}

function rows(board,layers,topFirst=false){
    const fs=board?.layerFolders??[],result=[];
    function rank(f){let min=layers.length+fs.indexOf(f);for(let i=0;i<layers.length;i++){const path=ancestors(board,layers[i]);if(path&&path.some(x=>x.id===f.id)){min=Math.min(min,i);break;}}return min;}
    function visit(parent,depth){
        const entries=[];
        for(let i=0;i<layers.length;i++){const l=layers[i];if((l.folderId??"")===parent)entries.push({kind:"layer",rank:i,data:l});}
        for(const f of fs)if((f.parentId??"")===parent)entries.push({kind:"folder",rank:rank(f),data:f});
        entries.sort((a,b)=>topFirst?b.rank-a.rank:a.rank-b.rank);
        for(const e of entries){result.push(Object.assign({},e.data,{kind:e.kind,depth:depth}));if(e.kind==="folder"&&!e.data.collapsed&&depth<8)visit(e.data.id,depth+1);}
    }
    visit("",0);return result;
}

// Group the exact selected hierarchy roots. Existing marks, settings and
// folder subtrees are never copied or flattened. The new group occupies
// the first selected member's compositing position (normal folder policy).
function groupState(board){
    return {layers:(board.layers??[]).map(l=>({id:l.id,parent:l.folderId??null})),
            folders:(board.layerFolders??[]).map(f=>({id:f.id,parent:f.parentId??""}))};
}
function groupPlan(board,ids,serial){
    const ls=board.layers??[],fs=board.layerFolders??[],fail=reason=>({ok:false,reason:reason});
    if(fs.length>=64||!Number.isInteger(serial)||serial<1||serial>=1000000000)return fail("FOLDER LIMIT");
    const id="folder-"+serial;if(fs.some(f=>f.id===id))return fail("FOLDER ID CHANGED");
    const unfolded=Object.assign({},board,{layerFolders:fs.map(f=>Object.assign({},f,{collapsed:false}))});
    const ordered=rows(unfolded,ls),selected=new Set(ids);
    if(ids.some(v=>!ordered.some(r=>r.id===v)))return fail("SELECTION CHANGED");
    const roots=ordered.filter(r=>selected.has(r.id)&&!(folderPath(board,r.kind==="folder"?r.parentId??"":r.folderId??"")??[]).some(f=>selected.has(f.id)));
    const paths=roots.map(r=>folderPath(board,r.kind==="folder"?r.parentId??"":r.folderId??""));
    if(paths.some(p=>!p))return fail("INVALID FOLDER PATH");
    let parent="";
    if(paths.length){for(let i=0;i<paths[0].length;i++){if(paths.every(p=>p[i]?.id===paths[0][i].id))parent=paths[0][i].id;else break;}}
    if(folderLocked(board,parent))return fail("DESTINATION FOLDER LOCKED");
    const movedFolders=fs.filter(f=>roots.some(r=>r.kind==="folder"&&(f.id===r.id||(folderPath(board,f.parentId??"")??[]).some(p=>p.id===r.id))));
    const movedLayers=ls.filter(l=>roots.some(r=>r.kind==="layer"?l.id===r.id:(ancestors(board,l)??[]).some(f=>f.id===r.id)));
    if(movedFolders.some(f=>folderLocked(board,f.id))||movedLayers.some(l=>locked(board,l)))return fail("SELECTED CONTENT OR FOLDER LOCKED");
    if(movedLayers.some(l=>l.storageType==="perspective3d"))return fail("PERSPECTIVE SCENE GROUPING NOT SUPPORTED");
    const folder={id:id,name:"Folder "+serial,parentId:parent,collapsed:false,visible:true,locked:false,opacity:100,blendMode:"normal"};
    const rootIds=new Set(roots.map(r=>r.id)),newFolders=fs.map(f=>rootIds.has(f.id)?Object.assign({},f,{parentId:id}):f).concat([folder]);
    let newLayers=ls.map(l=>rootIds.has(l.id)?Object.assign({},l,{folderId:id}):l);
    // For mixed-parent selections the rendered tree may differ from raw
    // storage order. Keep the selected items in their actual prior tree order.
    if(paths.some(p=>(p[p.length-1]?.id??"")!==parent)){
        const movedIds=new Set(movedLayers.map(l=>l.id)),selectedOrder=ordered.filter(r=>r.kind==="layer"&&movedIds.has(r.id)).map(r=>newLayers.find(l=>l.id===r.id));
        const first=newLayers.findIndex(l=>movedIds.has(l.id));
        newLayers=newLayers.filter(l=>!movedIds.has(l.id));if(first>=0)newLayers.splice(first,0,...selectedOrder);
    }
    const next=Object.assign({},board,{layers:newLayers,layerFolders:newFolders});
    if(newFolders.some(f=>!folderPath(next,f.id))||newLayers.some(l=>!ancestors(next,l)))return fail("FOLDER DEPTH LIMIT");
    if(ls.some(l=>l.clipBaseId&&resolvedClip(board,l)!==resolvedClip(next,newLayers.find(v=>v.id===l.id))))return fail("GROUP CLIPPING BASE AND DEPENDENTS TOGETHER");
    if(ls.some(l=>l.linkGroupId&&ls.some(v=>v.id!==l.id&&v.linkGroupId===l.linkGroupId&&(l.folderId??"")===(v.folderId??"")&&(newLayers.find(n=>n.id===l.id).folderId??"")!==(newLayers.find(n=>n.id===v.id).folderId??""))))return fail("GROUP LINKED LAYERS TOGETHER");
    return {ok:true,folder:folder,before:groupState(board),after:groupState(next),movedLayers:movedLayers.map(l=>l.id),movedFolders:movedFolders.map(f=>f.id)};
}
function replayGroup(board,entry,reverse){
    const before=reverse?entry.after:entry.before,after=reverse?entry.before:entry.after;
    if(JSON.stringify(groupState(board))!==JSON.stringify(before))return false;
    const ls=board.layers??[],fs=board.layerFolders??[],g=fs.find(f=>f.id===entry.folder.id);
    if(reverse&&(!g||JSON.stringify(g)!==JSON.stringify(entry.folder)||folderLocked(board,g.id)))return false;
    if(folderLocked(board,entry.folder.parentId)||entry.movedLayers.some(id=>locked(board,ls.find(l=>l.id===id)))||entry.movedFolders.some(id=>folderLocked(board,id)))return false;
    const layerMap=new Map(ls.map(l=>[l.id,l])),folderMap=new Map(fs.map(f=>[f.id,f]));
    if(!reverse)folderMap.set(entry.folder.id,Object.assign({},entry.folder));
    board.layers=after.layers.map(r=>{const l=layerMap.get(r.id);if(r.parent===null)delete l.folderId;else l.folderId=r.parent;return l;});
    board.layerFolders=after.folders.map(r=>{const f=folderMap.get(r.id);f.parentId=r.parent;return f;});
    board.nextLayerFolderId=Math.max(board.nextLayerFolderId??1,Number(entry.folder.id.slice(7))+1);
    board.selectedLayerId=reverse?entry.selectedBefore:entry.selectedAfter;
    board.selectedFolderId=reverse?entry.folderBefore:entry.folderAfter;
    return true;
}

// Ungrouping is not deletion: remove only the chosen neutral containers,
// preserving exact layer records, surviving subfolders and their UI order.
function ungroupPlan(board,ids){
    const ls=board.layers??[],fs=board.layerFolders??[],fail=reason=>({ok:false,reason:reason});
    const selected=new Set(ids.filter(id=>fs.some(f=>f.id===id)));
    if(!selected.size)return fail("SELECT ONE OR MORE LAYER FOLDERS");
    const removed=fs.filter(f=>selected.has(f.id));
    if(removed.some(f=>f.mask))return fail("UNGROUP WOULD REMOVE EDITABLE FOLDER MASK");
    const affectedFolders=fs.filter(f=>(folderPath(board,f.id)??[]).some(p=>selected.has(p.id)));
    const affectedLayers=ls.filter(l=>(ancestors(board,l)??[]).some(f=>selected.has(f.id)));
    if(affectedFolders.some(f=>folderLocked(board,f.id))||affectedLayers.some(l=>locked(board,l)))return fail("FOLDER OR CONTENT LOCKED");
    // A non-neutral isolation boundary can change compositing if removed.
    // Preserve artwork rather than silently flatten or change its appearance.
    if(affectedFolders.some(f=>(f.blendMode??"normal")!=="normal"||selected.has(f.id)&&(f.visible===false||(f.opacity??100)!==100))||
       affectedLayers.some(l=>(l.blendMode??"normal")!=="normal"||l.storageType==="adjustment"||l.storageType==="perspective3d"))
        return fail("UNGROUP REQUIRES NEUTRAL FOLDERS AND NORMAL ARTWORK");
    function parent(id){while(selected.has(id))id=fs.find(f=>f.id===id).parentId??"";return id;}
    const unfolded=Object.assign({},board,{layerFolders:fs.map(f=>Object.assign({},f,{collapsed:false}))});
    const ordered=rows(unfolded,ls);
    const layerMap=new Map(ls.map(l=>[l.id,l]));
    const nextLayers=ordered.filter(r=>r.kind==="layer").map(r=>{const l=layerMap.get(r.id),p=parent(l.folderId??"");return p===(l.folderId??"")?l:Object.assign({},l,{folderId:p});});
    const nextFolders=fs.filter(f=>!selected.has(f.id)).map(f=>Object.assign({},f,{parentId:parent(f.parentId??"")}));
    const next=Object.assign({},board,{layers:nextLayers,layerFolders:nextFolders});
    if(nextLayers.length!==ls.length||nextFolders.some(f=>!folderPath(next,f.id)))return fail("INVALID FOLDER STRUCTURE");
    if(ls.some(l=>l.clipBaseId&&resolvedClip(board,l)!==resolvedClip(next,nextLayers.find(v=>v.id===l.id))))return fail("UNGROUP WOULD CHANGE CLIPPING");
    if(ls.some(l=>l.linkGroupId&&ls.some(v=>v.id!==l.id&&v.linkGroupId===l.linkGroupId&&(l.folderId??"")===(v.folderId??"")&&(nextLayers.find(n=>n.id===l.id).folderId??"")!==(nextLayers.find(n=>n.id===v.id).folderId??""))))return fail("UNGROUP LINKED LAYERS TOGETHER");
    return {ok:true,removed:removed,before:groupState(board),after:groupState(next),affectedLayers:affectedLayers.map(l=>l.id),affectedFolders:affectedFolders.map(f=>f.id),
        folderAfter:parent(board.selectedFolderId??""),firstChild:affectedLayers[0]?.id??""};
}
function replayUngroup(board,entry,reverse){
    const before=reverse?entry.after:entry.before,after=reverse?entry.before:entry.after;
    if(JSON.stringify(groupState(board))!==JSON.stringify(before))return false;
    const layers=board.layers??[],folders=board.layerFolders??[];
    if(entry.affectedLayers.some(id=>locked(board,layers.find(l=>l.id===id)))||
       entry.affectedFolders.some(id=>folders.some(f=>f.id===id)&&folderLocked(board,id)))return false;
    if(!reverse&&entry.removed.some(f=>JSON.stringify(folders.find(v=>v.id===f.id))!==JSON.stringify(f)))return false;
    const lm=new Map(layers.map(l=>[l.id,l])),fm=new Map(folders.map(f=>[f.id,f]));
    if(reverse)for(const f of entry.removed)fm.set(f.id,Object.assign({},f));
    board.layers=after.layers.map(r=>{const l=lm.get(r.id);if(r.parent===null)delete l.folderId;else l.folderId=r.parent;return l;});
    board.layerFolders=after.folders.map(r=>{const f=fm.get(r.id);f.parentId=r.parent;return f;});
    board.selectedLayerId=reverse?entry.selectedBefore:entry.selectedAfter;
    board.selectedFolderId=reverse?entry.folderBefore:entry.folderAfter;
    return true;
}
