"use strict";
const assert=require("node:assert/strict");
const fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const root=path.resolve(__dirname,"../..");
const read=p=>fs.readFileSync(path.join(root,p),"utf8");
const ctx=vm.createContext({});
vm.runInContext(read("widgets/hub/NoteChecklistPolicy.js").replace(/^\.pragma library\s*/m,""),ctx);
const body="# Report 🌲\r\n\r\n- [ ] Same\r\n  - [ ] Same\r\n- [X] Done\r\n\r\n```md\n- [ ] Example\n```\n\n    - [ ] Code\n";
const rows=ctx.project(body);
assert.equal(rows.length,3);
assert.equal(rows[1].indent,2);
assert.equal(ctx.toggle(body,body,rows[1].offset,true),body.replace("  - [ ] Same","  - [x] Same"));
assert.equal(ctx.toggle(body,body,rows[2].offset,true),body);
assert.equal(ctx.toggle(body,body+"!",rows[1].offset,true),null);
assert.equal(ctx.toggle(body,body,body.indexOf("Example"),true),null);
assert.equal(ctx.toggle(body,body,rows[1].offset,"true"),null);
for(const source of ["~~~md\n- [ ] Example\n~~~","    - [ ] Code","<pre>\n- [ ] Example\n</pre>","- ```\n- [ ] Example\n```","> ```\n- [ ] Example","- [ ] a\n".repeat(129),"x".repeat(65537)]) assert.equal(ctx.project(source).length,0,source.slice(0,50));
const segments=ctx.segments(body);
assert.equal(segments.filter(x=>x.kind==="task").length,3);
assert.ok(segments.filter(x=>x.kind==="text").map(x=>x.text).join("").includes("- [ ] Example"));
const editor=read("widgets/hub/ApolloHubNotesMini.qml");
const method=editor.slice(editor.indexOf("function toggleReadChecklist("),editor.indexOf("function editReadAttachment("));
for(const x of ["!fullNotebookMode","!visible","!editorOpen","!previewMode","!writable","!bodyValid","moveOpen","metadataOpen","linksOpen","ChecklistPolicy.toggle(bodyInput.text, expected, offset, checked)","bodyInput.text = next","discardArmed = false","deleteArmed = false"]) assert.ok(method.includes(x),x);
assert.ok(!/notesStore\.|saveDraft\(|createNote\(|saveNote\(/.test(method));
assert.ok(editor.includes("notesMini.fullNotebookMode ? interactiveReadComponent : legacyReadComponent"));
assert.ok(editor.includes("notesStore.saveNote(openedId, openedRevision, title, body)"));
const view=read("widgets/hub/NoteInteractiveRead.qml");
assert.ok(view.includes("NotesPolicy.previewInline("));
assert.ok(view.includes("NotesPolicy.boundedMarkdownPreview("));
assert.ok(!/notesStore|FileView|Process \{|openUrlExternally|onLinkActivated/.test(view));
console.log("R1b checklist projection, exact mutation and draft-only integration contracts passed");


// P1: one immutable-source preparation, no partial transfer, no write.
const prepare=(source,expected=source,id="n1",rev=1)=>ctx.prepareTaskTransfer(source,expected,id,rev);
const batch=prepare(body);
assert.equal(batch.ok,true);
assert.equal(batch.items.length,3);
assert.deepEqual(JSON.parse(JSON.stringify(batch.items.map(x=>[x.title,x.done,x.occurrence]))),
    [["Same",false,1],["Same",false,2],["Done",true,1]]);
assert.deepEqual(JSON.parse(JSON.stringify(prepare(body))),JSON.parse(JSON.stringify(batch)));
const shifted=prepare("Heading\n\n"+body);
assert.deepEqual(JSON.parse(JSON.stringify(shifted.items.map(x=>[x.title,x.occurrence]))),
    JSON.parse(JSON.stringify(batch.items.map(x=>[x.title,x.occurrence]))));
assert.equal(prepare(body,body+"!").reason,"STALE_OR_INVALID_SOURCE");
assert.equal(prepare(body,body,"",0).reason,"SAVED_NOTE_REQUIRED");
assert.equal(prepare("~~~md\n- [ ] Example\n~~~").reason,"NO_SUPPORTED_CHECKLIST");
const invalid=prepare("- [ ] Good\n- [ ] "+"x".repeat(161));
assert.equal(invalid.ok,false);
assert.equal(invalid.items.length,0);
assert.equal(prepare("- [ ] "+ "x".repeat(160)).ok,true);
assert.equal(prepare("- [ ] Bad\tTitle").reason,"INVALID_TASK_TITLE");
assert.equal(prepare("- [ ] a\n".repeat(129)).ok,false);
console.log("P1 Notes task transfer: exact source, completion, duplicate occurrence, limits and all-or-nothing preparation PASS");
