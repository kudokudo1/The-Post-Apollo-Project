"use strict";
// Synthetic QML Burn click + receipt lifecycle. No GIO or local files.
const fs=require("node:fs"), path=require("node:path"), vm=require("node:vm");
const assert=require("node:assert/strict"), test=require("node:test");
const qml=fs.readFileSync(path.resolve(__dirname,"../../modules/Trash.qml"),"utf8");

function method(name) {
    const i=qml.indexOf("    function "+name+"(");
    assert.ok(i>=0,"missing method "+name);
    const start=qml.indexOf("{",i);
    let n=0;
    for(let j=start;j<qml.length;j++) {
        if(qml[j]==="{")n++;
        if(qml[j]==="}")n--;
        if(n===0)return qml.slice(i,j+1);
    }
    throw Error("bad method "+name);
}
const methods=[
    "armResearchBurn","advanceResearchBurn","confirmResearchBurn",
    "clearResearchBurn","clearConfirmation","showBurnReceipt",
    "failBurnReceipt","dismissBurnReceipt","armBurn","armBurnAll",
    "armCombinedBurnAll","confirmBurn"
].map(method).join("\n");

const copy={id:"0123456789abcdef0123456789abcdef",kind:"SAVED EVENT",
            title:"Storm copy",state:"trashed"};
function harness(overrides={}) {
    const ctx={
        menuOpen:true,activeMode:"burn",busy:false,researchBusy:false,
        confirmMode:"",confirmUri:"",confirmOriginal:"",confirmName:"",
        confirmRevision:"",confirmCount:0,burnAllPointerRelocated:false,
        total:1,revision:"b".repeat(64),
        researchRows:[copy],researchRevision:8,researchBurnId:"",
        researchBurnTitle:"",researchBurnScope:"",researchBurnRevision:-1,
        researchBurnCount:0,researchBurnDigest:"",researchBinCount:1,
        researchBinRows:[copy],researchBinDigest:"d".repeat(64),
        researchBurnPointerRelocated:false,researchBurnClickArmed:false,
        researchBurnLoadComplete:false,researchBurnLoadProgress:0,
        burnUiStage:"",burnReceiptItems:[],burnReceiptRequested:0,
        burnReceiptCount:0,burnReceiptVerified:false,
        burnReceiptMessage:"",burnReceiptScope:"",
        calls:[],started:0,stopped:0,delays:0,delayStops:0,
        researchBurnArmAnimation:{
            restart(){ctx.started++},stop(){ctx.stopped++}
        },
        burnCommitDelay:{
            restart(){ctx.delays++},stop(){ctx.delayStops++}
        },
        runResearch(action,args){
            ctx.calls.push({engine:"copies",action,args:Array.from(args)});
            return true;
        },
        run(action,args){
            ctx.calls.push({engine:"gio",action,args:Array.from(args)});
            return true;
        },
        ...overrides
    };
    vm.createContext(ctx);
    vm.runInContext(methods,ctx);
    return ctx;
}
function armTwoClicks(ctx,expression){
    assert.equal(vm.runInContext(expression,ctx),true);
    assert.equal(vm.runInContext("advanceResearchBurn()",ctx),false);
    ctx.researchBurnPointerRelocated=true;
    assert.equal(vm.runInContext("advanceResearchBurn()",ctx),true);
    assert.equal(ctx.researchBurnClickArmed,true);
    assert.equal(ctx.started,1);
    assert.equal(vm.runInContext("advanceResearchBurn()",ctx),false);
    ctx.researchBurnLoadComplete=true;
    assert.equal(vm.runInContext("advanceResearchBurn()",ctx),true);
    assert.equal(ctx.burnUiStage,"clicked");
    assert.equal(ctx.delays,1);
    assert.equal(ctx.calls.length,0);
}

