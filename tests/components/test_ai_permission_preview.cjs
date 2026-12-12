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
    "preview.reviewedScope = PreviewPolicy.review(preview.draft)",
    "SIMULATED // NO REAL ACCESS", "REVIEW ONLY // NOT A GRANT",
    "GRANT // UNAVAILABLE", "interactive: false"
]) assert.ok(pane.includes(required), required);
assert.match(pane, /label: "GRANT \/\/ UNAVAILABLE"[\s\S]*?available: false\s+interactive: false\s*\}/);
for (const forbidden of ["ConnectionsBroker", "ConnectionsRegistry", "Process {", "Timer {",
    "FileView", "XMLHttpRequest", "Quickshell", "Component.onCompleted", "signal "])
    assert.ok(!pane.includes(forbidden), forbidden);
console.log("III.5b permission draft, exact review, reset and passive UI source contracts PASS");
