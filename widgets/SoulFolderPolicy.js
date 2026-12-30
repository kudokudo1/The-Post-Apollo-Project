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
function build(board,sources){
    const tree={children:[]}, groups={};
    for(const src of sources){
        const layer=src.layer;
        if(!visible(board,layer)||layer.opacity===0)continue;
        const path=ancestors(board,layer);if(!path)return null;if(path.some(f=>f.opacity===0))continue;
        let branch=tree;
        for(const f of path){
            if(!groups[f.id]){
                const node={kind:"group",id:f.id,mode:f.blendMode??"normal",opacity:(f.opacity??100)/100,children:[]};
                branch.children.push(node);groups[f.id]=node;
            }
            branch=groups[f.id];
        }
        branch.children.push({kind:"layer",item:src.item,mode:layer.blendMode??"normal",opacity:layer.opacity/100});
    }
    const ops=[];
    function flatten(node,depth){
        for(const child of node.children){
            if(child.kind==="layer")ops.push(child);
            else {ops.push({kind:"begin",depth:depth+1,id:child.id});flatten(child,depth+1);ops.push({kind:"end",id:child.id,mode:child.mode,opacity:child.opacity});}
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
