const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const root = path.resolve(__dirname, "../..");
const policy = fs.readFileSync(path.join(root, "services/connections/AiPermissionPreviewPolicy.js"), "utf8");
const pane = fs.readFileSync(path.join(root, "widgets/cpuplus/CpuPlusSettingsAiPermissionPreview.qml"), "utf8");
const host = fs.readFileSync(path.join(root, "widgets/cpuplus/CpuPlusSettingsAiConnectionsPane.qml"), "utf8");
const fixture = fs.readFileSync(path.join(root, "services/connections/ai_note_permission_fixture.py"), "utf8");
const sandbox = vm.createContext({});
vm.runInContext(policy.replace(/^\.pragma library\s*/m, ""), sandbox);
const p = sandbox;
const plain = x => JSON.parse(JSON.stringify(x));

assert.deepEqual(plain(p.fieldNames()), ["id", "title", "revision", "body"]);
assert.ok(fixture.includes('FIELDS = ("id", "title", "revision", "body")'));
assert.ok(fixture.includes('("n1", 1, "Synthetic lantern",'));
assert.ok(fixture.includes('MAX_TTL = 120_000'));
assert.ok(fixture.includes('_OPERATION = "notes.read"'));
assert.ok(fixture.includes('_PURPOSE = "fixture-read"'));
let draft = p.blank();
assert.equal(p.review(draft), null);
assert.deepEqual(plain(p.toggleField(draft, "body")), plain(draft));
draft = p.selectNote(draft);
assert.equal(p.review(draft), null);
draft = p.toggleField(draft, "body");
draft = p.toggleField(draft, "id");
assert.deepEqual(plain(draft.fields), ["id", "body"]);
draft = p.setDuration(draft, 120);
const reviewed = p.review(draft);
assert.deepEqual(plain(reviewed), {
    simulated: true, recipient: "CLAUDE CODE // UNVERIFIED",
    audience: "fixture-audience", purpose: "fixture-read", note: "n1",
    title: "Synthetic lantern", revision: 1, operation: "notes.read",
    fields: ["id", "body"], seconds: 120, uses: 1,
    grantsEnabled: false, externalReleaseEnabled: false
});
draft = p.toggleField(draft, "body");
assert.deepEqual(plain(reviewed.fields), ["id", "body"]);
assert.deepEqual(plain(p.review(draft).fields), ["id"]);
assert.equal(p.setDuration(draft, 121).seconds, 120);
assert.equal(p.setDuration(draft, "120").seconds, 120);
assert.equal(p.review(p.selectNote(draft)), null);
assert.equal(p.review(p.blank()), null);
for (const bad of [
    null, [], {}, {...plain(draft), note:"n2"}, {...plain(draft), grant:true},
    {...plain(draft), seconds: true}, {...plain(draft), fields:["body","id"]},
    {...plain(draft), fields:["id","id"]}, {...plain(draft), fields:["attachment"]},
    {...plain(draft), noteSelected:false}
]) assert.equal(p.review(bad), null);

assert.ok(host.includes("CpuPlusSettingsAiPermissionPreview {"));
for (const required of [
    "onDraftChanged: reviewedScope = null",
    "if (!visible) resetPreview()",
    "available: preview.candidate !== null",
    "preview.reviewedScope = PreviewPolicy.savedReview(preview.draft, preview.selection, preview.selectedId)",
    "LOCAL SAVED NOTES // NO EXTERNAL ACCESS", "REVIEW ONLY // NOT A GRANT",
    "GRANT // UNAVAILABLE", "interactive: false"
]) assert.ok(pane.includes(required), required);
assert.match(pane, /label: "GRANT \/\/ UNAVAILABLE"[\s\S]*?available: false\s+interactive: false\s*\}/);
for (const forbidden of ["ConnectionsBroker", "ConnectionsRegistry", "Process {", "Timer {",
    "FileView", "XMLHttpRequest", "Quickshell", "Component.onCompleted", "signal "])
    assert.ok(!pane.includes(forbidden), forbidden);
console.log("III.5b permission draft, exact review, reset and passive UI source contracts PASS");