test("single copy persists through second-click glow and background commit",()=>{
    const ctx=harness();
    armTwoClicks(ctx,"armResearchBurn(researchRows[0])");
    assert.equal(ctx.researchBurnId,copy.id);
    ctx.burnUiStage="working"; // simulated 420ms delayed callback
    assert.equal(vm.runInContext("confirmResearchBurn()",ctx),true);
    assert.equal(ctx.calls.length,1);
    assert.deepEqual(Array.from(ctx.calls[0].args),
       [copy.id,"8","BURN_SAVED_COPY_CONFIRMED"]);
    assert.equal(ctx.researchBurnId,copy.id); // do not close before receipt
    vm.runInContext(
       'showBurnReceipt({verified:true,burnedItems:[{name:"Storm copy",kind:"SAVED EVENT",source:"WEATHER"}]},"MANAGED COPY",1)',
       ctx);
    assert.equal(ctx.burnUiStage,"result");
    assert.equal(ctx.burnReceiptVerified,true);
    assert.equal(ctx.burnReceiptItems[0].name,"Storm copy");
    assert.equal(ctx.activeMode,"burn");
    assert.equal(vm.runInContext("dismissBurnReceipt()",ctx),true);
    assert.equal(ctx.researchBurnId,"");
    assert.equal(ctx.burnUiStage,"");
    assert.equal(ctx.activeMode,"burn");
});

test("single GIO file uses identical confirmation and waits for named receipt",()=>{
    const ctx=harness();
    const item={name:"note.txt",uri:"trash:///note.txt",original:"/tmp/note.txt"};
    ctx.file=item;
    armTwoClicks(ctx,"armBurn(file)");
    assert.equal(ctx.activeMode,"burn");
    assert.equal(ctx.confirmMode,"item");
    assert.equal(ctx.confirmName,"note.txt");
    ctx.burnUiStage="working";
    assert.equal(vm.runInContext("confirmBurn()",ctx),true);
    assert.deepEqual(Array.from(ctx.calls[0].args),
       ["burn",item.uri,item.original,"BURN_CONFIRMED"]);
    assert.equal(ctx.confirmMode,"item");
    vm.runInContext(
      'showBurnReceipt({verified:true,burnedItems:[{name:"note.txt",kind:"SYSTEM FILE",original:"/tmp/note.txt"}]},"SYSTEM TRASH // FILE",1)',
      ctx);
    assert.equal(ctx.burnReceiptItems[0].name,"note.txt");
    assert.equal(ctx.activeMode,"burn");
    vm.runInContext("dismissBurnReceipt()",ctx);
    assert.equal(ctx.confirmMode,"");
});

test("cancel before commit and incomplete animation cannot delete",()=>{
    const ctx=harness();
    vm.runInContext("armResearchBurn(researchRows[0])",ctx);
    ctx.researchBurnPointerRelocated=true;
    vm.runInContext("advanceResearchBurn()",ctx);
    assert.equal(vm.runInContext("advanceResearchBurn()",ctx),false);
    assert.equal(ctx.calls.length,0);
    assert.equal(vm.runInContext("dismissBurnReceipt()",ctx),true);
    assert.equal(ctx.calls.length,0);
    assert.equal(ctx.researchBurnId,"");
});

test("working and second-click flash do not allow early dismissal",()=>{
    for(const stage of ["clicked","working"]) {
        const ctx=harness({burnUiStage:stage});
        assert.equal(vm.runInContext("dismissBurnReceipt()",ctx),false);
        assert.equal(ctx.burnUiStage,stage);
        assert.equal(ctx.calls.length,0);
    }
});

