#!/usr/bin/env node
"use strict";
// Exercise the actual Hub B8 Notes policy; no real user data or file writes.
const assert=require("node:assert/strict");
const fs=require("node:fs");
const path=require("node:path");
const vm=require("node:vm");

const script=fs.readFileSync(path.join(__dirname,
    "../../services/hub/ApolloHubNotesPolicy.js"),"utf8")
    .replace(/^\.pragma library\s*/m,"");
const policy=vm.createContext({});
vm.runInContext(script,policy,{filename:"ApolloHubNotesPolicy.js"});

const time=1000000;
let base=policy.emptyDocument();
assert.equal(policy.validate(base).ok,true);
assert.equal(policy.displayList("empty",base).writable,true);
assert.equal(policy.displayList("loading",base).writable,false);
assert.equal(policy.displayList("unsupported",base,"UNSUPPORTED_VERSION").error,
             "UNSUPPORTED_VERSION");
assert.equal(policy.detail("error",base,"n1"),null);

let first=policy.create(base,"  Reading list  ","Line 1\r\nLine 2",time);
assert.equal(first.ok,true);
assert.equal(first.document.notes.length,1);
assert.equal(first.document.notes[0].id,"n1");
assert.equal(first.document.notes[0].title,"Reading list");
assert.equal(first.document.notes[0].body,"Line 1\nLine 2");
assert.equal(first.document.notes[0].revision,1);
assert.equal(first.document.nextId,2);
assert.equal(base.notes.length,0); // immutable
base=first.document;
assert.equal(policy.create(base,"", "body",time+10).reason,"INVALID_TITLE");
assert.equal(policy.create(base,"a\nb","body",time+10).reason,"INVALID_TITLE");
assert.equal(policy.create(base,"x".repeat(121),"body",time+10).reason,"INVALID_TITLE");
assert.equal(policy.create(base,"ok",null,time+10).reason,"INVALID_BODY");
assert.equal(policy.create(base,"ok","x".repeat(65537),time+10).reason,"INVALID_BODY");
assert.equal(policy.create(base,"ok","nul\u0000bad",time+10).reason,"INVALID_BODY");
assert.equal(policy.create(base,"ok","",0).reason,"INVALID_TIME");

let second=policy.create(base,"Quick note","",time+10);
assert.equal(second.ok,true);
base=second.document;
assert.equal(policy.displayList("ready",base).total,2);
assert.equal(policy.displayList("ready",base).items[0].id,"n2");
assert.equal(policy.displayList("ready",base).items[1].id,"n1");
let details=policy.detail("ready",base,"n1");
assert.equal(details.title,"Reading list");
assert.equal(details.body,"Line 1\nLine 2");
assert.equal(details.revision,1);
details.body="local edit is not stored";
assert.equal(base.notes[0].body,"Line 1\nLine 2");
assert.equal(policy.detail("saving",base,"n1"),null);
assert.equal(policy.detail("ready",base,"nope"),null);

assert.equal(policy.update(base,"n1",0,"Title","Body",time+20).reason,
             "STALE_REVISION");
assert.equal(policy.update(base,"n1",2,"Title","Body",time+20).reason,
             "STALE_REVISION");
assert.equal(policy.update(base,"n1",1,"Reading list","Line 1\nLine 2",
                           time+20).reason,"NO_CHANGE");
assert.equal(policy.update(base,"n1",1,"Title","Body",time-1).reason,
             "INVALID_TIME");
assert.equal(policy.update(base,"n1",1,"Title",123,time+20).reason,
             "INVALID_BODY");
assert.equal(policy.update(base,"missing",1,"Title","Body",time+20).reason,
             "UNKNOWN_ID");

const updated=policy.update(base,"n1",1,"Revised","Saved explicitly",time+30);
assert.equal(updated.ok,true);
assert.equal(updated.document.notes[0].id,"n1");
assert.equal(updated.document.notes[0].revision,2);
assert.equal(updated.document.notes[0].body,"Saved explicitly");
assert.equal(base.notes[0].revision,1);
assert.equal(policy.update(updated.document,"n1",1,"Old","Stale",time+40).reason,
             "STALE_REVISION");
