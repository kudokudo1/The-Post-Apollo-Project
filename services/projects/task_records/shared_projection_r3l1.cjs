"use strict";
// Disposable read-only projection using the actual production policy functions.
const fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const root=path.resolve(__dirname,"../../..");
function policy(relative) {
    const ctx=vm.createContext({});
    vm.runInContext(fs.readFileSync(path.join(root,relative),"utf8").replace(/^\.pragma library\s*$/m,""),ctx);
    return ctx;
}
const todo=policy("services/hub/ApolloHubTodoPolicy.js");
const today=policy("widgets/tasks/TaskTodayPolicy.js");
const planner=policy("widgets/tasks/TaskPlannerPolicy.js");
const {document,revision,digest,day}=JSON.parse(fs.readFileSync(0,"utf8"));
if (!todo.validate(document).ok) throw Error("UNREPRESENTABLE_LEGACY_PROJECTION");
const snapshot=todo.view(document.tasks.length?"ready":"empty",document,"");
// This is an observation, not permission to use legacy mutators.
snapshot.writable=false;
if(typeof day!=="string" || !/^\d{4}-\d{2}-\d{2}$/.test(day)) throw Error("INVALID_CIVIL_DATE");
process.stdout.write(JSON.stringify({revision,digest,snapshot,
    today:today.view(snapshot,day),planner:planner.view(snapshot,day.slice(0,7)+"-01",day,day),
    hub:{items:snapshot.items,total:snapshot.total,remaining:snapshot.remaining},
    projects:{items:snapshot.items,projects:snapshot.projects}}));
