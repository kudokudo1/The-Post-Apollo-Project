"use strict";
// Reuse the exact legacy Notes transfer policy; no production write.
const fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const root=path.resolve(__dirname,"../../..");
const policy=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(root,"services/hub/ApolloHubTodoPolicy.js"),"utf8").replace(/^\.pragma library\s*$/m,""),policy);
const {document,batch,nowMs}=JSON.parse(fs.readFileSync(0,"utf8"));
process.stdout.write(JSON.stringify(policy.importNoteTasks(document,batch,nowMs)));
