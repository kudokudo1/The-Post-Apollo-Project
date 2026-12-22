"use strict";
const test=require("node:test");
const assert=require("node:assert/strict");
const fs=require("node:fs");
const path=require("node:path");
const qml=fs.readFileSync(path.resolve(__dirname,"../../widgets/appcontrol/SystemMonitorView.qml"),"utf8");
const a=qml.indexOf("                ListView {\n                    id: contributorScroll");
const z=qml.indexOf("                NeonScrollBar {",a);
const list=qml.slice(a,z);
test("one contributor model uses a native finite viewport in the pinned host",()=>{
    assert.ok(a>=0&&z>a);
    assert.match(qml,/detailAvailable: !detailSubscriptionControl\s*\|\| \(detailSubscribed && detailSettled\)/);
    const readRows=list.match(/rawRows: (systemMonitorBody\.detailAvailable\s*\? controller\.contributorRows\(systemMonitorBody\.currentComponent\) : \[\])/)[1];
    const runtime={systemMonitorBody:{detailAvailable:false,currentComponent:"owned-memory"}};
    let reads=0;
    runtime.controller={contributorRows(component) {
        assert.equal(component,"owned-memory");
        reads++;
        return ["current"];
    }};
    assert.deepEqual(Array.from(vm.runInNewContext(readRows,runtime)),[]);
    assert.equal(reads,0,"paused or waiting must not call the contributor reader");
    runtime.systemMonitorBody.detailAvailable=true;
    assert.deepEqual(Array.from(vm.runInNewContext(readRows,runtime)),["current"]);
    assert.equal(reads,1);
    assert.match(list,/model: systemMonitorBody\.compactMemoryReading[\s\S]*?visibleProcesses\([\s\S]*?: rawRows/);
    assert.doesNotMatch(list,/\bRepeater\s*\{/);
    assert.match(list,/cacheBuffer: 80/);
    assert.match(list,/reuseItems: false/);
    assert.match(list,/clip: systemMonitorBody.pinnedInstrument/);
    assert.match(list,/interactive: systemMonitorBody.pinnedInstrument && contentHeight > height/);
        assert.match(qml,/readonly property real pinnedDetailsHeight:\s*Math.max\(0, height - fixedInstrument.height - spacing/);
    assert.match(qml,/height: systemMonitorBody.pinnedInstrument \? systemMonitorBody.pinnedDetailsHeight\s*: contributorScroll.fullFlowHeight/);
    assert.match(qml,/flickable: contributorScroll/);
    assert.match(qml,/contributorScroll.positionViewAtBeginning\(\)/);
});
test("row geometry, source order, note and action remain intact",()=>{
    assert.match(list,/width: Math.max\(0, parent.width - 8\)\s*height: 38/);
    assert.match(list,/count \* 38 \+ Math.max\(0, count - 1\) \* systemMonitorBody.spacing/);
    assert.match(list,/required property var modelData/);
    assert.match(list,/String\(contributorRow.modelData.name \|\| "PROCESS"\)/);
    assert.match(list,/String\(contributorRow.modelData.valueText \|\| ""\)/);
    assert.match(list,/!!contributorRow.modelData.killable\s*&& Number\.isSafeInteger\(contributorRow.modelData.pid\)\s*&& contributorRow.modelData.pid > 1/);
    assert.match(list,/systemMonitorBody.beginContributorReview\(\s*contributorRow.modelData\s*\)/);
    assert.match(list,/text: contributorRow.modelData.startTicks > 0 \? "TERM" : "NO ID"/);
    assert.match(list,/text: systemMonitorBody\.pinnedMemoryInk \? "✦" : "⚙"/);
    assert.match(list,/NO PER-PROCESS ATTRIBUTION AVAILABLE/);
    assert.match(list,/visible: contributorScroll.count === 0/);
    assert.doesNotMatch(list,/\.slice\(|\.sort\(|\.filter\(/);
});

const vm=require("node:vm");
const labelSource=fs.readFileSync(path.resolve(__dirname,"../../components/MemoryProcessLabel.js"),"utf8");
const paletteSource=fs.readFileSync(path.resolve(__dirname,"../../components/SystemHelpPolicy.js"),"utf8");
const label={}; const palette={};
vm.runInNewContext(labelSource.replace(/^\.pragma library/m,""),label);
vm.runInNewContext(paletteSource.replace(/^\.pragma library/m,""),palette);
test("bounded known roles come from leading child switches and an agreeing Chromium owner",()=>{
    const base={name:"brave",comm:"brave",pid:18};
    for(const [args,role] of [
        ["/opt/brave/brave --type=renderer --private-hint=secret","RENDERER"],
        ["brave --type=gpu-process","GPU"],
        ["brave --type=utility --utility-sub-type=network.mojom.NetworkService","NETWORK"],
        ["brave --type=utility --utility-sub-type=audio.mojom.AudioService","AUDIO"],
        ["brave --type=utility --utility-sub-type=other.mojom.PrivateName","UTILITY"],
        ["brave --type=zygote --no-zygote-sandbox","ZYGOTE"]
    ]) {
        const output=label.presentation({...base,args},true);
        assert.equal(output.label,"Brave // "+role);
        assert.equal(output.secondary,"PID 18");
        assert.doesNotMatch(JSON.stringify(output),/secret|PrivateName|--type/);
    }
    const repeated={...base,args:"brave --type=renderer"};
    assert.equal(label.presentation(repeated,true).label,label.presentation({...repeated,pid:19},true).label);
    assert.notEqual(label.presentation(repeated,true).secondary,label.presentation({...repeated,pid:19},true).secondary);
});
test("unknown, malformed, truncated, or census-only metadata safely falls back",()=>{
    const base={name:"brave",comm:"brave",pid:18};
    for(const args of [
        "brave --type=renderer-extra",
        "brave --type=renderer --type=gpu-process",
        "brave --type=renderer.service",
        "brave https://example.test/--type=renderer",
        'brave --profile-name="foo --type=renderer"',
        'brave --type="renderer"',
        "unrelated --type=renderer",
        "brave --type=renderer\n",
        "brave --type=renderer --utility-sub-type=audio.mojom.AudioService",
        "a".repeat(746)+"brave --type=renderer-extra"
    ]) assert.equal(label.presentation({...base,args},true).label,"Brave // PID 18");
    assert.equal(label.presentation({name:"Chat",pid:30,args:"brave --type=renderer"},true).label,"Chat // PID 30");
    assert.equal(label.presentation({name:"autotiling",pid:31},true).label,"autotiling // PID 31");
    assert.equal(label.presentation({...base,args:"brave --type=renderer"},false).label,"Brave // PID 18");
    assert.equal(label.presentation({...base,censusLean:true,args:"brave --type=renderer"},true).label,"Brave // PID 18");
    assert.equal(label.presentation({name:"/private/path/task",pid:"3"},true).label,"task // PID ?");
    assert.equal(palette.slashInk(label.presentation({name:"<b>&",pid:7},false).label),
        '&lt;b&gt;&amp; <font color="#ffffff">//</font> PID 7');
});

test("folder boundaries require birth-attested matching ownership and keep raw action rows",()=>{
    function brave(pid,startTicks,ppid,args="brave") {
        return {pid,startTicks,ppid,args,name:"brave",comm:"brave"};
    }
    const a=brave(10,100,2), zg=brave(11,101,10,"brave --type=zygote");
    const renderer=brave(12,102,11,"brave --type=renderer");
    const b=brave(20,150,2), gpu=brave(21,151,20,"brave --type=gpu-process");
    const sameName=brave(30,100,2);
    const missing=brave(31,101,333,"brave --type=renderer");
    const youngerParent=brave(32,99,10,"brave --type=renderer");
    const cyclic=brave(33,103,33,"brave --type=renderer");
    const mismatched=brave(34,103,10,"chrome --type=renderer");
    const noBirth=brave(35,0,10,"brave --type=renderer");
    const duplicate=brave(31,101,10,"brave --type=renderer");
    const shell={pid:41,startTicks:10,ppid:2,name:"bash",comm:"bash",args:"bash"};
    const shellChild=brave(42,20,41,"brave --type=renderer");
    const loose=[sameName,missing,youngerParent,cyclic,mismatched,noBirth,duplicate,shell,shellChild];
    const source=[renderer,a,b,gpu,zg,...loose];
    const graph=source.map(row=>({...row,cpuParsedAtMs:1000}));
    assert.equal(label.appFolders(source,graph,13001).length,source.length,"old graph cannot group");
    assert.equal(label.appFolders(source,[],1000).length,source.length,"no graph cannot group");
    const recycled=graph.map(row=>row.pid===a.pid?{...row,startTicks:1}:row);
    assert.equal(label.appFolders(source,recycled,1000).filter(row=>row._memoryGroupHeader).length,
        1,"same PID with different birth does not become a root");
    const output=label.appFolders(source,graph,1000);
    assert.equal(output.length,2+loose.length);
    assert.equal(output[0].key,"10:100");
    assert.equal(output[1].key,"20:150");
    assert.equal(output[0].listed.length,3);
    assert.equal(output[1].listed.length,2);
    assert.equal(output[0].killable,undefined,"folder has no action identity");
    for(let i=0;i<loose.length;i++) assert.equal(output[i+2],loose[i]);
    const expanded=label.visibleProcesses(output,"10:100");
    assert.equal(expanded[1],a,"root action row stays exactly the original object");
    assert.equal(expanded[2],renderer);
    assert.equal(expanded[3],zg);
    assert.equal(expanded[4],output[1],"other browser session stays collapsed");
    assert.equal(label.visibleProcesses(output,"").length,output.length);
});

test("ChatGPT desktop needs the observed package path and distinct lineage",()=>{
    const bin="/usr/lib/chatgpt/ChatGPT";
    const app=(pid,ppid,startTicks,tail="",exe=bin)=>({
        pid,ppid,startTicks,name:"ChatGPT",comm:"ChatGPT",args:exe+tail
    });
    const a=app(50,2,200), b=app(60,2,300);
    const ar=app(51,50,201," --type=renderer --hidden=unused");
    const bg=app(61,60,301," --type=gpu-process");
    const sameName=app(52,50,202," --type=renderer","/tmp/ChatGPT");
    const unknown=app(53,50,203," --type=unrecognized");
    const missing=app(54,49,204," --type=utility");
    const brave={pid:55,ppid:50,startTicks:205,name:"brave",comm:"brave",args:"brave --type=renderer"};
    const source=[ar,a,b,bg,sameName,unknown,missing,brave];
    const graph=source.map(row=>({...row,cpuParsedAtMs:1000}));
    const output=label.appFolders(source,graph,1000);
    assert.equal(output.length,6);
    assert.equal(output[0].app,"ChatGPT");
    assert.equal(output[1].app,"ChatGPT");
    assert.equal(output[0].listed[1],ar);
    assert.equal(output[1].listed[1],bg);
    assert.equal(label.presentation(ar,true).label,"ChatGPT // RENDERER");
    assert.equal(label.presentation(sameName,true).label,"ChatGPT // PID 52");
    assert.equal(output[2],sameName);
    assert.equal(output[3],unknown);
    assert.equal(output[4],missing);
    assert.equal(output[5],brave);
});

test("Go To requires exact current PID/birth/comm and unique numeric window IDs",()=>{
    const target={pid:27,startTicks:809,comm:"brave"};
    const row={...target,cpuParsedAtMs:100};
    const owned={pid:27,id:30}, second={pid:27,id:31};
    const other={pid:28,id:32};
    const ids=(rows,wins,now=100)=>Array.from(label.windowCandidates(target,rows,wins,now),x=>x.id);
    assert.deepEqual(ids([row],[owned,second,other]),[30,31]);
    assert.deepEqual(ids([row],[owned,{...other,id:30},second]),[31]);
    assert.deepEqual(ids([row],[{...owned,id:"30"},{...owned,id:-1},other]),[]);
    assert.deepEqual(ids([{...row,startTicks:810}],[owned]),[]);
    assert.deepEqual(ids([{...row,comm:"ChatGPT"}],[owned]),[]);
    assert.deepEqual(ids([row,row],[owned]),[]);
    assert.deepEqual(ids([row],[owned],12101),[]);
});
test("Memory typography keeps numeric ink, white suffixes and safe PID markup",()=>{
    const m="#abcabc", w='#ffffff';
    const tag=(s,c)=>'<font color="'+c+'">'+s+'</font>';
    assert.equal(label.measurementInk("12.5 MiB RSS / 1.2%",m),
        tag("12",m)+tag(".",w)+tag("5",m)+" "+tag("MiB",w)+" "+tag("RSS",m)+" "+tag("/",w)+" "+
        tag("1",m)+tag(".",w)+tag("2",m)+tag("%",w));
    assert.equal(label.processInk("<name> // PID 938",m),
        "&lt;name&gt; "+tag("//",w)+" "+tag("PID",m)+" "+tag("938",w));
    assert.equal(label.processInk("ChatGPT // GPU",m), "ChatGPT "+tag("//",w)+" GPU");
});

test("Go To child resolves only to its own verified app instance",()=>{
    const main={pid:20,comm:"brave",startTicks:40,args:"brave"};
    const peer={...main,pid:30};
    const child={...main,pid:21,startTicks:42,ppid:20,args:"brave --type=renderer"};
    const rows=[main,peer,child];
    const graph=rows.map(row=>({...row,cpuParsedAtMs:500}));
    assert.equal(label.helperAppOwner(child,rows,graph,500),main);
    assert.equal(label.helperAppOwner(main,rows,graph,500),null);
    assert.equal(label.helperAppOwner({...child,startTicks:43},rows,graph,500),null);
    assert.equal(label.helperAppOwner(child,rows,graph.map(x=>x.pid===20?{...x,startTicks:39}:x),500),null);
    assert.equal(label.helperAppOwner(child,rows,graph,13000),null);
    const moved=graph.map(x=>x.pid===21?{...x,ppid:30}:x);
    assert.equal(label.helperAppOwner(child,rows,moved,500),peer);
    assert.equal(label.sameProcess(label.helperAppOwner(child,rows,moved,500),main),false);
});
test("generic memory tree uses only listed, same-frame process edges without app ownership",()=>{
    const user="fixture", now=1000;
    const member=(pid,ppid,startTicks,comm)=>({pid,ppid,startTicks,comm,user,cpuParsedAtMs:now});
    const root=member(20,8,100,"unfamiliar");
    const child=member(30,20,101,"worker");
    const grandchild=member(40,30,102,"helper");
    const sibling=member(50,20,103,"other");
    const orphan=member(60,70,104,"worker");
    const protectedRoot=member(80,1,105,"session");
    const protectedChild=member(90,80,106,"app");
    const changedParent=member(100,20,110,"new");
    const rows=[grandchild,child,sibling,root,orphan,protectedRoot,protectedChild,changedParent];
    const graph=rows.slice(0,-1).concat([{...changedParent,ppid:73}]);
    const model=label.displayFolders(rows,graph,now);
    const family=model.find(x=>x.processFamily);
    assert.ok(family);
    assert.deepEqual(Array.from(family.listed,x=>x.pid),[20,30,40,50]);
    const visible=label.visibleProcesses(model,family.key);
    assert.deepEqual(Array.from(visible.slice(1,5),x=>x._memoryProcessDepth),[0,1,2,1]);
    assert.notEqual(label.helperAppOwner(child,rows,graph,now),root);
    assert.equal(visible.filter(x=>x.pid===40).length,1);
    assert.ok(model.includes(orphan) && model.includes(protectedChild) && model.includes(changedParent));
    const recycled=graph.map(x=>x.pid===20?{...x,startTicks:999}:x);
    assert.ok(!label.displayFolders([root,child],recycled,now).some(x=>x.processFamily));
    const splitFrame=graph.map(x=>x.pid===30?{...x,cpuParsedAtMs:999}:x);
    assert.ok(!label.displayFolders([root,child],splitFrame,now).some(x=>x.processFamily));
    const duplicate=graph.concat([{...root}]);
    assert.ok(!label.displayFolders([root,child],duplicate,now).some(x=>x.processFamily));
    const over=[root,...Array.from({length:11},(_,i)=>member(200+i,20,201+i,"busy"))];
    assert.equal(label.displayFolders(over,over,now).length,over.length,"broad manager tree stays flat");
});
