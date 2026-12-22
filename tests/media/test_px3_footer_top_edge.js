const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const source = fs.readFileSync(path.join(__dirname, "../../widgets/MediaDeckW.qml"), "utf8");
const sourceKey = source.split("id: contextSourceKey")[1].split("Accessible.role")[0];
const selector = source.split("id: trayDisplaySelector\n")[1].split("readonly property int thumbWidth")[0];
function binding(block, name, values) {
    const lines = block.split("\n").map(line => line.trim());
    const key = new RegExp("^(?:(?:readonly )?property (?:int|real) )?" + name + ": (.+)$");
    const i = lines.findIndex(line => key.test(line));
    assert.ok(i >= 0, name);
    let expr = lines[i].match(key)[1].split("//")[0].trim();
    if (name === "faderSpan") expr += lines.slice(i + 1, i + 3).join(" ");
    return Function(...Object.keys(values), "return (" + expr + ");")(...Object.values(values));
}
for (const chassis of [206, 289]) {
    const vals = {parent:{width:chassis}};
    for (const name of ["width", "x", "volumeLeft", "volumeGap", "footerMarginX",
        "muteDiameter", "volumeMuteLane", "faderSpan", "footerBankWidth", "faderLead"])
        vals[name] = binding(sourceKey, name, vals);
    assert.ok(Math.abs(vals.x + vals.width / 2 - chassis / 2) <= .5);
    assert.ok(vals.faderSpan >= 16 && vals.footerBankWidth >= 31);
    const leftEnd = vals.footerMarginX + vals.footerBankWidth;
    assert.ok(leftEnd <= vals.x - vals.volumeGap);
    assert.ok(vals.x + vals.width + vals.volumeGap <= vals.faderLead);
    const {width, height, mountInset} = {width: 46, height: 20, mountInset: 13};
    const selectorWidth = binding(selector, "width", {});
    const selectorHeight = binding(selector, "height", {});
    assert.deepEqual([selectorWidth, selectorHeight], [width, height]);
    for (const native of [false, true]) {
        const values = {deck:{contextNativeOwner:native ? {leftBand:26,faceTop:20} : null},
            contextTray:{x:200,y:60}, mountInset, height};
        const selectorX = binding(selector, "x", values);
        const selectorY = binding(selector, "y", values);
        const trayLeft=native ? 26 : 200, trayTop=native ? 20 : 60;
        assert.equal(selectorY + height, trayTop + 2);
        assert.equal(selectorX, trayLeft + mountInset);
        // Left edge of original top USB out; the new mic in is farther right.
        assert.ok(selectorX + width < trayLeft + Math.round(chassis*.72 - 20/2));
    }
    console.log(`PX3 footer ${chassis}: Source center ${vals.x + vals.width / 2}, each travel ${vals.faderSpan}`);
}
assert.ok(!source.includes("contextPictureSettings.x"));
assert.match(source,/upperBand: trayDisplaySelector.height/);
assert.match(source,/x: trayDisplaySelector.x; y: trayDisplaySelector.y/);
assert.match(source, /onRightClicked: trayRhythm.toggle\(\)/);
assert.match(source, /function trayUsbMicInputPort\(/);
