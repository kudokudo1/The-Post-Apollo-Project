"use strict";
const fs=require("node:fs"),vm=require("node:vm");
const {project}=require("./TaskBucketsR3b2.cjs");
const legacy=vm.createContext({});
vm.runInContext(fs.readFileSync("services/hub/ApolloHubTodoPolicy.js","utf8").replace(/^\.pragma library\s*$/m,""),legacy);
const s=JSON.parse(fs.readFileSync(0,"utf8"));
const origins=new Map(s.origins.map(o=>[o.taskId,{noteId:o.noteId,title:o.title,occurrence:o.occurrence}]));
const doc={version:3,nextId:s.model.nextId,nextProjectId:s.model.nextProjectId,
 projects:s.model.projects.map(({id,name,createdAtMs,updatedAtMs})=>({id,name,createdAtMs,updatedAtMs})),
 tasks:s.model.tasks.map(({id,title,done,createdAtMs,updatedAtMs,priority,description,dueDate,projectId})=>{
  const t={id,title,done,createdAtMs,updatedAtMs,priority,description,dueDate,projectId};
  if(origins.has(id))t.noteOrigin=origins.get(id);return t;
 })};
const result=project({document:doc,revision:s.revision,nextBucketId:s.nextBucketId,buckets:s.buckets,placements:s.placements},legacy);
process.stdout.write(JSON.stringify(result));