const notesSandbox = vm.createContext({});
const notesPolicy = fs.readFileSync(path.join(root,"services/hub/ApolloHubNotesPolicy.js"),"utf8");
vm.runInContext(notesPolicy.replace(/^\.pragma library\s*/m,""),notesSandbox);
const owner = notesSandbox;
const created = owner.create(owner.emptyDocument(),"Real note","DO NOT PROJECT THIS BODY",1);
assert.equal(created.ok,true);
const hash = "a".repeat(64);
const selection = owner.aiSelection("ready",created.document,hash,false);
assert.deepEqual(plain(selection),{sourceHash:hash,notes:[{id:"n1",title:"Real note",revision:1}]});
for (const state of ["empty","saving","loading","error","unsupported"])
    assert.equal(owner.aiSelection(state,created.document,hash,false),null);
assert.equal(owner.aiSelection("ready",created.document,hash,true),null);
assert.equal(owner.aiSelection("ready",created.document,"ABSENT",false),null);
let saved = p.toggleField(p.selectNote(p.blank()),"body");
const real = p.savedReview(saved,selection,"n1");
assert.deepEqual(plain(real),{reviewOnly:true,recipient:"CLAUDE CODE // UNVERIFIED",
    audience:"UNVERIFIED",purpose:"PROPOSED NOTE RETRIEVAL",note:"n1",title:"Real note",
    revision:1,sourceHash:hash,operation:"notes.read",fields:["body"],seconds:30,uses:1,
    grantsEnabled:false,externalReleaseEnabled:false});
assert.equal(p.savedReview(p.blank(),selection,"n1"),null);
assert.equal(p.savedReview(saved,null,"n1"),null);
assert.equal(p.savedReview(saved,selection,"n2"),null);
assert.equal(p.savedReview(saved,{sourceHash:hash,notes:[...selection.notes,...selection.notes]},"n1"),null);
assert.equal(p.savedReview(saved,{sourceHash:hash,notes:[{id:"n1",title:"Real note",revision:true}]},"n1"),null);
assert.equal(JSON.stringify(real).includes("DO NOT PROJECT"),false);
assert.equal(JSON.stringify(real).includes("fixture-audience"),false);
assert.ok(pane.includes("expanded && visible ? ApolloHubNotesStore.aiSelection() : null"));
assert.match(pane,/onSelectionChanged:\s*\{[\s\S]*?selectedId = "";\s*reviewedScope = null;\s*draft = PreviewPolicy.blank\(\);/);
assert.ok(pane.includes("onSelectedIdChanged: reviewedScope = null"));
assert.ok(!pane.includes("SYNTHETIC LANTERN"));
assert.ok(!pane.includes(".getNote("));
console.log("III.5g real local owner selection and nonauthorizing review PASS");

assert.ok(pane.includes("onReviewedScopeChanged: resetCheck()"));
assert.ok(pane.includes("preview.checkId !== requestId"));
assert.ok(pane.includes("if (key === lastSelectionKey) return"));
assert.ok(pane.includes("ApolloHubNotesStore.requestAiScopeCheck(preview.reviewedScope)"));
assert.ok(pane.includes("SAVED SCOPE CHECKED // NOT A GRANT"));
const bridge=fs.readFileSync(path.join(root,"services/hub/NotesJsonWriterBridge.qml"),"utf8");
const store=fs.readFileSync(path.join(root,"services/hub/ApolloHubNotesStore.qml"),"utf8");
assert.ok(bridge.includes('Object.keys(data).sort().join(",")==="fields,note,revision,sourceHash"'));
assert.ok(bridge.includes("data.fields.every((f,i)=>f===requestRef.fields[i])"));
assert.ok(store.includes('authority.request("ai_scope_check",selection.sourceHash'));
assert.ok(store.includes("authority.busy && !aiScopeCheckBusy"));
console.log("III.5h local scope check source contracts PASS");

const normalized = p.releaseIntent(real);
assert.equal(normalized.arguments.note,"n1");
assert.equal(normalized.arguments.revision,1);
assert.equal(normalized.audience,"unverified");
assert.equal(normalized.requestedAdapter,"claude-code");
assert.ok(!JSON.stringify(normalized).includes("Real note"));
assert.ok(!JSON.stringify(normalized).includes("DO NOT PROJECT"));
assert.equal(p.releaseIntent(reviewed),null);
assert.equal(p.releaseIntent({...plain(real),grantsEnabled:true}),null);
assert.equal(p.releaseIntent({...plain(real),audience:"verified"}),null);
assert.equal(p.releaseIntent({...plain(real),fields:["body","id"]}),null);
assert.ok(pane.includes("PreviewPolicy.releaseIntent(reviewedScope)"));
assert.ok(pane.includes("preview.pendingIntent !== JSON.stringify(preview.releaseIntent)"));
console.log("III.5i exact review intent, no authority PASS");
