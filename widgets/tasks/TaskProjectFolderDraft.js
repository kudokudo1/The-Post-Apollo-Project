.pragma library
// In-memory interaction draft; no production persistence or credentials.
function seed() {
    return {nextId:5, nodes:[
        {id:"d1",kind:"folder",title:"Development",parent:null,done:false,showProgress:true},
        {id:"d2",kind:"folder",title:"Interface",parent:"d1",done:false,showProgress:true},
        {id:"d3",kind:"task",title:"Design controls",parent:"d2",done:false,showProgress:false},
        {id:"d4",kind:"task",title:"Test layout",parent:"d1",done:true,showProgress:false}
    ]};
}
function find(s,id) { return s.nodes.find(n=>n.id===id); }
function children(s,id) { return s.nodes.filter(n=>n.parent===id); }
function copy(s) { return JSON.parse(JSON.stringify(s)); }
function depth(s,id) {
    let n=find(s,id),d=0;
    while(n && n.parent!==null) { if(++d>8)return 99; n=find(s,n.parent); }
    return d;
}
function height(s,id) {
    return children(s,id).reduce((m,n)=>Math.max(m,1+height(s,n.id)),0);
}
function destination(s,id,target,zone) {
    let n=find(s,id),t=target===null?null:find(s,target);
    if(!n || (target!==null&&!t) || id===target || !["inside","before","after"].includes(zone))return null;
    if(target===null&&zone!=="inside")return null;
    if(zone==="inside"&&t&&n.kind==="folder"&&t.kind!=="folder")return null;
    let parent=zone==="inside"?target:t.parent;
    let p=parent===null?null:find(s,parent);
    if(p&&p.kind==="task"&&n.kind==="folder")return null;
    for(let a=p;a;a=a.parent===null?null:find(s,a.parent))if(a.id===id)return null;
    if((p?depth(s,p.id)+1:0)+height(s,id)>8)return null;
    return {parent:parent,target:target,zone:zone};
}
function move(s,id,target,zone) {
    let d=destination(s,id,target,zone);
    if(!d)return null;
    let out=copy(s),n=find(out,id);
    out.nodes=out.nodes.filter(x=>x.id!==id);
    n.parent=d.parent;
    let index=zone==="inside"?out.nodes.length:out.nodes.findIndex(x=>x.id===target)+(zone==="after"?1:0);
    out.nodes.splice(index,0,n);
    return out;
}
function create(s,kind,parent,title) {
    title=String(title).trim();
    let p=parent===null?null:find(s,parent);
    if(!["folder","task"].includes(kind)||!title||title.length>160||/[\x00-\x1f\x7f]/.test(title)
        ||s.nodes.length>=200||(parent!==null&&(!p||depth(s,parent)>=8||(kind==="folder"&&p.kind!=="folder"))))return null;
    let out=copy(s);out.nodes.push({id:"d"+out.nextId++,kind:kind,title:title,parent:parent,done:false,showProgress:kind==="folder"});
    return out;
}
function edit(s,id,action,value) {
    let n=find(s,id);
    if(!n)return null;
    let out=copy(s),v=find(out,id);
    if(action==="done"&&n.kind==="task"&&!children(s,id).length)v.done=!n.done;
    else if(action==="progress"&&n.kind==="folder")v.showProgress=!n.showProgress;
    else if(action==="rename"&&typeof value==="string"&&value.trim()&&value.trim().length<=160&&!/[\x00-\x1f\x7f]/.test(value))v.title=value.trim();
    else return null;
    return out;
}
function rows(s,closed) {
    let out=[];
    function visit(n,d,hidden) {
        let kids=children(s,n.id),row=Object.assign({},n,{depth:d,hasChildren:kids.length>0,doneCount:0,total:0});
        if(!hidden)out.push(row);
        if(n.kind==="task"&&!kids.length){row.total=1;row.doneCount=n.done?1:0;}
        for(let k of kids){let c=visit(k,d+1,hidden||closed.includes(n.id));row.doneCount+=c.doneCount;row.total+=c.total;}
        return row;
    }
    for(let n of children(s,null))visit(n,0,false);
    return out;
}

 // Recoverable draft deletion: remove a subtree in one history step.
function remove(s,id) {
    if(!find(s,id))return null;
    let ids=[id];
    for(let i=0;i<ids.length;i++)
        for(let child of children(s,ids[i]))ids.push(child.id);
    let out=copy(s);
    out.nodes=out.nodes.filter(n=>!ids.includes(n.id));
    return out;
}
function historyPush(history,s) {
    return history.concat([s]).slice(-50);
}
function historyRestore(current,stack) {
    if(!stack.length)return null;
    let restored=copy(stack[stack.length-1]);
    // Do not recycle IDs after undoing a creation.
    restored.nextId=Math.max(current.nextId,restored.nextId);
    return {state:restored,remaining:stack.slice(0,-1)};
}
function edgeVelocity(y,h) {
    if(h<=0||y<0||y>=h)return 0;
    let edge=Math.min(44,h/3);
    if(y<edge)return -Math.ceil(12*(edge-y)/edge);
    if(y>h-edge)return Math.ceil(12*(y-h+edge)/edge);
    return 0;
}
