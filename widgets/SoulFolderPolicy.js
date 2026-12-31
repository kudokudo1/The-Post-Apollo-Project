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
// A folder is a boundary; hidden/empty layers still occupy their true position.
function clipTarget(board,layer){
    if(!board||!layer)return null;const list=siblings(board,layer.folderId??""),index=list.findIndex(v=>v.kind==="layer"&&v.data.id===layer.id),chain=[];
    for(let i=index-1;i>=0;i--){const e=list[i];if(e.kind!=="layer")return null;const l=e.data;if(l.storageType==="perspective3d")continue;if(l.storageType==="adjustment")return null;if(l.clipBaseId)chain.push(l.clipBaseId);else return chain.every(id=>id===l.id)?l.id:null;}
    return null;
}
function resolvedClip(board,layer){return layer?.clipBaseId&&clipTarget(board,layer)===layer.clipBaseId?layer.clipBaseId:null;}
function build(board,sources){
    const tree={children:[]}, groups={};
    const available=new Set(sources.filter(src=>visible(board,src.layer)&&src.layer.opacity!==0&&(ancestors(board,src.layer)??[]).every(f=>f.opacity!==0)).map(src=>src.layer.id));
    for(const src of sources){
        const layer=src.layer;
        if(!visible(board,layer)||layer.opacity===0)continue;
        const base=board&&layer.clipBaseId?resolvedClip(board,layer):null;if(board&&layer.clipBaseId&&(!base||!available.has(base)))continue;
        const path=ancestors(board,layer);if(!path)return null;if(path.some(f=>f.opacity===0))continue;
        let branch=tree;
        for(const f of path){
            if(!groups[f.id]){
                const node={kind:"group",id:f.id,mode:f.blendMode??"normal",opacity:(f.opacity??100)/100,children:[]};
                branch.children.push(node);groups[f.id]=node;
            }
            branch=groups[f.id];
        }
        if(layer.storageType==="adjustment"){branch.children.push({kind:"adjustment",id:layer.id,item:src.item,maskItem:src.maskItem??null,recipe:layer.adjustment,opacity:layer.opacity/100});continue;}
        branch.children.push({kind:"layer",id:layer.id,item:src.item,maskItem:src.maskItem??null,mode:layer.blendMode??"normal",opacity:layer.opacity/100,clipBaseId:base});
    }
    const ops=[];
    function layerOp(c,overrides={}){const op={kind:"layer",item:c.item,mode:c.mode,opacity:c.opacity};if(c.maskItem)op.maskItem=c.maskItem;return Object.assign(op,overrides);}
    function flatten(node,depth){
        for(let i=0;i<node.children.length;i++){
            const child=node.children[i];
            if(child.kind==="adjustment"){ops.push(child);continue;}
            if(child.kind==="layer"){
                if(child.clipBaseId)continue; // never paint an orphan without its exact base
                let end=i+1;while(end<node.children.length&&node.children[end].kind==="layer"&&node.children[end].clipBaseId===child.id)end++;
                if(end===i+1){ops.push(layerOp(child));continue;}
                const id="clip:"+child.id;ops.push({kind:"begin",depth:depth+1,id:id});
                ops.push(layerOp(child,{mode:"normal",opacity:1}));
                for(let j=i+1;j<end;j++)ops.push(layerOp(node.children[j],{clipped:true,clipBaseId:node.children[j].clipBaseId}));
                ops.push({kind:"end",id:id,mode:child.mode,opacity:child.opacity});i=end-1;
            }else {ops.push({kind:"begin",depth:depth+1,id:child.id});flatten(child,depth+1);ops.push({kind:"end",id:child.id,mode:child.mode,opacity:child.opacity});}
        }
    }
    flatten(tree,0);
    return ops;
}
function maxDepth(ops){let active=0,max=0;for(const op of ops){if(op.kind==="begin")max=Math.max(max,++active);if(op.kind==="end")active--;}return max;}

function rows(board,layers){
    const fs=board?.layerFolders??[],result=[];
    function rank(f){let min=layers.length+fs.indexOf(f);for(let i=0;i<layers.length;i++){const path=ancestors(board,layers[i]);if(path&&path.some(x=>x.id===f.id)){min=Math.min(min,i);break;}}return min;}
    function visit(parent,depth){
        const entries=[];
        for(let i=0;i<layers.length;i++){const l=layers[i];if((l.folderId??"")===parent)entries.push({kind:"layer",rank:i,data:l});}
        for(const f of fs)if((f.parentId??"")===parent)entries.push({kind:"folder",rank:rank(f),data:f});
        entries.sort((a,b)=>a.rank-b.rank);
        for(const e of entries){result.push(Object.assign({},e.data,{kind:e.kind,depth:depth}));if(e.kind==="folder"&&!e.data.collapsed&&depth<8)visit(e.data.id,depth+1);}
    }
    visit("",0);return result;
}