assert.equal(policy.remove(updated.document,"n1",1,true).reason,
             "STALE_REVISION");
assert.equal(policy.remove(updated.document,"n1",2,false).reason,
             "CONFIRM_REQUIRED");
assert.equal(updated.document.notes.length,2);
const deleted=policy.remove(updated.document,"n1",2,true);
assert.equal(deleted.ok,true);
assert.equal(deleted.document.notes.length,1);
assert.equal(deleted.document.nextId,3);
assert.equal(policy.create(deleted.document,"Next","",time+70)
             .document.notes[1].id,"n3");

const raw=JSON.stringify(updated.document);
assert.equal(policy.parse(raw).ok,true);
assert.equal(policy.parse(raw).document.notes[0].revision,2);
assert.equal(policy.parse("{garbage").reason,"INVALID_JSON");
assert.equal(policy.parse("").reason,"INVALID_FILE");
assert.equal(policy.parse("x".repeat(1048577)).reason,"INVALID_FILE");
assert.equal(policy.parse(JSON.stringify({version:5,nextId:1,notes:[]})).reason,
             "UNSUPPORTED_VERSION");
assert.equal(policy.parse(JSON.stringify({version:1,nextId:1,notes:[{
    id:"n1",title:"A",body:"",revision:1,createdAtMs:1,updatedAtMs:1
}]})).reason,"SEQUENCE_REWIND");
assert.equal(policy.parse(JSON.stringify({version:1,nextId:3,notes:[
    {id:"n1",title:"A",body:"",revision:1,createdAtMs:1,updatedAtMs:1},
    {id:"n1",title:"B",body:"",revision:1,createdAtMs:1,updatedAtMs:1}
]})).reason,"DUPLICATE_ID");
for(const n of [
    {id:"n0",title:"T",body:"",revision:1,createdAtMs:1,updatedAtMs:1},
    {id:"n1",title:"",body:"",revision:1,createdAtMs:1,updatedAtMs:1},
    {id:"n1",title:"T ",body:"",revision:1,createdAtMs:1,updatedAtMs:1},
    {id:"n1",title:"T",body:"",revision:0,createdAtMs:1,updatedAtMs:1},
    {id:"n1",title:"T",body:"",revision:1,createdAtMs:10,updatedAtMs:5},
    {id:"n1",title:"T",body:"\u0000",revision:1,createdAtMs:1,updatedAtMs:1}
]){
    assert.equal(policy.parse(JSON.stringify({version:1,nextId:3,
                                             notes:[n]})).ok,false);
}
const extra={...updated.document,accessToken:"PRIVATE",notes:[
    {...updated.document.notes[0],exec:"DANGEROUS"},
    updated.document.notes[1]
]};
const parsedExtra=policy.parse(JSON.stringify(extra));
assert.equal(parsedExtra.ok,true);
assert.equal(JSON.stringify(parsedExtra.document).includes("PRIVATE"),false);
const listing=policy.displayList("ready",parsedExtra.document);
assert.equal(listing.items[0].title,"Revised");
assert.equal(listing.items[0].preview,"Saved explicitly");
assert.equal(JSON.stringify(listing).includes("DANGEROUS"),false);
assert.equal(JSON.stringify(listing).includes("createdAtMs"),false);
assert.equal(JSON.stringify(listing).includes("body"),false);
assert.equal(policy.displayList("saving",updated.document).writable,false);
assert.equal(policy.displayList("error",updated.document).total,0);
assert.equal(policy.displayList("unsupported",updated.document).total,0);

const full=policy.emptyDocument();
full.nextId=102;
full.notes=Array.from({length:100},(_,i)=>({
    id:"n"+(i+1),title:"Note "+i,body:"",revision:1,
    createdAtMs:1,updatedAtMs:1
}));
assert.equal(policy.validate(full).ok,true);
assert.equal(policy.create(full,"Extra","",time).reason,"CAPACITY");
const large=policy.create(policy.emptyDocument(),"Big","a".repeat(65536),time);
assert.equal(large.ok,true);
assert.equal(large.document.notes[0].body.length,65536);
assert.equal(policy.inputBody("with\r\nnewlines"),"with\nnewlines");

