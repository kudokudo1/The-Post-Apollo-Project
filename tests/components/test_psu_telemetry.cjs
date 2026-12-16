const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { spawnSync } = require("node:child_process");
const qml = fs.readFileSync(path.join(__dirname, "../../services/system/SystemTelemetry.qml"), "utf8");
function fixture(source, runPython) {
  const assert = (b, why) => {if (!b) throw Error(why);};
  function extract(name) {
    const i = source.indexOf("function " + name + "(");
    assert(i >= 0, name);
    let k = source.indexOf("{", i), depth = 1;
    while (depth && k + 1 < source.length) {
      k++;
      if (source[k] === "{") depth++;
      if (source[k] === "}") depth--;
    }
    return source.slice(i, k + 1);
  }
  const setup = ["validPsuWatts", "decodePsuAnchors", "describePsu"].map(extract).join("\n");
  const api = new Function(setup + "\nreturn {decodePsuAnchors, describePsu};")();
  const d = api.describePsu;
  const p = [{key:"gpu-a",basis:30,wall:120},{key:"gpu-a",basis:80,wall:220}];
  assert(d(null,[]).measuredDcWatts === null, "closed has no fabricated zero");
  assert(d({dc:185,gpu:45,gpuBasis:"gpu-a"},[]).measuredDcWatts === 185, "separate direct DC");
  assert(d({gpu:55,gpuBasis:"gpu-a"}, p).estimatedAcWatts === 170, "bounded interpolation");
  assert(d({gpu:90,gpuBasis:"gpu-a"}, p).estimateState === "out_of_range", "no extrapolation");
  assert(d({gpu:55,gpuBasis:"gpu-b"}, p).estimateState === "uncalibrated", "cannot cross hardware/attribute identity");
  assert(d({gpu:55,gpuBasis:"gpu-a"}, p).source === "AMD GPU HWMON", "internal identity is not exposed");
  assert(api.decodePsuAnchors(JSON.stringify(p)).length === 2, "valid settings hydrate");
  assert(api.decodePsuAnchors('{"basis":0}').length === 0, "malformed settings fail closed");
  assert(source.includes('psuDemand.length ? "psu" : ""'), "single collector demand flag");
  if (runPython) runPython(source);
}

fixture(qml, source => {
  const line = source.split("\n").find(line => line.includes("def psu_observation()"));
  assert.ok(line);
  const body = JSON.parse(line.trimStart().slice("return ".length, -1));
  const start = body.indexOf("def psu_observation()");
  const end = body.indexOf("\npsu = ", start);
  assert.ok(start >= 0 && end > start);
  const fixturePy = [
    "import os, math",
    "class Glob:",
    "    def glob(self, path): return list(nodes)",
    "glob = Glob()",
    "def read_text(path): return values.get(path, '')",
    "def read_num(path, default): return values.get(path, default)",
    body.slice(start, end),
    "nodes = ['/fixture/hwmon0', '/fixture/hwmon1']",
    "values = {'/fixture/hwmon0/name':'mystery', '/fixture/hwmon0/power1_input':800000000, '/fixture/hwmon1/name':'amdgpu', '/fixture/hwmon1/power1_input':52000000}",
    "view = psu_observation()",
    "assert view['ac'] is None and view['dc'] is None and view['gpu'] == 52",
    "assert len(view['gpuBasis']) == 64 and '/fixture' not in view['gpuBasis']",
    "values['/fixture/hwmon0/name'] = 'corsairpsu'",
    "assert psu_observation()['dc'] == 800",
    "values['/fixture/hwmon0/name'] = 'amdgpu'",
    "assert psu_observation()['gpu'] is None",
    "nodes = []",
    "assert psu_observation()['gpu'] is None and psu_observation()['dc'] is None",
  ].join("\n");
  const result = spawnSync("python3", ["-I", "-B", "-c", fixturePy], {encoding:"utf8"});
  assert.equal(result.status, 0, result.stderr || String(result.error));
});
console.log("PSU policy and simulated read-only hwmon fixture PASS");
