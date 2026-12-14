import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: processTelemetry
    // Ephemeral comparison identity, not a security credential or persistent ID.
    readonly property string accountingLifetime: Date.now().toString(36)+"-"+Math.random().toString(36).slice(2)


    // Optional diagnostic of QProcess completion-induced QML allocations.
    // No payload text, executable command, PID, or arguments are logged.
    readonly property bool processCompletionProbeEnabled:
        String(Quickshell.env("POST_APOLLO_SUBPROCESS_LAG_PROBE") || "").trim() === "1"
    property int processCompletionProbeSequence: 0

    function beginCompletionProbe(stage, characterCount) {
        if (!processCompletionProbeEnabled)
            return null;
        const count = Math.max(0, Number(characterCount || 0));
        const seq = ++processCompletionProbeSequence;
        const now = Date.now();
        const sampled = count >= 2048 || seq % 16 === 1;
        if (sampled)
            console.warn("SYNTAGMA_COMPLETION_PROBE // service=process-telemetry"
                         + " stage=" + stage + ":begin"
                         + " size=" + count + " seq=" + seq + " tsMs=" + now);
        return { startedAtMs: now, count: count, seq: seq, sampled: sampled };
    }

    function endCompletionProbe(stage, trace) {
        if (!trace)
            return;
        const now = Date.now();
        const elapsedMs = now - trace.startedAtMs;
        if (trace.sampled || elapsedMs >= 25)
            console.warn("SYNTAGMA_COMPLETION_PROBE // service=process-telemetry"
                         + " stage=" + stage + ":end"
                         + " size=" + trace.count + " seq=" + trace.seq
                         + " elapsedMs=" + elapsedMs + " tsMs=" + now);
    }


    // Subdivide the same snapshot stdout completion into synchronous stages.
    // Uses the existing completion sequence so stages correlate to one callback.
    // No text, process arguments, PID or command is logged.
    function beginSnapshotPhase(stage, completionTrace) {
        if (!completionTrace)
            return null;
        const now = Date.now();
        if (completionTrace.sampled)
            console.warn("SYNTAGMA_COMPLETION_PROBE // service=process-telemetry"
                         + " stage=snapshot:" + stage + ":begin"
                         + " size=" + completionTrace.count
                         + " seq=" + completionTrace.seq + " tsMs=" + now);
        return { startedAtMs: now, sampled: completionTrace.sampled,
                 count: completionTrace.count, seq: completionTrace.seq };
    }

    function endSnapshotPhase(stage, trace) {
        if (!trace)
            return;
        const now = Date.now();
        const elapsedMs = now - trace.startedAtMs;
        if (trace.sampled || elapsedMs >= 25)
            console.warn("SYNTAGMA_COMPLETION_PROBE // service=process-telemetry"
                         + " stage=snapshot:" + stage + ":end"
                         + " size=" + trace.count + " seq=" + trace.seq
                         + " elapsedMs=" + elapsedMs + " tsMs=" + now);
    }

    // Read-only process telemetry. Mutation (freeze/limit/terminate/restart)
    // deliberately remains outside this service.
    // Detail-only channels cannot launch all-process probes.
    property bool detailOnly: false
    property var rows: []
    property bool snapshotLoading: false
    // Lean census: owner-declared idle demand. Lean rows omit argv and carry
    // censusLean:true; argv-based safety checks must refuse them.
    property bool snapshotLean: false
    // Built once per variant; no per-tick script string rebuild.
    readonly property string fullCensusScript: snapshotCensusScript(false)
    readonly property string leanCensusScript: snapshotCensusScript(true)
    property string snapshotError: ""
    property int processCount: 0

    property bool miniProbeLoading: false
    // Standalone callers retain their existing admission by default.
    // KillStore explicitly supplies actual acquisition demand.
    property bool miniCollectionAllowed: true
    property double miniDemandEpoch: 0
    property double miniLaunchDemandEpoch: -1
    onMiniCollectionAllowedChanged: {
        miniDemandEpoch += 1;
        if (!miniCollectionAllowed) {
            miniCpuSamples = ({});
            miniIoSamples = ({});
        }
    }

    function miniDemandCurrent() {
        return miniCollectionAllowed && miniLaunchDemandEpoch === miniDemandEpoch;
    }

    // Tickets are issued at launch, not at stdout completion. The two
    // existing collectors share a sequence, and demand changes fence
    // old requests without changing the collection cadence.
    property string historyMode: "legacy"
    property double historyEpoch: 0
    property double historyRequestSequence: 0
    property var snapshotHistoryTicket: null
    property var miniHistoryTicket: null
    property int snapshotStreamsPending: 0
    property int miniStreamsPending: 0
    property var snapshotSettlement: null
    property var miniSettlement: null
    property string miniProbeError: ""
    onHistoryModeChanged: historyEpoch += 1

    // Keep the launch ticket in custody until both streams and exit agree.
    // No order of exit/stdout/stderr is assumed.
    // Fixed-size owner-local counters. No history, timer or new acquisition.
    property var acquisitionCounts: ({
        snapshot:{attempts:0,settled:0,successful:0,failed:0,expired:0,lastAttemptMs:null,intervalMs:null,durationMs:null,durationCount:0,durationTotalMs:0,durationMaxMs:null,clockRejects:0,completionMs:null,completionCount:0,completionTotalMs:0,completionMaxMs:null,completionClockRejects:0},
        mini:{attempts:0,settled:0,successful:0,failed:0,expired:0,lastAttemptMs:null,intervalMs:null,durationMs:null,durationCount:0,durationTotalMs:0,durationMaxMs:null,clockRejects:0,completionMs:null,completionCount:0,completionTotalMs:0,completionMaxMs:null,completionClockRejects:0},
        detail:{attempts:0,settled:0,successful:0,failed:0,expired:0,lastAttemptMs:null,intervalMs:null,durationMs:null,durationCount:0,durationTotalMs:0,durationMaxMs:null,clockRejects:0,completionMs:null,completionCount:0,completionTotalMs:0,completionMaxMs:null,completionClockRejects:0}
    })
    function accountAttempt(kind) {
        const c=acquisitionCounts[kind];
        const now=Date.now();
        c.intervalMs=c.lastAttemptMs!==null && now>c.lastAttemptMs ? now-c.lastAttemptMs : null;
        if(c.lastAttemptMs!==null && now<c.lastAttemptMs) c.clockRejects++;
        c.lastAttemptMs=now;
        c.attempts++;
    }
    function accountSettlement(kind, state) {
        const c=acquisitionCounts[kind];
        c.settled++;
        const now=Date.now();
        const duration=c.lastAttemptMs===null ? -1 : now-c.lastAttemptMs;
        c.durationMs=duration>=0 ? duration : null;
        if(duration>=0) {
            c.durationCount++;
            c.durationTotalMs+=duration;
            c.durationMaxMs=c.durationMaxMs===null ? duration : Math.max(c.durationMaxMs,duration);
        } else c.clockRejects++;
        if (state.expired) c.expired++;
        else if (acquisitionSucceeded(state)) c.successful++;
        else c.failed++;
    }
    // Fixed-size synchronous post-settlement handler timing, not CPU time.
    function accountCompletion(kind, startedMs) {
        const c=acquisitionCounts[kind];
        const elapsed=Date.now()-startedMs;
        c.completionMs=elapsed>=0 ? elapsed : null;
        if(elapsed<0) { c.completionClockRejects++; return; }
        c.completionCount++;
        c.completionTotalMs+=elapsed;
        c.completionMaxMs=c.completionMaxMs===null ? elapsed : Math.max(c.completionMaxMs,elapsed);
    }
    function acquisitionCountReport() {
        const out={};
        for (const kind of ["snapshot","mini","detail"]) {
            const c=acquisitionCounts[kind];
            out[kind]={attempts:c.attempts,settled:c.settled,
                successful:c.successful,failed:c.failed,expired:c.expired,
                timing:{intervalMs:c.intervalMs,durationMs:c.durationMs,durationCount:c.durationCount,
                    durationTotalMs:c.durationTotalMs,durationMaxMs:c.durationMaxMs,clockRejects:c.clockRejects},
                completionTiming:{lastMs:c.completionMs,count:c.completionCount,totalMs:c.completionTotalMs,
                    maxMs:c.completionMaxMs,clockRejects:c.completionClockRejects}};
        }
        return out;
    }

    function newAcquisitionSettlement() {
        return {stdoutDone:false, stderrDone:false, exited:false,
            stdout:"", stderr:"", code:-1, status:-1, finished:false, expired:false};
    }

    function recordAcquisitionEvent(state, event, value, status) {
        if (!state || state.finished) return false;
        if (event === "stdout" && !state.stdoutDone) {
            state.stdout = String(value || "");
            state.stdoutDone = true;
        } else if (event === "stderr" && !state.stderrDone) {
            state.stderr = String(value || "");
            state.stderrDone = true;
        } else if (event === "exit" && !state.exited) {
            state.code = value;
            state.status = status;
            state.exited = true;
        } else return false;
        if (!state.stdoutDone || !state.stderrDone || !state.exited) return false;
        state.finished = true;
        return true;
    }

    function markAcquisitionExpired(state) {
        if (!state || state.finished || state.expired) return false;
        state.expired = true;
        return true;
    }

    function acquisitionSucceeded(state) {
        return !!state && state.finished && !state.expired && state.code === 0
            && state.status === 0 && !state.stderr.trim();
    }

    function acceptSnapshotEvent(event, value, status) {
        const state = snapshotSettlement;
        const settled = recordAcquisitionEvent(state, event, value, status);
        if (!state) return;
        snapshotStreamsPending = Number(!state.stdoutDone) + Number(!state.stderrDone);
        if (!settled) return;
        accountSettlement("snapshot",state);
        const completionStartedMs=Date.now();
        try {
            if (!acquisitionSucceeded(state)) {
                snapshotError = state.expired ? "Process census timed out"
                    : state.stderr.trim() || "Process census failed";
                return;
            }
            finishSnapshotAcquisition(state.stdout, state.lean === true);
        } finally {
            snapshotLoading = false;
            snapshotSettlement = null;
            accountCompletion("snapshot",completionStartedMs);
        }
    }

    function acceptMiniEvent(event, value, status) {
        const state = miniSettlement;
        const settled = recordAcquisitionEvent(state, event, value, status);
        if (!state) return;
        miniStreamsPending = Number(!state.stdoutDone) + Number(!state.stderrDone);
        if (!settled) return;
        accountSettlement("mini",state);
        const completionStartedMs=Date.now();
        try {
            if (!acquisitionSucceeded(state)) {
                miniProbeError = state.expired ? "Mini acquisition timed out"
                    : state.stderr.trim() || "Mini acquisition failed";
                return;
            }
            if (!miniDemandCurrent()) return;
            if (historyMode.startsWith("ring:")
                    && !historyTicketCurrent(miniHistoryTicket, "mini")) return;
            let payload;
            try { payload = JSON.parse(state.stdout); }
            catch (error) { miniProbeError = "Mini acquisition invalid"; return; }
            if (!Array.isArray(payload)) {
                miniProbeError = "Mini acquisition invalid";
                return;
            }
            miniProbeError = "";
            const trace = beginCompletionProbe("mini-stdout", state.stdout.length);
            try { miniProbeReady(parseMiniProbe(payload)); }
            finally { endCompletionProbe("mini-stdout", trace); }
        } finally {
            miniProbeLoading = false;
            miniSettlement = null;
            accountCompletion("mini",completionStartedMs);
        }
    }

    // Expiry revokes publication before requesting termination of the
    // owned collector only. Never recycle a ticket until all events drain.
    function expireSnapshotAcquisition() {
        if (!markAcquisitionExpired(snapshotSettlement)) return false;
        snapshotError = "Process census timed out // draining";
        snapshotProcess.running = false;
        return true;
    }

    function expireMiniAcquisition() {
        if (!markAcquisitionExpired(miniSettlement)) return false;
        miniProbeError = "Mini acquisition timed out // draining";
        miniProbeProcess.running = false;
        return true;
    }

    Timer {
        interval: 15000
        repeat: false
        running: processTelemetry.snapshotLoading && !processTelemetry.detailOnly
        onTriggered: processTelemetry.expireSnapshotAcquisition()
    }

    Timer {
        interval: 10000
        repeat: false
        running: processTelemetry.miniProbeLoading && !processTelemetry.detailOnly
        onTriggered: processTelemetry.expireMiniAcquisition()
    }

    function issueHistoryTicket(kind) {
        historyRequestSequence += 1;
        return {kind: kind, epoch: historyEpoch, sequence: historyRequestSequence};
    }

    function historyTicketCurrent(ticket, kind) {
        return !!ticket && ticket.kind === kind && ticket.epoch === historyEpoch
            && Number.isSafeInteger(ticket.sequence) && ticket.sequence > 0
            && ticket.sequence <= historyRequestSequence;
    }

    property bool detailProbeLoading: false
    property var detailSettlement: null
    property int detailProbePid: 0
    property real detailProbeLastTicks: -1
    property real detailProbeLastIoBytes: -1
    property real detailProbeLastMs: 0
    property var detailSourceBaseline: null
    property int detailProbeGeneration: 0
    property int detailProbeActiveGeneration: 0
    property var detailProbeRequest: ({})

    // Raw counters used only to derive live rates between samples.
    property var snapshotCpuSamples: ({})
    property var snapshotIoSamples: ({})
    property var miniCpuSamples: ({})
    property var miniIoSamples: ({})

    // Explicit inspection only: count owned logical records and settled
    // stream strings, not Qt collector buffers or engine heap allocation.
    function telemetryResourceUsage() {
        function entries(map) {
            if (!map || typeof map !== "object" || Array.isArray(map)) return null;
            let count = 0;
            for (const key in map)
                if (Object.prototype.hasOwnProperty.call(map, key)) count++;
            return count;
        }
        function stream(state, running, loading) {
            const lifecycle = {running:running, loading:loading,
                stdoutDone:state ? state.stdoutDone : null,
                stderrDone:state ? state.stderrDone : null,
                exited:state ? state.exited : null,
                expired:state ? state.expired : null};
            if (!state) return {present:false, stdoutUnits:0, stderrUnits:0, lifecycle:lifecycle};
            return {present:true,
                stdoutUnits:typeof state.stdout === "string" ? state.stdout.length : null,
                stderrUnits:typeof state.stderr === "string" ? state.stderr.length : null,
                lifecycle:lifecycle};
        }
        return {
            rowCount:Array.isArray(rows) ? rows.length : null,
            snapshotCpuEntries:entries(snapshotCpuSamples),
            snapshotIoEntries:entries(snapshotIoSamples),
            miniCpuEntries:entries(miniCpuSamples),
            miniIoEntries:entries(miniIoSamples),
            detailBaselinePresent:detailSourceBaseline !== null,
            detailRequestFields:entries(detailProbeRequest),
            snapshot:stream(snapshotSettlement,snapshotProcess.running,snapshotLoading),
            mini:stream(miniSettlement,miniProbeProcess.running,miniProbeLoading),
            detail:stream(detailSettlement,detailProbeProcess.running,detailProbeLoading),
            executionEvidence:{historyTicketsIssued:historyRequestSequence,
                completionProbeEnabled:processCompletionProbeEnabled,
                completionCallbacksObserved:processCompletionProbeEnabled ? processCompletionProbeSequence : null},
            accountingLifetime:accountingLifetime,
            acquisitionCounts:acquisitionCountReport(),
            heapBytes:null, collectorBufferBytes:null
        };
    }

    signal snapshotReady(var rows)
    signal miniProbeReady(var rows)
    signal detailProbeReady(var sample)
    signal detailProbeRetryRequested()

    function refreshSnapshot() {
        if (detailOnly || snapshotLoading)
            return;

        // Do not reuse the ticket while a previous stdout/stderr callback
        // is still outstanding, even if another callback cleared loading.
        if (snapshotStreamsPending || snapshotProcess.running) return;
        snapshotHistoryTicket = issueHistoryTicket("snapshot");
        const lean = snapshotLean === true;
        snapshotSettlement = newAcquisitionSettlement();
        snapshotSettlement.lean = lean;
        snapshotStreamsPending = 2;
        snapshotLoading = true;
        snapshotError = "";

        accountAttempt("snapshot");
        snapshotProcess.exec([
            "/usr/bin/python3", "-c", lean ? leanCensusScript : fullCensusScript
        ]);
    }

    // P1.1: bounded one-shot reader, no login shell or per-PID subprocess.
    // Keep the existing wire format, boot-clock brackets and birth recheck.
    function snapshotCensusScript(lean) {
        const columns = "pid=,ppid=,user=,stat=,tty=,pcpu=,pmem=,rss=,vsz=,nlwp=,etime=,comm="
            + (lean === true ? "" : ",args=");
        return "import os, subprocess, sys\n"
             + "def proc_read(path):\n"
             + "    try:\n"
             + "        with open(path, 'rb') as f:\n"
             + "            return f.read()\n"
             + "    except OSError:\n"
             + "        return b''\n"
             + "def clock():\n"
             + "    parts = proc_read('/proc/uptime').split()\n"
             + "    return parts[0] if parts else b'-'\n"
             + "def stat_pair(raw):\n"
             + "    _, sep, tail = raw.rpartition(b') ')\n"
             + "    f = tail.split()\n"
             + "    if not sep or len(f) < 20 or not all(f[i].isdigit() for i in (11,12,19)) or int(f[19]) <= 0:\n"
             + "        return b'-', b'0'\n"
             + "    return str(int(f[11])+int(f[12])).encode('ascii'), f[19]\n"
             + "def io_pair(raw):\n"
             + "    found = {}\n"
             + "    for line in raw.split(b'\\n'):\n"
             + "        f = line.split()\n"
             + "        if f and f[0] in (b'read_bytes:', b'write_bytes:') and f[0] not in found:\n"
             + "            found[f[0]] = f[1] if len(f) > 1 and f[1].isdigit() else b'-'\n"
             + "    return found.get(b'read_bytes:', b'-'), found.get(b'write_bytes:', b'-')\n"
             + "def sample(pid, rest, clk):\n"
             + "    root = '/proc/' + pid.decode('ascii')\n"
             + "    cb = clock()\n"
             + "    ticks, birth = stat_pair(proc_read(root+'/stat'))\n"
             + "    ce = clock()\n"
             + "    ib = clock()\n"
             + "    rb, wb = io_pair(proc_read(root+'/io'))\n"
             + "    ie = clock()\n"
             + "    _, final_birth = stat_pair(proc_read(root+'/stat'))\n"
             + "    if birth == b'0' or final_birth != birth:\n"
             + "        ticks, birth, rb, wb = b'-', b'0', b'-', b'-'\n"
             + "    return b'@'+b':'.join((cb,ce,ib,ie))+b' '+b' '.join((clk,ticks,rb,wb,pid+b':'+birth,rest))\n"
             + "def census():\n"
             + "    try:\n"
             + "        clk = str(os.sysconf('SC_CLK_TCK')).encode('ascii')\n"
             + "    except (OSError, ValueError):\n"
             + "        clk = b'100'\n"
             + "    # One child for the existing ps metadata; all procfs reads are in-process.\n"
             + "    result = subprocess.run(['ps','-eo','" + columns + "','--sort=-pcpu'], stdout=subprocess.PIPE, env=dict(os.environ, LC_ALL='C'), check=True, timeout=5)\n"
             + "    out = sys.stdout.buffer\n"
             + "    # The census's own ps child is the only child of this process.\n"
             + "    me = str(os.getpid()).encode('ascii')\n"
             + "    for line in result.stdout.split(b'\\n'):\n"
             + "        f = line.strip().split(None, 1)\n"
             + "        if len(f) == 2 and f[0].isdigit() and f[1].split(None, 1)[0] != me:\n"
             + "            out.write(sample(f[0], f[1], clk)+b'\\n')\n"
             + "    out.write(b'__POST_APOLLO_CENSUS_COMPLETE__\\n')\n"
             + "if __name__ == '__main__':\n"
             + "    census()\n";
    }

    function snapshotOutputComplete(output) {
        // ps must finish successfully, even if its pipeline produces partial
        // rows on failure. The sentinel is only emitted by the producer.
        return String(output || "").trim().split("\n").pop()
            === "__POST_APOLLO_CENSUS_COMPLETE__";
    }

    function parseSnapshot(output, lean) {
        const lines = String(output || "").split("\n");
        const parsed = [];
        const nowMs = Date.now();
        // /proc/uptime is boot elapsed time including suspend, printed in
        // centiseconds. Never mix this clock with mini CLOCK_MONOTONIC.
        function clockPair(parts, offset) {
            if (!parts || !/^\d+\.\d{2}$/.test(parts[offset] || "")
                    || !/^\d+\.\d{2}$/.test(parts[offset+1] || "")) return null;
            const start = Math.round(Number(parts[offset])*100);
            const end = Math.round(Number(parts[offset+1])*100);
            return Number.isSafeInteger(start) && Number.isSafeInteger(end)
                && start >= 0 && end >= start ? {start:start,end:end} : null;
        }
        function windowMs(before,after) {
            if (!before || !after || after.start < before.end) return null;
            const cs = (after.start-before.start)+((after.end-after.start)-(before.end-before.start))/2;
            return cs >= 2 ? cs*10 : null;
        }
        const previousTickSamples = snapshotCpuSamples;
        const nextTickSamples = ({});
        const previousIoSamples = snapshotIoSamples;
        const nextIoSamples = ({});

        for (let i = 0; i < lines.length; i++) {
            const line = String(lines[i] || "").trim();

            if (!line)
                continue;

            const fields = line.split(/\s+/);
            const timed = fields[0].startsWith("@");
            const clockFields = timed ? fields.shift().slice(1).split(":") : null;
            const cpuClock = clockPair(clockFields,0);
            const ioClock = clockPair(clockFields,2);

            if (fields.length < 16)
                continue;

            const tickRate = Math.max(1, Number(fields[0] || 100));
            const observed = value => /^\d+$/.test(value)
                && Number.isSafeInteger(Number(value));
            const ticksObserved = observed(fields[1]);
            const countersObserved = observed(fields[2]) && observed(fields[3]);
            const cpuTicks = ticksObserved ? Number(fields[1]) : 0;
            const ioReadBytes = countersObserved ? Number(fields[2]) : 0;
            const ioWriteBytes = countersObserved ? Number(fields[3]) : 0;
            // Composite PID:birth keeps the existing ps field indexes and
            // appends no sensitive data. A legacy plain PID remains readable
            // but cannot authorize a Hub mutation without its birth token.
            const pidToken = String(fields[4] || "");
            const separator = pidToken.indexOf(":");
            const pid = Number(separator >= 0 ? pidToken.slice(0, separator)
                                             : pidToken);
            const startTicks = separator >= 0
                               ? Number(pidToken.slice(separator + 1)) : 0;

            if (!pid)
                continue;

            const args =
                fields.length > 16
                ? fields.slice(16).join(" ")
                : String(fields[15] || "");

            const comm = String(fields[15] || "").trim();
            const birthKnown = Number.isSafeInteger(startTicks) && startTicks > 0;
            const tickKey = "pid:" + String(pid) + ":" + String(startTicks);
            const previousTick = birthKnown ? previousTickSamples[tickKey] : null;
            const previousIo = birthKnown ? previousIoSamples[tickKey] : null;
            let cpuInstant = Math.max(0, Number(fields[9] || 0));
            let cpuRateWindowMs = null;
            let ioReadRate = 0;
            let ioWriteRate = 0;
            let ioRateObserved = false;

            if (ticksObserved && previousTick
                    && cpuTicks >= Number(previousTick.ticks || 0)
                    && nowMs > Number(previousTick.ms || 0)) {
                const elapsedSeconds = Math.max(
                    0.001,
                    (nowMs - Number(previousTick.ms || 0)) / 1000.0
                );
                const tickDelta = Math.max(
                    0,
                    cpuTicks - Number(previousTick.ticks || 0)
                );
                cpuInstant = ((tickDelta / tickRate) / elapsedSeconds) * 100.0;
                cpuRateWindowMs = nowMs - previousTick.ms;
            }

            // Preserve the uncapped candidate separately from the legacy
            // policy/display field until consumers migrate. Parse clock is
            // not the kernel observation clock; this remains an estimate.
            const rateValid = /^\d+$/.test(fields[0]) && Number.isSafeInteger(Number(fields[0]))
                && Number(fields[0]) > 0;
            const sourceCpuWindow = birthKnown && ticksObserved && rateValid && previousTick
                && previousTick.rate === tickRate && cpuTicks >= previousTick.ticks
                ? windowMs(previousTick.clock,cpuClock) : null;
            const sourceCpu = sourceCpuWindow !== null
                ? (cpuTicks-previousTick.ticks)/tickRate/(sourceCpuWindow/1000)*100 : null;
            const sourceIoWindow = birthKnown && countersObserved && previousIo
                && ioReadBytes >= previousIo.read && ioWriteBytes >= previousIo.write
                ? windowMs(previousIo.clock,ioClock) : null;
            const sourceIo = sourceIoWindow !== null
                ? ((ioReadBytes-previousIo.read)+(ioWriteBytes-previousIo.write))/(sourceIoWindow/1000) : null;
            const cpuOutOfOrder = cpuClock && previousTick && previousTick.clock
                && cpuClock.start < previousTick.clock.end;
            const ioOutOfOrder = ioClock && previousIo && previousIo.clock
                && ioClock.start < previousIo.clock.end;
            const legacyEstimate = !timed && (!previousTick || !previousTick.clock)
                && Number.isFinite(cpuInstant);
            const cpuCorePercent = timed ? sourceCpu : legacyEstimate ? cpuInstant : null;
            cpuInstant = Math.max(0, Math.min(100, cpuInstant));
            if (birthKnown && ticksObserved) nextTickSamples[tickKey] = {
                ticks: cpuTicks,
                ms: nowMs,
                rate: rateValid ? tickRate : null,
                // Rejected timing must not seed a later rate.
                clock: cpuOutOfOrder ? null : cpuClock
            };

            if (countersObserved && previousIo && nowMs > Number(previousIo.ms || 0)
                    && ioReadBytes >= previousIo.read && ioWriteBytes >= previousIo.write) {
                const ioElapsedSeconds = Math.max(
                    0.001,
                    (nowMs - Number(previousIo.ms || 0)) / 1000.0
                );
                ioReadRate = Math.max(
                    0,
                    (ioReadBytes - Number(previousIo.read || 0)) / ioElapsedSeconds
                );
                ioWriteRate = Math.max(
                    0,
                    (ioWriteBytes - Number(previousIo.write || 0)) / ioElapsedSeconds
                );
                ioRateObserved = Number.isFinite(ioReadRate + ioWriteRate);
            }

            if (birthKnown && countersObserved) nextIoSamples[tickKey] = {
                read: ioReadBytes,
                write: ioWriteBytes,
                ms: nowMs,
                clock: ioOutOfOrder ? null : ioClock
            };

            // The ps command used to collect the snapshot can appear in its own
            // output as a one-shot high-CPU task. It exits immediately and
            // cannot produce a meaningful continuous history, so hide it.
            if (comm === "ps"
                    && args.indexOf("pid=,ppid=,user=,stat=,tty=,pcpu=") !== -1)
                continue;

            parsed.push({
                _taskRecord: true,
                id: "task:" + String(pid),
                pid: pid,
                startTicks: Number.isSafeInteger(startTicks) && startTicks > 0
                            ? startTicks : 0,
                ppid: Number(fields[5] || 0),
                user: String(fields[6] || ""),
                state: String(fields[7] || ""),
                tty: String(fields[8] || "?"),
                cpu: Number(fields[9] || 0),
                cpuInstant: cpuInstant,
                cpuCorePercent: cpuCorePercent,
                cpuCoreQuality: timed ? (sourceCpu !== null ? "derived"
                    : !birthKnown || !ticksObserved || !rateValid || !cpuClock ? "unavailable" : "warming")
                    : cpuCorePercent === null ? "unavailable" : "estimated",
                cpuCoreBasis: timed ? (sourceCpu !== null ? "boot-clock-read-midpoint" : "no-fresh-rate")
                    : cpuRateWindowMs === null ? "lifetime-ps" : "parse-clock-delta",
                cpuRateWindowMs: timed ? sourceCpuWindow : cpuRateWindowMs,
                cpuReadStartBootCs: cpuClock ? cpuClock.start : null,
                cpuReadEndBootCs: cpuClock ? cpuClock.end : null,
                ioReadStartBootCs: ioClock && countersObserved ? ioClock.start : null,
                ioReadEndBootCs: ioClock && countersObserved ? ioClock.end : null,
                ioStorageRateBytesPerSecond: sourceIo,
                ioStorageRateWindowMs: sourceIoWindow,
                ioStorageRateQuality: sourceIo !== null ? "derived"
                    : !birthKnown || !countersObserved || !ioClock ? "unavailable" : "warming",
                cpuParsedAtMs: nowMs,
                cpuTicks: ticksObserved ? cpuTicks : null,
                cpuTickRate: /^\d+$/.test(fields[0]) && Number(fields[0]) > 0 ? tickRate : null,
                mem: Number(fields[10] || 0),
                rss: Number(fields[11] || 0),
                vsz: Number(fields[12] || 0),
                threads: Number(fields[13] || 0),
                elapsed: String(fields[14] || ""),
                comm: String(fields[15] || ""),
                args: args,
                ioReadRate: ioReadRate,
                ioWriteRate: ioWriteRate,
                ioRate: ioReadRate + ioWriteRate,
                ioRateObserved: ioRateObserved,
                name: String(fields[15] || "PROCESS"),
                label: String(fields[15] || "PROCESS"),
                // No argv was collected; args above is only comm.
                censusLean: lean === true
            });
        }

        // No usable census is not evidence that every process exited.
        if (parsed.length) {
            snapshotCpuSamples = nextTickSamples;
            snapshotIoSamples = nextIoSamples;
        }
        return parsed;
    }

    function miniProbeScript() {
        return "import json, os, sys, time\n"
             + "items=json.loads(sys.argv[1] if len(sys.argv)>1 else '[]')\n"
             + "clk=float(os.sysconf('SC_CLK_TCK'))\n"
             + "uptime=float(open('/proc/uptime','r',encoding='utf-8').read().split()[0])\n"
             + "mem_total=None\n"
             + "try:\n"
             + "    for line in open('/proc/meminfo','r',encoding='utf-8'):\n"
             + "        if line.startswith('MemTotal:'):\n"
             + "            mem_total=float(line.split()[1]); break\n"
             + "except Exception: pass\n"
             + "rows=[]\n"
             + "def elapsed_text(seconds):\n"
             + "    s=max(0,int(seconds)); d=s//86400; s%=86400; h=s//3600; s%=3600; m=s//60; sec=s%60\n"
             + "    clock=f'{h:02d}:{m:02d}:{sec:02d}'\n"
             + "    return (str(d)+'-'+clock) if d else clock\n"
             + "for item in items:\n"
             + "    try:\n"
             + "        pid=int(item.get('pid',0));\n"
             + "        if pid<=1: continue\n"
             + "        cpu_begin=time.monotonic_ns()//1000\n"
             + "        raw=open(f'/proc/{pid}/stat','r',encoding='utf-8').read().strip()\n"
             + "        cpu_end=time.monotonic_ns()//1000\n"
             + "        r=raw.rfind(')'); parts=raw[r+2:].split()\n"
             + "        ticks=float(parts[11])+float(parts[12]); start=int(parts[19])\n"
             + "        expected=item.get('startTicks')\n"
             + "        if type(expected) is not int or start<=0 or start!=expected: continue\n"
             + "        rss=None\n"
             + "        rss_begin=time.monotonic_ns()//1000\n"
             + "        try:\n"
             + "            for line in open(f'/proc/{pid}/status','r',encoding='utf-8'):\n"
             + "                if line.startswith('VmRSS:'): rss=float(line.split()[1]); break\n"
             + "        except Exception: pass\n"
             + "        rss_end=time.monotonic_ns()//1000\n"
             + "        rb=None; wb=None\n"
             + "        io_begin=time.monotonic_ns()//1000\n"
             + "        try:\n"
             + "            for line in open(f'/proc/{pid}/io','r',encoding='utf-8'):\n"
             + "                if line.startswith('read_bytes:'): rb=float(line.split()[1])\n"
             + "                elif line.startswith('write_bytes:'): wb=float(line.split()[1])\n"
             + "        except Exception: pass\n"
             + "        io_end=time.monotonic_ns()//1000\n"
             + "        age=max(0.0,uptime-start/clk)\n"
             + "        comm=str(item.get('comm') or '').strip()\n"
             + "        if not comm:\n"
             + "            try: comm=open(f'/proc/{pid}/comm','r',encoding='utf-8').read().strip()\n"
             + "            except Exception: comm='PROCESS'\n"
             + "        final=open(f'/proc/{pid}/stat','r',encoding='utf-8').read().strip()\n"
             + "        if int(final[final.rfind(')')+2:].split()[19])!=start: continue\n"
             + "        mem=(rss/mem_total)*100.0 if rss is not None and mem_total is not None and mem_total>0 else None\n"
             + "        rows.append({'pid':pid,'startTicks':start,'comm':comm,'ticks':ticks,'tickRate':clk,'read':rb,'write':wb,'rss':rss,'mem':mem,'ageSeconds':age,'elapsed':elapsed_text(age),'fallbackCpu':float(item.get('fallbackCpu',0) or 0),'cpuReadStartUs':cpu_begin,'cpuReadEndUs':cpu_end,'rssReadStartUs':rss_begin,'rssReadEndUs':rss_end,'ioReadStartUs':io_begin,'ioReadEndUs':io_end})\n"
             + "    except Exception:\n"
             + "        continue\n"
             + "print(json.dumps(rows,separators=(',',':')))\n";
    }

    function refreshMiniProbe(request) {
        if (detailOnly || !miniCollectionAllowed || miniProbeLoading)
            return;

        const items = Array.isArray(request) ? request : [];
        if (items.length === 0)
            return;

        if (miniStreamsPending || miniProbeProcess.running) return;
        miniHistoryTicket = issueHistoryTicket("mini");
        miniLaunchDemandEpoch = miniDemandEpoch;
        miniSettlement = newAcquisitionSettlement();
        miniProbeError = "";
        miniStreamsPending = 2;
        miniProbeLoading = true;
        accountAttempt("mini");
        miniProbeProcess.exec([
            "/usr/bin/python3",
            "-c",
            miniProbeScript(),
            JSON.stringify(items)
        ]);
    }

    function parseMiniProbe(output) {
        let payload = [];

        try {
            payload = Array.isArray(output) ? output : JSON.parse(String(output || "[]"));
        } catch (error) {
            return [];
        }

        if (!Array.isArray(payload))
            return [];

        const nowMs = Date.now();
        // CLOCK_MONOTONIC read brackets, not publication/parse timestamps.
        function bracket(sample, prefix) {
            const start = sample[prefix + "ReadStartUs"];
            const end = sample[prefix + "ReadEndUs"];
            if (start === undefined && end === undefined) return {kind:"absent"};
            if (!Number.isSafeInteger(start) || !Number.isSafeInteger(end)
                    || start < 0 || end < start) return {kind:"invalid"};
            return {kind:"monotonic", start:start, end:end};
        }
        function windowUs(before, after) {
            if (!before || before.kind !== "monotonic" || after.kind !== "monotonic"
                    || after.start < before.end) return null;
            const delta = (after.start - before.start) + ((after.end - after.start)
                - (before.end - before.start)) / 2;
            return Number.isFinite(delta) && delta > 0 ? delta : null;
        }
        const previousCpu = miniCpuSamples;
        const previousIo = miniIoSamples;
        const nextCpu = ({});
        const nextIo = ({});
        const parsed = [];

        for (let i = 0; i < payload.length; i++) {
            const sample = payload[i] || ({});
            const pid = Number(sample.pid || 0);

            const startTicks = sample.startTicks;
            if (!Number.isSafeInteger(pid) || pid <= 1
                    || !Number.isSafeInteger(startTicks) || startTicks <= 0)
                continue;

            // Counter deltas never cross a process birth, even if Linux
            // reuses its numeric PID between two acquisitions.
            const key = "pid:" + String(pid) + ":" + String(startTicks);
            const ticks = Math.max(0, Number(sample.ticks || 0));
            const tickRate = Math.max(1, Number(sample.tickRate || 100));
            const counterObserved = typeof sample.read === "number"
                && Number.isFinite(sample.read) && sample.read >= 0
                && typeof sample.write === "number"
                && Number.isFinite(sample.write) && sample.write >= 0;
            const readBytes = counterObserved ? sample.read : 0;
            const writeBytes = counterObserved ? sample.write : 0;
            const rssObserved = typeof sample.rss === "number"
                && Number.isFinite(sample.rss) && sample.rss >= 0;
            const memObserved = typeof sample.mem === "number"
                && Number.isFinite(sample.mem) && sample.mem >= 0;
            const oldCpu = previousCpu[key];
            const oldIo = previousIo[key];
            const cpuClock = bracket(sample, "cpu");
            const rssClock = bracket(sample, "rss");
            const ioClock = bracket(sample, "io");
            const ticksValid = Number.isSafeInteger(sample.ticks) && sample.ticks >= 0;
            const rateValid = Number.isFinite(sample.tickRate) && sample.tickRate > 0;
            let sourceCpu = null, sourceCpuWindow = null;
            let sourceIo = null, sourceIoWindow = null;
            if (ticksValid && rateValid && oldCpu && oldCpu.valid
                    && oldCpu.rate === sample.tickRate && ticks >= oldCpu.ticks) {
                sourceCpuWindow = windowUs(oldCpu.clock, cpuClock);
                if (sourceCpuWindow !== null) {
                    const v = (ticks - oldCpu.ticks) / sample.tickRate / (sourceCpuWindow / 1000000) * 100;
                    if (Number.isFinite(v)) sourceCpu = v;
                }
            }
            if (counterObserved && oldIo && readBytes >= oldIo.read && writeBytes >= oldIo.write) {
                sourceIoWindow = windowUs(oldIo.clock, ioClock);
                if (sourceIoWindow !== null) {
                    const v = ((readBytes - oldIo.read) + (writeBytes - oldIo.write))
                        / (sourceIoWindow / 1000000);
                    if (Number.isFinite(v)) sourceIo = v;
                }
            }
            let cpuInstant = Math.max(0, Number(sample.fallbackCpu || 0));
            let cpuRateWindowMs = null;
            let ioRate = 0;
            let ioRateObserved = false;

            if (oldCpu && nowMs > Number(oldCpu.ms || 0)
                    && ticks >= Number(oldCpu.ticks || 0)) {
                const dt = Math.max(
                    0.001,
                    (nowMs - Number(oldCpu.ms || 0)) / 1000.0
                );
                cpuInstant = Math.max(0,
                    (((ticks - Number(oldCpu.ticks || 0)) / tickRate) / dt) * 100.0);
                cpuRateWindowMs = nowMs - oldCpu.ms;
            }

            if (counterObserved && oldIo && nowMs > Number(oldIo.ms || 0)
                    && readBytes >= oldIo.read && writeBytes >= oldIo.write) {
                const dt = Math.max(
                    0.001,
                    (nowMs - Number(oldIo.ms || 0)) / 1000.0
                );
                ioRate = ((readBytes - oldIo.read) + (writeBytes - oldIo.write)) / dt;
                ioRateObserved = Number.isFinite(ioRate);
                if (!ioRateObserved) ioRate = 0;
            }

            const cpuOutOfOrder = oldCpu && oldCpu.clock.kind === "monotonic"
                && cpuClock.kind === "monotonic" && cpuClock.start < oldCpu.clock.end;
            const ioOutOfOrder = oldIo && oldIo.clock.kind === "monotonic"
                && ioClock.kind === "monotonic" && ioClock.start < oldIo.clock.end;
            nextCpu[key] = { ticks: ticks, ms: nowMs,
                clock: cpuOutOfOrder ? {kind:"invalid"} : cpuClock,
                valid: ticksValid && rateValid, rate: sample.tickRate };
            // A denied read breaks the rate baseline. A later successful
            // read must establish a fresh baseline instead of bridging a gap.
            if (counterObserved) nextIo[key] = {
                read: readBytes,
                write: writeBytes,
                ms: nowMs,
                clock: ioOutOfOrder ? {kind:"invalid"} : ioClock
            };

            // Keep old policy fields during migration; no mixed-clock rate.
            const parseEstimate = ticksValid && rateValid && oldCpu && oldCpu.valid
                && oldCpu.rate === sample.tickRate && cpuClock.kind === "absent"
                && oldCpu.clock.kind === "absent" && cpuRateWindowMs !== null
                && Number.isFinite(cpuInstant);
            const coreValue = sourceCpu !== null ? sourceCpu : parseEstimate ? cpuInstant : null;
            parsed.push({
                _taskRecord: true,
                id: "task:" + String(pid),
                pid: pid,
                startTicks: startTicks,
                comm: String(sample.comm || "PROCESS"),
                name: String(sample.comm || "PROCESS"),
                label: String(sample.comm || "PROCESS"),
                cpu: Math.min(100, cpuInstant),
                cpuInstant: Math.min(100, cpuInstant),
                cpuCorePercent: coreValue,
                cpuCoreQuality: coreValue !== null ? (sourceCpu !== null ? "derived" : "estimated")
                    : !ticksValid || !rateValid || cpuClock.kind === "invalid" ? "unavailable" : "warming",
                cpuCoreBasis: sourceCpu !== null ? "monotonic-read-midpoint"
                    : parseEstimate ? "parse-clock-delta" : "no-fresh-rate",
                cpuRateWindowMs: sourceCpu !== null ? sourceCpuWindow / 1000
                    : parseEstimate ? cpuRateWindowMs : null,
                cpuReadStartUs: cpuClock.kind === "monotonic" ? cpuClock.start : null,
                cpuReadEndUs: cpuClock.kind === "monotonic" ? cpuClock.end : null,
                rssReadStartUs: rssObserved && rssClock.kind === "monotonic" ? rssClock.start : null,
                rssReadEndUs: rssObserved && rssClock.kind === "monotonic" ? rssClock.end : null,
                ioReadStartUs: counterObserved && ioClock.kind === "monotonic" ? ioClock.start : null,
                ioReadEndUs: counterObserved && ioClock.kind === "monotonic" ? ioClock.end : null,
                ioStorageRateBytesPerSecond: sourceIo,
                ioStorageRateWindowMs: sourceIo !== null ? sourceIoWindow / 1000 : null,
                ioStorageRateQuality: sourceIo !== null ? "derived"
                    : !counterObserved || ioClock.kind === "invalid" ? "unavailable" : "warming",
                cpuParsedAtMs: nowMs,
                cpuTicks: Number.isSafeInteger(sample.ticks) && sample.ticks >= 0 ? sample.ticks : null,
                cpuTickRate: Number.isFinite(sample.tickRate) && sample.tickRate > 0 ? sample.tickRate : null,
                mem: memObserved ? sample.mem : 0,
                memObserved: memObserved,
                rss: rssObserved ? sample.rss : 0,
                rssObserved: rssObserved,
                ioRate: ioRate,
                ioRateObserved: ioRateObserved,
                elapsed: String(sample.elapsed || ""),
                ageSeconds: Math.max(0, Number(sample.ageSeconds || 0))
            });
        }

        miniCpuSamples = nextCpu;
        miniIoSamples = nextIo;
        return parsed;
    }

    function resetDetailProbe(pid) {
        detailProbeGeneration += 1;
        detailProbePid = Math.max(0, Number(pid || 0));
        detailProbeLastTicks = -1;
        detailProbeLastIoBytes = -1;
        detailProbeLastMs = 0;
        detailSourceBaseline = null;
        detailProbeRequest = ({});
    }

    function refreshDetailProbe(request) {
        const item = request || ({});
        const pid = Math.max(0, Number(item.pid || 0));

        if (!Number.isSafeInteger(pid) || pid <= 1 || detailProbeLoading || detailSettlement || detailProbeProcess.running)
            return;

        if (detailProbePid !== pid)
            resetDetailProbe(pid);

        detailProbeLoading = true;
        detailProbeActiveGeneration = detailProbeGeneration;
        detailProbeRequest = {
            pid: pid,
            startTicks: Number(item.startTicks || 0),
            fallbackCpu: Math.max(0, Number(item.fallbackCpu || 0)),
            fallbackIoRate: Math.max(0, Number(item.fallbackIoRate || 0)),
            fallbackAgeSeconds: Math.max(0, Number(item.fallbackAgeSeconds || 0))
        };

        detailSettlement = newAcquisitionSettlement();
        accountAttempt("detail");
        detailProbeProcess.exec([
            "/usr/bin/python3", "-c", detailProbeScript(), String(pid)
        ]);
    }

    function detailProbeScript() {
        return "import os, sys\ndef read(path):\n    try:\n        with open(path, 'rb') as f:\n            return f.read()\n    except OSError:\n        return b''\ndef clock():\n    parts = read('/proc/uptime').split()\n    return parts[0] if parts else b'-'\ndef stat(raw):\n    _, sep, tail = raw.rpartition(b') ')\n    f = tail.split()\n    if not sep or len(f) < 20:\n        return None\n    try:\n        ticks = int(f[11]) + int(f[12])\n        birth = int(f[19])\n        threads = int(f[17])\n        nice = int(f[16])\n        if ticks < 0 or birth <= 0 or threads <= 0:\n            return None\n        return tuple(str(x).encode('ascii') for x in (ticks, birth, threads, nice))\n    except ValueError:\n        return None\ndef values(raw):\n    result = {}\n    for line in raw.splitlines():\n        fields = line.split()\n        if len(fields) >= 2 and fields[0] not in result:\n            result[fields[0]] = fields[1]\n    return result\ndef number(v, fallback=b'-'):\n    return v if v.isdigit() else fallback\ndef main():\n    pid = int(sys.argv[1])\n    if pid <= 1:\n        return\n    root = '/proc/' + str(pid)\n    cb = clock()\n    first = stat(read(root + '/stat'))\n    ce = clock()\n    if first is None:\n        return\n    ticks, birth, threads, nice = first\n    rb = clock()\n    status = values(read(root + '/status'))\n    re = clock()\n    total = number(values(read('/proc/meminfo')).get(b'MemTotal:', b''), b'1')\n    clk = str(os.sysconf('SC_CLK_TCK')).encode('ascii')\n    cores = str(os.cpu_count() or 1).encode('ascii')\n    ib = clock()\n    io = values(read(root + '/io'))\n    ie = clock()\n    rd, wr = io.get(b'read_bytes:', b''), io.get(b'write_bytes:', b'')\n    totalio = str(int(rd)+int(wr)).encode('ascii') if rd.isdigit() and wr.isdigit() else b'-'\n    last = stat(read(root + '/stat'))\n    if last is None or last[1] != birth:\n        return\n    fields = [str(pid).encode('ascii'), ticks, number(status.get(b'VmRSS:', b'')), total, clk, cores, totalio, birth, clock(), threads, number(status.get(b'VmSwap:', b'')), nice, status.get(b'Cpus_allowed_list:', b'-'), cb, ce, rb, re, ib, ie]\n    sys.stdout.buffer.write(b' '.join(fields) + b'\\n')\nif __name__ == '__main__':\n    main()\n";
    }


    function parseDetailProbe(output) {
        if (detailProbeActiveGeneration !== detailProbeGeneration)
            return null;

        const fields = String(output || "").trim().split(/\s+/);

        if (fields.length < 9)
            return null;

        const pid = Number(fields[0] || 0);
        const ticks = Number(fields[1] || 0);
        const rssObserved = /^\d+$/.test(fields[2]) && Number.isSafeInteger(Number(fields[2]));
        const rssKiB = rssObserved ? Number(fields[2]) : 0;
        const swapKiB = /^\d+$/.test(fields[10] || "")
            && Number.isSafeInteger(Number(fields[10])) ? Number(fields[10]) : null;
        const totalKiB = Math.max(1, Number(fields[3] || 1));
        const tickRate = Math.max(1, Number(fields[4] || 100));
        const ioObserved = /^\d+$/.test(fields[6]) && Number.isSafeInteger(Number(fields[6]));
        const ioBytes = ioObserved ? Number(fields[6]) : 0;
        const startTicks = Math.max(0, Number(fields[7] || 0));
        const uptimeSeconds = Math.max(0, Number(fields[8]) || 0);
        const threadCount = /^[1-9]\d*$/.test(fields[9] || "")
            && Number.isSafeInteger(Number(fields[9])) ? Number(fields[9]) : null;
        const niceValue = /^-?\d+$/.test(fields[11] || "") && Number(fields[11])>=-20
            && Number(fields[11])<=19 ? Number(fields[11]) : null;
        const cpuMask = typeof fields[12] === "string" && fields[12].length<=4096
            && /^\d+(?:-\d+)?(?:,\d+(?:-\d+)?)*$/.test(fields[12]) ? fields[12] : "";
        const nowMs = Date.now();
        const request = detailProbeRequest || ({});

        if (pid <= 1 || pid !== Number(request.pid || 0)
                || !Number.isSafeInteger(startTicks) || startTicks <= 0
                || (Number(request.startTicks || 0)>0
                    && startTicks !== Number(request.startTicks)))
            return null;

        let cpuPercent = Math.max(
            0,
            Math.min(100, Number(request.fallbackCpu || 0))
        );

        if (detailProbePid === pid
                && detailProbeLastTicks >= 0
                && detailProbeLastMs > 0) {
            const elapsedSeconds = Math.max(
                0.001,
                (nowMs - detailProbeLastMs) / 1000.0
            );
            const tickDelta = Math.max(0, ticks - detailProbeLastTicks);
            cpuPercent = ((tickDelta / tickRate) / elapsedSeconds) * 100.0;
        }

        cpuPercent = Math.max(0, Math.min(100, cpuPercent));
        const memPercent = Math.max(0, (rssKiB / totalKiB) * 100.0);

        let ioRateBytes = Math.max(0, Number(request.fallbackIoRate || 0));
        const ioRateObserved = ioObserved && detailProbePid === pid
            && detailProbeLastIoBytes >= 0 && ioBytes >= detailProbeLastIoBytes
            && detailProbeLastMs > 0 && nowMs > detailProbeLastMs;

        if (ioObserved && detailProbePid === pid
                && detailProbeLastIoBytes >= 0
                && detailProbeLastMs > 0) {
            const ioElapsed =
                Math.max(0.001, (nowMs - detailProbeLastMs) / 1000.0);
            ioRateBytes =
                Math.max(0, ioBytes - detailProbeLastIoBytes) / ioElapsed;
        }

        const ageSeconds =
            startTicks > 0
            ? Math.max(0, uptimeSeconds - (startTicks / tickRate))
            : Math.max(0, Number(request.fallbackAgeSeconds || 0));

        let core = null, coreWindow = null, storageRate = null, storageWindow = null;
        let cpuClock = null, rssClock = null, ioClock = null;
        const timed = fields.length >= 19;
        const validTicks = /^\d+$/.test(fields[1]) && Number.isSafeInteger(ticks);
        const validRate = /^\d+$/.test(fields[4]) && Number.isSafeInteger(Number(fields[4]))
            && Number(fields[4]) > 0;
        if (timed) {
            function pair(offset) {
                if (!/^\d+\.\d{2}$/.test(fields[offset] || "")
                        || !/^\d+\.\d{2}$/.test(fields[offset+1] || "")) return null;
                const start = Math.round(Number(fields[offset])*100);
                const end = Math.round(Number(fields[offset+1])*100);
                return Number.isSafeInteger(start) && Number.isSafeInteger(end)
                    && start >= 0 && end >= start ? {start:start,end:end} : null;
            }
            function window(before,after) {
                if (!before || !after || after.start < before.end) return null;
                const cs = (after.start-before.start)+((after.end-after.start)-(before.end-before.start))/2;
                return cs >= 2 ? cs*10 : null;
            }
            cpuClock = pair(13); rssClock = pair(15); ioClock = pair(17);
            const old = detailSourceBaseline;
            if (old && old.pid === pid && old.birth === startTicks) {
                if (validTicks && validRate && old.ticks !== null && old.rate === tickRate && ticks >= old.ticks) {
                    coreWindow = window(old.cpu,cpuClock);
                    if (coreWindow !== null) core = (ticks-old.ticks)/tickRate/(coreWindow/1000)*100;
                }
                if (ioObserved && old.ioBytes !== null && ioBytes >= old.ioBytes) {
                    storageWindow = window(old.io,ioClock);
                    if (storageWindow !== null) storageRate = (ioBytes-old.ioBytes)/(storageWindow/1000);
                }
            }
            const same = old && old.pid === pid && old.birth === startTicks;
            const cpuOutOfOrder = same && old.cpu && cpuClock && cpuClock.start < old.cpu.end;
            const ioOutOfOrder = same && old.io && ioClock && ioClock.start < old.io.end;
            detailSourceBaseline = {pid:pid,birth:startTicks,ticks:validTicks ? ticks : null,
                rate:validRate ? tickRate : null,ioBytes:ioObserved ? ioBytes : null,
                cpu:cpuOutOfOrder ? null : cpuClock,io:ioOutOfOrder ? null : ioClock};
        } else if (typeof detailSourceBaseline !== "undefined") {
            detailSourceBaseline = null;
        }

        detailProbePid = pid;
        detailProbeLastTicks = ticks;
        detailProbeLastIoBytes = ioObserved ? ioBytes : -1;
        detailProbeLastMs = nowMs;

        return {
            pid: pid,
            startTicks: startTicks,
            cpuPercent: cpuPercent,
            cpuCorePercent: core,
            cpuCoreQuality: core !== null ? "derived"
                : !timed || !validTicks || !validRate || !cpuClock ? "unavailable" : "warming",
            cpuCoreBasis: core !== null ? "boot-clock-read-midpoint" : "no-fresh-rate",
            cpuRateWindowMs: coreWindow,
            cpuReadStartBootCs: cpuClock ? cpuClock.start : null,
            cpuReadEndBootCs: cpuClock ? cpuClock.end : null,
            rssReadStartBootCs: rssObserved && rssClock ? rssClock.start : null,
            rssReadEndBootCs: rssObserved && rssClock ? rssClock.end : null,
            ioReadStartBootCs: ioObserved && ioClock ? ioClock.start : null,
            ioReadEndBootCs: ioObserved && ioClock ? ioClock.end : null,
            ioStorageRateBytesPerSecond: storageRate,
            ioStorageRateWindowMs: storageWindow,
            ioStorageRateQuality: storageRate !== null ? "derived"
                : !timed || !ioObserved || !ioClock ? "unavailable" : "warming",
            cpuParsedAtMs: nowMs,
            memPercent: memPercent,
            rssKiB: rssKiB,
            rssObserved: rssObserved,
            swapKiB: swapKiB,
            threadCount: threadCount,
            niceValue: niceValue,
            cpuMask: cpuMask,
            ioRateBytes: ioRateBytes,
            ioRateObserved: ioRateObserved,
            ageSeconds: ageSeconds,
            ageObserved: /^\d+(\.\d+)?$/.test(fields[8])
                && uptimeSeconds >= startTicks / tickRate
        };
    }

    Process {
        id: detailProbeProcess
        onExited: function(code, status) {
            processTelemetry.acceptDetailEvent("exit", code, status);
        }
        stdout: StdioCollector {
            onStreamFinished: processTelemetry.acceptDetailEvent("stdout", text, 0)
        }
        stderr: StdioCollector {
            onStreamFinished: processTelemetry.acceptDetailEvent("stderr", text, 0)
        }
    }

    function acceptDetailEvent(event, value, status) {
        const state = detailSettlement;
        if (!recordAcquisitionEvent(state, event, value, status)) return;
        accountSettlement("detail",state);
        const completionStartedMs=Date.now();
        try {
            let sample = null;
            const trace = beginCompletionProbe("detail-stdout", state.stdout.length);
            try {
                if (acquisitionSucceeded(state))
                    sample = parseDetailProbe(state.stdout);
            } finally {
                detailProbeLoading = false;
                detailSettlement = null;
                endCompletionProbe("detail-stdout", trace);
            }
            if (sample) detailProbeReady(sample);
            else detailProbeRetryRequested();
        } finally {
            accountCompletion("detail",completionStartedMs);
        }
    }

    Timer {
        interval: 5000
        repeat: false
        running: processTelemetry.detailProbeLoading
        onTriggered: {
            if (processTelemetry.markAcquisitionExpired(processTelemetry.detailSettlement))
                detailProbeProcess.running = false;
        }
    }

    function finishSnapshotAcquisition(output, lean) {
        const completionTrace = beginCompletionProbe("snapshot-stdout", output.length);
        try {
            if (!snapshotOutputComplete(output)) {
                snapshotError = "Process census incomplete";
                return;
            }
            let parsed;
            const parseTrace = beginSnapshotPhase("parse", completionTrace);
            try { parsed = parseSnapshot(output, lean === true); }
            finally { endSnapshotPhase("parse", parseTrace); }
            if (!parsed.length) {
                snapshotError = "Process census unavailable";
                return;
            }
            const publishTrace = beginSnapshotPhase("publish", completionTrace);
            try { snapshotReady(parsed); }
            finally { endSnapshotPhase("publish", publishTrace); }
            const settleTrace = beginSnapshotPhase("settle", completionTrace);
            try {
                processCount = parsed.length;
                snapshotError = "";
            } finally { endSnapshotPhase("settle", settleTrace); }
        } finally { endCompletionProbe("snapshot-stdout", completionTrace); }
    }

    Process {
        id: snapshotProcess
        onExited: function(code, status) {
            processTelemetry.acceptSnapshotEvent("exit", code, status);
        }
        stdout: StdioCollector {
            onStreamFinished: processTelemetry.acceptSnapshotEvent("stdout", text, 0)
        }
        stderr: StdioCollector {
            onStreamFinished: processTelemetry.acceptSnapshotEvent("stderr", text, 0)
        }
    }

    Process {
        id: miniProbeProcess
        onExited: function(code, status) {
            processTelemetry.acceptMiniEvent("exit", code, status);
        }
        stdout: StdioCollector {
            onStreamFinished: processTelemetry.acceptMiniEvent("stdout", text, 0)
        }
        stderr: StdioCollector {
            onStreamFinished: processTelemetry.acceptMiniEvent("stderr", text, 0)
        }
    }

}