const markdown = "# Plan\n\n" + "- **保留** `code`\n".repeat(1800);
assert.ok(markdown.length > 20000 && markdown.length < policy.MAX_BODY_LENGTH);
const plan = policy.create(policy.emptyDocument(),"Foundation",markdown,time);
assert.equal(plan.ok,true);
assert.equal(policy.parse(policy.serialize(plan.document)).document.notes[0].body,markdown);
let crowded=policy.emptyDocument();
for(let i=0;i<15;i++) {
    const add=policy.create(crowded,"Plan "+i,"x".repeat(65536),time+i);
    assert.equal(add.ok,true); crowded=add.document;
}
assert.equal(policy.create(crowded,"Overflow","x".repeat(65536),time+20).reason,"NOTEBOOK_CAPACITY");
assert.equal(policy.update(crowded,"n1",1,"Escaped","\\\\".repeat(32768),time+30).reason,"NOTEBOOK_CAPACITY");
assert.equal(policy.parse(policy.serialize(crowded)).ok,true);

const sought=policy.create(policy.emptyDocument(),"Title","A".repeat(200)+" Hidden Needle",time);
assert.equal(policy.search("ready",sought.document,"NEEDLE")[0].id,"n1");
assert.equal(policy.search("ready",sought.document,"title").length,1);
assert.equal(policy.search("ready",sought.document,"missing").length,0);
assert.equal(policy.search("error",sought.document,"needle").length,0);
assert.equal(policy.search("ready",sought.document,"x".repeat(161)).length,0);
assert.equal(JSON.stringify(policy.search("ready",sought.document,"needle")).includes("Hidden Needle"),false);
const unsafe='# Heading\n**bold** and *italic*\n![x](https://example.org/evil)\n<img src="file:///private">\n`<script>`\n```\n<iframe>\n```';
const preview=policy.markdownPreview(unsafe);
assert.ok(preview.includes("<h1>Heading</h1>"));
assert.ok(preview.includes("<b>bold</b>") && preview.includes("<i>italic</i>"));
assert.ok(preview.includes("&lt;img") && preview.includes("&lt;iframe&gt;"));
assert.ok(preview.includes("<code>&lt;script&gt;</code>"));
assert.ok(!/<(?:img|iframe|script|a)(?:\s|>)/i.test(preview));
assert.equal(policy.markdownPreview("x".repeat(65537)),"");

