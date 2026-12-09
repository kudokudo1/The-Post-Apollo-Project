import QtQuick
import "../system/MiniHistoryBank.js" as MiniBank

QtObject {
    id: taskGraphController

    required property var presentationState
    required property var telemetry
    required property var hunterPresentation
    property var taskRows: []
    property var sharedMiniController: null
    property bool extraDetailHistoryEnabled: false

    // The owner chooses one representation; the recipient delegates.
    property bool circularMiniEnabled: sharedMiniController
        ? sharedMiniController.circularMiniEnabled : false
    property var miniHistoryBank: null
    onCircularMiniEnabledChanged: {
        if (sharedMiniController || !presentationState) return;
        miniHistoryBank = null;
        presentationState.taskMiniCpuHistories = ({});
        presentationState.taskMiniHunterMetricHistories = ({});
        presentationState.taskMiniCpuIdentityHistories = ({});
    }

    function normalizedMiniSample(row, census) {
        const cpu = row.cpuInstant !== undefined ? row.cpuInstant : row.cpu;
        const rss = (census || row.rssObserved === true) && typeof row.rss === "number"
            && Number.isFinite(row.rss) && row.rss >= 0 ? row.rss / 1024 : null;
        const io = row.ioRateObserved === true && typeof row.ioRate === "number"
            && Number.isFinite(row.ioRate) && row.ioRate >= 0
            ? row.ioRate / (1024 * 1024) : null;
        const seconds = row.ageSeconds !== undefined ? row.ageSeconds
            : (typeof row.elapsed === "string" && /^(?:\d+-)?\d+(?::\d+){0,2}$/.test(row.elapsed)
                ? hunterPresentation.elapsedSeconds(row.elapsed) : null);
        const age = typeof seconds === "number" && Number.isFinite(seconds)
            && seconds >= 0 ? seconds / 60 : null;
        const memPercent = row.mem;
        const combined = typeof cpu === "number" && Number.isFinite(cpu)
            && cpu >= 0 && typeof memPercent === "number"
            && Number.isFinite(memPercent) && memPercent >= 0
            && (census || row.memObserved === true)
            && rss !== null && io !== null
            ? cpu + memPercent * 0.35 + Math.log(1 + io) * 3 : null;
        // Actual source provenance, not capped/parse-clock measurements.
        function observation(prefix,value,quality,windowMs) {
            if (typeof value !== "number" || !Number.isFinite(value) || value < 0)
                return null;
            let start = row[prefix+"ReadStartUs"], end = row[prefix+"ReadEndUs"];
            let clock = "monotonic";
            if (start === undefined && end === undefined) {
                start = row[prefix+"ReadStartBootCs"];
                end = row[prefix+"ReadEndBootCs"];
                if (!Number.isSafeInteger(start) || !Number.isSafeInteger(end)) return null;
                start *= 10000; end *= 10000; clock = "boot";
            }
            if (!Number.isSafeInteger(start) || !Number.isSafeInteger(end)
                    || start < 0 || end < start) return null;
            return {value:value,startUs:start,endUs:end,clock:clock,quality:quality,windowMs:windowMs};
        }
        const observations = {
            "cpu.process.core": row.cpuCoreQuality === "derived"
                ? observation("cpu",row.cpuCorePercent,"derived",row.cpuRateWindowMs) : null,
            "memory.process.rss": !census && row.rssObserved === true && Number.isSafeInteger(row.rss*1024)
                ? observation("rss",row.rss*1024,"observed",null) : null,
            "io.process.storage.total": row.ioStorageRateQuality === "derived"
                ? observation("io",row.ioStorageRateBytesPerSecond,"derived",row.ioStorageRateWindowMs) : null
        };
        return {pid: row.pid, startTicks: row.startTicks, observations:observations,
            values: {cpu: cpu, mem: rss, io: io, age: age, combined: combined}};
    }

    function appendCircularMiniBatch(liveRows, rows, selectedRows, sequence, census) {
        if (!circularMiniEnabled || sharedMiniController) return false;
        if (!miniHistoryBank)
            miniHistoryBank = MiniBank.create(presentationState.taskMiniHistoryLimit);
        return MiniBank.appendBatch(miniHistoryBank, liveRows, rows,
            selectedRows, sequence, row => normalizedMiniSample(row, census));
    }

    // Explicit request only. Do not bind to a history revision or frame.
    // The CPU++ recipient delegates to the shared owner, never counts twice.
    function miniHistoryResourceUsage() {
        if (sharedMiniController)
            return sharedMiniController.miniHistoryResourceUsage();
        if (!circularMiniEnabled)
            return {ownerId:"kill-store", resourceId:"mini-history-bank",
                    status:"legacy-unaccounted", usage:null};
        if (!miniHistoryBank)
            return {ownerId:"kill-store", resourceId:"mini-history-bank",
                    status:"not-initialized", usage:null};
        return {ownerId:"kill-store", resourceId:"mini-history-bank",
                status:"observed", usage:MiniBank.resourceUsage(miniHistoryBank)};
    }

    function circularProcessHistory(entry, metric) {
        if (sharedMiniController)
            return sharedMiniController.circularProcessHistory(entry, metric);
        const revision = presentationState.taskMiniHistoryRevision;
        return circularMiniEnabled && miniHistoryBank
            ? MiniBank.readProcess(miniHistoryBank, entry, metric) : [];
    }

    // Demand-only reader, delegated to the single owner.
    function circularObservationHistory(entry, metric) {
        if (sharedMiniController)
            return sharedMiniController.circularObservationHistory(entry, metric);
        const revision = presentationState.taskMiniHistoryRevision;
        return circularMiniEnabled && miniHistoryBank
            ? MiniBank.readObservations(miniHistoryBank,entry,metric) : [];
    }

    function circularCpuStats(entry) {
        if (sharedMiniController)
            return sharedMiniController.circularCpuStats(entry);
        const revision = presentationState.taskMiniHistoryRevision;
        return circularMiniEnabled && miniHistoryBank
            ? MiniBank.cpuStats(miniHistoryBank, entry) : null;
    }

    function circularFavoriteHistory(identity) {
        if (sharedMiniController)
            return sharedMiniController.circularFavoriteHistory(identity);
        const revision = presentationState.taskMiniHistoryRevision;
        return circularMiniEnabled && miniHistoryBank
            ? MiniBank.readFavorite(miniHistoryBank, identity) : [];
    }
    // Standalone consumers retain eager behavior. KillStore supplies
    // presentation demand; hidden explicit reads use the current rows.
    property bool miniLookupDemand: true
    readonly property var miniTaskLookup: sharedMiniController
        ? sharedMiniController.miniTaskLookup
        : miniLookupDemand ? buildMiniTaskLookup(taskRows) : null

    signal prepareCpuMemAppend()
    signal prepareCombiAppend()
    signal repaintCpuMem(bool forceReset)
    signal repaintCpu(bool forceReset)
    signal repaintAll(bool forceReset)
    signal retryRequested()

    function seedHunterDetailHistories(entry) {
        const pid = Number(entry && entry.pid || 0);
        const histories = presentationState.taskMiniHunterMetricHistories;

        function seed(metric) {
            if (pid <= 0)
                return [];

            const values = circularMiniEnabled
                ? circularProcessHistory(entry, metric)
                : histories[metric + ":pid:" + String(pid)];
            return Array.isArray(values)
                   ? values.slice(-presentationState.taskHistoryLimit)
                   : [];
        }

        presentationState.taskHunterDetailHistories = {
            cpu: seed("cpu"),
            mem: seed("mem"),
            io: seed("io"),
            age: seed("age"),
            combined: seed("combined")
        };
        presentationState.taskHunterDetailHistoryRevision += 1;
    }

    function appendSelectedTaskHunterHistories(
        entry,
        cpuPercent,
        rssKiB,
        memPercent,
        ioRateBytes,
        ageSeconds
    ) {
        if (!entry)
            return;

        const pid = Number(entry.pid || 0);
        if (pid <= 1)
            return;

        const ioBytesPerSecond = Math.max(
            0,
            Number(
                ioRateBytes !== undefined
                ? ioRateBytes
                : hunterPresentation.taskIoRate(entry)
            )
        );
        const ioMiB = ioBytesPerSecond / (1024.0 * 1024.0);
        const ageMinutes = Math.max(
            0,
            Number(
                ageSeconds !== undefined
                ? ageSeconds
                : hunterPresentation.elapsedSeconds(entry.elapsed)
            )
        ) / 60.0;
        const memoryMiB = Math.max(0, Number(rssKiB || 0)) / 1024.0;
        const combined =
            Math.max(0, Number(cpuPercent || 0))
            + Math.max(0, Number(memPercent || 0)) * 0.35
            + Math.log(1 + ioMiB) * 3.0;

        const previous = presentationState.taskHunterDetailHistories;
        const next = ({
            cpu: Array.isArray(previous.cpu) ? previous.cpu.slice() : [],
            mem: Array.isArray(previous.mem) ? previous.mem.slice() : [],
            io: Array.isArray(previous.io) ? previous.io.slice() : [],
            age: Array.isArray(previous.age) ? previous.age.slice() : [],
            combined: Array.isArray(previous.combined)
                      ? previous.combined.slice() : []
        });

        function append(metric, value) {
            next[metric].push(Math.max(0, Number(value || 0)));
            while (next[metric].length > presentationState.taskHistoryLimit)
                next[metric].shift();
        }

        append("cpu", cpuPercent);
        append("mem", memoryMiB);
        append("io", ioMiB);
        append("age", ageMinutes);
        append("combined", combined);

        prepareCombiAppend();
        presentationState.taskHunterDetailHistories = next;
        presentationState.taskHunterDetailHistoryRevision += 1;

        Qt.callLater(function() {
            taskGraphController.repaintCpu(false);
        });
    }

    function clearDetailHistory() {
        presentationState.taskHistoryPid = 0;
        presentationState.taskCpuHistory = [];
        presentationState.taskMemHistory = [];
        presentationState.taskExtraDetailHistories = ({rss: [], threads: [], io: [], age: [], swap: []});
        presentationState.taskHunterDetailHistories = ({
            cpu: [], mem: [], io: [], age: [], combined: []
        });
        presentationState.taskHunterDetailHistoryRevision += 1;
        telemetry.resetDetailProbe(0);
    }

    function resetForSelection(entry, preloadedCpu, forceReset) {
        if (!entry) {
            clearDetailHistory();
            return;
        }

        const pid = Number(entry.pid || 0);

        if (presentationState.taskHistoryPid === pid) {
            if (forceReset) {
                presentationState.taskMiniHistoryRevision += 1;
                presentationState.taskHunterDetailHistoryRevision += 1;
                Qt.callLater(function() {
                    taskGraphController.repaintCpuMem(true);
                });
            }
            return;
        }

        presentationState.taskHistoryPid = pid;
        presentationState.taskExtraDetailHistories = ({rss: [], threads: [], io: [], age: [], swap: []});

        const preload =
            Array.isArray(preloadedCpu) && preloadedCpu.length > 0
            ? preloadedCpu.slice(-presentationState.taskHistoryLimit)
            : [Math.max(0, Math.min(100, Number(entry.cpu || 0)))];

        presentationState.taskCpuHistory = preload;

        const memorySeed = Math.max(0, Number(entry.mem || 0));
        const mem = [];
        for (let i = 0; i < Math.max(1, preload.length); i++)
            mem.push(memorySeed);
        presentationState.taskMemHistory = mem;

        seedHunterDetailHistories(entry);
        telemetry.resetDetailProbe(pid);

        Qt.callLater(function() {
            taskGraphController.repaintAll(true);
        });
    }

    function appendTaskHistoryValues(cpuValue, memValue) {
        const cpu = presentationState.taskCpuHistory.slice();
        const mem = presentationState.taskMemHistory.slice();

        cpu.push(Math.max(0, Math.min(100, Number(cpuValue || 0))));
        mem.push(Math.max(0, Number(memValue || 0)));

        while (cpu.length > presentationState.taskHistoryLimit)
            cpu.shift();
        while (mem.length > presentationState.taskHistoryLimit)
            mem.shift();

        prepareCpuMemAppend();

        presentationState.taskCpuHistory = cpu;
        presentationState.taskMemHistory = mem;

        Qt.callLater(function() {
            taskGraphController.repaintCpuMem(false);
        });
    }

    function appendTaskHistory(entry) {
        if (!entry
                || Number(entry.pid || 0)
                   !== presentationState.taskHistoryPid)
            return;

        appendTaskHistoryValues(
            Number(entry.cpu || 0),
            Number(entry.mem || 0)
        );
    }

    function refreshDetailProbe(entry) {
        if (!entry
                || Number(entry.pid || 0) <= 1
                || telemetry.detailProbeLoading)
            return;

        telemetry.refreshDetailProbe({
            pid: Number(entry.pid || 0),
            startTicks: Number(entry.startTicks || 0),
            fallbackCpu:
                Math.max(0, Math.min(100, Number(entry.cpu || 0))),
            fallbackIoRate:
                Math.max(0, hunterPresentation.taskIoRate(entry)),
            fallbackAgeSeconds:
                Math.max(0, hunterPresentation.elapsedSeconds(entry.elapsed))
        });
    }

    // Missing observations break a series instead of inventing zeroes.
    function appendExtraDetailHistories(data) {
        const previous = presentationState.taskExtraDetailHistories;
        const next = ({});
        const values = {
            rss: data.rssObserved === true ? data.rssKiB / 1024 : null,
            threads: data.threadCount,
            swap: typeof data.swapKiB === "number" && Number.isSafeInteger(data.swapKiB) && data.swapKiB >= 0 ? data.swapKiB / 1024 : null,
            io: data.ioRateObserved === true ? data.ioRateBytes / (1024 * 1024) : null,
            age: data.ageObserved === true ? data.ageSeconds / 60 : null
        };
        for (const key of ["rss", "threads", "io", "age", "swap"]) {
            const value = values[key];
            if (typeof value !== "number" || !Number.isFinite(value) || value < 0
                    || (key === "threads" && (!Number.isSafeInteger(value) || value < 1))) {
                next[key] = [];
                continue;
            }
            next[key] = (Array.isArray(previous[key]) ? previous[key] : [])
                .slice(-(presentationState.taskHistoryLimit - 1));
            next[key].push(value);
        }
        presentationState.taskExtraDetailHistories = next;
    }

    function applyDetailProbe(sample, currentEntry) {
        const data = sample || ({});
        const pid = Number(data.pid || 0);

        if (pid !== presentationState.taskHistoryPid) {
            Qt.callLater(function() {
                taskGraphController.retryRequested();
            });
            return;
        }

        appendTaskHistoryValues(
            Number(data.cpuPercent || 0),
            Number(data.memPercent || 0)
        );

        if (extraDetailHistoryEnabled) appendExtraDetailHistories(data);

        appendSelectedTaskHunterHistories(
            currentEntry,
            Number(data.cpuPercent || 0),
            Number(data.rssKiB || 0),
            Number(data.memPercent || 0),
            Number(data.ioRateBytes || 0),
            Number(data.ageSeconds || 0)
        );
    }
    function sourceItem(entry) {
        if (entry && entry._favoriteRecord)
            return entry._sourceItem;
        return entry;
    }

    function identityFromFavoriteKey(key) {
        const raw = String(key || "");
        if (raw.indexOf("task|") !== 0)
            return "";
        try {
            return decodeURIComponent(raw.slice(5));
        } catch (error) {
            return "";
        }
    }

    function persistentIdentity(entry) {
        const source = sourceItem(entry) || entry;
        if (!source)
            return "";

        const comm = String(
            source.comm || source.name || source.label || ""
        ).trim();
        if (comm)
            return comm.toLowerCase();

        const args = String(source.args || "").trim();
        if (!args)
            return "";

        const first = args.split(/\s+/)[0] || "";
        const pieces = first.split("/");
        return String(pieces[pieces.length - 1] || first).toLowerCase();
    }

    function identityForEntry(entry) {
        if (!entry)
            return "";

        if (entry._favoriteRecord
                && String(entry._favoriteType || "") === "task") {
            const stored = identityFromFavoriteKey(entry._favoriteKey);
            if (stored)
                return String(stored).trim().toLowerCase();
        }

        return persistentIdentity(entry);
    }

    // One derived lookup per taskRows publication, shared by all graph readers.
    // The snapshot is replaced (not mutated) by applyTaskSnapshot. Keep first
    // PID match and first highest-CPU identity match, just like the old scans.
    function buildMiniTaskLookup(rows) {
        const byPid = Object.create(null);
        const byIdentity = Object.create(null);
        const sourceRows = Array.isArray(rows) ? rows : [];
        for (let i = 0; i < sourceRows.length; i++) {
            const candidate = sourceRows[i];
            const pid = Number(candidate && candidate.pid || 0);
            if (pid > 1 && byPid[String(pid)] === undefined)
                byPid[String(pid)] = candidate;
            const identity = persistentIdentity(candidate);
            if (!identity || pid <= 0)
                continue;
            const best = byIdentity[identity];
            if (!best || Number(candidate.cpu || 0) > Number(best.cpu || 0))
                byIdentity[identity] = candidate;
        }
        return { byPid: byPid, byIdentity: byIdentity };
    }

    // Hidden reads preserve exact first-PID and highest-CPU identity
    // semantics without retaining a second index or mutating QML bindings.
    function currentMiniTaskByPid(pid) {
        if (sharedMiniController) return sharedMiniController.currentMiniTaskByPid(pid);
        if (miniTaskLookup) return miniTaskLookup.byPid[String(pid)];
        if (!(pid > 1)) return undefined;
        for (const candidate of taskRows)
            if (Number(candidate && candidate.pid || 0) === pid) return candidate;
        return undefined;
    }

    function currentMiniTaskByIdentity(identity) {
        if (sharedMiniController) return sharedMiniController.currentMiniTaskByIdentity(identity);
        if (miniTaskLookup) return miniTaskLookup.byIdentity[identity];
        let best;
        for (const candidate of taskRows) {
            if (persistentIdentity(candidate) !== identity
                    || Number(candidate && candidate.pid || 0) <= 0) continue;
            if (!best || Number(candidate.cpu || 0) > Number(best.cpu || 0))
                best = candidate;
        }
        return best;
    }

    function liveTaskForMiniGraph(entry) {
        const source = sourceItem(entry) || entry;
        if (!source || !source._taskRecord)
            return null;

        const sourcePid = Number(source.pid || 0);
        if (sourcePid > 1) {
            const exact = currentMiniTaskByPid(sourcePid);
            if (exact !== undefined && (!circularMiniEnabled
                    || (Number(source.startTicks || 0) > 0
                        && Number(source.startTicks) === Number(exact.startTicks)
                        && (!entry._favoriteRecord
                            || persistentIdentity(exact) === identityForEntry(entry)))))
                return exact;
            if (!entry._favoriteRecord)
                return source;
        }

        const identity = identityForEntry(entry);
        if (identity) {
            const best = currentMiniTaskByIdentity(identity);
            if (best)
                return best;
        }

        return source;
    }

    // Hidden state is the owned history store. Update arrays and map keys in
    // place while the menu is closed, without emitting per-snapshot QML map
    // changes. On visible views, preserve the existing copy-on-write contract
    // so active graph readers never observe a previously returned array mutate.
    // Both paths record every sample and keep the same 48-sample cap.
    function updateMiniCpuHistories(rows) {
        const sourceRows = Array.isArray(rows) ? rows : [];
        const previous = presentationState.taskMiniCpuHistories;
        const previousIdentity = presentationState.taskMiniCpuIdentityHistories;
        const immutable = presentationState.taskMiniHistoryKeepImmutable !== false;
        const next = immutable ? ({}) : previous;
        const nextIdentity = immutable ? ({}) : previousIdentity;
        const identitySamples = ({});
        const livePids = immutable ? null : ({});

        for (let i = 0; i < sourceRows.length; i++) {
            const entry = sourceRows[i];
            const pid = Number(entry && entry.pid || 0);
            if (pid <= 0)
                continue;

            const cpu = Math.max(0, Math.min(100, Number(
                entry.cpuInstant !== undefined
                ? entry.cpuInstant : entry.cpu || 0
            )));
            const key = "pid:" + String(pid);
            const prior = previous[key];
            const history = Array.isArray(prior)
                            ? (immutable ? prior.slice() : prior) : [];
            history.push(cpu);
            while (history.length > presentationState.taskMiniHistoryLimit)
                history.shift();
            next[key] = history;
            if (!immutable)
                livePids[key] = true;

            const identity = persistentIdentity(entry);
            if (identity
                    && (identitySamples[identity] === undefined
                        || cpu > identitySamples[identity]))
                identitySamples[identity] = cpu;
        }

        for (const identity in identitySamples) {
            const key = "identity:" + identity;
            const prior = previousIdentity[key];
            const history = Array.isArray(prior)
                            ? (immutable ? prior.slice() : prior) : [];
            history.push(identitySamples[identity]);
            while (history.length > presentationState.taskMiniHistoryLimit)
                history.shift();
            nextIdentity[key] = history;
        }

        if (immutable) {
            presentationState.taskMiniCpuHistories = next;
            presentationState.taskMiniCpuIdentityHistories = nextIdentity;
        } else {
            // Reproduce the old next-map semantics without allocating a new
            // public object or leaving dead PIDs/identities behind.
            for (const key of Object.keys(previous)) {
                if (!livePids[key])
                    delete previous[key];
            }
            for (const key of Object.keys(previousIdentity)) {
                if (identitySamples[key.slice(9)] === undefined)
                    delete previousIdentity[key];
            }
        }
    }

    function updateMiniHunterMetricHistories(rows) {
        const sourceRows = Array.isArray(rows) ? rows : [];
        const previous = presentationState.taskMiniHunterMetricHistories;
        const immutable = presentationState.taskMiniHistoryKeepImmutable !== false;
        const next = immutable ? ({}) : previous;
        const selectedPid = Number(presentationState.taskHistoryPid || 0);
        const livePids = immutable ? null : ({});

        if (immutable) {
            // Preserve non-process extensions and the selected PID even when
            // its process has exited. Other PIDs are rebuilt from live rows.
            for (const key of Object.keys(previous)) {
                const at = key.indexOf(":pid:");
                const isProcessKey =
                    at >= 0 && key.indexOf(":pid:", at + 5) === -1;
                if (!isProcessKey
                        || Number(key.slice(at + 5) || 0) === selectedPid)
                    next[key] = previous[key];
            }
        }

        function append(metric, pid, value) {
            const key = metric + ":pid:" + String(pid);
            const prior = previous[key];
            const history = Array.isArray(prior)
                            ? (immutable ? prior.slice() : prior) : [];
            history.push(Math.max(0, Number(value || 0)));
            while (history.length > presentationState.taskMiniHistoryLimit)
                history.shift();
            next[key] = history;
        }

        for (let i = 0; i < sourceRows.length; i++) {
            const entry = sourceRows[i];
            const pid = Number(entry && entry.pid || 0);
            if (pid <= 0)
                continue;
            if (!immutable)
                livePids[String(pid)] = true;

            const cpu = Math.max(0, Number(
                entry.cpuInstant !== undefined
                ? entry.cpuInstant : entry.cpu || 0
            ));
            const memMiB = Math.max(0, Number(entry.rss || 0)) / 1024.0;
            const ioMiB = Math.max(0, Number(entry.ioRate || 0))
                          / (1024.0 * 1024.0);
            const ageMinutes = Math.max(0,
                entry.ageSeconds !== undefined
                ? Number(entry.ageSeconds || 0)
                : hunterPresentation.elapsedSeconds(entry.elapsed)
            ) / 60.0;
            const combined = cpu
                + Math.max(0, Number(entry.mem || 0)) * 0.35
                + Math.log(1 + ioMiB) * 3.0;

            append("cpu", pid, cpu);
            append("mem", pid, memMiB);
            append("io", pid, ioMiB);
            append("age", pid, ageMinutes);
            append("combined", pid, combined);
        }

        if (immutable) {
            presentationState.taskMiniHunterMetricHistories = next;
        } else {
            for (const key of Object.keys(previous)) {
                const at = key.indexOf(":pid:");
                const isProcessKey =
                    at >= 0 && key.indexOf(":pid:", at + 5) === -1;
                if (isProcessKey
                        && Number(key.slice(at + 5) || 0) !== selectedPid
                        && !livePids[key.slice(at + 5)])
                    delete previous[key];
            }
        }
    }

    function miniCpuHistoryByIdentity(identity, liveEntry) {
        if (circularMiniEnabled) {
            // Exact processes never inherit persistent application aggregates.
            const values = liveEntry ? circularProcessHistory(liveEntry, "miniCpu")
                                     : circularFavoriteHistory(identity);
            return values.length === 1 ? [values[0], values[0]] : values;
        }
        const normalized = String(identity || "").trim().toLowerCase();
        const source = liveEntry || null;
        const pid = Number(source && source.pid || 0);

        if (pid > 0) {
            const pidHistory =
                presentationState.taskMiniCpuHistories[
                    "pid:" + String(pid)
                ];
            if (Array.isArray(pidHistory) && pidHistory.length >= 2)
                return pidHistory;
            if (Array.isArray(pidHistory) && pidHistory.length === 1)
                return [pidHistory[0], pidHistory[0]];
        }

        if (normalized) {
            const identityHistory =
                presentationState.taskMiniCpuIdentityHistories[
                    "identity:" + normalized
                ];
            if (Array.isArray(identityHistory)
                    && identityHistory.length >= 2)
                return identityHistory;
            if (Array.isArray(identityHistory)
                    && identityHistory.length === 1)
                return [identityHistory[0], identityHistory[0]];
        }

        const current = Math.max(
            0,
            Math.min(100, Number(source && source.cpu || 0))
        );
        return [current, current];
    }

    function miniHunterHistoryForMetric(entry, metric) {
        if (circularMiniEnabled)
            return circularProcessHistory(entry, String(metric || "combined"));
        const pid = Number(entry && entry.pid || 0);
        if (pid <= 0)
            return [];

        const key = String(metric || "combined");
        const values =
            presentationState.taskMiniHunterMetricHistories[
                key + ":pid:" + String(pid)
            ];
        return Array.isArray(values) ? values : [];
    }

    function miniCpuHistory(entry) {
        const source =
            liveTaskForMiniGraph(entry)
            || sourceItem(entry)
            || entry;
        if (!source || !source._taskRecord)
            return [];

        const identity = identityForEntry(entry);
        if (circularMiniEnabled && entry && entry._favoriteRecord) {
            // Only an explicitly wrapped task Favorite may use persistent
            // aggregate history. A retained old birth or a changed comm
            // cannot masquerade as the currently bound Favorite.
            const live = currentMiniTaskByPid(Number(source.pid || 0));
            const same = live && Number(source.startTicks || 0) > 0
                && Number(live.startTicks) === Number(source.startTicks)
                && persistentIdentity(live) === identity;
            const exact = same ? miniCpuHistoryByIdentity(identity, live) : [];
            return exact.length ? exact : miniCpuHistoryByIdentity(identity, null);
        }
        return miniCpuHistoryByIdentity(identity, source);
    }

    function miniHunterHistoryForEntry(entry) {
        let metric = "combined";

        if (hunterPresentation.metricMode
                === hunterPresentation.metricCpu)
            metric = "cpu";
        else if (hunterPresentation.metricMode
                 === hunterPresentation.metricMemory)
            metric = "mem";
        else if (hunterPresentation.metricMode
                 === hunterPresentation.metricIo)
            metric = "io";
        else if (hunterPresentation.metricMode
                 === hunterPresentation.metricAge)
            metric = "age";

        return miniHunterHistoryForMetric(entry, metric);
    }

}
