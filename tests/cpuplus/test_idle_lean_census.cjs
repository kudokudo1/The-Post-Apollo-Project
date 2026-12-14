"use strict";
// Idle census: a quiet shell runs a 10 s argv-free census; lean rows never
// feed the argv-based Hunter protection checks.

const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { spawnSync } = require("node:child_process");

const root = path.resolve(__dirname, "../..");
const read = rel => fs.readFileSync(path.join(root, rel), "utf8");
const slice = (source, from, to) => {
    const a = source.indexOf(from);
    const b = source.indexOf(to, a);
    assert.ok(a >= 0 && b > a, from);
    return source.slice(a, b);
};

const telemetry = read("services/system/ProcessTelemetry.qml");
const store = read("services/kill/KillStore.qml");
const build = new Function(slice(telemetry, "    function snapshotCensusScript(",
    "    function snapshotOutputComplete(") + "return snapshotCensusScript;")();
const parse = new Function("let snapshotCpuSamples={}, snapshotIoSamples={};"
    + slice(telemetry, "    function parseSnapshot(", "    function miniProbeScript(")
    + "return parseSnapshot;")();

test("lean script drops only argv and hides its own ps child", () => {
    const full = build(false), lean = build(true);
    assert.match(full, /comm=,args='/);
    assert.doesNotMatch(lean, /args=/);
    assert.match(lean, /comm=','--sort=-pcpu'/);
    for (const script of [full, lean]) {
        const run = spawnSync("/usr/bin/python3", ["-c", script], { encoding: "utf8", timeout: 15000 });
        assert.equal(run.status, 0, run.stderr);
        const lines = run.stdout.trim().split("\n");
        assert.equal(lines.pop(), "__POST_APOLLO_CENSUS_COMPLETE__");
        assert.ok(lines.length > 0);
    }
    // Controlled ps: its own row has the census python as parent ($PPID).
    const dir = fs.mkdtempSync(path.join(require("node:os").tmpdir(), "lean-census-"));
    try {
        const ps = path.join(dir, "ps");
        fs.writeFileSync(ps, '#!/bin/sh\nprintf "%s\\n" "$$ $PPID user R ? 9 0 0 0 1 00:00 ps" "777777 1 user S ? 0 0 0 0 1 00:05 other"\n', { mode: 0o700 });
        const run = spawnSync("/usr/bin/python3", ["-c", lean], { encoding: "utf8", timeout: 15000,
            env: { ...process.env, PATH: dir + ":" + process.env.PATH } });
        assert.equal(run.status, 0, run.stderr);
        const rows = parse(run.stdout, true);
        assert.deepEqual(rows.map(row => row.pid), [777777]);
        assert.equal(rows[0].censusLean, true);
        assert.equal(rows[0].comm, "other");
        assert.equal(rows[0].args, "other");
        assert.equal(rows[0].ppid, 1);
        assert.equal(rows[0].user, "user");
        assert.equal(parse(run.stdout, false)[0].censusLean, false);
        assert.equal(parse(run.stdout)[0].censusLean, false);
    } finally { fs.rmSync(dir, { recursive: true, force: true }); }
});

test("lean rows are refused by the interactive and protected Hunter checks", () => {
    const interactive = new Function(slice(store, "    function hunterInteractiveTask(",
        "    function hunterDescendsFromVisibleWindow(") + "return hunterInteractiveTask;")();
    const leanRow = { _taskRecord: true, pid: 4321, ppid: 99, tty: "?", comm: "synthetic",
        args: "synthetic", state: "S", censusLean: true };
    const fullRow = { ...leanRow, censusLean: false };
    assert.equal(interactive(leanRow), true);
    assert.equal(interactive(fullRow), false);

    const reasonSource = slice(store, "    function hunterMouseProtectedReason(",
        "    function hunterMouseCandidates(");
    const reason = new Function("hunterVisibleWindows", "isTaskFavorite", "taskEligibleForKillAll",
        "hunterDescendsFromVisibleWindow", "hunterDescendsFromInteractiveTask", "hunterTaskHasChildren",
        reasonSource + "return hunterMouseProtectedReason;")(
        [], () => false, () => true, () => false, () => false, () => false);
    assert.equal(reason(leanRow), "LEAN CENSUS");
    assert.equal(reason(fullRow), "");
});

test("only a quiet shell or Hub-only demand is lean; leaving lean refreshes", () => {
    assert.match(store, /readonly property bool snapshotLean: quietDemand && snapshotInterval >= 3200/);
    assert.match(store, /onHubProcessesVisibleChanged: if \(hubProcessesVisible && collectionEnabled\) refreshSnapshot\(\)/);
    assert.match(telemetry, /snapshotSettlement\.lean = lean;/);
    assert.match(telemetry, /finishSnapshotAcquisition\(state\.stdout, state\.lean === true\)/);
    const shell = read("shell.qml");
    assert.match(shell, /property: "cpuPlusOpen"\s*value: cpuPlusWindow\.menuOpen/);
    assert.match(shell, /property: "hubProcessesVisible"\s*value: apolloHubWindow\.menuOpen/);
});