// N2a: explicit v1->v2 first folder, nesting, revision-safe moves and deletion.
const legacy=policy.create(policy.emptyDocument(),"Original","Preserve this",time).document;
const top=policy.createFolder(legacy,null,"Post Apollo");
assert.equal(top.ok,true);
assert.equal(legacy.version,1);
assert.equal(top.document.version,2);
assert.equal(top.document.notes[0].folderId,null);
assert.equal(top.document.notes[0].body,"Preserve this");
assert.equal(top.document.notes[0].revision,1);
const sub=policy.createFolder(top.document,"f1","Forest");
assert.equal(sub.ok,true);
assert.equal(policy.createFolder(sub.document,"f1","forest").reason,"DUPLICATE_FOLDER");
assert.equal(policy.createFolder(sub.document,"missing","Unknown").reason,"UNKNOWN_FOLDER");
assert.equal(policy.createFolder(sub.document,null,"../escape").reason,"INVALID_FOLDER_NAME");
const inFolder=policy.create(sub.document,"Plan","Deep Forest",time+1,"f2");
assert.equal(inFolder.ok,true);
assert.equal(inFolder.document.notes[1].folderId,"f2");
const moved=policy.moveNote(inFolder.document,"n1",1,"f2",time+2);
assert.equal(moved.ok,true);
assert.equal(moved.document.notes[0].revision,2);
assert.equal(moved.document.notes[0].body,"Preserve this");
assert.equal(policy.moveNote(moved.document,"n1",1,null,time+3).reason,"STALE_REVISION");
assert.equal(policy.removeFolder(moved.document,"f2",1,true).reason,"FOLDER_NOT_EMPTY");
assert.equal(policy.removeFolder(sub.document,"f1",1,true).reason,"FOLDER_NOT_EMPTY");
assert.equal(policy.removeFolder(sub.document,"f2",1,false).reason,"CONFIRM_REQUIRED");
const renamed=policy.renameFolder(moved.document,"f2",1,"Deep Forest");
assert.equal(renamed.ok,true);
assert.equal(policy.renameFolder(renamed.document,"f2",1,"Stale").reason,"STALE_REVISION");
const projection=policy.displayList("ready",renamed.document);
assert.equal(projection.folders.find(f=>f.id==="f1").total,2);
assert.equal(policy.folderPath(projection.folders,"f2"),"NOTES / Post Apollo / Deep Forest");
assert.equal(policy.folderRows(projection.items,projection.folders,null)[0].kind,"folder");
assert.equal(policy.folderRows(projection.items,projection.folders,"f2").length,2);
assert.equal(policy.search("ready",renamed.document,"preserve")[0].folderId,"f2");
const edit=policy.update(renamed.document,"n1",2,"Original","New body",time+4);
assert.equal(edit.document.notes[0].folderId,"f2");
assert.equal(policy.parse(policy.serialize(edit.document)).document.folders[1].name,"Deep Forest");
const removed=policy.removeFolder(sub.document,"f2",1,true);
assert.equal(removed.ok,true);
assert.equal(removed.document.nextFolderId,3);
assert.equal(policy.createFolder(removed.document,"f1","Replacement").document.folders[1].id,"f3");
const cyclic=JSON.parse(policy.serialize(sub.document));
cyclic.folders[0].parentId="f2";
assert.equal(policy.validate(cyclic).reason,"INVALID_FOLDER_TREE");
const dangling=JSON.parse(policy.serialize(moved.document));
dangling.notes[0].folderId="f99";
assert.equal(policy.validate(dangling).reason,"INVALID_NOTE_FOLDER");
let deep=policy.emptyDocument();
let parent=null;
for(let i=1;i<=8;i++){
    const next=policy.createFolder(deep,parent,"Layer "+i);
    assert.equal(next.ok,true);
    deep=next.document; parent="f"+i;
}
assert.equal(policy.createFolder(deep,parent,"Too deep").reason,"FOLDER_DEPTH_LIMIT");
assert.equal(policy.parse(policy.serialize(legacy)).document.version,1);

// N2b metadata is explicit, independent of folder placement and source body.
const tags=policy.parseTags("Forest,  Architecture");
assert.equal(JSON.stringify(tags),'["forest","architecture"]');
assert.equal(policy.parseTags("forest, FOREST"),null);
assert.equal(policy.parseTags("#forest"),null);
assert.equal(policy.parseTags("a,,b"),null);
assert.equal(policy.parseTags("x".repeat(33)),null);
const tagged=policy.setNoteMetadata(legacy,"n1",1,tags,true,time+1);
assert.equal(tagged.ok,true);
assert.equal(tagged.document.version,3);
assert.equal(legacy.version,1);
assert.equal(tagged.document.notes[0].body,"Preserve this");
assert.equal(tagged.document.notes[0].folderId,null);
assert.equal(tagged.document.notes[0].revision,2);
assert.equal(policy.setNoteMetadata(tagged.document,"n1",1,[],false,time+2).reason,"STALE_REVISION");
assert.equal(policy.setNoteMetadata(tagged.document,"n1",2,tags,true,time+2).reason,"NO_CHANGE");
assert.equal(policy.setNoteMetadata(tagged.document,"n1",2,["Forest"],true,time+2).reason,"INVALID_NOTE_METADATA");
assert.equal(policy.search("ready",tagged.document,"#forest",true).length,1);
assert.equal(policy.search("ready",tagged.document,"#for",true).length,0);
assert.equal(policy.search("ready",tagged.document,"architecture").length,1);
const taggedFolder=policy.createFolder(tagged.document,null,"Plans");
assert.equal(taggedFolder.document.version,3);
const relocated=policy.moveNote(taggedFolder.document,"n1",2,"f1",time+2);
assert.equal(relocated.document.notes[0].favorite,true);
assert.equal(relocated.document.notes[0].tags[0],"forest");
const retitled=policy.update(relocated.document,"n1",3,"Original","Edited",time+3);
assert.equal(retitled.document.notes[0].tags[1],"architecture");
assert.equal(retitled.document.notes[0].folderId,"f1");
const extraNote=policy.create(retitled.document,"Other","Body",time+4);
assert.equal(extraNote.document.notes[1].favorite,false);
assert.equal(policy.search("ready",extraNote.document,"",true).length,1);
assert.equal(policy.search("error",extraNote.document,"",true).length,0);
const restoredMeta=policy.parse(policy.serialize(extraNote.document));
assert.equal(restoredMeta.ok,true);
assert.equal(restoredMeta.document.notes[0].favorite,true);
const malformedMeta=JSON.parse(policy.serialize(extraNote.document));
malformedMeta.notes[0].tags=["forest","forest"];
assert.equal(policy.validate(malformedMeta).reason,"INVALID_NOTE_METADATA");
const v2tagged=policy.setNoteMetadata(sub.document,"n1",1,["work"],false,time+5);
assert.equal(v2tagged.document.version,3);
assert.equal(v2tagged.document.folders.length,2);
assert.equal(v2tagged.document.notes[0].tags[0],"work");

