import QtQuick
import QtCore as QtCore
import Quickshell
import Quickshell.Io
import "SystemObservationHistory.js" as ObservationHistory

Scope {
    id: systemTelemetry

    // Same disabled-by-default completion trace as PR #805. Never logs
    // sensor values, commands, paths, or process lists.
    readonly property bool subprocessLagProbeEnabled:
        String(Quickshell.env("POST_APOLLO_SUBPROCESS_LAG_PROBE") || "").trim() === "1"

    function traceSubprocessLag(stage, size) {
        if (!subprocessLagProbeEnabled)
            return;
        console.warn("SYNTAGMA_SUBPROCESS_PROBE // service=system-telemetry"
                     + " stage=" + stage + " size=" + Number(size || 0)
                     + " tsMs=" + Date.now());
    }

    property var thermalRows: []
    property var fanRows: []
    property var systemRows: []

    property var psuDemand: []
    // Namespaced local preferences only. No samples, device controls or
    // writes to the monitor's hardware source are persisted.
    QtCore.Settings {
        id: psuPreferences
        category: "PostApolloPsu"
        property string model: ""
        property int ratedWatts: 0
        property string anchorsJson: "[]"
    }
    readonly property string psuModel: psuPreferences.model
    readonly property int psuRatedWatts: psuPreferences.ratedWatts
    readonly property var psuAnchors: decodePsuAnchors(psuPreferences.anchorsJson)
    function decodePsuAnchors(raw) {
        try {
            if (typeof raw !== "string" || raw.length > 2048) return [];
            const anchors = JSON.parse(raw);
            if (!Array.isArray(anchors) || anchors.length > 2) return [];
            if (!anchors.every(point => point && validPsuWatts(point.basis) &&
                    validPsuWatts(point.wall) && point.wall > 0 &&
                    typeof point.key === "string" && point.key.length > 0 && point.key.length <= 512)) return [];
            return anchors;
        } catch (_) { return []; }
    }
    function storePsuAnchors(anchors) {
        psuPreferences.anchorsJson = JSON.stringify(anchors);
        psuPreferences.sync();
    }
    readonly property int psuCalibrationCount: psuAnchors.length
    property var psuSample: null
    property double psuSampleAt: 0
    property var psuReading: describePsu(psuSample, psuAnchors)
    function acquirePsuDemand(token) {
        if (typeof token !== "string" || !token || psuDemand.indexOf(token) >= 0) return;
        psuDemand = psuDemand.concat([token]);
        if (psuDemand.length === 1) Qt.callLater(refresh);
    }
    function releasePsuDemand(token) {
        psuDemand = psuDemand.filter(owner => owner !== token);
        if (!psuDemand.length) { psuSample = null; psuSampleAt = 0; }
    }
    function setPsuIdentity(model, ratedWatts) {
        if (typeof model !== "string" || model.trim().length > 120 || !Number.isInteger(ratedWatts) || ratedWatts < 0 || ratedWatts > 10000) return false;
        if (psuModel !== model.trim() || psuRatedWatts !== ratedWatts) storePsuAnchors([]);
        psuPreferences.model = model.trim();
        psuPreferences.ratedWatts = ratedWatts;
        psuPreferences.sync();
        return true;
    }
    function validPsuWatts(value) {
        return typeof value === "number" && Number.isFinite(value) && value >= 0 && value <= 10000;
    }
    function describePsu(sample, anchors) {
        const result = {measuredAcWatts:null, measuredDcWatts:null, gpuWatts:null, estimatedAcWatts:null,
            estimateState:"missing_basis", basisWatts:null, basis:"", source:""};
        if (!sample) return result;
        result.measuredAcWatts = validPsuWatts(sample.ac) ? sample.ac : null;
        result.measuredDcWatts = validPsuWatts(sample.dc) ? sample.dc : null;
        result.gpuWatts = validPsuWatts(sample.gpu) ? sample.gpu : null;
        result.source = String(sample.psuSource || (sample.gpuBasis ? "AMD GPU HWMON" : ""));
        if (result.gpuWatts === null || !sample.gpuBasis) return result;
        result.basis = "gpu_only";
        result.basisWatts = result.gpuWatts;
        result.estimateState = "uncalibrated";
        const points = anchors.filter(point => point.key === sample.gpuBasis);
        if (points.length !== 2) return result;
        const low = points[0], high = points[1];
        const current = result.basisWatts;
        if (high.basis - low.basis < 5 || high.wall < low.wall) return result;
        if (current < low.basis || current > high.basis) { result.estimateState = "out_of_range"; return result; }
        result.estimatedAcWatts = low.wall + (current - low.basis) * (high.wall - low.wall) / (high.basis - low.basis);
        result.estimateState = "estimated";
        return result;
    }
    function capturePsuCalibration(wallWatts) {
        if (!psuDemand.length || !psuSample || Date.now() - psuSampleAt > 6000 ||
                !validPsuWatts(wallWatts) || wallWatts <= 0 || !validPsuWatts(psuSample.gpu) || !psuSample.gpuBasis) return false;
        const point = {key:psuSample.gpuBasis, basis:psuSample.gpu, wall:wallWatts};
        const latest = psuAnchors.filter(anchor => anchor.key === point.key);
        const other = latest.length < 2 ? latest[0] : latest[Math.abs(latest[0].basis - point.basis) >= Math.abs(latest[1].basis - point.basis) ? 0 : 1];
        if (!other) { storePsuAnchors([point]); return true; }
        const sorted = [other, point].sort((a,b) => a.basis - b.basis);
        if (sorted[1].basis - sorted[0].basis < 5 || sorted[1].wall < sorted[0].wall) return false;
        storePsuAnchors(sorted);
        return true;
    }
    function clearPsuCalibration() { storePsuAnchors([]); return true; }
    readonly property var psuSystemRow: ({
        _systemRecord:true, id:"psu:system", name:"PSU", label:"PSU", category:"PSU",
        role:"POWER SUPPLY", usage:-1,
        metric:psuReading.measuredAcWatts !== null ? psuReading.measuredAcWatts.toFixed(1) + " W INPUT"
            : psuReading.measuredDcWatts !== null ? psuReading.measuredDcWatts.toFixed(1) + " W DC OUTPUT"
            : psuReading.estimatedAcWatts !== null ? "~" + psuReading.estimatedAcWatts.toFixed(1) + " W WALL EST." : "MEASURED POWER N/A",
        secondary:psuRatedWatts > 0 ? psuRatedWatts + " W RATED" : "RATING UNSET",
        detail:psuModel || "POWER SUPPLY // NO CONTROL",
        canDisconnect:false, canReconnect:false, canReboot:false, contributors:[], contributorsObserved:false
    });

    // The shell supplies the union of periodic consumers. Their clocks
    // must not each launch this expensive shared collector at staggered times.
    // Explicit refresh(), including first open and selected-detail requests,
    // retains its own acquisition/custody boundary.
    property int periodicIntervalMs: 0
    Timer {
        id: monitorPeriodicTimer
        interval: Math.max(1, systemTelemetry.periodicIntervalMs)
        repeat: true
        running: systemTelemetry.periodicIntervalMs > 0
        onTriggered: systemTelemetry.refresh()
    }

    // Compatibility default for standalone consumers; shell supplies union.
    property var contributorDemand: ["CPU", "MEMORY", "SWAP", "STORAGE", "GPU"]

    // One optional CPU detail request shares the existing collector and
    // settlement. No new timer, reader process, or global thread census.
    property var cpuDetailRequest: null
    property var cpuDetailSample: null
    property double cpuDetailSampleAt: 0
    property double cpuDetailEpoch: 0
    function acquireCpuDetail(token, pid=0, birth=0) {
        if (typeof token !== "string" || !token || !Number.isSafeInteger(pid)
                || !Number.isSafeInteger(birth) || pid < 0 || birth < 0
                || (pid === 0 ? birth !== 0 : pid <= 1 || birth <= 0)) return false;
        const current=cpuDetailRequest;
        if (current && current.token===token && current.pid===pid && current.birth===birth) return true;
        cpuDetailEpoch++;
        cpuDetailRequest={token:token,pid:pid,birth:birth};
        cpuDetailSample=null;cpuDetailSampleAt=0;
        refresh();
        return true;
    }
    function releaseCpuDetail(token) {
        if (!cpuDetailRequest || cpuDetailRequest.token!==token) return false;
        cpuDetailEpoch++;
        cpuDetailRequest=null;
        cpuDetailSample=null;cpuDetailSampleAt=0;
        return true;
    }
    function publishCpuDetail(state, payload) {
        if (!cpuDetailRequest || state.cpuDetailEpoch!==cpuDetailEpoch) return;
        const row=payload?.cpuDetail;
        if (!row || row.scope!=="host" || row.pid!==cpuDetailRequest.pid
                || row.startTicks!==cpuDetailRequest.birth || !Array.isArray(row.threads)
                || row.threads.length>32 || !row.pressurePercent) {
            cpuDetailSample=null;cpuDetailSampleAt=0; return;
        }
        cpuDetailSample=row;cpuDetailSampleAt=Date.now();
    }


    // Bounded optional session recorder. CPU++ Fluoroscope requests it on first open.
    // The shared collector remains the only acquisition owner.
    property var observationHistoryBank: null
    property double observationHistorySequence: 0
    property double observationHistoryUnrecorded: 0
    property double observationHistoryFailures: 0
    property double observationHistoryTimeouts: 0

    function configureObservationHistory(capacity, maxGapMs) {
        if (monitorSettlement || monitorProcess.running || observationHistoryBank)
            return false;
        observationHistoryBank = ObservationHistory.create(capacity, maxGapMs);
        observationHistorySequence = 0;
        observationHistoryUnrecorded = 0;
        observationHistoryFailures = 0;
        observationHistoryTimeouts = 0;
        return true;
    }

    function disableObservationHistory() {
        if (monitorSettlement || monitorProcess.running) return false;
        observationHistoryBank = null;
        observationHistorySequence = 0;
        observationHistoryUnrecorded = 0;
        observationHistoryFailures = 0;
        observationHistoryTimeouts = 0;
        return true;
    }

    function readObservationHistory() {
        return ObservationHistory.snapshot(observationHistoryBank);
    }

    function selectObservationTrend(kind,id) {
        return ObservationHistory.selectTrend(observationHistoryBank,kind,id);
    }
    function readObservationTrend(kind,id) {
        return ObservationHistory.trendSnapshot(observationHistoryBank,kind,id);
    }
    function recordHistoryOutcome(payload, outcome) {
        const bank = observationHistoryBank;
        if (!bank) return;
        observationHistorySequence += 1;
        if (outcome === "failure") observationHistoryFailures += 1;
        if (outcome === "timeout") observationHistoryTimeouts += 1;
        const meta = payload && payload.history;
        // Failed or timed-out requests have no trustworthy source timestamp.
        // Count them without inventing one; next success exposes sequence gap.
        if (outcome !== "success" || !meta || meta.clock !== "monotonic" || !Number.isFinite(meta.atMs)) {
            observationHistoryUnrecorded += 1;
            return;
        }
        // Optional diagnostics cannot break authoritative publication.
        try {
            function usage(id) {
                const row = payload.system.find(entry => entry && entry.id === id);
                return row ? row.usage : null;
            }
            if (!ObservationHistory.append(bank, {
                sequence:observationHistorySequence, atMs:meta.atMs, outcome:"success",
                mode:null, values:{cpuPercent:usage("system:cpu"),
                    memoryPercent:usage("system:memory"), swapPercent:usage("system:swap"),
                    rootStoragePercent:usage("system:rootfs"),
                    collectorCpuMs:meta.collectorCpuMs, collectorWallMs:meta.collectorWallMs}
            })) observationHistoryUnrecorded += 1;
            else if (bank.trend) ObservationHistory.appendTrend(bank,payload);
        } catch (error) {
            observationHistoryUnrecorded += 1;
        }
    }

    // Fixed-size owner-local counters; no additional acquisition or history.
    readonly property string accountingLifetime: Date.now().toString()+":"+Math.random().toString(36)
    property var acquisitionAccounting: ({attempts:0,successful:0,failed:0,expired:0,
        timed:0,totalMs:0,maxMs:null,lastMs:null,clockRejects:0})
    function accountMonitorOutcome(state,outcome,now) {
        const a=acquisitionAccounting;
        a[outcome]+=1;
        const elapsed=now-state.accountingStartedAt;
        if (!Number.isSafeInteger(elapsed)||elapsed<0) { a.clockRejects+=1; return; }
        a.timed+=1;
        a.totalMs+=elapsed;
        a.lastMs=elapsed;
        a.maxMs=a.maxMs===null?elapsed:Math.max(a.maxMs,elapsed);
    }
    function readAcquisitionAccounting() {
        const a=acquisitionAccounting;
        return {lifetime:accountingLifetime,attempts:a.attempts,successful:a.successful,failed:a.failed,expired:a.expired,
            timed:a.timed,totalMs:a.totalMs,maxMs:a.maxMs,lastMs:a.lastMs,clockRejects:a.clockRejects,
            loading:loading,custodyPending:!!monitorSettlement,
            thermalRows:thermalRows.length,fanRows:fanRows.length,systemRows:systemRows.length};
    }

    property var monitorSettlement: null
    property double detailPublishedAttempt: 0
    property bool loading: false
    property string errorText: ""

    signal refreshed()
    // Only completed monitor outcomes, not errorText's optimistic reset at
    // refresh start or unrelated FanControl UI errors.
    signal monitorObservation(bool healthy)
    // Explicit presentation receipt only; periodic callers never attach one.
    readonly property bool canExplicitReadback: !loading && !monitorSettlement && !monitorProcess.running
    signal explicitReadbackSettled(var ticket, bool ok)
    function requestExplicitReadback(ticket) {
        if(!ticket || !canExplicitReadback)return false;
        return startMonitor(ticket);
    }

    function monitorScript() {
        return "import glob\nimport json\nimport math\nimport os\nimport platform\nimport re\nimport shutil\nimport subprocess\nimport time\nimport sys\n\nhistory_enabled = len(sys.argv) > 2 and sys.argv[2] == \"history\"\nif history_enabled:\n    import resource\n    history_start_ns = time.monotonic_ns()\n\ndef read_text(path, default=\"\"):\n    try:\n        with open(path, \"r\", encoding=\"utf-8\", errors=\"ignore\") as handle:\n            return handle.read().strip()\n    except Exception:\n        return default\n\ndef read_num(path, default=0.0):\n    try:\n        return float(read_text(path, str(default)))\n    except Exception:\n        return float(default)\n\ndef human_bytes(value):\n    value = float(value or 0)\n    units = [\"B\", \"KiB\", \"MiB\", \"GiB\", \"TiB\"]\n    index = 0\n    while value >= 1024.0 and index < len(units) - 1:\n        value /= 1024.0\n        index += 1\n    if index == 0:\n        return \"%d %s\" % (int(value), units[index])\n    return \"%.1f %s\" % (value, units[index])\n\ndef cpu_sample():\n    raw = read_text(\"/proc/stat\")\n    first = raw.splitlines()[0].split() if raw else []\n    nums = [int(v) for v in first[1:]] if len(first) > 1 else [0] * 10\n    while len(nums) < 8:\n        nums.append(0)\n    idle = nums[3] + nums[4]\n    return sum(nums), idle\n\ndef net_sample():\n    rows = {}\n    raw = read_text(\"/proc/net/dev\")\n    for line in raw.splitlines()[2:]:\n        if \":\" not in line:\n            continue\n        name, data = line.split(\":\", 1)\n        fields = data.split()\n        if len(fields) >= 9:\n            rows[name.strip()] = (int(fields[0]), int(fields[8]))\n    return rows\n\ndef disk_sample():\n    rows = {}\n    for line in read_text(\"/proc/diskstats\").splitlines():\n        fields = line.split()\n        if len(fields) < 14:\n            continue\n        name = fields[2]\n        if name.startswith((\"loop\", \"ram\", \"zram\")):\n            continue\n        try:\n            rows[name] = (int(fields[5]), int(fields[9]))\n        except Exception:\n            pass\n    return rows\n\ndef proc_identity(pid):\n    # Keep spaces and parentheses in comm; the final ')' ends stat field 2.\n    data = read_text(\"/proc/%d/stat\" % pid)\n    head, sep, rest = data.rpartition(\") \")\n    prefix = \"%d (\" % pid\n    if not sep or not head.startswith(prefix):\n        return None\n    fields = rest.split()\n    if len(fields) < 20 or fields[0] == \"Z\":\n        return None\n    try:\n        born = int(fields[19])\n    except ValueError:\n        return None\n    comm = head[len(prefix):]\n    return (born, comm) if born > 0 and comm else None\n\ndef contributor_identity_baseline():\n    # No idle scan: this is called only inside demand-driven ps_rows.\n    eligible = {}\n    uid = os.geteuid()\n    try:\n        with os.scandir(\"/proc\") as entries:\n            for entry in entries:\n                if not entry.name.isdecimal() or int(entry.name) <= 1:\n                    continue\n                try:\n                    if uid != 0 and entry.stat(follow_symlinks=False).st_uid != uid:\n                        continue\n                except OSError:\n                    continue\n                pid = int(entry.name)\n                identity = proc_identity(pid)\n                if identity:\n                    eligible[pid] = identity\n    except OSError:\n        pass\n    return eligible\n\ndef ps_rows(attest=False):\n    rows = []\n    baseline = contributor_identity_baseline() if attest else {}\n    # Numeric columns must precede free-form text. A comm value can\n    # contain spaces, and one bad row must not truncate the whole census.\n    try:\n        proc = subprocess.run(\n            [\"ps\", \"-ww\", \"-eo\", \"pid=,pcpu=,pmem=,rss=,args=\"],\n            stdout=subprocess.PIPE,\n            stderr=subprocess.DEVNULL,\n            text=True,\n            env={**os.environ, \"LC_ALL\": \"C\"},\n            timeout=2.0\n        )\n    except (OSError, subprocess.SubprocessError):\n        return rows\n    if proc.returncode != 0:\n        return rows\n\n    for raw in proc.stdout.splitlines():\n        fields = raw.strip().split(None, 4)\n        if len(fields) < 4:\n            continue\n        try:\n            pid = int(fields[0])\n            cpu = float(fields[1])\n            mem = float(fields[2])\n            rss = int(fields[3]) * 1024\n            if pid <= 0 or not math.isfinite(cpu) or not math.isfinite(mem) or cpu < 0 or mem < 0 or rss < 0:\n                continue\n        except (ValueError, OverflowError):\n            continue\n        if pid == os.getpid():\n            continue\n\n        killable = True\n        try:\n            os.kill(pid, 0)\n        except PermissionError:\n            killable = False\n        except ProcessLookupError:\n            continue\n        except OSError:\n            killable = False\n\n        # A ps row is actionable only when birth + comm bracket that ps\n        # observation. Don't fill missing identity from a later PID lookup.\n        args = fields[4] if len(fields) > 4 else \"\"\n        observed = proc_identity(pid) if killable else None\n        identity = observed if observed and observed == baseline.get(pid) else None\n        name = observed[1] if observed else read_text(\"/proc/%d/comm\" % pid)\n        if not name:\n            name = args.split(None, 1)[0] if args else \"PROCESS\"\n\n        rows.append({\n            \"pid\": pid,\n            \"killable\": bool(killable and identity),\n            \"startTicks\": identity[0] if identity else 0,\n            \"comm\": identity[1] if identity else \"\",\n            \"observedIdentity\": observed,\n            \"name\": name,\n            \"cpu\": cpu,\n            \"mem\": mem,\n            \"rss\": rss,\n            \"args\": args or name\n        })\n    return rows\n\ndef proc_swap_bytes(pid):\n    total = 0\n    for line in read_text(\"/proc/%d/status\" % pid).splitlines():\n        if line.startswith(\"VmSwap:\"):\n            try:\n                total = int(line.split()[1]) * 1024\n            except Exception:\n                pass\n            break\n    return total\n\ndef proc_io(pid):\n    result = {\"read\": 0, \"write\": 0}\n    for line in read_text(\"/proc/%d/io\" % pid).splitlines():\n        if \":\" not in line:\n            continue\n        key, value = line.split(\":\", 1)\n        try:\n            number = int(value.strip())\n        except Exception:\n            continue\n        if key == \"read_bytes\":\n            result[\"read\"] = number\n        elif key == \"write_bytes\":\n            result[\"write\"] = number\n    return result\n\ndef parse_size_value(text):\n    parts = str(text or \"\").split()\n    if not parts:\n        return 0\n    try:\n        value = float(parts[0])\n    except Exception:\n        return 0\n    unit = parts[1].lower() if len(parts) > 1 else \"b\"\n    if unit.startswith(\"k\"):\n        value *= 1024\n    elif unit.startswith(\"m\"):\n        value *= 1024 ** 2\n    elif unit.startswith(\"g\"):\n        value *= 1024 ** 3\n    return int(value)\n\ndef proc_gpu(pid):\n    engine_ns = 0\n    vram = 0\n    for fdinfo in glob.glob(\"/proc/%d/fdinfo/*\" % pid):\n        content = read_text(fdinfo)\n        if \"drm-\" not in content:\n            continue\n        for line in content.splitlines():\n            if line.startswith(\"drm-engine-\") and \":\" in line:\n                try:\n                    value = line.split(\":\", 1)[1].strip().split()[0]\n                    engine_ns += int(value)\n                except Exception:\n                    pass\n            elif line.startswith(\"drm-memory-vram:\"):\n                vram += parse_size_value(line.split(\":\", 1)[1].strip())\n    return {\"engine\": engine_ns, \"vram\": vram}\n\ndef contributor(row, value, value_text):\n    return {\n        \"pid\": row.get(\"pid\", 0),\n        \"name\": row.get(\"name\", \"PROCESS\"),\n        \"args\": row.get(\"args\", \"\"),\n        \"cpu\": row.get(\"cpu\", 0.0),\n        \"mem\": row.get(\"mem\", 0.0),\n        \"killable\": bool(row.get(\"killable\", False)),\n        \"startTicks\": row.get(\"startTicks\", 0),\n        \"comm\": row.get(\"comm\", \"\"),\n        \"value\": float(value or 0),\n        \"valueText\": value_text\n    }\n\n# All resource summaries remain live for passive consumers. Only detailed\n# process attribution is demand-driven. No argument preserves legacy full mode.\nimport sys\nATTRIBUTION_KINDS = {\"CPU\", \"MEMORY\", \"SWAP\", \"STORAGE\", \"GPU\"}\ndemand = ATTRIBUTION_KINDS if len(sys.argv) < 2 else set(sys.argv[1].split(\",\")) & ATTRIBUTION_KINDS\nwant_io = \"STORAGE\" in demand\nwant_gpu = \"GPU\" in demand\nwant_swap = \"SWAP\" in demand\n\nps0 = ps_rows() if want_io or want_gpu else []\nps0.sort(key=lambda r: r.get(\"cpu\", 0), reverse=True)\ncandidate_pids = [row[\"pid\"] for row in ps0[:140]]\ninitial_identity = {row[\"pid\"]: row[\"observedIdentity\"] for row in ps0[:140]}\n\nio0 = {}\ngpu0 = {}\nfor pid in candidate_pids:\n    if want_io:\n        io0[pid] = proc_io(pid)\n    if want_gpu:\n        gpu0[pid] = proc_gpu(pid)\n\n# Optional view-scoped CPU++ detail, acquired by this same worker.\ncpu_detail = None\ndetail_first = None\ndetail_reader = None\nif len(sys.argv) > 6 and sys.argv[4]:\n    try:\n        sys.dont_write_bytecode = True\n        sys.path.insert(0, sys.argv[4])\n        import selected_cpu_detail as detail_reader\n        detail_pid, detail_birth = int(sys.argv[5]), int(sys.argv[6])\n        detail_first = detail_reader.snapshot(detail_pid, detail_birth)\n    except (OSError, ValueError, ImportError):\n        detail_reader = None\n\ncpu0 = cpu_sample()\nnet0 = net_sample()\ndisk0 = disk_sample()\ntime.sleep(0.16)\ndt = 0.16\ncpu1 = cpu_sample()\nnet1 = net_sample()\ndisk1 = disk_sample()\nif detail_reader is not None and detail_first is not None:\n    try:\n        detail_second = detail_reader.snapshot(detail_pid, detail_birth)\n        cpu_detail = detail_reader.summarize(detail_first, detail_second, detail_pid, detail_birth)\n    except (OSError, ValueError, TypeError):\n        cpu_detail = None\n\n\nps1 = ps_rows(attest=True) if demand else []\nps_by_pid = {row[\"pid\"]: row for row in ps1}\n\nfor row in ps1:\n    row[\"swapBytes\"] = proc_swap_bytes(row[\"pid\"]) if want_swap else 0\n    row[\"ioReadRate\"] = 0.0\n    row[\"ioWriteRate\"] = 0.0\n    row[\"gpuPercent\"] = 0.0\n    row[\"gpuVram\"] = 0\n\nfor pid in candidate_pids:\n    row = ps_by_pid.get(pid)\n    if (not row or not initial_identity.get(pid)\n            or row[\"observedIdentity\"] != initial_identity.get(pid)):\n        continue\n\n    if want_io:\n        io_after = proc_io(pid)\n        before = io0.get(pid, {\"read\": 0, \"write\": 0})\n        row[\"ioReadRate\"] = max(0.0, (io_after[\"read\"] - before[\"read\"]) / dt)\n        row[\"ioWriteRate\"] = max(0.0, (io_after[\"write\"] - before[\"write\"]) / dt)\n\n    if want_gpu:\n        gpu_after = proc_gpu(pid)\n        gpu_before = gpu0.get(pid, {\"engine\": 0, \"vram\": 0})\n        engine_delta = max(0, gpu_after[\"engine\"] - gpu_before[\"engine\"])\n        row[\"gpuPercent\"] = max(\n            0.0,\n            min(999.0, (engine_delta / (dt * 1_000_000_000.0)) * 100.0)\n        )\n        row[\"gpuVram\"] = gpu_after[\"vram\"]\n\ntotal_delta = max(1, cpu1[0] - cpu0[0])\nidle_delta = max(0, cpu1[1] - cpu0[1])\ncpu_usage = max(0.0, min(100.0, 100.0 * (total_delta - idle_delta) / total_delta))\n\ncpu_contributors = [\n    contributor(row, row[\"cpu\"], \"%.1f%% CPU\" % row[\"cpu\"])\n    for row in sorted(ps1, key=lambda r: r.get(\"cpu\", 0), reverse=True)\n    if row.get(\"cpu\", 0) > 0\n] if \"CPU\" in demand else []\n\nmem_contributors = [\n    contributor(row, row[\"rss\"], \"%s RSS\" % human_bytes(row[\"rss\"]))\n    for row in sorted(ps1, key=lambda r: r.get(\"rss\", 0), reverse=True)\n    if row.get(\"rss\", 0) > 0\n] if \"MEMORY\" in demand else []\n\nswap_contributors = [\n    contributor(row, row[\"swapBytes\"], \"%s SWAP\" % human_bytes(row[\"swapBytes\"]))\n    for row in sorted(ps1, key=lambda r: r.get(\"swapBytes\", 0), reverse=True)\n    if row.get(\"swapBytes\", 0) > 0\n] if \"SWAP\" in demand else []\n\nio_contributors = [\n    contributor(\n        row,\n        row.get(\"ioReadRate\", 0) + row.get(\"ioWriteRate\", 0),\n        \"R %s/s • W %s/s\"\n        % (human_bytes(row.get(\"ioReadRate\", 0)), human_bytes(row.get(\"ioWriteRate\", 0)))\n    )\n    for row in sorted(\n        ps1,\n        key=lambda r: r.get(\"ioReadRate\", 0) + r.get(\"ioWriteRate\", 0),\n        reverse=True\n    )\n    if row.get(\"ioReadRate\", 0) + row.get(\"ioWriteRate\", 0) > 0\n] if \"STORAGE\" in demand else []\n\ngpu_contributors = [\n    contributor(\n        row,\n        row.get(\"gpuPercent\", 0),\n        (\"%.1f%% GPU\" % row.get(\"gpuPercent\", 0))\n        + ((\" • %s VRAM\" % human_bytes(row.get(\"gpuVram\", 0)))\n           if row.get(\"gpuVram\", 0) > 0 else \"\")\n    )\n    for row in sorted(\n        ps1,\n        key=lambda r: (r.get(\"gpuPercent\", 0), r.get(\"gpuVram\", 0)),\n        reverse=True\n    )\n    if row.get(\"gpuPercent\", 0) > 0 or row.get(\"gpuVram\", 0) > 0\n] if \"GPU\" in demand else []\n\nsystemctl_available = shutil.which(\"systemctl\") is not None\nnmcli_available = shutil.which(\"nmcli\") is not None\npkexec_available = shutil.which(\"pkexec\") is not None\n\nthermal = []\nfans = []\nseen_thermal = set()\nseen_fans = set()\nseen_fan_channels = set()\n\nfor hwmon in sorted(glob.glob(\"/sys/class/hwmon/hwmon*\")):\n    chip = read_text(os.path.join(hwmon, \"name\"), os.path.basename(hwmon))\n\n    for input_path in sorted(glob.glob(os.path.join(hwmon, \"temp*_input\"))):\n        base = input_path[:-6]\n        label = read_text(base + \"label\", \"\")\n        if not label:\n            label = os.path.basename(base).replace(\"temp\", \"SENSOR \")\n\n        temp_raw = read_num(input_path, float(\"nan\"))\n        temp_available = math.isfinite(temp_raw) and -273150 <= temp_raw <= 1000000\n        temp = temp_raw / 1000.0 if temp_available else 0.0\n        high = read_num(base + \"max\", 0.0) / 1000.0\n        crit = read_num(base + \"crit\", 0.0) / 1000.0\n\n        key = (chip, label)\n        if key in seen_thermal:\n            continue\n        seen_thermal.add(key)\n\n        identity = (chip + \" \" + label).lower()\n\n        if any(token in identity for token in (\"gpu\", \"amdgpu\", \"nvidia\")):\n            contributors = gpu_contributors[:24]\n            contributor_note = \"ESTIMATED FROM GPU ENGINE/VRAM ACTIVITY; THE SENSOR DOES NOT ATTRIBUTE HEAT TO A PID.\"\n        elif any(token in identity for token in (\"nvme\", \"ssd\", \"drive\", \"disk\")):\n            contributors = io_contributors[:24]\n            contributor_note = \"ESTIMATED FROM LIVE PROCESS STORAGE I/O; THE SENSOR DOES NOT ATTRIBUTE HEAT TO A PID.\"\n        else:\n            contributors = cpu_contributors[:24]\n            contributor_note = \"ESTIMATED FROM PROCESS CPU ACTIVITY; HARDWARE TEMPERATURE SENSORS DO NOT DIRECTLY ATTRIBUTE HEAT TO A PID.\"\n\n        thermal.append({\n            \"_thermalRecord\": True,\n            \"sensorKind\": \"temperature\",\n            \"id\": \"thermal:%s:%s\" % (chip, label),\n            \"name\": label,\n            \"label\": label,\n            \"chip\": chip,\n            \"tempC\": temp,\n            \"tempAvailable\": temp_available,\n            \"highC\": high,\n            \"critC\": crit,\n            \"source\": input_path,\n            \"role\": \"HARDWARE TEMPERATURE SENSOR\",\n            \"contributors\": contributors,\n            \"contributorNote\": contributor_note\n        })\n\n    for input_path in sorted(glob.glob(os.path.join(hwmon, \"fan*_input\"))):\n        base = input_path[:-6]\n        label = read_text(base + \"label\", \"\")\n        if not label:\n            label = os.path.basename(base).replace(\"fan\", \"FAN \")\n\n        rpm_raw = read_num(input_path, float(\"nan\"))\n        rpm_read_available = math.isfinite(rpm_raw) and 0 <= rpm_raw <= 100000\n        rpm = rpm_raw if rpm_read_available else 0.0\n        minimum = read_num(base + \"min\", 0.0)\n        maximum = read_num(base + \"max\", 0.0)\n\n        match = re.search(r\"fan(\\d+)_input$\", input_path)\n        channel = match.group(1) if match else \"\"\n        pwm_path = os.path.join(hwmon, \"pwm\" + channel) if channel else \"\"\n        enable_path = pwm_path + \"_enable\" if pwm_path else \"\"\n\n        pwm_exists = bool(pwm_path and os.path.exists(pwm_path))\n        enable_exists = bool(enable_path and os.path.exists(enable_path))\n        pwm_value = read_num(pwm_path, -1.0) if pwm_exists else -1.0\n        enable_value = read_num(enable_path, -1.0) if enable_exists else -1.0\n\n        # Keep physical hwmon channels distinct even when firmware gives\n        # several headers the same human-readable label.\n        key = input_path\n        if key in seen_fans:\n            continue\n        seen_fans.add(key)\n\n        if channel:\n            seen_fan_channels.add((hwmon, channel))\n\n        fans.append({\n            \"_thermalRecord\": True,\n            \"sensorKind\": \"fan\",\n            \"id\": \"fan:%s:%s\" % (chip, label),\n            \"name\": label,\n            \"label\": label,\n            \"chip\": chip,\n            \"rpm\": rpm,\n            \"rpmAvailable\": True,\n            \"rpmReadAvailable\": rpm_read_available,\n            \"minRpm\": minimum,\n            \"maxRpm\": maximum,\n            \"source\": input_path,\n            \"role\": \"COOLING FAN SPEED SENSOR\",\n            \"pwmPath\": pwm_path if pwm_exists else \"\",\n            \"pwmEnablePath\": enable_path if enable_exists else \"\",\n            \"pwmValue\": pwm_value,\n            \"pwmPercent\": (pwm_value / 255.0 * 100.0) if pwm_value >= 0 else -1.0,\n            \"pwmEnable\": enable_value,\n            \"controlAvailable\": pwm_exists,\n            \"controlWritable\": (\n                pwm_exists\n                and os.access(pwm_path, os.W_OK)\n                and (not enable_exists or os.access(enable_path, os.W_OK))\n            ),\n            \"controlRequiresAuth\": (\n                pwm_exists\n                and pkexec_available\n                and not (\n                    os.access(pwm_path, os.W_OK)\n                    and (not enable_exists or os.access(enable_path, os.W_OK))\n                )\n            ),\n            \"contributors\": cpu_contributors[:24],\n            \"contributorNote\": \"FAN DEMAND IS CONTROLLED BY FIRMWARE/HARDWARE. PROCESS CONTRIBUTIONS BELOW ARE ONLY ESTIMATED FROM ACTIVE CPU LOAD.\"\n        })\n\n    # Some boards/controllers expose a PWM output without a corresponding\n    # fanN_input tachometer. Keep those channels visible instead of silently\n    # dropping them; they may represent additional physical fan headers.\n    for pwm_path in sorted(glob.glob(os.path.join(hwmon, \"pwm[0-9]*\"))):\n        pwm_name = os.path.basename(pwm_path)\n        pwm_match = re.fullmatch(r\"pwm(\\d+)\", pwm_name)\n        if not pwm_match:\n            continue\n\n        channel = pwm_match.group(1)\n        channel_key = (hwmon, channel)\n        if channel_key in seen_fan_channels:\n            continue\n\n        enable_path = pwm_path + \"_enable\"\n        enable_exists = os.path.exists(enable_path)\n        pwm_value = read_num(pwm_path, -1.0)\n        enable_value = read_num(enable_path, -1.0) if enable_exists else -1.0\n        label = \"PWM %s\" % channel\n\n        seen_fan_channels.add(channel_key)\n        fans.append({\n            \"_thermalRecord\": True,\n            \"sensorKind\": \"fan\",\n            \"id\": \"fan:%s:pwm%s\" % (chip, channel),\n            \"name\": label,\n            \"label\": label,\n            \"chip\": chip,\n            \"rpm\": 0.0,\n            \"rpmAvailable\": False,\n            \"minRpm\": 0.0,\n            \"maxRpm\": 0.0,\n            \"source\": pwm_path,\n            \"role\": \"PWM CONTROL CHANNEL • NO TACHOMETER INPUT EXPOSED\",\n            \"pwmPath\": pwm_path,\n            \"pwmEnablePath\": enable_path if enable_exists else \"\",\n            \"pwmValue\": pwm_value,\n            \"pwmPercent\": (pwm_value / 255.0 * 100.0) if pwm_value >= 0 else -1.0,\n            \"pwmEnable\": enable_value,\n            \"controlAvailable\": True,\n            \"controlWritable\": (\n                os.access(pwm_path, os.W_OK)\n                and (not enable_exists or os.access(enable_path, os.W_OK))\n            ),\n            \"controlRequiresAuth\": (\n                pkexec_available\n                and not (\n                    os.access(pwm_path, os.W_OK)\n                    and (not enable_exists or os.access(enable_path, os.W_OK))\n                )\n            ),\n            \"contributors\": cpu_contributors[:24],\n            \"contributorNote\": \"THIS HWMON CHANNEL EXPOSES PWM CONTROL WITHOUT A FAN TACHOMETER INPUT. PROCESS CONTRIBUTIONS ARE ESTIMATED FROM ACTIVE CPU LOAD.\"\n        })\n\n    # Expose target-only fan channels too. Some drivers publish fanN_target\n    # without a tachometer input or PWM node.\n    for target_path in sorted(glob.glob(os.path.join(hwmon, \"fan*_target\"))):\n        target_match = re.search(r\"fan(\\d+)_target$\", target_path)\n        if not target_match:\n            continue\n        channel = target_match.group(1)\n        channel_key = (hwmon, channel)\n        if channel_key in seen_fan_channels:\n            continue\n        label = read_text(os.path.join(hwmon, \"fan%s_label\" % channel), \"FAN %s TARGET\" % channel)\n        target_rpm = read_num(target_path, 0.0)\n        seen_fan_channels.add(channel_key)\n        fans.append({\n            \"_thermalRecord\": True,\n            \"sensorKind\": \"fan\",\n            \"id\": \"fan:%s:target%s\" % (chip, channel),\n            \"name\": label,\n            \"label\": label,\n            \"chip\": chip,\n            \"rpm\": 0.0,\n            \"rpmAvailable\": False,\n            \"targetRpm\": target_rpm,\n            \"minRpm\": read_num(os.path.join(hwmon, \"fan%s_min\" % channel), 0.0),\n            \"maxRpm\": read_num(os.path.join(hwmon, \"fan%s_max\" % channel), 0.0),\n            \"source\": target_path,\n            \"role\": \"FAN TARGET CHANNEL • NO LIVE TACHOMETER/PWM EXPOSED\",\n            \"pwmPath\": \"\",\n            \"pwmEnablePath\": \"\",\n            \"pwmValue\": -1.0,\n            \"pwmPercent\": -1.0,\n            \"pwmEnable\": -1.0,\n            \"controlAvailable\": False,\n            \"controlWritable\": False,\n            \"controlRequiresAuth\": False,\n            \"contributors\": cpu_contributors[:24],\n            \"contributorNote\": \"THIS DRIVER EXPOSES A FAN TARGET CHANNEL WITHOUT A LIVE HWMON TACHOMETER/PWM CONTROL.\"\n        })\n\nif not thermal:\n    for zone in sorted(glob.glob(\"/sys/class/thermal/thermal_zone*\")):\n        name = read_text(os.path.join(zone, \"type\"), os.path.basename(zone))\n        temp_raw = read_num(os.path.join(zone, \"temp\"), float(\"nan\"))\n        temp_available = math.isfinite(temp_raw) and -273150 <= temp_raw <= 1000000\n        temp = temp_raw / 1000.0 if temp_available else 0.0\n\n        thermal.append({\n            \"_thermalRecord\": True,\n            \"sensorKind\": \"temperature\",\n            \"id\": \"thermal:\" + os.path.basename(zone),\n            \"name\": name,\n            \"label\": name,\n            \"chip\": os.path.basename(zone),\n            \"tempC\": temp,\n            \"tempAvailable\": temp_available,\n            \"highC\": 0.0,\n            \"critC\": 0.0,\n            \"source\": zone,\n            \"role\": \"KERNEL THERMAL ZONE\",\n            \"contributors\": cpu_contributors[:24],\n            \"contributorNote\": \"ESTIMATED FROM PROCESS CPU ACTIVITY; THIS THERMAL ZONE DOES NOT DIRECTLY ATTRIBUTE HEAT TO A PID.\"\n        })\n\nthermal.sort(key=lambda row: row.get(\"tempC\", 0.0), reverse=True)\nfans.sort(key=lambda row: row.get(\"rpm\", 0.0), reverse=True)\n\nsystem = []\n\ncpu_model = \"\"\nfor line in read_text(\"/proc/cpuinfo\").splitlines():\n    if line.lower().startswith(\"model name\") and \":\" in line:\n        cpu_model = line.split(\":\", 1)[1].strip()\n        break\nif not cpu_model:\n    cpu_model = platform.processor() or platform.machine() or \"CPU\"\n\nload1, load5, load15 = os.getloadavg()\n\nsystem.append({\n    \"_systemRecord\": True,\n    \"id\": \"system:cpu\",\n    \"name\": \"CPU\",\n    \"label\": \"CPU\",\n    \"category\": \"CPU\",\n    \"role\": \"EXECUTING USER + KERNEL WORKLOADS\",\n    \"usage\": cpu_usage,\n    \"metric\": \"%.1f%% BUSY\" % cpu_usage,\n    \"secondary\": \"%d LOGICAL CPUS\" % (os.cpu_count() or 1),\n    \"detail\": \"%s • LOAD %.2f / %.2f / %.2f\" % (cpu_model, load1, load5, load15),\n    \"controlKind\": \"system-reboot\",\n    \"controlTarget\": \"\",\n    \"canDisconnect\": False,\n    \"canReconnect\": False,\n    \"canReboot\": systemctl_available,\n    \"contributors\": cpu_contributors,\n    \"contributorNote\": \"ALL PROCESSES REPORTING NON-ZERO CPU IN THIS SNAPSHOT.\"\n})\n\nmeminfo = {}\nfor line in read_text(\"/proc/meminfo\").splitlines():\n    if \":\" not in line:\n        continue\n    key, value = line.split(\":\", 1)\n    try:\n        meminfo[key] = int(value.strip().split()[0]) * 1024\n    except Exception:\n        pass\n\nmem_total = meminfo.get(\"MemTotal\", 0)\nmem_available = meminfo.get(\"MemAvailable\", meminfo.get(\"MemFree\", 0))\nmem_used = max(0, mem_total - mem_available)\nmem_usage = (100.0 * mem_used / mem_total) if mem_total else 0.0\n\nsystem.append({\n    \"_systemRecord\": True,\n    \"id\": \"system:memory\",\n    \"name\": \"MEMORY\",\n    \"label\": \"MEMORY\",\n    \"category\": \"MEMORY\",\n    \"role\": \"ACTIVE RAM ALLOCATION + CACHE\",\n    \"usage\": mem_usage,\n    \"metric\": \"%.1f%% USED\" % mem_usage,\n    \"secondary\": \"%s / %s\" % (human_bytes(mem_used), human_bytes(mem_total)),\n    \"detail\": \"AVAILABLE %s\" % human_bytes(mem_available),\n    \"controlKind\": \"system-reboot\",\n    \"controlTarget\": \"\",\n    \"canDisconnect\": False,\n    \"canReconnect\": False,\n    \"canReboot\": systemctl_available,\n    \"contributors\": mem_contributors,\n    \"contributorNote\": \"PROCESSES SORTED BY RESIDENT MEMORY (RSS). SHARED PAGES MEAN SUMS DO NOT EQUAL TOTAL RAM.\"\n})\n\nswap_total = meminfo.get(\"SwapTotal\", 0)\nswap_free = meminfo.get(\"SwapFree\", 0)\nswap_used = max(0, swap_total - swap_free)\nswap_usage = (100.0 * swap_used / swap_total) if swap_total else 0.0\n\nsystem.append({\n    \"_systemRecord\": True,\n    \"id\": \"system:swap\",\n    \"name\": \"SWAP\",\n    \"label\": \"SWAP\",\n    \"category\": \"SWAP\",\n    \"role\": \"MEMORY PRESSURE OVERFLOW\",\n    \"usage\": swap_usage,\n    \"metric\": \"%.1f%% USED\" % swap_usage,\n    \"secondary\": \"%s / %s\" % (human_bytes(swap_used), human_bytes(swap_total)),\n    \"detail\": \"INACTIVE\" if not swap_total else \"KERNEL SWAP SPACE\",\n    \"controlKind\": \"system-reboot\",\n    \"controlTarget\": \"\",\n    \"canDisconnect\": False,\n    \"canReconnect\": False,\n    \"canReboot\": systemctl_available,\n    \"contributors\": swap_contributors,\n    \"contributorNote\": \"PROCESSES WITH NON-ZERO VmSwap.\"\n})\n\ndef storage_metadata_volumes():\n    # Btrfs FS_INFO and DEV_INFO are read-only Linux UAPI ioctls. DEV_INFO\n    # reports filesystem-owned device bytes (not partition capacity), including\n    # replicated allocation. Use logical sysfs metadata bytes for the meter.\n    import fcntl\n    import struct\n    import uuid\n    volumes = {}\n    def unescape(token):\n        return re.sub(r\"\\\\([0-7]{3})\", lambda m: chr(int(m[1], 8)), token)\n    def integer(path):\n        try:\n            value = int(read_text(path, \"\"))\n            return value if value >= 0 else None\n        except ValueError:\n            return None\n    def physical_names(base):\n        names = set()\n        for path in glob.glob(base + \"/devices/*\")[:64]:\n            target = os.path.realpath(path)\n            names.add(os.path.basename(path))\n            if os.path.isfile(target + \"/partition\"):\n                names.add(os.path.basename(os.path.dirname(target)))\n        return sorted(names)\n    mounts = []\n    for line in read_text(\"/proc/self/mountinfo\").splitlines():\n        head, sep, tail = line.partition(\" - \")\n        fields, fs = head.split(), tail.split()\n        if sep and len(fields) >= 5 and len(fs) >= 2 and fs[0] == \"btrfs\":\n            mounts.append((unescape(fields[4]), unescape(fs[1]), int(fields[0])))\n    # Prefer recognizable writable mount roots to deep bind/subvolume paths.\n    def rank(item):\n        name = item[0]\n        return (0 if name == \"/\" else 1 if name == \"/var\" else 2,\n                name.count(\"/\"), len(name), name)\n    for mount, source, observed_mount_id in sorted(set(mounts), key=rank)[:32]:\n        fd = None\n        try:\n            fd = os.open(mount, os.O_RDONLY | os.O_DIRECTORY | os.O_CLOEXEC)\n            info = bytearray(1024)  # struct btrfs_ioctl_fs_info_args\n            fcntl.ioctl(fd, 0x8400941f, info, True)\n            max_id, count, raw_id = struct.unpack_from(\"=QQ16s\", info)\n            fsid = str(uuid.UUID(bytes=raw_id))\n            if fsid in volumes or len(volumes) >= 16:\n                continue\n            base = \"/sys/fs/btrfs/\" + fsid\n            used = integer(base + \"/allocation/metadata/bytes_used\")\n            allocated = integer(base + \"/allocation/metadata/total_bytes\")\n            # A mixed data/metadata block group is not an independent metadata\n            # allocation pool. Do not present its utilization as metadata-only.\n            flags = integer(base + \"/allocation/metadata/flags\")\n            valid = flags == 4 and allocated is not None and allocated > 0 and used is not None and used <= allocated\n            unallocated = None\n            physical_total = None\n            ids = sorted(int(os.path.basename(path)) for path in glob.glob(base + \"/devinfo/*\")\n                         if os.path.basename(path).isdigit())\n            if 0 < count <= 64 and len(ids) == count and max(ids) <= max_id:\n                total, reserved = 0, 0\n                complete = True\n                for devid in ids:\n                    try:\n                        if integer(base + \"/devinfo/%d/missing\" % devid) != 0:\n                            complete = False\n                            break\n                        dev = bytearray(4096)  # struct btrfs_ioctl_dev_info_args\n                        struct.pack_into(\"=Q\", dev, 0, devid)\n                        fcntl.ioctl(fd, 0xd000941e, dev, True)\n                        got, _, taken, capacity = struct.unpack_from(\"=Q16sQQ\", dev)\n                        if got != devid or not capacity or taken > capacity:\n                            complete = False\n                            break\n                        total += capacity\n                        reserved += taken\n                    except (OSError, ValueError):\n                        complete = False\n                        break\n                if complete:\n                    unallocated = total - reserved\n                    physical_total = total\n            # A volume action must also bind the exact observed mount instance.\n            mount_id = None\n            for line in read_text(\"/proc/self/fdinfo/%d\" % fd).splitlines():\n                if line.startswith(\"mnt_id:\"):\n                    try:\n                        value = int(line.split()[1])\n                        if value == observed_mount_id and value > 0:\n                            mount_id = value\n                    except (ValueError, IndexError):\n                        pass\n            volumes[fsid] = {\"id\": fsid, \"mount\": mount, \"mountId\": mount_id, \"devices\": physical_names(base),\n                \"state\": \"available\" if valid else \"unavailable\",\n                \"usedBytes\": used if valid else None, \"allocatedBytes\": allocated if valid else None,\n                \"unallocatedBytes\": unallocated, \"physicalTotalBytes\": physical_total}\n        except (OSError, ValueError):\n            # The mount genuinely reports Btrfs, but its exact volume identity\n            # or metadata could not be read. Do not invent a zero.\n            name = os.path.basename(os.path.realpath(source))\n            key = \"unavailable:\" + source\n            if key not in volumes and len(volumes) < 16:\n                target = os.path.realpath(\"/sys/class/block/\" + name)\n                devices = [name] if name else []\n                if os.path.isfile(target + \"/partition\"):\n                    devices.append(os.path.basename(os.path.dirname(target)))\n                volumes[key] = {\"id\": key, \"mount\": mount, \"devices\": devices,\n                    \"state\": \"unavailable\", \"usedBytes\": None,\n                    \"allocatedBytes\": None, \"unallocatedBytes\": None, \"physicalTotalBytes\": None}\n        finally:\n            if fd is not None:\n                os.close(fd)\n    return list(volumes.values())\n\nmetadata_volumes = storage_metadata_volumes()\n\ntry:\n    du = shutil.disk_usage(\"/\")\n    root_percent = 100.0 * du.used / du.total if du.total else 0.0\n    system.append({\n        \"_systemRecord\": True,\n        \"id\": \"system:rootfs\",\n        \"filesystemMetadata\": metadata_volumes,\n        \"name\": \"ROOT FILESYSTEM\",\n        \"label\": \"ROOT FILESYSTEM\",\n        \"category\": \"STORAGE\",\n        \"role\": \"FILESYSTEM CAPACITY + LIVE PROCESS I/O\",\n        \"usage\": root_percent,\n        \"metric\": \"%.1f%% USED\" % root_percent,\n        \"secondary\": \"%s / %s\" % (human_bytes(du.used), human_bytes(du.total)),\n        \"detail\": \"FREE %s • MOUNT /\" % human_bytes(du.free),\n        \"controlKind\": \"system-reboot\",\n        \"controlTarget\": \"\",\n        \"canDisconnect\": False,\n        \"canReconnect\": False,\n        \"canReboot\": systemctl_available,\n        \"contributors\": io_contributors,\n        \"contributorNote\": \"ACTIVE PROCESS I/O IS ATTRIBUTED FROM /proc/PID/io. PAGE-CACHE ACTIVITY MAY NOT APPEAR AS PHYSICAL I/O.\"\n    })\nexcept Exception:\n    pass\n\nblock_capacity_usage = {}\ntry:\n    lsblk = subprocess.run([\"lsblk\", \"-J\", \"-o\", \"NAME,MOUNTPOINTS\"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=1.2)\n    payload = json.loads(lsblk.stdout or \"{}\") if lsblk.returncode == 0 else {}\n    def collect_mounts(node):\n        mounts = []\n        raw_mounts = node.get(\"mountpoints\") or []\n        if isinstance(raw_mounts, str): raw_mounts = [raw_mounts]\n        for mount in raw_mounts:\n            if mount and mount not in mounts: mounts.append(mount)\n        for child in node.get(\"children\") or []:\n            for mount in collect_mounts(child):\n                if mount not in mounts: mounts.append(mount)\n        return mounts\n    def record_capacity(node):\n        name = str(node.get(\"name\") or \"\")\n        mounts = collect_mounts(node)\n        total = 0; used = 0\n        seen_mounts = set()\n        for mount in mounts:\n            if mount in seen_mounts: continue\n            seen_mounts.add(mount)\n            try:\n                du = shutil.disk_usage(mount); total += int(du.total); used += int(du.used)\n            except Exception: pass\n        if name:\n            block_capacity_usage[name] = (100.0 * used / total) if total else 0.0\n        for child in node.get(\"children\") or []:\n            record_capacity(child)\n    for node in payload.get(\"blockdevices\") or []:\n        record_capacity(node)\nexcept Exception:\n    pass\n\nfor block_path in sorted(glob.glob(\"/sys/block/*\")):\n    dev = os.path.basename(block_path)\n    if dev.startswith((\"loop\", \"ram\", \"zram\")):\n        continue\n\n    size_bytes = read_num(os.path.join(block_path, \"size\"), 0) * 512.0\n    model = read_text(os.path.join(block_path, \"device/model\"), \"\")\n    r0, w0 = disk0.get(dev, (0, 0))\n    r1, w1 = disk1.get(dev, (r0, w0))\n    read_rate = max(0.0, (r1 - r0) * 512.0 / dt)\n    write_rate = max(0.0, (w1 - w0) * 512.0 / dt)\n\n    system.append({\n        \"_systemRecord\": True,\n        \"id\": \"system:disk:\" + dev,\n        \"filesystemMetadata\": [volume for volume in metadata_volumes if dev in volume[\"devices\"]],\n        \"name\": dev.upper(),\n        \"label\": dev.upper(),\n        \"category\": \"STORAGE\",\n        \"role\": \"BLOCK STORAGE I/O\",\n        \"traceReadBps\": read_rate if dev in disk0 and dev in disk1 and r1 >= r0 else None,\n        \"traceWriteBps\": write_rate if dev in disk0 and dev in disk1 and w1 >= w0 else None,\n        \"usage\": max(0.0, min(100.0, float(block_capacity_usage.get(dev, 0.0)))),\n        \"metric\": \"R %s/s • W %s/s\" % (human_bytes(read_rate), human_bytes(write_rate)),\n        \"secondary\": human_bytes(size_bytes),\n        \"detail\": model or \"BLOCK DEVICE\",\n        \"controlKind\": \"system-reboot\",\n        \"controlTarget\": \"/dev/\" + dev,\n        \"canDisconnect\": False,\n        \"canReconnect\": False,\n        \"canReboot\": systemctl_available,\n        \"contributors\": io_contributors,\n        \"contributorNote\": \"PROCESS I/O IS SYSTEM-WIDE; GENERIC procfs DOES NOT RELIABLY MAP EACH I/O TO ONE PHYSICAL BLOCK DEVICE.\"\n    })\n\nfor card in sorted(glob.glob(\"/sys/class/drm/card[0-9]*\")):\n    device = os.path.join(card, \"device\")\n    if not os.path.exists(device):\n        continue\n\n    name = os.path.basename(card).upper()\n    drm_kind = \"connector\" if \"DEVTYPE=drm_connector\" in read_text(os.path.join(card, \"uevent\")).splitlines() else \"card\"\n    vendor = read_text(os.path.join(device, \"vendor\"), \"\")\n    dev_id = read_text(os.path.join(device, \"device\"), \"\")\n    busy = read_num(os.path.join(device, \"gpu_busy_percent\"), -1.0)\n    vram_total = read_num(os.path.join(device, \"mem_info_vram_total\"), 0.0)\n    vram_used = read_num(os.path.join(device, \"mem_info_vram_used\"), 0.0)\n    display_related = any(\n        read_text(os.path.join(connector, \"status\"), \"\").lower() == \"connected\"\n        for connector in glob.glob(card + \"-*\")\n        if os.path.isdir(connector)\n    )\n\n    details = []\n    if vram_total > 0:\n        details.append(\"VRAM %s / %s\" % (human_bytes(vram_used), human_bytes(vram_total)))\n    if vendor or dev_id:\n        details.append(\"%s %s\" % (vendor, dev_id))\n\n    system.append({\n        \"_systemRecord\": True,\n        \"id\": \"system:gpu:\" + name,\n        \"name\": name,\n        \"label\": name,\n        \"category\": \"GPU\",\n        \"displayRelated\": display_related,\n        \"drmKind\": drm_kind,\n        \"role\": \"GRAPHICS + COMPUTE WORKLOADS\",\n        \"usage\": busy,\n        \"metric\": (\"%.0f%% BUSY\" % busy) if busy >= 0 else \"BUSY N/A\",\n        \"secondary\": \"GPU\",\n        \"detail\": \" • \".join(details) if details else \"DRM GRAPHICS DEVICE\",\n        \"controlKind\": \"system-reboot\",\n        \"controlTarget\": name,\n        \"canDisconnect\": False,\n        \"canReconnect\": False,\n        \"canReboot\": systemctl_available,\n        \"contributors\": gpu_contributors,\n        \"contributorNote\": \"GPU PROCESS DATA COMES FROM DRM fdinfo WHEN THE DRIVER EXPOSES IT; OTHER DRIVERS MAY SHOW NO PER-PROCESS DATA.\"\n    })\n\nfor iface in sorted(net1):\n    if iface == \"lo\":\n        continue\n\n    rx0, tx0 = net0.get(iface, net1[iface])\n    rx1, tx1 = net1[iface]\n    rx_rate = max(0.0, (rx1 - rx0) / dt)\n    tx_rate = max(0.0, (tx1 - tx0) / dt)\n    oper = read_text(\"/sys/class/net/%s/operstate\" % iface, \"unknown\").upper()\n\n    system.append({\n        \"_systemRecord\": True,\n        \"id\": \"system:net:\" + iface,\n        \"name\": iface.upper(),\n        \"label\": iface.upper(),\n        \"category\": \"NETWORK\",\n        \"role\": \"NETWORK RECEIVE + TRANSMIT\",\n        \"traceRxBps\": rx_rate if iface in net0 and rx1 >= rx0 else None,\n        \"traceTxBps\": tx_rate if iface in net0 and tx1 >= tx0 else None,\n        \"usage\": -1.0,\n        \"metric\": \"↓ %s/s • ↑ %s/s\" % (human_bytes(rx_rate), human_bytes(tx_rate)),\n        \"secondary\": oper,\n        \"detail\": \"NETWORK INTERFACE\",\n        \"controlKind\": \"network\",\n        \"controlTarget\": iface,\n        \"canDisconnect\": nmcli_available,\n        \"canReconnect\": nmcli_available,\n        \"canReboot\": systemctl_available,\n        \"contributors\": [],\n        \"contributorNote\": \"GENERIC procfs DOES NOT PROVIDE RELIABLE PER-PROCESS NETWORK BYTE ACCOUNTING. eBPF/nethogs-STYLE TELEMETRY WOULD BE NEEDED FOR THAT.\"\n    })\n\n# Never retain stale contributor/action rows or describe omitted attribution\n# as a measured zero. Summary fields and every resource identity are intact.\nfor row in system:\n    category = row.get(\"category\")\n    if category in ATTRIBUTION_KINDS and category not in demand:\n        row[\"contributorNote\"] = \"PROCESS ATTRIBUTION ON DEMAND // SELECT THIS INSTRUMENT TO SAMPLE.\"\n    row[\"contributorsObserved\"] = category in demand\n\nhistory_meta = {}\nif history_enabled:\n    history_end_ns = time.monotonic_ns()\n    own = resource.getrusage(resource.RUSAGE_SELF)\n    children = resource.getrusage(resource.RUSAGE_CHILDREN)\n    history_meta = {\"history\": {\"clock\": \"monotonic\",\n        \"atMs\": history_end_ns / 1e6,\n        \"collectorWallMs\": (history_end_ns - history_start_ns) / 1e6,\n        \"collectorCpuMs\": (own.ru_utime + own.ru_stime + children.ru_utime + children.ru_stime) * 1000}}\n\ndef psu_observation():\n    import hashlib\n    # These driver/channel roles are deliberately not inferred from generic\n    # \"power\" names. Linux hwmon units are microwatts.\n    ac, dc, gpu = [], [], []\n    def watts(path):\n        value = read_num(path, -1)\n        return value / 1e6 if math.isfinite(value) and 0 <= value <= 1e10 else None\n    for node in sorted(glob.glob(\"/sys/class/hwmon/hwmon*\")):\n        driver = read_text(os.path.join(node, \"name\"))\n        source = os.path.realpath(node)\n        if driver == \"corsairpsu\":\n            # Documented total PSU output, not the three individual rails.\n            v = watts(os.path.join(node, \"power1_input\"))\n            if v is not None:\n                dc.append((v, \"corsairpsu total output\"))\n        elif driver == \"amdgpu\":\n            # One GPU and one stable driver/channel identity only. A GPU SoC\n            # measurement is never presented as CPU or total machine power.\n            for channel in (\"power1_average\", \"power1_input\"):\n                v = watts(os.path.join(node, channel))\n                if v is not None:\n                    gpu.append((v, hashlib.sha256((source.rsplit(\"/hwmon/\", 1)[0] + \":\" + channel).encode()).hexdigest()))\n                    break\n    return {\"ac\": ac[0][0] if len(ac) == 1 else None, \"dc\": dc[0][0] if len(dc) == 1 else None,\n            \"psuSource\": dc[0][1] if len(dc) == 1 else \"\",\n            \"gpu\": gpu[0][0] if len(gpu) == 1 else None, \"gpuBasis\": gpu[0][1] if len(gpu) == 1 else \"\"}\n\npsu = psu_observation() if len(sys.argv) > 3 and sys.argv[3] == \"psu\" else None\n\nprint(json.dumps({\n    \"psu\": psu,\n    \"cpuDetail\": cpu_detail,\n    \"thermal\": thermal,\n    \"fans\": fans,\n    \"system\": system,\n    \"error\": \"\",\n    **history_meta\n}))\n";
    }

    // Parsed telemetry consists only of JSON values. Compare every field,
    // including action eligibility, identity, raw values and contributor order.
    // Do not use rounding, thresholds, hashing or whole-payload serialization.
    function sameObservationValue(previous, next) {
        if (previous === next) return true;
        if (previous === null || next === null
                || typeof previous !== "object" || typeof next !== "object")
            return false;
        const array = Array.isArray(previous);
        if (array !== Array.isArray(next)) return false;
        if (array) {
            if (previous.length !== next.length) return false;
            for (let i = 0; i < next.length; ++i)
                if (!sameObservationValue(previous[i], next[i])) return false;
            return true;
        }
        const keys = Object.keys(next);
        if (Object.keys(previous).length !== keys.length) return false;
        for (const key of keys) {
            if (!Object.prototype.hasOwnProperty.call(previous, key)
                    || !sameObservationValue(previous[key], next[key]))
                return false;
        }
        return true;
    }

    function publishObservationRows(payload) {
        const thermal = Array.isArray(payload.thermal) ? payload.thermal : [];
        const fans = Array.isArray(payload.fans) ? payload.fans : [];
        const system = Array.isArray(payload.system) ? payload.system : [];
        if (!sameObservationValue(thermalRows, thermal)) thermalRows = thermal;
        if (!sameObservationValue(fanRows, fans)) fanRows = fans;
        if (!sameObservationValue(systemRows, system)) systemRows = system;
    }

    function refresh() { startMonitor(null); }
    function startMonitor(explicitTicket) {
        if (loading || monitorSettlement || monitorProcess.running)
            return false;

        monitorSettlement = {stdoutDone:false, stderrDone:false, exited:false,
            stdout:"", stderr:"", code:-1, status:-1, expired:false, reported:false, accountingStartedAt:Date.now(),cpuDetailEpoch:cpuDetailEpoch,explicitTicket:explicitTicket};
        loading = true;
        errorText = "";

        systemTelemetry.acquisitionAccounting.attempts+=1;
        monitorProcess.exec([
            "/usr/bin/python3",
            "-c",
            monitorScript(),
            contributorDemand.join(","),
            observationHistoryBank ? "history" : "",
            systemTelemetry.psuDemand && systemTelemetry.psuDemand.length ? "psu" : "",
            cpuDetailRequest ? Quickshell.shellPath("services/system") : "",
            String(cpuDetailRequest?.pid ?? 0), String(cpuDetailRequest?.birth ?? 0)
        ]);
        return true;
    }

    // Keep the single worker in custody until all three callbacks arrive.
    // Expiry revokes publication immediately, but never opens another slot
    // while exit or stream custody is ambiguous.
    function acceptMonitorEvent(event, value, status) {
        const state = monitorSettlement;
        if (!state) return;
        if (event === "stdout" && !state.stdoutDone) {
            state.stdoutDone = true;
            if (!state.expired) state.stdout = String(value || "");
        } else if (event === "stderr" && !state.stderrDone) {
            state.stderrDone = true;
            if (!state.expired) state.stderr = String(value || "");
        } else if (event === "exit" && !state.exited) {
            state.exited = true;
            state.code = value;
            state.status = status;
        } else return;
        if (!state.stdoutDone || !state.stderrDone || !state.exited) return;
        if (state.expired) {
            monitorSettlement = null;
            return;
        }
        finishMonitorObservation(state);
    }

    function finishMonitorObservation(state) {
        if (state.reported) return;
        state.reported = true;
        let historyPayload = null;
        try {
            if (state.code !== 0 || state.status !== 0 || state.stderr.trim())
                throw new Error("Collector exit or stream failure");
            systemTelemetry.traceSubprocessLag("parse:begin", state.stdout.length);
            const payload = JSON.parse(state.stdout);
            systemTelemetry.traceSubprocessLag("parse:end", 0);
            if (!payload || !Array.isArray(payload.thermal)
                    || !Array.isArray(payload.fans) || !Array.isArray(payload.system)
                    || typeof payload.error !== "string" || payload.error
                    || !payload.system.some(row => row && row.id === "system:memory")
                    || !payload.system.some(row => row && row.id === "system:cpu"))
                throw new Error("Incomplete collector observation");
            systemTelemetry.traceSubprocessLag("publish:begin",
                payload.thermal.length + payload.fans.length + payload.system.length);
            systemTelemetry.psuSample = systemTelemetry.psuDemand && systemTelemetry.psuDemand.length ? payload.psu || null : null;
            systemTelemetry.psuSampleAt = systemTelemetry.psuSample ? Date.now() : 0;
            systemTelemetry.publishObservationRows(payload);
            systemTelemetry.publishCpuDetail(state,payload);
            // The sole worker remains in custody; attempts is this sample's start serial.
            systemTelemetry.detailPublishedAttempt = systemTelemetry.acquisitionAccounting.attempts;
            systemTelemetry.errorText = "";
            historyPayload = payload;
            systemTelemetry.traceSubprocessLag("publish:end",
                thermalRows.length + fanRows.length + systemRows.length);
        } catch (error) {
            systemTelemetry.traceSubprocessLag("parse-or-publish:error", 0);
            systemTelemetry.psuSample = null;
            systemTelemetry.psuSampleAt = 0;
            systemTelemetry.publishObservationRows({});
            systemTelemetry.publishCpuDetail(state,null);
            systemTelemetry.errorText = "MONITOR: " + String(error);
        }
        systemTelemetry.recordHistoryOutcome(historyPayload,
            systemTelemetry.errorText === "" ? "success" : "failure");
        systemTelemetry.accountMonitorOutcome(state,systemTelemetry.errorText===""?"successful":"failed",Date.now());
        // Keep custody through synchronous publication callbacks.
        reportMonitorOutcome();
        if(state.explicitTicket)explicitReadbackSettled(state.explicitTicket,systemTelemetry.errorText==="");
        monitorSettlement = null;
    }

    function reportMonitorOutcome() {
        systemTelemetry.loading = false;
        systemTelemetry.traceSubprocessLag("refreshed:begin", 0);
        systemTelemetry.refreshed();
        systemTelemetry.traceSubprocessLag("refreshed:end", 0);
        systemTelemetry.traceSubprocessLag("monitor-observation:begin", 0);
        systemTelemetry.monitorObservation(systemTelemetry.errorText === "");
        systemTelemetry.traceSubprocessLag("monitor-observation:end", 0);
    }

    function expireMonitor() {
        const state = monitorSettlement;
        if (!state || state.reported) return;
        state.expired = true;
        state.reported = true;
        state.stdout = "";
        state.stderr = "";
        systemTelemetry.psuSample = null;
        systemTelemetry.psuSampleAt = 0;
        systemTelemetry.publishObservationRows({});
        systemTelemetry.publishCpuDetail(state,null);
        systemTelemetry.errorText = "MONITOR: acquisition timed out";
        systemTelemetry.recordHistoryOutcome(null, "timeout");
        systemTelemetry.accountMonitorOutcome(state,"expired",Date.now());
        reportMonitorOutcome();
        if(state.explicitTicket)explicitReadbackSettled(state.explicitTicket,false);
        if (monitorProcess.running) monitorProcess.running = false;
    }

    // One-shot deadline only; no additional polling.
    Timer {
        id: monitorDeadline
        interval: 15000
        repeat: false
        running: systemTelemetry.loading
        onTriggered: systemTelemetry.expireMonitor()
    }

    Process {
        id: monitorProcess
        onExited: function(code, status) {
            systemTelemetry.acceptMonitorEvent("exit", code, status);
        }
        stdout: StdioCollector {
            onStreamFinished: {
                systemTelemetry.traceSubprocessLag("stdout:begin", this.text.length);
                systemTelemetry.acceptMonitorEvent("stdout", text, 0);
                systemTelemetry.traceSubprocessLag("stdout:end", 0);
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                systemTelemetry.traceSubprocessLag("stderr:begin", this.text.length);
                systemTelemetry.acceptMonitorEvent("stderr", text, 0);
                systemTelemetry.traceSubprocessLag("stderr:end", 0);
            }
        }
    }
}
