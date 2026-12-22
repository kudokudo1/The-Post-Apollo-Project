const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const root = path.resolve(__dirname,"../..");
function inspect(dir) {
    for (const entry of fs.readdirSync(dir,{withFileTypes:true})) {
        if (entry.isDirectory() && !entry.name.startsWith(".")) inspect(path.join(dir,entry.name));
        if (!entry.isFile() || !entry.name.endsWith(".qml")) continue;
        const file = path.join(dir,entry.name);
        const qualifiers = new Map();
        for (const [i,line] of fs.readFileSync(file,"utf8").split("\n").entries()) {
            const m = line.match(/^\s*import\s+("[^"]+"|\S+)(?:\s+[\d.]+)?\s+as\s+(\w+)\b/);
            if (!m) continue;
            assert.ok(!qualifiers.has(m[2]), `${path.relative(root,file)}:${i+1}: duplicate qualifier ${m[2]} (first at line ${qualifiers.get(m[2])})`);
            qualifiers.set(m[2],i+1);
        }
    }
}
for (const part of ["widgets","components","modules","services"]) inspect(path.join(root,part));
console.log("PASS unique QML import qualifiers across runtime components");
