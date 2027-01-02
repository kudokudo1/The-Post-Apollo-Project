const assert=require("node:assert/strict");
const fs=require("node:fs");
const vm=require("node:vm");
const path=require("node:path");
const root=path.resolve(__dirname,"../..");
const read=p=>fs.readFileSync(path.join(root,p),"utf8");
const ExactObjects=vm.runInNewContext(read("widgets/MediaDeckExactObjectLedger.js").replace(".pragma library","")+"\n({create})");
const ownerQml=read("widgets/MediaDeckDesktopMediaOwner.qml");
const cut=(from,to)=>ownerQml.slice(ownerQml.indexOf(from),ownerQml.indexOf(to,ownerQml.indexOf(from)));
const policy=vm.runInNewContext(read("widgets/MediaDeckDesktopSavePolicy.js").replace(/^\.pragma library/,"")+"\n({equalSavedRecord});");
const row={state:"ready",id:"a",receipt:{kind:"take",identity:"test",uri:"file:///test.wav"},
    size:130,pose:{output:"DP-1",screenWidth:900,screenHeight:650,x:20,y:50}};
const other={...row,id:"b",receipt:{...row.receipt,identity:"other",uri:"file:///other.wav"}};
const output={name:"DP-1",width:900,height:650}, full={x:100,y:200};
let forgotten, saved, finish, rejected;
const context=vm.createContext({Saves:policy,startupDone:true,restoreTicket:0,pending:null,drop:null,
    rows:[row,other],displayRows:[row,other],lastNotice:"",readbackRetries:0,startRestore:{restart(){}},
    store:{forgetTake(r){forgotten=r;return 2;},saveTake(...a){saved=a;return 1;}},
    prepareResume:null,rejectWork:r=>{rejected=r;},durableMedia:ExactObjects.create(128),scheduleAutoPark(){},schedulePhotoPreview(){},Array});
context.owner=context;
vm.runInContext(cut("function discKind","// The previous durable placement")+cut("function photoReady","function schedulePhotoPreview")+cut("function handleDrop","function restore")+"\n"
    +cut("function onFinished","\n    }\n    Instantiator"),context);
const go=(r=row)=>context.handleDrop(r,output,{x:150,y:220},full,{x:890,y:500});
assert.equal(go(),true);
assert.equal(saved[4],"a");
assert.equal(saved[2].x,770);
assert.equal(go(other),false);
context.onFinished(99,"save",{state:"saved",id:"a"});
assert.equal(context.rows[0],row);
context.onFinished(1,"save",{state:"saved",id:"a"});
assert.equal(context.rows[0].pose.x,770);
assert.equal(context.rows[1],other);
context.displayRows=context.rows;
context.prepareResume=()=>({finish:x=>{finish=x;}});
const moved=context.rows[0];
assert.equal(go(row),false,"reject a stale pose");
assert.equal(go(moved),true);
assert.equal(forgotten,moved);
assert.equal(finish,undefined,"not interactive until durable removal");
context.onFinished(2,"forget",{state:"refused"});
assert.equal(finish,false);
assert.equal(rejected,moved);
assert.equal(context.rows[0],moved);
assert.equal(go(moved),true);
context.onFinished(2,"forget",{state:"outcome-unknown"});
assert.equal(context.rows[0],moved);
context.restoreTicket=3;
context.onFinished(3,"restore",{state:"restored",items:[other]});
assert.equal(finish,true);
assert.deepEqual(Array.from(context.rows),[other]);
console.log("DESKTOP_DISC_RESUME_PASS");
