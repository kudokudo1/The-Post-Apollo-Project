const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

const root = path.resolve(__dirname, "../..");
const read = file => fs.readFileSync(path.join(root, file), "utf8");
const source = read("components/NeonScrollBar.qml");
const scrollTo = source.match(/^    function scrollTo\(pointerAxis, handleOffset\) \{[\s\S]*?^    \}/m)[0];
for (const horizontal of [false, true]) {
    const target = {contentX: 125, contentY: 125};
    const onTrack = (trackLength, thumb) =>
        new Function("flickable", "interactive", "scrollable",
            "activeHandleExtent", "trackLength", "clamp",
            "horizontal", "contentStart", "maxContentExtent",
            scrollTo + "\nreturn scrollTo")(target, true, true, () => thumb,
                trackLength, (value, low, high) => Math.max(low, Math.min(high, value)),
                horizontal, 25, 200);
    const axis = horizontal ? "contentX" : "contentY";
    onTrack(18, 18)(8, 3);
    assert.equal(target[axis], 125, "zero-travel thumb leaves the position alone");
    onTrack(100, 20)(50, 10);
    assert.equal(target[axis], 125, "normal drag keeps its ratio and origin");
    onTrack(100, 20)(90, 10);
    assert.equal(target[axis], 225, "normal drag still reaches the end");
    onTrack(100, 20)(NaN, 10);
    assert.equal(target[axis], 225, "invalid coordinates do not jump to the beginning");
}
const cpu = read("widgets/CpuPlusW.qml");
assert.doesNotMatch(cpu, /onModelChanged:\s*\{\s*monitorSelectorScroll\.contentY\s*=/);
for (const action of ["selectMode", "selectThermalSubMode", "selectSystemSubMode"]) {
    const body = cpu.split("function " + action + "(")[1].split("\n    }")[0];
    assert.match(body, /monitorSelectorScroll\.contentY = 0;/,
        "intentional navigation still resets the viewport");
}
console.log("Shared scrollbar travel and CPU++ refresh stability: PASS");