// N2c: one stable directed edge, derived backlinks, no dangling targets.
const linked=policy.setNoteLinks(extraNote.document,"n1",4,["n2"],time+5);
assert.equal(linked.ok,true);
assert.equal(linked.document.version,4);
assert.equal(extraNote.document.version,3);
assert.equal(linked.document.notes[0].revision,5);
assert.equal(linked.document.notes[0].body,"Edited");
assert.equal(linked.document.notes[0].folderId,"f1");
assert.equal(linked.document.notes[0].favorite,true);
assert.equal(linked.document.notes[0].tags[0],"forest");
assert.equal(linked.document.notes[1].revision,1);
assert.equal(policy.setNoteLinks(linked.document,"n1",4,[],time+6).reason,"STALE_REVISION");
assert.equal(policy.setNoteLinks(linked.document,"n1",5,["n1"],time+6).reason,"INVALID_NOTE_LINKS");
assert.equal(policy.setNoteLinks(linked.document,"n1",5,["n2","n2"],time+6).reason,"INVALID_NOTE_LINKS");
assert.equal(policy.setNoteLinks(linked.document,"n1",5,["n99"],time+6).reason,"UNKNOWN_LINK_TARGET");
assert.equal(policy.setNoteLinks(linked.document,"n1",5,["n2"],time+6).reason,"NO_CHANGE");
let rows=policy.displayList("ready",linked.document).items;
assert.equal(policy.relationshipRows(rows,"n1","related","")[0].outgoing,true);
assert.equal(policy.relationshipRows(rows,"n2","related","")[0].incoming,true);
assert.equal(policy.relationshipRows(rows,"n2","related","")[0].outgoing,false);
assert.equal(policy.relationshipRows(rows,"n2","related","missing").length,0);
assert.equal(policy.relationshipRows(rows,"n99","all","").length,0);
assert.equal(policy.relationshipRows(policy.displayList("error",linked.document).items,"n1","all","").length,0);
assert.equal(policy.remove(linked.document,"n2",1,true).reason,"UNLINK_NOTE_FIRST");
assert.equal(policy.remove(linked.document,"n1",5,true).reason,"UNLINK_NOTE_FIRST");
const renamedTarget=policy.update(linked.document,"n2",1,"New Target","Body",time+6);
assert.equal(policy.relationshipRows(policy.displayList("ready",renamedTarget.document).items,"n1","related","")[0].title,"New Target");
const changedSource=policy.update(renamedTarget.document,"n1",5,"New Source","Body edit",time+7);
assert.equal(changedSource.document.notes[0].links[0],"n2");
const movedTarget=policy.moveNote(changedSource.document,"n2",2,"f1",time+8);
assert.equal(movedTarget.document.notes[0].links[0],"n2");
const retagged=policy.setNoteMetadata(movedTarget.document,"n1",6,["new"],false,time+9);
assert.equal(retagged.document.notes[0].links[0],"n2");
const reciprocal=policy.setNoteLinks(retagged.document,"n2",3,["n1"],time+10);
assert.equal(reciprocal.ok,true);
assert.equal(policy.relationshipRows(policy.displayList("ready",reciprocal.document).items,"n1","related","")[0].incoming,true);
assert.equal(policy.parse(policy.serialize(reciprocal.document)).ok,true);
const missingLink=JSON.parse(policy.serialize(reciprocal.document));
missingLink.notes[0].links=["n99"];
assert.equal(policy.validate(missingLink).reason,"UNKNOWN_LINK_TARGET");
const duplicateLink=JSON.parse(policy.serialize(reciprocal.document));
duplicateLink.notes[0].links=["n2","n2"];
assert.equal(policy.validate(duplicateLink).reason,"INVALID_NOTE_LINKS");
const unlinked1=policy.setNoteLinks(reciprocal.document,"n1",7,[],time+11);
const unlinked2=policy.setNoteLinks(unlinked1.document,"n2",4,[],time+12);
assert.equal(policy.remove(unlinked2.document,"n2",5,true).ok,true);
const fromV2=policy.setNoteLinks(inFolder.document,"n1",1,["n2"],time+2);
assert.equal(fromV2.ok,true);
assert.equal(fromV2.document.folders.length,2);
assert.equal(fromV2.document.notes[0].tags.length,0);
const fromV1=policy.setNoteLinks(base,"n1",1,["n2"],time+20);
assert.equal(fromV1.ok,true);
assert.equal(fromV1.document.notes[0].folderId,null);
assert.equal(fromV1.document.folders.length,0);
assert.equal(policy.create(fromV1.document,"Fresh","",time+21).document.notes[2].links.length,0);
assert.equal(policy.validLinkIds(Array.from({length:33},(_,i)=>"n"+(i+2)),"n1"),false);

