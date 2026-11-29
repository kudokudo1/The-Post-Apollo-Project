#!/usr/bin/env node
"use strict";
const fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const ctx=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname,"../../services/hub/ApolloHubNotesPolicy.js"),"utf8").replace(/^\.pragma library\s*/m,""),ctx);
let doc=ctx.emptyDocument();
doc=ctx.create(doc,"Original","Keep **Markdown**\n🌲",100).document;
doc=ctx.create(doc,"Second","Other",101).document;
const v1=doc;
const v2=ctx.createFolder(v1,null,"Work").document;
const moved=ctx.moveNote(v2,"n1",1,"f1",102).document;
const v3=ctx.setNoteMetadata(moved,"n1",2,["forest"],true,103).document;
const v4=ctx.setNoteLinks(v3,"n1",3,["n2"],104).document;
process.stdout.write(JSON.stringify([v1,v2,v3,v4].map(d=>ctx.parse(ctx.serialize(d)).document)));
