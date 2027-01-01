.pragma library
.import "ControlMenuActionPolicy.js" as Actions
var slots=["SIDE 1","SIDE 2","SIDE 3","SIDE 4","SIDE 5","SIDE 6","SIDE 7","SIDE 8","SIDE 9","SIDE 10","SIDE 11","SIDE 12","TRIPLE CLICK","DPI +","DPI −"];
var actions=["none"].concat(Actions.actions);
var pointerNames={275:"BTN_SIDE",276:"BTN_EXTRA",277:"BTN_FORWARD",278:"BTN_BACK",279:"BTN_TASK"};
function validKey(code){return Number.isInteger(code)&&((code>=2&&code<=13)||(code>=16&&code<=27)||(code>=30&&code<=41)||(code>=44&&code<=53)||(code>=59&&code<=68)||(code>=71&&code<=83)||code===87||code===88||(code>=183&&code<=194));}
function validRow(row) {
    return row&&(Object.keys(row).length===5&&row.source===undefined||Object.keys(row).length===6&&["qt-focused","swaypx"].includes(row.source))&&Number.isInteger(row.slot)&&row.slot>=0&&row.slot<slots.length
        &&typeof row.identifier==="string"&&/^[A-Za-z0-9_.:+-]{1,160}$/.test(row.identifier)
        &&(row.kind==="keyboard"?validKey(row.code):row.kind==="pointer"&&Number.isInteger(row.code)&&Object.prototype.hasOwnProperty.call(pointerNames,row.code))
        &&actions.includes(row.action);
}
function initial(){return {version:1,profiles:[]};}
function parse(raw){
    let v;try{v=JSON.parse(raw);}catch(_){return null;}
    if(!v||Object.keys(v).length!==2||v.version!==1||!Array.isArray(v.profiles)||v.profiles.length>32)return null;
    const seen=new Set();
    for(const p of v.profiles){
        if(!p||Object.keys(p).length!==2||typeof p.key!=="string"||!p.key.length||p.key.length>1024||seen.has(p.key)||!Array.isArray(p.rows)||p.rows.length>15)return null;
        seen.add(p.key);const indices=new Set(),controls=new Set();
        for(const r of p.rows){if(!validRow(r)||indices.has(r.slot)||controls.has(r.identifier+"|"+r.kind+"|"+r.code))return null;indices.add(r.slot);controls.add(r.identifier+"|"+r.kind+"|"+r.code);}
    }
    return v;
}
function permitted(row,group){
    if(!validRow(row)||!group?.unique)return false;
    return group.endpoints.filter(e=>e.unique&&e.identifier===row.identifier&&e.kind===row.kind&&e.codes.includes(row.code)).length===1;
}
function withRow(rows,row,group){
    if(!permitted(row,group)||rows.some(r=>r.slot!==row.slot&&r.identifier===row.identifier&&r.kind===row.kind&&r.code===row.code))return null;
    return rows.filter(r=>r.slot!==row.slot).concat([row]).sort((a,b)=>a.slot-b.slot);
}
function withProfile(doc,key,rows){
    const next={version:1,profiles:doc.profiles.filter(p=>p.key!==key).concat([{key:key,rows:rows}])};
    return parse(JSON.stringify(next));
}
function preview(rows,group){
    if(!rows.every(r=>permitted(r,group)))return "";
    return rows.filter(r=>r.action!=="none").map(r=>
        (r.kind==="keyboard"?"bindcode --no-repeat ":"bindsym --whole-window ")+
        "--input-device="+r.identifier+" "+(r.kind==="keyboard"?String(r.code+8):pointerNames[r.code])+
        " exec qs ipc call controlMenus "+r.action).join("\n");
}
function keyboardCode(nativeScan,wayland){return wayland&&Number.isInteger(nativeScan)&&validKey(nativeScan-8)?nativeScan-8:-1;}
function pointerCode(button){
    // Qt maps Wayland BTN_SIDE/EXTRA/FORWARD/BACK/TASK to ExtraButton1..5.
    const buttons={8:275,16:276,32:277,64:278,128:279};
    return buttons[button]??-1;
}
