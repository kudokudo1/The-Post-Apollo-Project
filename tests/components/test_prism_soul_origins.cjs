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
    assert.match(reader, /if \(tesseractOpen \|\| !Origins\.chapter\(entry, id\) \|\| \(id === chapterId && !selfHelp\)\) return/);
    assert.match(reader, /visible: reader\.expanded/);
    assert.match(reader, /textFormat: Text\.PlainText/);
    assert.doesNotMatch(reader, /PanelWindow\s*\{|Process\s*\{|FileView\s*\{/);
});

test("recursive header controls manage only the immediate Soul surface", () => {
    const reader = read("widgets/PrismSoulReader.qml");
    const prism = read("widgets/PrismW.qml");
    const help = read("widgets/PrismHelpContent.qml");
    assert.match(reader, /SoulButton\s*\{[\s\S]*?objectName: "prismSoulDepth"[\s\S]*?onLeftClicked: reader\.showOrigins\(!reader\.expanded\)/);
    assert.match(reader, /ResizeCubeButton\s*\{[\s\S]*?objectName: "prismSoulTesseract"[\s\S]*?managementEnabled: true/);
    assert.doesNotMatch(reader, /EXPLORE THE ORIGIN|BACK \/\/ EXCERPT|prismSoulOriginsToggle/);
    assert.match(reader, /TesseractMenu\s*\{[\s\S]*?hostWidth: surface\.width[\s\S]*?hostHeight: surface\.height/);
    assert.match(reader, /currentSize: reader\.sizeOptions\[reader\.sizeLevel\]\.id/);
    assert.match(reader, /if \(descendantOpen\) return/);
    assert.match(reader, /if \(!sizeMenu\.closeDescendant\(\)\) tesseractOpen = false/);
    assert.match(reader, /onVisibleChanged: if \(!visible\) tesseractOpen = false/);
    assert.match(reader, /label: "SOUL \/\/ HELP"/);
    assert.match(reader, /reader\.selfHelp \? "SYSTEM INFORMATION"/);
    assert.match(reader, /enabled: !reader\.tesseractOpen/);
    assert.doesNotMatch(reader, /submitSpatial|geometryStore|positionRequested|screen\.width/);
    assert.match(help, /page === "soul" && soulReader\.closeDescendant\(\)/);
    assert.match(prism, /else if \(!prismHelpContent\.closeDescendant\(\)\) root\.requestClose\(false\)/);
    const expression = reader.match(/height: (Math\.max\(0, Math\.min\(reader\.height,[\s\S]*?Math\.floor\(reader\.height \* 0\.55\)\)\)\))/)[1];
    const height = Function("reader", "return " + expression);
    for (const h of [0, 200, 360, 420, 650, 1000, 1300]) {
        const sizes = [0,1,2].map(sizeLevel => height({height:h,sizeLevel}));
        assert.ok(sizes[0] >= 0 && sizes[0] <= sizes[1] && sizes[1] <= sizes[2]);
        assert.equal(sizes[2], h);
    }
});
