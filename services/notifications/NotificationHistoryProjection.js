.pragma library

// Stable-ID projection only. It changes no durable notification or focus.
function ids(model){const result=[];for(let i=0;i<model.count;i++)result.push(String(model.get(i).notificationId));return result;}
function scopeKey(filter,query){return JSON.stringify([String(filter),String(query||"").trim().toLowerCase()]);}
function capture(view,model){
    if(!view||view.contentY<=view.originY+0.75||!model.count)return {top:true,id:"",index:0,offset:0};
    let index=view.indexAt(Math.max(1,view.width/2),view.contentY+0.5);
    if(index<0){
        // Actual visible delegate geometry, not an estimated average card
        // height. This also admits the short header/gutter between cards.
        let best=Infinity;
        for(const item of view.contentItem.children){
            if(!item.notificationId||item.index<0||item.index>=model.count||item.y+item.height<=view.contentY)continue;
            if(item.y<best){best=item.y;index=item.index;}
        }
    }
    const item=index>=0?view.itemAtIndex(index):null;
    if(!item)return {top:false,id:"",index:Math.max(0,index),offset:0};
    return {top:false,id:String(model.get(index).notificationId),index:index,offset:view.contentY-item.y};
}
function locate(anchor,oldIds,rows){
    if(anchor.top||!rows.length)return {index:0,offset:0};
    const positions=new Map();for(let i=0;i<rows.length;i++)positions.set(String(rows[i].data.notificationId),i);
    if(positions.has(anchor.id))return {index:positions.get(anchor.id),offset:anchor.offset};
    // The deleted anchor's closest surviving logical neighbor is preferred
    // over resetting to the top. Ties follow the prior reading direction.
    for(let d=1;d<=oldIds.length;d++){
        for(const i of [anchor.index+d,anchor.index-d])if(i>=0&&i<oldIds.length&&positions.has(oldIds[i]))return {index:positions.get(oldIds[i]),offset:anchor.offset};
    }
    return {index:Math.min(anchor.index,rows.length-1),offset:0};
}
function reconcile(model,rows,count){
    const wanted=rows.slice(0,count).map(r=>r.data), target=new Set(wanted.map(r=>String(r.notificationId)));
    const current=ids(model);let changed=false;
    // Remove only obsolete rows; never clear/recreate a surviving delegate.
    for(let i=current.length-1;i>=0;i--)if(!target.has(current[i])){model.remove(i);current.splice(i,1);changed=true;}
    for(let i=0;i<wanted.length;i++){
        const row=wanted[i],id=String(row.notificationId);
        if(current[i]!==id){
            const from=current.indexOf(id,i+1);
            if(from<0){model.insert(i,row);current.splice(i,0,id);changed=true;continue;}
            model.move(from,i,1);current.splice(from,1);current.splice(i,0,id);changed=true;
        }
        const prior=model.get(i);
        for(const key of Object.keys(row))if(prior[key]!==row[key]){model.setProperty(i,key,row[key]);changed=true;}
    }
    return changed;
}
function restore(view,anchor,resolved,beginning){
    if(!view)return;
    view.forceLayout();
    if(anchor.top){if(view.contentY>view.originY+0.75)view.positionViewAtBeginning();return;}
    if(!view.count)return;
    let item=view.itemAtIndex(resolved.index);
    if(!item){view.positionViewAtIndex(resolved.index,beginning);view.forceLayout();item=view.itemAtIndex(resolved.index);}
    if(!item)return;
    const offset=Math.max(-Math.max(0,view.height-1),Math.min(resolved.offset,Math.max(0,item.height-1)));
    const position=Math.max(view.originY,Math.min(item.y+offset,view.originY+Math.max(0,view.contentHeight-view.height)));
    if(Math.abs(view.contentY-position)>0.5)view.contentY=position;
}

function focusReceipt(view,item){
    // Exact currently focused descendant of a live history delegate only.
    // Never claim focus for a search input, any other pane, or a new row.
    if(!view||!item||!item.activeFocus)return null;
    let node=item,owner=null;
    while(node&&node!==view){if(!owner&&node.notificationId)owner=node;node=node.parent;}
    return node===view&&owner?{item:item,owner:owner,id:String(owner.notificationId)}:null;
}
function restoreFocus(view,receipt){
    if(!receipt?.item||!receipt.owner||String(receipt.owner.notificationId)!==receipt.id||!receipt.item.enabled||!receipt.item.visible)return;
    let node=receipt.item,owns=false;while(node&&node!==view){if(node===receipt.owner)owns=true;node=node.parent;}
    if(node===view&&owns&&!receipt.item.activeFocus)receipt.item.forceActiveFocus();
}
