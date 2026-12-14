"use strict";
const fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const root=path.resolve(__dirname,"../../..");
const {migrate}=require("./TaskHierarchyMigrationR3c1.cjs");
function policy(relative){
 const c=vm.createContext({});
 vm.runInContext(fs.readFileSync(path.join(root,relative),"utf8").replace(/^\.pragma library\s*$/m,""),c);
 return c;
}
const legacy=policy("services/hub/ApolloHubTodoPolicy.js");
const strict=policy("services/projects/UnifiedProjectModelV2.js");
const raw=fs.readFileSync(0,"utf8");
const result=migrate(raw,legacy,strict);
if(!result.ok){process.stdout.write(JSON.stringify(result));}
else {
 const s=result.envelope.state,doc=s.document;
 const model={version:2,revision:0,nextId:doc.nextId,nextProjectId:doc.nextProjectId,nextOperationId:1,
   projects:doc.projects.map(p=>({...p,family:"normal",remote:null,fields:[]})),
   tasks:doc.tasks.map(t=>{const {noteOrigin,...record}=t;return {...record,remote:null,values:{}};}),
   operations:[]};
 const verified=strict.verify(model);
 if(!verified.ok)process.stdout.write(JSON.stringify({ok:false,reason:verified.reason}));
 else {
 const origins=doc.tasks.filter(t=>t.noteOrigin).map(t=>({taskId:t.id,...t.noteOrigin})).sort((a,b)=>a.taskId<b.taskId?-1:a.taskId>b.taskId?1:0);
 const placements=s.placements.slice().sort((a,b)=>a.id<b.id?-1:a.id>b.id?1:0);
 process.stdout.write(JSON.stringify({ok:true,sourceDigest:result.envelope.sourceDigest,normalized:doc,state:{model,revision:0,nextBucketId:1,buckets:[],origins,placements}}));
 }
}