test("failure and partial verification never claim everything was burned",()=>{
    const ctx=harness();
    vm.runInContext('failBurnReceipt("GIO_INDEX_UNAVAILABLE")',ctx);
    assert.equal(ctx.burnUiStage,"error");
    assert.equal(ctx.burnReceiptVerified,false);
    assert.match(ctx.burnReceiptMessage,/NOT CONFIRMED/);
    vm.runInContext(
      'showBurnReceipt({verified:true,partial:true,burnedItems:[{name:"one.txt",kind:"SYSTEM FILE"}]},"SYSTEM TRASH // ALL",2)',ctx);
    assert.equal(ctx.burnReceiptVerified,false);
    assert.equal(ctx.burnReceiptCount,1);
    assert.equal(ctx.burnReceiptRequested,2);
    assert.equal(ctx.burnUiStage,"result");
});

test("one visual modal and one Burn workspace hold result until DONE",()=>{
    assert.equal((qml.match(/id: managedResearchBurnConfirm/g)||[]).length,1);
    assert.doesNotMatch(qml,/id: burnAllConfirmMenu/);
    assert.match(qml,/visible: trashLauncher\.burnConfirmationOpen/);
    assert.match(qml,/id: burnReviewContent/);
    assert.match(qml,/id: burnResultContent/);
    assert.match(qml,/id: burnReceiptList/);
    assert.match(qml,/model: trashLauncher\.burnReceiptItems/);
    assert.match(qml,/id: burnReceiptDone/);
    assert.match(qml,/DONE \/\/ RETURN TO BURN/);
    assert.match(qml,/function showBurnReceipt\(/);
    assert.match(qml,/function failBurnReceipt\(/);
    assert.match(qml,/burnUiStage = "clicked";/);
    assert.match(qml,/interval: 420/);
    assert.match(qml,/selected: trashLauncher\.researchBurnClickArmed\s*\|\| trashLauncher\.burnUiStage === "clicked"/);
    assert.match(qml,/selectedBorderColor: trashLauncher\.burnUiStage === "clicked" \? Colors\.magenta : Colors\.red/);
    assert.match(qml,/onLeftClicked: trashLauncher\.advanceResearchBurn\(\)/);
    assert.match(qml,/EnergyProgressBurnSequence\s*\{\s*id: researchBurnFace/);
    assert.match(qml,/visible: !researchBurnFace\.receiptReady/);
    assert.match(qml,/visible: researchBurnFace\.receiptReady/);
});

test("shared burn sequence preserves arm progress and gates verified receipt",()=>{
    const face=qml.slice(qml.indexOf("id: researchBurnFace"),
                         qml.indexOf("id: cancelManagedResearchBurn"));
    for(const binding of [
        "armed: trashLauncher.researchBurnClickArmed",
        "armReady: trashLauncher.researchBurnLoadComplete",
        "armProgress: trashLauncher.researchBurnLoadProgress",
        "operationStage: trashLauncher.burnUiStage",
        "verified: trashLauncher.burnReceiptVerified"
    ]) assert.ok(face.includes(binding),binding);
    assert.match(face,/: "CLICK AGAIN \/\/ BURN"/);
    const sequence=fs.readFileSync(path.resolve(__dirname,"../../components/EnergyProgressBurnSequence.qml"),"utf8");
    // Evaluate the actual readonly QML expressions with synthetic owner inputs.
    function expression(name) {
        const match=sequence.match(new RegExp("readonly property (?:bool|string) "+name+":\\s*([\\s\\S]*?)(?=\\n    (?:readonly property|property|//))"));
        assert.ok(match,"missing "+name);
        return match[1].trim();
    }
    function state(armed,operationStage,verified,travel,phase,repair,finishFrom,active,reducedMotion=false) {
        const ctx={armed,operationStage,verified,travel,reducedMotion,burnFace:{phase,fireState:{repair,active},finishFrom}};
        for(const name of ["terminal","verifiedResult","operationVisible","ashVisible","burnPhase","receiptReady"])
            ctx[name]=vm.runInNewContext(expression(name),ctx);
        return ctx;
    }
    assert.equal(state(false,"",false,0,"idle",0,0,false).ashVisible,false);
    assert.equal(state(true,"",false,0,"idle",0,0,false).ashVisible,true);
    assert.equal(state(true,"clicked",false,0,"idle",0,0,false).receiptReady,false);
    const working=state(true,"working",false,.9,"running",0,0,true);
    assert.equal(working.ashVisible,false);
    assert.equal(working.burnPhase,"running");
    assert.equal(working.receiptReady,false);
    assert.equal(state(true,"result",true,.5,"running",0,0,true).burnPhase,"running");
    assert.equal(state(true,"result",true,.9,"success",.5,0,true).receiptReady,false);
    assert.equal(state(true,"result",true,.9,"success",1,0,false).receiptReady,true);
    assert.equal(state(true,"result",false,.9,"success",1,0,false).receiptReady,false);
    assert.equal(state(true,"result",false,.9,"failure",0,1,true).burnPhase,"failure");
    assert.equal(state(true,"error",false,.9,"failure",0,1,true).receiptReady,false);
    assert.equal(state(true,"error",false,.9,"failure",0,1,false).receiptReady,true);
    assert.equal(state(true,"result",true,0,"success",1,0,false,true).burnPhase,"success");
    assert.match(sequence,/progress: sequence\.armProgress/);
    assert.match(sequence,/phase: sequence\.ashVisible \? \(sequence\.armReady \? "ready" : "running"\) : "idle"/);
    assert.match(sequence,/visible: sequence\.ashVisible/);
    assert.match(sequence,/visible: sequence\.operationVisible/);
    assert.doesNotMatch(sequence,/\b(?:Process|FileView|MouseArea|ActionButton|TapHandler)\s*\{/);
    assert.doesNotMatch(sequence,/\b(?:confirmBurn|confirmResearchBurn|advanceResearchBurn)\s*\(/);
});

test("single Burn menu filters both sources and requires scope for bulk",()=>{
    assert.match(qml,/id: burnSourceFilters/);
    assert.match(qml,/model: trashLauncher\.burnDisplayRows/);
    assert.match(qml,/fileRows\.concat\(copyRows\)/);
    for(const v of ["all","files","records","events","research"]){
        assert.ok(qml.includes('{id:"'+v+'", label:'),v);
    }
    assert.match(qml,/onLeftClicked: trashLauncher\.setMode\("burn"\)/);
    assert.match(qml,/trashLauncher\.burnFilter === "files"/);
    assert.match(qml,/trashLauncher\.burnFilter === "records"/);
    assert.match(qml,/onLeftClicked: \{\s+if \(trashLauncher\.burnFilter === "all"\)\s+trashLauncher\.armCombinedBurnAll\(\);\s+else if \(trashLauncher\.burnFilter === "files"\)/);
});


// Native acceptance found a real regression: file Burn's first click stayed on
// LOADING SAFETY... forever. The animation used to complete only for managed
// copies because file Burn deliberately has researchBurnId === "".
function finishRealQmlArmAnimation(ctx) {
    const first=qml.indexOf("id: researchBurnArmAnimation");
    const end=qml.indexOf("// The second click",first);
    assert.ok(first>=0 && end>first,"missing shared QML Burn animation");
    const animation=qml.slice(first,end);
    const callback=animation.match(/onFinished:\s*\{([\s\S]*?)\n\s{8}\}/);
    assert.ok(callback,"missing QML animation completion callback");
    ctx.trashLauncher=ctx;
    Object.defineProperty(ctx,"burnConfirmationOpen",{
        configurable:true,
        get(){return ctx.confirmMode!=="" || ctx.researchBurnId!=="" || ctx.burnUiStage!=="";}
    });
    vm.runInContext(callback[1],ctx);
}

test("P1 native regression: single GIO file reaches second Burn click after real QML animation",()=>{
    const ctx=harness();
    ctx.file={name:"disposable.txt",uri:"trash:///disposable.txt",
              original:"/tmp/disposable.txt"};
    assert.equal(vm.runInContext("armBurn(file)",ctx),true);
    assert.equal(ctx.researchBurnId,""); // The old animation condition rejected this.
    ctx.researchBurnPointerRelocated=true;
    assert.equal(vm.runInContext("advanceResearchBurn()",ctx),true);
    assert.equal(ctx.researchBurnClickArmed,true);
    assert.equal(ctx.researchBurnLoadComplete,false);
    finishRealQmlArmAnimation(ctx);
    assert.equal(ctx.researchBurnLoadComplete,true,
                 "GIO file must become CLICK AGAIN // BURN after 850 ms");
    assert.equal(ctx.calls.length,0,"arming must not delete a file");
    assert.equal(vm.runInContext("advanceResearchBurn()",ctx),true);
    assert.equal(ctx.burnUiStage,"clicked");
    assert.equal(ctx.delays,1);
    assert.equal(ctx.calls.length,0,"second click still waits for safety feedback");
});

test("P1 native regression: GIO Burn All animation has the same bounded arming path",()=>{
    const ctx=harness({burnFilter:"files"});
    assert.equal(vm.runInContext("armBurnAll()",ctx),true);
    assert.equal(ctx.confirmMode,"all");
    assert.equal(ctx.researchBurnId,"");
    ctx.researchBurnPointerRelocated=true;
    assert.equal(vm.runInContext("advanceResearchBurn()",ctx),true);
    finishRealQmlArmAnimation(ctx);
    assert.equal(ctx.researchBurnLoadComplete,true);
    assert.equal(vm.runInContext("advanceResearchBurn()",ctx),true);
    assert.equal(ctx.burnUiStage,"clicked");
    assert.equal(ctx.calls.length,0,"no Burn All before delayed confirmation");
});

test("P1 regression: managed-copy Burn still arms and canceled modal never completes",()=>{
    const ctx=harness();
    assert.equal(vm.runInContext("armResearchBurn(researchRows[0])",ctx),true);
    ctx.researchBurnPointerRelocated=true;
    assert.equal(vm.runInContext("advanceResearchBurn()",ctx),true);
    finishRealQmlArmAnimation(ctx);
    assert.equal(ctx.researchBurnLoadComplete,true,"managed copy must not regress");
    vm.runInContext("clearResearchBurn()",ctx);
    ctx.researchBurnLoadComplete=false;
    finishRealQmlArmAnimation(ctx);
    assert.equal(ctx.researchBurnLoadComplete,false,"canceled modal must remain disarmed");
    assert.equal(ctx.calls.length,0);
});

test("P1 regression: paused/offscreen and unarmed animations cannot grant a Burn click",()=>{
    for(const overrides of [
        {menuOpen:false,confirmMode:"item",researchBurnClickArmed:true},
        {menuOpen:true,confirmMode:"",researchBurnClickArmed:true},
        {menuOpen:true,confirmMode:"item",researchBurnClickArmed:false},
        {menuOpen:true,confirmMode:"item",researchBurnClickArmed:true,burnUiStage:"working"}
    ]) {
        const ctx=harness(overrides);
        finishRealQmlArmAnimation(ctx);
        assert.equal(ctx.researchBurnLoadComplete,false,JSON.stringify(overrides));
        assert.equal(ctx.calls.length,0);
    }
});


test("ALL Burn arms both reviewed stores and delays both mutations until second click",()=>{
    const ctx=harness({
        burnFilter:"all", indexReady:true, lastError:false,
        total:2, revision:"b".repeat(64),
        researchBinCount:1,researchBinRows:[copy],
        researchBinDigest:"d".repeat(64)
    });
    ctx.Quickshell={dataDir:"/tmp/disposable-test-data"};
    assert.equal(vm.runInContext("armCombinedBurnAll()",ctx),true);
    assert.equal(ctx.confirmMode,"combined");
    assert.equal(ctx.confirmCount,2);
    assert.equal(ctx.researchBurnCount,1);
    assert.equal(ctx.researchBurnScope,"combined");
    assert.equal(ctx.calls.length,0);
    assert.equal(vm.runInContext("advanceResearchBurn()",ctx),false);
    ctx.researchBurnPointerRelocated=true;
    assert.equal(vm.runInContext("advanceResearchBurn()",ctx),true);
    finishRealQmlArmAnimation(ctx);
    assert.equal(ctx.researchBurnLoadComplete,true);
    assert.equal(ctx.calls.length,0);
    assert.equal(vm.runInContext("advanceResearchBurn()",ctx),true);
    assert.equal(ctx.burnUiStage,"clicked");
    assert.equal(ctx.calls.length,0,"even second click must wait 420ms");
    ctx.burnUiStage="working"; // simulated genuine timer callback
    assert.equal(vm.runInContext("confirmBurn()",ctx),true);
    assert.deepEqual(Array.from(ctx.calls[0].args),[
        "burn-all","/tmp/disposable-test-data","b".repeat(64),"2",
        "8","1","d".repeat(64),
        "BURN_ALL_FILES_AND_COPIES_CONFIRMED"
    ]);
    assert.equal(ctx.calls[0].action,"burn-combined");
});

test("ALL Burn refuses missing inventory or wrong revision and never schedules deletion",()=>{
    for(const changes of [
        {indexReady:false}, {lastError:true},
        {researchBinDigest:""},
        {total:0,researchBinCount:0,researchBinRows:[]},
        {researchBinCount:2,researchBinRows:[copy]}
    ]){
        const ctx=harness({
            burnFilter:"all",indexReady:true,lastError:false,total:1,
            researchBinCount:1,researchBinRows:[copy],
            researchBinDigest:"d".repeat(64),...changes
        });
        assert.equal(vm.runInContext("armCombinedBurnAll()",ctx),false,
                     JSON.stringify(changes));
        assert.equal(ctx.calls.length,0);
    }
    for(const changes of [
        {revision:"a".repeat(64)},
        {total:4},
        {researchRevision:9},
        {researchBinDigest:"e".repeat(64)},
        {researchBinCount:2}
    ]){
        const ctx=harness({burnFilter:"all",indexReady:true,lastError:false,
                           researchBinDigest:"d".repeat(64)});
        ctx.Quickshell={dataDir:"/tmp/disposable-test-data"};
        assert.equal(vm.runInContext("armCombinedBurnAll()",ctx),true);
        ctx.researchBurnPointerRelocated=true;
        assert.equal(vm.runInContext("advanceResearchBurn()",ctx),true);
        Object.assign(ctx,changes);
        assert.equal(vm.runInContext("advanceResearchBurn()",ctx),false,
                     JSON.stringify(changes));
        ctx.burnUiStage="working";
        assert.equal(vm.runInContext("confirmBurn()",ctx),false,
                     JSON.stringify(changes));
        assert.equal(ctx.calls.length,0);
    }
});

test("ALL Burn button uses both scopes and advertises non-atomic partial outcome",()=>{
    assert.match(qml,/burnFilter === "all"\s*\?\s*trashLauncher\.indexReady/);
    assert.match(qml,/trashLauncher\.armCombinedBurnAll\(\)/);
    assert.match(qml,/BURN ALL \/\/ SYSTEM FILES \+ TRASHED COPIES/);
    assert.match(qml,/Two separate backends; a failure can leave a PARTIAL deletion/);
    assert.match(qml,/action === "burn-combined"\s*\?\s*Quickshell\.shellPath\("scripts\/trash\/trash_all_cli.py"\)/);
    assert.match(qml,/confirmMode === "combined"/);
    assert.match(qml,/BURN_ALL_FILES_AND_COPIES_CONFIRMED/);
    assert.doesNotMatch(qml,/burnFilter === "all"\s*\?\s*trashLauncher\.armBurnAll\(\)/);
});
