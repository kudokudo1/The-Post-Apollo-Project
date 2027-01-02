import QtQuick
import Quickshell
import Quickshell.Io
import qs.components

Scope {
    id: githubService

    readonly property bool subprocessLagProbeEnabled:
        String(Quickshell.env("POST_APOLLO_SUBPROCESS_LAG_PROBE") || "").trim() === "1"

    // Opt-in only; static stage IDs and counts, never subprocess output.
    function traceSubprocessLag(stage, size) {
        if (!subprocessLagProbeEnabled)
            return;
        console.warn("SYNTAGMA_SUBPROCESS_PROBE // service=github-service"
                     + " stage=" + stage + " size=" + Number(size || 0)
                     + " tsMs=" + Date.now());
    }

    property string originUrl: ""

    readonly property string repoSlug: {
        const raw = String(originUrl || "").trim();

        if (!raw || raw === "NOT CONNECTED" || raw === "NO ORIGIN")
            return "";

        let value = raw;

        if (value.indexOf("git@github.com:") === 0)
            value = value.slice("git@github.com:".length);
        else if (value.indexOf("ssh://git@github.com/") === 0)
            value = value.slice("ssh://git@github.com/".length);
        else if (value.indexOf("https://github.com/") === 0)
            value = value.slice("https://github.com/".length);
        else if (value.indexOf("http://github.com/") === 0)
            value = value.slice("http://github.com/".length);
        else
            return "";

        if (value.endsWith(".git"))
            value = value.slice(0, -4);

        return value;
    }

    property bool available: false
    property bool refreshing: false
    property bool workflowRetiring: false
    readonly property bool refreshAvailable: !refreshing && !workflowRetiring && !workflowsProcess.running && !runsProcess.running
    readonly property alias refreshLifecycle: refreshLife
    property string refreshScope: ""
    RepeatOperationLifecycle { id: refreshLife }
    property bool workflowDone: false
    property bool runsDone: false

    property bool workflowExitSeen: false
    property bool workflowStdoutSeen: false
    property bool workflowStderrSeen: false
    property int workflowExitCode: -1
    property string workflowStdoutText: ""
    property string workflowStderrText: ""

    property bool runsExitSeen: false
    property bool runsStdoutSeen: false
    property bool runsStderrSeen: false
    property int runsExitCode: -1
    property string runsStdoutText: ""
    property string runsStderrText: ""

    property int workflowCount: 0
    property int runCount: 0
    property var workflows: []
    property var runs: []
    property string latestWorkflow: "NOT REQUESTED"
    property string latestRunStatus: "NOT REQUESTED"
    property string latestRunConclusion: ""
    property string latestRunBranch: ""

    // Exact-SHA evidence query state. This is separate from the normal
    // recent-runs surface so evidence collection never changes GitW's view.
    property bool evidenceRunsBusy: false
    property string evidenceRunsSha: ""
    property var evidenceRuns: []
    property string evidenceRunsError: ""
    property bool evidenceRunsExitSeen: false
    property bool evidenceRunsStdoutSeen: false
    property bool evidenceRunsStderrSeen: false
    property int evidenceRunsExitCode: -1
    property string evidenceRunsStdoutText: ""
    property string evidenceRunsStderrText: ""

    signal evidenceRunsReady(string sha, var runs, string error)

    property bool inspectorBusy: false
    property bool inspectorRetiring: false
    readonly property bool inspectorAvailable: !inspectorBusy && !inspectorRetiring && !inspectorProcess.running && !inspectorLogsProcess.running
    readonly property alias inspectorLifecycle: inspectorLife
    property string inspectorScope: ""
    RepeatOperationLifecycle { id: inspectorLife }
    property string inspectorRunId: ""
    property var inspectedRun: ({})
    property var inspectorJobs: []
    property string inspectorLogText: ""
    property string inspectorError: ""

    property bool inspectorMetaExitSeen: false
    property bool inspectorMetaStdoutSeen: false
    property bool inspectorMetaStderrSeen: false
    property int inspectorMetaExitCode: -1
    property string inspectorMetaStdoutText: ""
    property string inspectorMetaStderrText: ""

    property bool inspectorLogsExitSeen: false
    property bool inspectorLogsStdoutSeen: false
    property bool inspectorLogsStderrSeen: false
    property int inspectorLogsExitCode: -1
    property string inspectorLogsStdoutText: ""
    property string inspectorLogsStderrText: ""

    property bool factoryBusy: false
    property string factoryMode: ""
    property bool factoryExitSeen: false
    property bool factoryStdoutSeen: false
    property bool factoryStderrSeen: false
    property int factoryExitCode: -1
    property string factoryStdoutText: ""
    property string factoryStderrText: ""
    property string factoryYaml: ""
    property string factoryPath: ""
    property string factoryValidationStatus: "NOT PREVIEWED"
    property string factoryValidationValidator: ""
    property string factoryValidationMessage: ""
    property string factoryInstallBranch: ""
    property string factoryPullRequest: ""
    property string factoryInstallCommit: ""
    property string factoryLastTemplate: ""
    property string factoryLastTrigger: ""
    property string factoryLastSlug: ""
    property string factoryLastScriptPath: ""

    property bool actionBusy: false
    property string actionKind: ""
    property string actionTarget: ""
    property string actionResult: "READY"

    property var batchStepResults: []
    property string batchRepository: ""
    property string batchRef: ""
    readonly property int batchStepSuccessCount:
        batchStepResults.filter(function(row) {
            return String((row || {}).state || "") === "OK";
        }).length
    readonly property int batchStepFailureCount:
        batchStepResults.filter(function(row) {
            return String((row || {}).state || "") === "FAILED";
        }).length
    readonly property int batchStepSkippedCount:
        batchStepResults.filter(function(row) {
            return String((row || {}).state || "") === "SKIPPED";
        }).length
    property bool actionExitSeen: false
    property bool actionStdoutSeen: false
    property bool actionStderrSeen: false
    property int actionExitCode: -1
    property string actionStdoutText: ""
    property string actionStderrText: ""

    property string pxRuntimeState: "UNKNOWN"
    property string pxRuntimeInstalledHash: ""
    property string pxRuntimeSourceHash: ""
    property string pxRuntimeSourceHead: ""
    property string pxRuntimeDetail: "PX RUNTIME NOT CHECKED"

    readonly property bool pxRuntimeStale:
        pxRuntimeState === "STALE"
    readonly property bool pxRuntimeMissing:
        pxRuntimeState === "MISSING"

    property string lastError: ""

    function parsePxRuntime(payload) {
        const raw = String(payload || "").trim();
        const lines = raw.split("\n");
        let row = null;

        for (let i = 0; i < lines.length; ++i) {
            const line = String(lines[i] || "");
            if (line.indexOf("PX\t") === 0) {
                row = line.split("\t");
                break;
            }
        }

        if (!row) {
            pxRuntimeState = "ERROR";
            pxRuntimeDetail =
                "PX RUNTIME CHECK RETURNED NO IDENTITY";
            return;
        }

        pxRuntimeState =
            String(row.length > 1 ? row[1] : "ERROR")
            .toUpperCase();
        pxRuntimeInstalledHash =
            String(row.length > 2 ? row[2] : "");
        pxRuntimeSourceHash =
            String(row.length > 3 ? row[3] : "");
        pxRuntimeSourceHead =
            String(row.length > 4 ? row[4] : "");

        if (pxRuntimeState === "CURRENT") {
            pxRuntimeDetail =
                "INSTALLED PX MATCHES RUNTIME SOURCE"
                + (
                    pxRuntimeSourceHead
                    ? " // " + pxRuntimeSourceHead.slice(0, 10)
                    : ""
                  );
        } else if (pxRuntimeState === "STALE") {
            pxRuntimeDetail =
                "INSTALLED PX DIFFERS FROM RUNTIME SOURCE"
                + (
                    pxRuntimeSourceHead
                    ? " // SOURCE " + pxRuntimeSourceHead.slice(0, 10)
                    : ""
                  );
        } else if (pxRuntimeState === "MISSING") {
            pxRuntimeDetail =
                "INSTALLED PX MISSING // ~/.local/bin/px";
        } else if (pxRuntimeState === "SOURCE_MISSING") {
            pxRuntimeDetail =
                "PX SOURCE COPY MISSING // CANNOT COMPARE INSTALL";
        } else {
            pxRuntimeDetail =
                "PX RUNTIME IDENTITY CHECK FAILED";
        }
    }

    function refreshPxRuntime() {
        if (pxRuntimeProcess.running)
            return false;

        pxRuntimeState = "CHECKING";
        pxRuntimeDetail = "CHECKING INSTALLED PX IDENTITY";

        pxRuntimeProcess.exec([
            "bash",
            "-lc",
            [
                'installed="$HOME/.local/bin/px"',
                'runtime="$HOME/.local/share/post-apollo-dev-runtime"',
                'source="$runtime/bin/px"',
                'if [ ! -f "$installed" ]; then',
                '  printf "PX\\tMISSING\\n"',
                '  exit 0',
                'fi',
                'installed_hash="$(sha256sum "$installed" 2>/dev/null | awk \'{print $1}\')"',
                'if [ -z "$installed_hash" ]; then',
                '  printf "PX\\tERROR\\n"',
                '  exit 0',
                'fi',
                'if [ ! -f "$source" ]; then',
                '  printf "PX\\tSOURCE_MISSING\\t%s\\n" "$installed_hash"',
                '  exit 0',
                'fi',
                'source_hash="$(sha256sum "$source" 2>/dev/null | awk \'{print $1}\')"',
                'head="$(git -C "$runtime" rev-parse HEAD 2>/dev/null || true)"',
                'if [ -z "$source_hash" ]; then',
                '  printf "PX\\tERROR\\t%s\\t\\t%s\\n" "$installed_hash" "$head"',
                '  exit 0',
                'fi',
                'state="STALE"',
                '[ "$installed_hash" = "$source_hash" ] && state="CURRENT"',
                'printf "PX\\t%s\\t%s\\t%s\\t%s\\n" "$state" "$installed_hash" "$source_hash" "$head"'
            ].join("\n")
        ]);

        return true;
    }

    function refresh() {
        // An in-flight refresh already owns the snapshot. Avoid launching
        // another installed-PX probe while it is still gathering data.
        if (!refreshAvailable)
            return;

        refreshPxRuntime();

        if (!repoSlug) {
            available = false;
            lastError = "ORIGIN IS NOT A GITHUB REPOSITORY";
            return;
        }

        refreshScope = repoSlug;
        refreshLife.begin(repoSlug);
        available = false;
        refreshing = true;
        workflowDone = false;
        runsDone = false;
        lastError = "";
        runCount = 0;

        workflowExitSeen = false;
        workflowStdoutSeen = false;
        workflowStderrSeen = false;
        workflowExitCode = -1;
        workflowStdoutText = "";
        workflowStderrText = "";

        runsExitSeen = false;
        runsStdoutSeen = false;
        runsStderrSeen = false;
        runsExitCode = -1;
        runsStdoutText = "";
        runsStderrText = "";

        // GitHub semantics belong to PX. This surface only supplies the
        // repository identity and consumes PX's stable JSON contract.
        workflowsProcess.exec([
            "bash",
            "-lc",
            'exec "$HOME/.local/bin/px" workflows "$1"',
            "px-workflows",
            repoSlug
        ]);

        runsProcess.exec([
            "bash",
            "-lc",
            'exec "$HOME/.local/bin/px" runs "$1" 8',
            "px-runs",
            repoSlug
        ]);

        watchdog.restart();
    }

    function recordError(prefix, message) {
        const clean = String(message || "").trim();

        if (!clean)
            return;

        if (!lastError)
            lastError = prefix + clean;
    }

    function parseWorkflows(payload) {
        const raw = String(payload || "").trim();

        if (!raw) {
            workflows = [];
            workflowCount = 0;
            latestWorkflow = "NO WORKFLOWS";
            return;
        }

        const rows = JSON.parse(raw);

        if (!Array.isArray(rows))
            throw new Error("WORKFLOW RESPONSE IS NOT AN ARRAY");

        workflows = rows;
        workflowCount = rows.length;
        latestWorkflow = rows.length > 0
            ? String(rows[0].name || rows[0].path || "UNKNOWN")
            : "NO WORKFLOWS";
    }

    function parseRuns(payload) {
        const raw = String(payload || "").trim();

        if (!raw) {
            runs = [];
            runCount = 0;
            latestRunStatus = "NO RUNS";
            latestRunConclusion = "";
            latestRunBranch = "";
            return;
        }

        const rows = JSON.parse(raw);

        if (!Array.isArray(rows))
            throw new Error("RUN RESPONSE IS NOT AN ARRAY");

        runs = rows;
        runCount = rows.length;

        if (rows.length > 0) {
            const run = rows[0];

            latestWorkflow = String(run.workflowName || latestWorkflow || "UNKNOWN");
            latestRunStatus = String(run.status || "UNKNOWN").toUpperCase();
            latestRunConclusion = String(run.conclusion || "").toUpperCase();
            latestRunBranch = String(run.headBranch || "");
        } else {
            latestRunStatus = "NO RUNS";
            latestRunConclusion = "";
            latestRunBranch = "";
        }
    }

    function requestEvidenceRuns(sha) {
        const cleanSha = String(sha || "").trim();

        if (!repoSlug) {
            evidenceRunsError = "ORIGIN IS NOT A GITHUB REPOSITORY";
            evidenceRunsReady(cleanSha, [], evidenceRunsError);
            return false;
        }

        if (!cleanSha) {
            evidenceRunsError = "COMMIT SHA REQUIRED";
            evidenceRunsReady("", [], evidenceRunsError);
            return false;
        }

        if (evidenceRunsBusy)
            return false;

        evidenceRunsBusy = true;
        evidenceRunsSha = cleanSha;
        evidenceRuns = [];
        evidenceRunsError = "";
        evidenceRunsExitSeen = false;
        evidenceRunsStdoutSeen = false;
        evidenceRunsStderrSeen = false;
        evidenceRunsExitCode = -1;
        evidenceRunsStdoutText = "";
        evidenceRunsStderrText = "";

        evidenceRunsProcess.exec([
            "bash",
            "-lc",
            'exec "$HOME/.local/bin/px" runs "$1" 100 "$2"',
            "px-evidence-runs",
            repoSlug,
            cleanSha
        ]);

        evidenceRunsWatchdog.restart();
        return true;
    }

    function maybeFinishEvidenceRuns() {
        if (!evidenceRunsBusy)
            return;

        if (!evidenceRunsExitSeen
                || !evidenceRunsStdoutSeen
                || !evidenceRunsStderrSeen) {
            return;
        }

        const requestSha = evidenceRunsSha;
        let rows = [];
        let error = "";

        if (evidenceRunsExitCode === 0) {
            try {
                const raw = String(evidenceRunsStdoutText || "").trim();
                rows = raw ? JSON.parse(raw) : [];

                if (!Array.isArray(rows))
                    throw new Error("EVIDENCE RUN RESPONSE IS NOT AN ARRAY");
            } catch (parseError) {
                error = "EVIDENCE RUN PARSE // " + String(parseError);
                rows = [];
            }
        } else {
            error = String(
                evidenceRunsStderrText
                || evidenceRunsStdoutText
                || "PX EVIDENCE RUN QUERY FAILED"
            ).trim();
        }

        evidenceRuns = rows;
        evidenceRunsError = error;
        evidenceRunsBusy = false;
        evidenceRunsWatchdog.stop();
        evidenceRunsReady(requestSha, rows, error);
    }

    function inspectRun(runId) {
        const cleanRunId = String(runId || "").trim();

        if (!repoSlug || !cleanRunId || !inspectorAvailable)
            return;

        inspectorScope = repoSlug + "|" + cleanRunId;
        inspectorLife.begin(inspectorScope);
        inspectorBusy = true;
        inspectorRunId = cleanRunId;
        inspectedRun = ({});
        inspectorJobs = [];
        inspectorLogText = "";
        inspectorError = "";

        inspectorMetaExitSeen = false;
        inspectorMetaStdoutSeen = false;
        inspectorMetaStderrSeen = false;
        inspectorMetaExitCode = -1;
        inspectorMetaStdoutText = "";
        inspectorMetaStderrText = "";

        inspectorLogsExitSeen = false;
        inspectorLogsStdoutSeen = false;
        inspectorLogsStderrSeen = false;
        inspectorLogsExitCode = -1;
        inspectorLogsStdoutText = "";
        inspectorLogsStderrText = "";

        inspectorProcess.exec([
            "bash",
            "-lc",
            'exec "$HOME/.local/bin/px" inspect "$1" "$2"',
            "px-inspect",
            repoSlug,
            cleanRunId
        ]);

        inspectorLogsProcess.exec([
            "bash",
            "-lc",
            'exec "$HOME/.local/bin/px" logs "$1" "$2"',
            "px-logs",
            repoSlug,
            cleanRunId
        ]);

        inspectorWatchdog.restart();
    }

    function parseInspectorMetadata(payload) {
        const raw = String(payload || "").trim();

        if (!raw)
            throw new Error("PX INSPECT RETURNED NO JSON");

        const data = JSON.parse(raw);
        if (!data || String(data.databaseId || "") !== inspectorRunId || !Array.isArray(data.jobs))
            throw new Error("RUN INSPECTOR RECEIPT MISMATCH");
        inspectedRun = data;
        inspectorJobs =
            data && Array.isArray(data.jobs)
            ? data.jobs
            : [];
    }

    function maybeFinishInspector() {
        const metaDone =
            inspectorMetaExitSeen
            && inspectorMetaStdoutSeen
            && inspectorMetaStderrSeen;

        const logsDone =
            inspectorLogsExitSeen
            && inspectorLogsStdoutSeen
            && inspectorLogsStderrSeen;

        if (!metaDone || !logsDone)
            return;
        if (inspectorRetiring) { inspectorRetiring=false; return; }
        if (!inspectorBusy) return;
        const exact = inspectorLife.ticket;
        if (!exact) return;
        if (exact.scope !== repoSlug + "|" + inspectorRunId) {
            inspectorLife.invalidate(exact);
            inspectorBusy=false;
            inspectorWatchdog.stop();
            return;
        }

        if (inspectorMetaExitCode === 0 && !String(inspectorMetaStderrText).trim()) {
            try {
                parseInspectorMetadata(inspectorMetaStdoutText);
            } catch (error) {
                inspectorError = "INSPECT PARSE // " + String(error);
            }
        } else {
            inspectorError =
                String(
                    inspectorMetaStderrText
                    || inspectorMetaStdoutText
                    || "PX INSPECT FAILED"
                ).trim();
        }

        if (inspectorLogsExitCode === 0 && !String(inspectorLogsStderrText).trim()) {
            inspectorLogText = String(inspectorLogsStdoutText || "");
        } else {
            const logError =
                String(
                    inspectorLogsStderrText
                    || inspectorLogsStdoutText
                    || "RUN LOGS UNAVAILABLE"
                ).trim();

            inspectorLogText =
                "LOGS UNAVAILABLE // "
                + logError;
        }

        inspectorLife.complete(exact, inspectorError || inspectorLogsExitCode !== 0
            || String(inspectorLogsStderrText).trim() ? "failure" : "success");
        inspectorBusy = false;
        inspectorWatchdog.stop();
    }

    function runWorkflow(workflowPath, ref) {
        runRemoteAction("run", workflowPath, ref);
    }

    function deleteWorkflow(workflowPath) {
        runRemoteAction("delete-workflow", workflowPath);
    }

    function runWorkflowBatch(workflowPaths, ref) {
        if (actionBusy || refreshing)
            return;

        if (!repoSlug) {
            actionResult = "ERROR // NO GITHUB REPOSITORY";
            return;
        }

        const targets = Array.isArray(workflowPaths)
            ? workflowPaths
                .map(function(path) { return String(path || "").trim(); })
                .filter(function(path) { return path.length > 0; })
            : [];

        if (targets.length === 0) {
            actionResult = "ERROR // QUEUE EMPTY";
            return;
        }

        actionBusy = true;
        actionKind = "batch";
        actionResult = "QUEUE // DISPATCHING " + String(targets.length);
        batchStepResults = [];
        batchRepository = repoSlug;
        batchRef = String(ref || "").trim();
        actionExitSeen = false;
        actionStdoutSeen = false;
        actionStderrSeen = false;
        actionExitCode = -1;
        actionStdoutText = "";
        actionStderrText = "";

        const cleanRef = String(ref || "").trim();

        const args = [
            "bash",
            "-lc",
            [
                'repo="$1"',
                'ref="$2"',
                'shift 2',
                'overall=0',
                'blocked=0',
                'for workflow in "$@"; do',
                '  if [ "$blocked" -ne 0 ]; then',
                '    printf "PXSTEP\\tSKIPPED\\t%s\\tBLOCKED BY PRIOR FAILURE\\n" "$workflow"',
                '    continue',
                '  fi',
                '  printf "PXSTEP\\tRUNNING\\t%s\\t\\n" "$workflow"',
                '  "$HOME/.local/bin/px" run "$repo" "$workflow" "$ref"',
                '  rc=$?',
                '  if [ "$rc" -eq 0 ]; then',
                '    printf "PXSTEP\\tOK\\t%s\\t\\n" "$workflow"',
                '  else',
                '    printf "PXSTEP\\tFAILED\\t%s\\tRC %s\\n" "$workflow" "$rc"',
                '    overall="$rc"',
                '    blocked=1',
                '  fi',
                'done',
                'exit "$overall"'
            ].join("\n"),
            "px-batch",
            repoSlug,
            cleanRef
        ];

        for (let i = 0; i < targets.length; ++i)
            args.push(targets[i]);

        remoteActionProcess.exec(args);
        actionWatchdog.restart();
    }

    function rerunRun(runId) {
        runRemoteAction("rerun", String(runId || ""), "");
    }

    function cancelRun(runId) {
        runRemoteAction("cancel", String(runId || ""), "");
    }

    function runRemoteAction(kind, target, ref) {
        if (actionBusy || refreshing)
            return;

        if (!repoSlug) {
            actionResult = "ERROR // NO GITHUB REPOSITORY";
            return;
        }

        const cleanTarget = String(target || "").trim();

        if (!cleanTarget) {
            actionResult = "ERROR // TARGET REQUIRED";
            return;
        }

        if (kind !== "run"
                && kind !== "rerun"
                && kind !== "cancel"
                && kind !== "delete-workflow") {
            actionResult = "ERROR // UNKNOWN ACTION";
            return;
        }

        actionBusy = true;
        actionKind = kind;
        actionTarget = cleanTarget;
        actionResult = kind.toUpperCase() + " // RUNNING";
        actionExitSeen = false;
        actionStdoutSeen = false;
        actionStderrSeen = false;
        actionExitCode = -1;
        actionStdoutText = "";
        actionStderrText = "";

        if (kind === "delete-workflow") {
            remoteActionProcess.exec([
                "bash",
                "-lc",
                [
                    'installed="$HOME/.local/bin/px"',
                    'source="$HOME/.local/share/post-apollo-dev-runtime/bin/px"',
                    'if [ -x "$installed" ] && "$installed" --help 2>/dev/null | grep -q "delete-workflow"; then',
                    '  exec "$installed" delete-workflow "$1" "$2"',
                    'fi',
                    'if [ -f "$source" ] && bash "$source" --help 2>/dev/null | grep -q "delete-workflow"; then',
                    '  exec bash "$source" delete-workflow "$1" "$2"',
                    'fi',
                    'printf "%s\\n" "PX DELETE-WORKFLOW UNAVAILABLE // UPDATE DEV EXPERIENCE RUNTIME" >&2',
                    'exit 64'
                ].join("\n"),
                "px-delete-workflow",
                repoSlug,
                cleanTarget
            ]);
        } else if (kind === "run") {
            remoteActionProcess.exec([
                "bash",
                "-lc",
                'exec "$HOME/.local/bin/px" run "$1" "$2" "$3"',
                "px-action",
                repoSlug,
                cleanTarget,
                String(ref || "").trim()
            ]);
        } else {
            remoteActionProcess.exec([
                "bash",
                "-lc",
                'exec "$HOME/.local/bin/px" "$1" "$2" "$3"',
                "px-action",
                kind,
                repoSlug,
                cleanTarget
            ]);
        }

        actionWatchdog.restart();
    }

    function parseBatchStepResults(text) {
        const lines = String(text || "").split("\n");
        const rows = [];
        const running = ({});

        for (let i = 0; i < lines.length; ++i) {
            const line = String(lines[i] || "");

            if (line.indexOf("PXSTEP\t") !== 0)
                continue;

            const fields = line.split("\t");
            const state = String(fields[1] || "");
            const workflow = String(fields[2] || "");
            const detail =
                fields.length > 3
                ? fields.slice(3).join("\t")
                : "";

            if (!workflow)
                continue;

            if (state === "RUNNING") {
                running[workflow] = true;
                continue;
            }

            rows.push({
                index: rows.length,
                workflow: workflow,
                state: state,
                detail: detail
            });

            delete running[workflow];
        }

        const stillRunning = Object.keys(running);
        for (let i = 0; i < stillRunning.length; ++i) {
            rows.push({
                index: rows.length,
                workflow: stillRunning[i],
                state: "UNCERTAIN",
                detail: "NO TERMINAL STEP RESULT"
            });
        }

        batchStepResults = rows;
    }

    function maybeFinishRemoteAction() {
        if (!actionBusy)
            return;

        if (!actionExitSeen || !actionStdoutSeen || !actionStderrSeen)
            return;

        actionBusy = false;
        actionWatchdog.stop();

        if (actionKind === "batch")
            parseBatchStepResults(actionStdoutText);

        if (actionExitCode === 0) {
            actionResult =
                actionKind === "batch"
                ? (
                    "QUEUE // "
                    + String(batchStepSuccessCount)
                    + " OK // "
                    + String(batchStepFailureCount)
                    + " FAILED // "
                    + String(batchStepSkippedCount)
                    + " SKIPPED"
                  )
                : actionKind === "delete-workflow"
                ? "WORKFLOW // DELETED"
                : actionKind.toUpperCase() + " // OK";
            refresh();
            return;
        }

        const error = String(actionStderrText || actionStdoutText || "PX ACTION FAILED").trim();

        actionResult =
            actionKind === "batch"
            ? (
                "QUEUE // "
                + String(batchStepSuccessCount)
                + " OK // "
                + String(batchStepFailureCount)
                + " FAILED // "
                + String(batchStepSkippedCount)
                + " SKIPPED"
              )
            : "ERROR // " + error;
    }

    function clearFactoryResult() {
        if (factoryBusy)
            return;

        factoryMode = "";
        factoryYaml = "";
        factoryPath = "";
        factoryValidationStatus = "NOT PREVIEWED";
        factoryValidationValidator = "";
        factoryValidationMessage = "";
        factoryInstallBranch = "";
        factoryPullRequest = "";
        factoryInstallCommit = "";
        factoryLastTemplate = "";
        factoryLastTrigger = "";
        factoryLastSlug = "";
        factoryLastScriptPath = "";
    }

    function friendlyFactoryMessage(message) {
        const raw = String(message || "").trim();
        const lower = raw.toLowerCase();

        if (!raw)
            return "PX COULD NOT BUILD THE WORKFLOW.";

        if (lower.indexOf("workflow slug must match") >= 0)
            return "WORKFLOW NAME // use lowercase letters, numbers, and hyphens only. Example: t6-audit";

        if (lower.indexOf("workflow slug required") >= 0)
            return "WORKFLOW NAME // type a name first. Example: t6-audit";

        if (lower.indexOf("template and name required") >= 0)
            return "WORKFLOW FACTORY // choose an operation and give the workflow a name.";

        if (lower.indexOf("script path") >= 0)
            return "SCRIPT TEST // choose a safe repository-relative script path.";

        if (lower.indexOf("no github repository") >= 0)
            return "GITHUB CONNECTION // this repo is not connected to a GitHub repository.";

        if (lower.indexOf("factory timeout") >= 0)
            return "PX FACTORY // GitHub took too long to answer. Try PREVIEW again.";

        return raw;
    }

    function previewWorkflow(templateId, slug, triggerId, scriptPath) {
        runFactory("preview", templateId, slug, triggerId, scriptPath);
    }

    function installWorkflow(templateId, slug, triggerId, scriptPath) {
        runFactory("install", templateId, slug, triggerId, scriptPath);
    }

    function runFactory(mode, templateId, slug, triggerId, scriptPath) {
        if (factoryBusy)
            return;

        if (!repoSlug) {
            factoryValidationStatus = "ERROR";
            factoryValidationMessage = "NO GITHUB REPOSITORY";
            return;
        }

        const cleanTemplate = String(templateId || "").trim();
        const cleanSlug = String(slug || "").trim();
        const cleanTrigger = String(triggerId || "manual").trim();
        const cleanScriptPath = String(scriptPath || "").trim();

        if (!cleanTemplate || !cleanSlug) {
            factoryValidationStatus = "ERROR";
            factoryValidationMessage = "WORKFLOW FACTORY // choose an operation and give the workflow a name.";
            return;
        }

        if (!/^[a-z0-9][a-z0-9-]*$/.test(cleanSlug)) {
            factoryValidationStatus = "ERROR";
            factoryValidationMessage = "WORKFLOW NAME // use lowercase letters, numbers, and hyphens only. Example: t6-audit";
            return;
        }

        if (cleanTemplate === "script-test" && !cleanScriptPath) {
            factoryValidationStatus = "ERROR";
            factoryValidationMessage = "SCRIPT TEST // choose a repository-relative script path.";
            return;
        }

        factoryBusy = true;
        factoryMode = mode;
        factoryExitSeen = false;
        factoryStdoutSeen = false;
        factoryStderrSeen = false;
        factoryExitCode = -1;
        factoryStdoutText = "";
        factoryStderrText = "";
        factoryYaml = "";
        factoryPath = "";
        factoryValidationStatus = mode === "install" ? "INSTALLING" : "PREVIEWING";
        factoryValidationValidator = "";
        factoryValidationMessage = "";
        factoryInstallBranch = "";
        factoryPullRequest = "";
        factoryInstallCommit = "";
        factoryLastTemplate = cleanTemplate;
        factoryLastTrigger = cleanTrigger;
        factoryLastSlug = cleanSlug;
        factoryLastScriptPath = cleanScriptPath;

        factoryProcess.exec([
            "bash",
            "-lc",
            'extra="$6"; if [ -n "$extra" ]; then exec "$HOME/.local/bin/px" create "$1" "$2" "$3" "$4" "$5" "$extra" --json; else exec "$HOME/.local/bin/px" create "$1" "$2" "$3" "$4" "$5" --json; fi',
            "px-factory",
            repoSlug,
            cleanTemplate,
            cleanSlug,
            cleanTrigger,
            mode === "install" ? "--install" : "--preview",
            cleanScriptPath ? "--script=" + cleanScriptPath : ""
        ]);

        factoryWatchdog.restart();
    }

    function parseFactory(payload) {
        const raw = String(payload || "").trim();

        if (!raw)
            throw new Error("PX FACTORY RETURNED NO JSON");

        const data = JSON.parse(raw);
        const validation = data.validation || {};
        const install = data.install || {};

        factoryYaml = String(data.yaml || "");
        factoryPath = String(data.path || "");
        factoryValidationStatus = String(validation.status || "unknown").toUpperCase();
        factoryValidationValidator = String(validation.validator || "");
        factoryValidationMessage = String(validation.message || "");
        factoryInstallBranch = String(install.branch || "");
        factoryPullRequest = String(install.pull_request || "");
        factoryInstallCommit = String(install.commit || "");
    }

    function maybeFinishFactory() {
        if (!factoryBusy)
            return;

        if (!factoryExitSeen || !factoryStdoutSeen || !factoryStderrSeen)
            return;

        let parsed = false;

        if (String(factoryStdoutText || "").trim()) {
            try {
                parseFactory(factoryStdoutText);
                parsed = true;
            } catch (error) {
                factoryValidationStatus = "ERROR";
                factoryValidationMessage = "FACTORY PARSE // " + String(error);
            }
        }

        if (factoryExitCode !== 0 && !parsed) {
            factoryValidationStatus = "ERROR";
            factoryValidationMessage = friendlyFactoryMessage(
                String(factoryStderrText || "PX FACTORY FAILED").trim()
            );
        } else if (factoryExitCode !== 0 && !factoryValidationMessage) {
            factoryValidationMessage = friendlyFactoryMessage(
                String(factoryStderrText || "").trim()
            );
        }

        factoryBusy = false;
        factoryWatchdog.stop();

        if (factoryMode === "install"
                && factoryExitCode === 0
                && (factoryInstallCommit || factoryPullRequest))
            refresh();
    }

    function maybeFinishWorkflow() {
        if (!workflowExitSeen || !workflowStdoutSeen || !workflowStderrSeen)
            return;
        if (workflowRetiring) { finishRetirement(); return; }
        if (!refreshing || workflowDone) return;
        if (refreshScope !== repoSlug) {
            workflowDone=true;
            finishIfComplete();
            return;
        }

        if (workflowExitCode !== 0 || String(workflowStderrText).trim()) {
            recordError(
                "WORKFLOWS EXIT " + String(workflowExitCode) + " // ",
                workflowStderrText || "NO STDERR"
            );
        } else {
            try {
                if (!String(workflowStdoutText).trim()) throw new Error("EMPTY PX RECEIPT");
                parseWorkflows(workflowStdoutText);
            } catch (error) {
                recordError("WORKFLOW PARSE // ", String(error));
            }
        }

        workflowDone = true;
        finishIfComplete();
    }

    function maybeFinishRuns() {
        if (!runsExitSeen || !runsStdoutSeen || !runsStderrSeen)
            return;
        if (workflowRetiring) { finishRetirement(); return; }
        if (!refreshing || runsDone) return;
        if (refreshScope !== repoSlug) {
            runsDone=true;
            finishIfComplete();
            return;
        }

        if (runsExitCode !== 0 || String(runsStderrText).trim()) {
            recordError(
                "RUNS EXIT " + String(runsExitCode) + " // ",
                runsStderrText || "NO STDERR"
            );
        } else {
            try {
                if (!String(runsStdoutText).trim()) throw new Error("EMPTY PX RECEIPT");
                parseRuns(runsStdoutText);
            } catch (error) {
                recordError("RUN PARSE // ", String(error));
            }
        }

        runsDone = true;
        finishIfComplete();
    }

    function finishRetirement() {
        if (workflowExitSeen && workflowStdoutSeen && workflowStderrSeen
                && runsExitSeen && runsStdoutSeen && runsStderrSeen)
            workflowRetiring=false;
    }

    function finishIfComplete() {
        if (!workflowDone || !runsDone)
            return;

        const exact = refreshLife.ticket;
        if (exact) refreshLife.complete(exact, exact.scope !== repoSlug
            ? "cancelled" : lastError ? "failure" : "success");
        available = refreshScope === repoSlug && !lastError;
        watchdog.stop();
        refreshing = false;
    }

    Process {
        id: evidenceRunsProcess

        stdout: StdioCollector {
            onStreamFinished: {
                githubService.traceSubprocessLag("evidenceRunsProcess:stdout:begin", this.text.length);
                githubService.evidenceRunsStdoutText = this.text;
                githubService.evidenceRunsStdoutSeen = true;
                githubService.maybeFinishEvidenceRuns();
                githubService.traceSubprocessLag("evidenceRunsProcess:stdout:end", 0);
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                githubService.traceSubprocessLag("evidenceRunsProcess:stderr:begin", this.text.length);
                githubService.evidenceRunsStderrText = this.text;
                githubService.evidenceRunsStderrSeen = true;
                githubService.maybeFinishEvidenceRuns();
                githubService.traceSubprocessLag("evidenceRunsProcess:stderr:end", 0);
            }
        }

        onExited: function(exitCode, exitStatus) {
            githubService.traceSubprocessLag("evidenceRunsProcess:exit:begin", 0);
            githubService.evidenceRunsExitCode = Number(exitCode);
            githubService.evidenceRunsExitSeen = true;
            githubService.maybeFinishEvidenceRuns();
            githubService.traceSubprocessLag("evidenceRunsProcess:exit:end", 0);
        }
    }

    Process {
        id: inspectorProcess

        stdout: StdioCollector {
            onStreamFinished: {
                githubService.traceSubprocessLag("inspectorProcess:stdout:begin", this.text.length);
                githubService.inspectorMetaStdoutText = this.text;
                githubService.inspectorMetaStdoutSeen = true;
                githubService.maybeFinishInspector();
                githubService.traceSubprocessLag("inspectorProcess:stdout:end", 0);
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                githubService.traceSubprocessLag("inspectorProcess:stderr:begin", this.text.length);
                githubService.inspectorMetaStderrText = this.text;
                githubService.inspectorMetaStderrSeen = true;
                githubService.maybeFinishInspector();
                githubService.traceSubprocessLag("inspectorProcess:stderr:end", 0);
            }
        }

        onExited: function(exitCode, exitStatus) {
            githubService.traceSubprocessLag("inspectorProcess:exit:begin", 0);
            githubService.inspectorMetaExitCode = Number(exitStatus) === 0 ? Number(exitCode) : -1;
            githubService.inspectorMetaExitSeen = true;
            githubService.maybeFinishInspector();
            githubService.traceSubprocessLag("inspectorProcess:exit:end", 0);
        }
    }

    Process {
        id: inspectorLogsProcess

        stdout: StdioCollector {
            onStreamFinished: {
                githubService.traceSubprocessLag("inspectorLogsProcess:stdout:begin", this.text.length);
                githubService.inspectorLogsStdoutText = this.text;
                githubService.inspectorLogsStdoutSeen = true;
                githubService.maybeFinishInspector();
                githubService.traceSubprocessLag("inspectorLogsProcess:stdout:end", 0);
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                githubService.traceSubprocessLag("inspectorLogsProcess:stderr:begin", this.text.length);
                githubService.inspectorLogsStderrText = this.text;
                githubService.inspectorLogsStderrSeen = true;
                githubService.maybeFinishInspector();
                githubService.traceSubprocessLag("inspectorLogsProcess:stderr:end", 0);
            }
        }

        onExited: function(exitCode, exitStatus) {
            githubService.traceSubprocessLag("inspectorLogsProcess:exit:begin", 0);
            githubService.inspectorLogsExitCode = Number(exitStatus) === 0 ? Number(exitCode) : -1;
            githubService.inspectorLogsExitSeen = true;
            githubService.maybeFinishInspector();
            githubService.traceSubprocessLag("inspectorLogsProcess:exit:end", 0);
        }
    }

    Process {
        id: remoteActionProcess

        stdout: StdioCollector {
            onStreamFinished: {
                githubService.traceSubprocessLag("remoteActionProcess:stdout:begin", this.text.length);
                githubService.actionStdoutText = this.text;
                githubService.actionStdoutSeen = true;
                githubService.maybeFinishRemoteAction();
                githubService.traceSubprocessLag("remoteActionProcess:stdout:end", 0);
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                githubService.traceSubprocessLag("remoteActionProcess:stderr:begin", this.text.length);
                githubService.actionStderrText = this.text;
                githubService.actionStderrSeen = true;
                githubService.maybeFinishRemoteAction();
                githubService.traceSubprocessLag("remoteActionProcess:stderr:end", 0);
            }
        }

        onExited: function(exitCode, exitStatus) {
            githubService.traceSubprocessLag("remoteActionProcess:exit:begin", 0);
            githubService.actionExitCode = Number(exitCode);
            githubService.actionExitSeen = true;
            githubService.maybeFinishRemoteAction();
            githubService.traceSubprocessLag("remoteActionProcess:exit:end", 0);
        }
    }

    Process {
        id: factoryProcess

        stdout: StdioCollector {
            onStreamFinished: {
                githubService.traceSubprocessLag("factoryProcess:stdout:begin", this.text.length);
                githubService.factoryStdoutText = this.text;
                githubService.factoryStdoutSeen = true;
                githubService.maybeFinishFactory();
                githubService.traceSubprocessLag("factoryProcess:stdout:end", 0);
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                githubService.traceSubprocessLag("factoryProcess:stderr:begin", this.text.length);
                githubService.factoryStderrText = this.text;
                githubService.factoryStderrSeen = true;
                githubService.maybeFinishFactory();
                githubService.traceSubprocessLag("factoryProcess:stderr:end", 0);
            }
        }

        onExited: function(exitCode, exitStatus) {
            githubService.traceSubprocessLag("factoryProcess:exit:begin", 0);
            githubService.factoryExitCode = Number(exitCode);
            githubService.factoryExitSeen = true;
            githubService.maybeFinishFactory();
            githubService.traceSubprocessLag("factoryProcess:exit:end", 0);
        }
    }

    Process {
        id: pxRuntimeProcess

        stdout: StdioCollector {
            onStreamFinished: {
                githubService.traceSubprocessLag("pxRuntimeProcess:stdout:begin", this.text.length);
                githubService.parsePxRuntime(this.text);
                githubService.traceSubprocessLag("pxRuntimeProcess:stdout:end", 0);
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                githubService.traceSubprocessLag("pxRuntimeProcess:stderr:begin", this.text.length);
                const error = String(this.text || "").trim();

                if (error
                        && githubService.pxRuntimeState === "CHECKING") {
                    githubService.pxRuntimeState = "ERROR";
                    githubService.pxRuntimeDetail =
                        "PX RUNTIME CHECK // " + error;
                }
                githubService.traceSubprocessLag("pxRuntimeProcess:stderr:end", 0);
            }
        }

        onExited: function(exitCode, exitStatus) {
            githubService.traceSubprocessLag("pxRuntimeProcess:exit:begin", 0);
            if (Number(exitCode) !== 0
                    && githubService.pxRuntimeState === "CHECKING") {
                githubService.pxRuntimeState = "ERROR";
                githubService.pxRuntimeDetail =
                    "PX RUNTIME CHECK EXIT "
                    + String(exitCode);
            }
            githubService.traceSubprocessLag("pxRuntimeProcess:exit:end", 0);
        }
    }

    Process {
        id: workflowsProcess

        stdout: StdioCollector {
            onStreamFinished: {
                githubService.traceSubprocessLag("workflowsProcess:stdout:begin", this.text.length);
                githubService.workflowStdoutText = this.text;
                githubService.workflowStdoutSeen = true;
                githubService.maybeFinishWorkflow();
                githubService.traceSubprocessLag("workflowsProcess:stdout:end", 0);
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                githubService.traceSubprocessLag("workflowsProcess:stderr:begin", this.text.length);
                githubService.workflowStderrText = this.text;
                githubService.workflowStderrSeen = true;
                githubService.maybeFinishWorkflow();
                githubService.traceSubprocessLag("workflowsProcess:stderr:end", 0);
            }
        }

        onExited: function(exitCode, exitStatus) {
            githubService.traceSubprocessLag("workflowsProcess:exit:begin", 0);
            githubService.workflowExitCode = Number(exitStatus) === 0 ? Number(exitCode) : -1;
            githubService.workflowExitSeen = true;
            githubService.maybeFinishWorkflow();
            githubService.traceSubprocessLag("workflowsProcess:exit:end", 0);
        }
    }

    Process {
        id: runsProcess

        stdout: StdioCollector {
            onStreamFinished: {
                githubService.traceSubprocessLag("runsProcess:stdout:begin", this.text.length);
                githubService.runsStdoutText = this.text;
                githubService.runsStdoutSeen = true;
                githubService.maybeFinishRuns();
                githubService.traceSubprocessLag("runsProcess:stdout:end", 0);
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                githubService.traceSubprocessLag("runsProcess:stderr:begin", this.text.length);
                githubService.runsStderrText = this.text;
                githubService.runsStderrSeen = true;
                githubService.maybeFinishRuns();
                githubService.traceSubprocessLag("runsProcess:stderr:end", 0);
            }
        }

        onExited: function(exitCode, exitStatus) {
            githubService.traceSubprocessLag("runsProcess:exit:begin", 0);
            githubService.runsExitCode = Number(exitStatus) === 0 ? Number(exitCode) : -1;
            githubService.runsExitSeen = true;
            githubService.maybeFinishRuns();
            githubService.traceSubprocessLag("runsProcess:exit:end", 0);
        }
    }

    Timer {
        id: evidenceRunsWatchdog
        interval: 15000
        repeat: false

        onTriggered: {
            if (!githubService.evidenceRunsBusy)
                return;

            const requestSha = githubService.evidenceRunsSha;
            githubService.evidenceRunsBusy = false;
            githubService.evidenceRuns = [];
            githubService.evidenceRunsError = "PX EVIDENCE RUN QUERY TIMEOUT";

            if (evidenceRunsProcess.running)
                evidenceRunsProcess.running = false;

            githubService.evidenceRunsReady(
                requestSha,
                [],
                githubService.evidenceRunsError
            );
        }
    }

    Timer {
        id: inspectorWatchdog
        interval: 25000
        repeat: false

        onTriggered: {
            if (!githubService.inspectorBusy)
                return;

            githubService.inspectorRetiring = inspectorProcess.running || inspectorLogsProcess.running
                || githubService.inspectorMetaExitSeen || githubService.inspectorLogsExitSeen;
            inspectorLife.complete(inspectorLife.ticket, "failure");
            githubService.inspectorBusy = false;
            githubService.inspectorError = "PX RUN INSPECTOR TIMEOUT";

            if (inspectorProcess.running)
                inspectorProcess.running = false;

            if (inspectorLogsProcess.running)
                inspectorLogsProcess.running = false;
        }
    }

    Timer {
        id: actionWatchdog
        interval: 15000
        repeat: false

        onTriggered: {
            if (!githubService.actionBusy)
                return;

            githubService.actionBusy = false;
            githubService.actionResult = "ERROR // PX ACTION TIMEOUT";

            if (remoteActionProcess.running)
                remoteActionProcess.running = false;
        }
    }

    Timer {
        id: factoryWatchdog
        interval: 30000
        repeat: false

        onTriggered: {
            if (!githubService.factoryBusy)
                return;

            githubService.factoryBusy = false;
            githubService.factoryValidationStatus = "ERROR";
            githubService.factoryValidationMessage = "PX FACTORY TIMEOUT";

            if (factoryProcess.running)
                factoryProcess.running = false;
        }
    }

    Timer {
        id: watchdog
        interval: 12000
        repeat: false

        onTriggered: {
            if (!githubService.refreshing)
                return;

            githubService.workflowRetiring = workflowsProcess.running || runsProcess.running
                || githubService.workflowExitSeen || githubService.runsExitSeen;
            refreshLife.complete(refreshLife.ticket, "failure");
            githubService.refreshing = false;
            githubService.available = false;
            githubService.lastError = "PX GITHUB BRIDGE TIMEOUT";

            if (workflowsProcess.running)
                workflowsProcess.running = false;

            if (runsProcess.running)
                runsProcess.running = false;
        }
    }
}
