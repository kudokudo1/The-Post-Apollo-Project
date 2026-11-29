const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const read = path => fs.readFileSync(path, "utf8");
const policy = Function(read("services/prism/SoulOrigins.js").replace(/^\.pragma library\s*/, "") + "\nreturn { orange, chapter };")();

test("Orange contains one excerpt and seven unique ordered authored chapters", () => {
    const e = policy.orange();
    assert.equal(e.id, "orange");
    assert.equal(e.status, "author-review");
    assert.equal(e.revision, 1);
    assert.match(e.excerpt, /Orange, Pink and Cyan/);
    assert.deepEqual(e.chapters.map(c => c.id), ["favorites", "artist", "compromise", "life", "copper", "wax", "hologram"]);
    for (const c of e.chapters) {
        assert.equal(policy.chapter(e, c.id), c);
        assert.ok(c.label && c.title && c.text.length > 100);
        assert.ok(Array.isArray(c.swatches));
        for (const [name, color] of c.swatches) {
            assert.ok(name);
            assert.match(color, /^#[0-9A-F]{6}$/);
        }
        if (c.swatches.some(s => s[0].includes("*"))) assert.ok(c.note.includes("Illustrative") || c.note.includes("Approximate"));
    }
    assert.match(policy.chapter(e, "wax").text, /golden-yellow/);
    assert.match(policy.chapter(e, "artist").text, /experience as an artist/);
    assert.equal(policy.chapter(e, "missing"), null);
    assert.equal(policy.chapter(null, "favorites"), null);
});
test("catalog reads are independent, not editable theme state", () => {
    const e = policy.orange();
    e.chapters[0].text = "changed";
    e.chapters[0].swatches[0][1] = "#000000";
    const next = policy.orange();
    assert.notEqual(next.chapters[0].text, "changed");
    assert.equal(next.chapters[0].swatches[0][1], "#ED981A");
    assert.doesNotMatch(read("services/prism/SoulOrigins.js"), /FileView|Process\s*\{|XMLHttpRequest/);
});
test("mounted Prism route and independently scrolled reader remain bounded", () => {
    const prism = read("widgets/PrismW.qml");
    const help = read("widgets/PrismHelpContent.qml");
    const reader = read("widgets/PrismSoulReader.qml");
    assert.match(prism, /id: "soul", label: "SOUL"/);
    assert.match(prism, /page !== "soul"/);
    assert.match(prism, /prismMainModes\.spacing \* \(root\.helpModes\.length - 1\)/);
    assert.match(help, /PrismSoulReader\s*\{[\s\S]*?visible: help\.page === "soul"/);
    assert.match(help, /visible: help\.page === "syntagma"/);
    assert.match(help, /visible: help\.page === "atlas"/);
    assert.equal((reader.match(/NeonScrollPaneV2\s*\{/g) || []).length, 2);
    assert.match(reader, /reading\.flickable\.cancelFlick\(\)/);
    assert.match(reader, /reading\.flickable\.contentY = 0/);
    assert.match(reader, /if \(!Origins\.chapter\(entry, id\) \|\| id === chapterId\) return/);
    assert.match(reader, /visible: reader\.expanded/);
    assert.match(reader, /textFormat: Text\.PlainText/);
    assert.doesNotMatch(reader, /PanelWindow\s*\{|Process\s*\{|FileView\s*\{/);
});
