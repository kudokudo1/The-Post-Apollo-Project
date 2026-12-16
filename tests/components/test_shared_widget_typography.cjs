const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const root = path.resolve(__dirname, "../..");
const read = name => fs.readFileSync(path.join(root, name), "utf8");
const typography = vm.createContext({});
vm.runInContext(read("components/TimePunctuation.js").replace(/^\.pragma library\s*/, ""), typography);
const white = ink => '<font color="#ffffff">' + ink + '</font>';
assert.equal(typography.plain("42 + 3, #4 // ready"),
    "42 " + white("+") + " 3" + white(",") + " " + white("#") + "4 " + white("//") + " ready");
assert.equal(typography.plain("<tag> &"), white("&lt;") + "tag" + white("&gt;") + " " + white("&amp;"));
const magenta = "#ff2bd6";
const glyphs = typography.styled('<font color="#ff2bd6">TITLE</font> // MORE');
const glow = typography.glowInk(glyphs, magenta, {"#ffffff":"#00e5ff"});
assert.ok(glow.markup.includes('<font color="#ff2bd6">//</font>'));
assert.ok(glyphs.includes(white("//")));

for (const name of ["ActionButton", "ModeButton"]) {
    const xml = read("components/" + name + ".qml");
    assert.match(xml, /property var labelTextFormatter: WidgetTypography\.plain/);
    assert.match(xml, /labelTextFormatter \? Text\.StyledText : Text\.AutoText/);
}
const heading = read("components/WidgetChrome.qml");
assert.match(heading, /WidgetHashText \{\s+id: defaultHeading\s+ownerGlowActive: root\.contextActive/);
const caption = read("components/WidgetHashText.qml");
assert.match(caption, /TimeHashText \{/);
assert.match(caption, /ownerGlowActive && visible && text\.length <= 160/);
assert.match(caption, /width \* height <= 24000/);
assert.match(read("components/GohuText.qml"), /\nText \{/);
assert.match(read("components/QuietText.qml"), /\nGohuText \{/);
console.log("Shared widget typography, raw label boundary and bounded heading glow: PASS");