console.log("ApolloHub B8 Notes revision, persistence schema and safety policy tests passed");

// N3i: bounded rich-text excerpt does not alter full source or legacy validation.
const largeBody="x".repeat(65535)+"🌲"+"TAIL";
assert.equal(policy.validBody(largeBody),false);
assert.equal(policy.validBodyForLimit(largeBody,1048576),true);
assert.equal(policy.validBodyForLimit(largeBody,65536),false);
const excerpt=policy.boundedMarkdownPreview(largeBody);
assert.ok(excerpt.includes("PREVIEW EXCERPT ONLY"));
assert.ok(!excerpt.includes("TAIL"));
assert.ok(!excerpt.includes("\ud83c"));
assert.equal(policy.boundedMarkdownPreview("# Hello"),policy.markdownPreview("# Hello"));


 // K4b: the shared renderer preserves Notes output and never applies its excerpt
 // limit to verified knowledge documents.
for (const input of ["", "# Heading\n\n**bold** and *italic*", "- item\n> quote\n---", "```qml\n<evil>&\n```", "<img src='https://example.invalid/a'>", "🟠 source"]) {
    assert.equal(policy.knowledgeMarkdownPreview(input), policy.markdownPreview(input));
}
const knowledgeLong="# Large protocol\n"+"x".repeat(80000)+"\n## FINAL SECTION\nEnd marker";
assert.equal(policy.markdownPreview(knowledgeLong),"");
assert.ok(policy.boundedMarkdownPreview(knowledgeLong).includes("PREVIEW EXCERPT ONLY"));
assert.ok(!policy.boundedMarkdownPreview(knowledgeLong).includes("End marker"));
assert.ok(policy.knowledgeMarkdownPreview(knowledgeLong).includes("<h2>FINAL SECTION</h2>"));
assert.ok(policy.knowledgeMarkdownPreview(knowledgeLong).endsWith("<p>End marker</p>"));
assert.equal(policy.knowledgeMarkdownPreview(null),null);
assert.equal(policy.knowledgeMarkdownPreview("x".repeat(2097153)),null);
const knowledgeUnsafe=policy.knowledgeMarkdownPreview("<img src='https://example.invalid/a'>\n[link](https://example.invalid)\n```\n<script>x</script>\n```");
assert.ok(!/<(?:img|a|script)\b/i.test(knowledgeUnsafe));
assert.ok(knowledgeUnsafe.includes("&lt;script&gt;"));
console.log("K4b shared inert formatting and complete knowledge document contracts passed");
