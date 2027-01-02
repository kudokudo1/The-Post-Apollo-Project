import QtQuick
import Quickshell
import Quickshell.Io
import qs.components
import "HospitalWorkerSessionPolicy.js" as SessionPolicy

Scope {
    id: root

    property string sessionId: ""

    property string status: "IDLE"
    property int activePid: 0
    property string turnStartedAt: ""
    property int elapsedSeconds: 0
    property bool operating: false
    property string lastActivityText: ""
    property string lastActivityAt: ""
    property string lastActivityType: ""

    property bool refreshing: false
    readonly property alias readLifecycle: statusLife
    RepeatOperationLifecycle{id:statusLife}
    property bool statusStdoutSeen:false
    property bool statusStderrSeen:false
    property bool statusExitSeen:false
    property int statusExitCode:-1
    property bool cancelling: false
    property bool quickRunning: false
    property string quickCommand: ""
    property bool feedbackRunning: false
    property string feedbackReportId: ""
    property string lastError: ""
    property var lastStatusPayload: null
    property var lastCancelResult: null
    property var lastQuickResult: null
    property var lastFeedbackResult: null

    readonly property string displayStatus:
        cancelling
        ? "STOPPING"
        : sessionId.length === 0
        ? "NO SESSION"
        : status

    readonly property string elapsedLabel:
        formatElapsed(elapsedSeconds)

    signal statusRefreshed()
    signal turnCancelled(var result)
    signal quickCompleted(string command, var result)
    signal reportFeedbackCompleted(string reportId, var result)

    function pxArgs(args) {
        const suffix = Array.isArray(args) ? args : [];

        return [
            "bash",
            "-lc",
            'px="$HOME/.local/share/post-apollo-dev-runtime/bin/px"; '
                + '[ -x "$px" ] || px="$HOME/.local/bin/px"; '
                + 'exec "$px" "$@"',
            "hospital-doctor-runtime"
        ].concat(suffix);
    }

    function compactPxError(value, context) {
        const detail = String(value || "").trim();

        if (!detail)
            return "";

        const lower = detail.toLowerCase();

        if (lower.indexOf("unknown command agent") >= 0
                || lower.indexOf("post-apollo px control bus") >= 0)
            return "PX RUNTIME OUT OF DATE // UPDATE POST-APOLLO DEV EXPERIENCE";

        const rows = detail.split("\n").map(function(row) {
            return String(row || "").trim();
        }).filter(function(row) {
            return row.length > 0;
        });

        let message =
            rows.length > 0
            ? rows[rows.length - 1]
            : detail;

        if (message.length > 240)
            message = message.slice(0, 237) + "...";

        const prefix = String(context || "").trim();
        return prefix ? prefix + " // " + message : message;
    }

    function formatElapsed(value) {
        const total = Math.max(0, Number(value || 0));
        const hours = Math.floor(total / 3600);
        const minutes = Math.floor((total % 3600) / 60);
        const seconds = Math.floor(total % 60);

        function pad(part) {
            return part < 10 ? "0" + String(part) : String(part);
        }

        if (hours > 0)
            return String(hours) + ":" + pad(minutes) + ":" + pad(seconds);

        return pad(minutes) + ":" + pad(seconds);
    }

    function resetRuntime() {
        status = "IDLE";
        activePid = 0;
        turnStartedAt = "";
        elapsedSeconds = 0;
        operating = false;
        lastActivityText = "";
        lastActivityAt = "";
        lastActivityType = "";
        lastStatusPayload = null;
        lastError = "";
    }

    function applyStatus(payload) {
        const data = payload || {};
        const session = data.session || {};
        const activity = data.lastActivity || {};

        lastStatusPayload = data;
        status = String(
            data.status
            || session.status
            || "IDLE"
        ).toUpperCase();
        activePid = Number(
            data.activePid
            || session.activePid
            || 0
        );
        turnStartedAt = String(
            data.turnStartedAt
            || session.turnStartedAt
            || ""
        );
        elapsedSeconds = Math.max(
            0,
            Number(data.elapsedSeconds || 0)
        );
        operating =
            data.operating === true
            || (
                status === "OPERATING"
                && activePid > 0
            );
        lastActivityText = String(activity.text || "");
        lastActivityAt = String(activity.createdAt || "");
        lastActivityType = String(activity.type || "");
    }

    function refresh() {
        const id = String(sessionId || "").trim();

        if (!id) {
            resetRuntime();
            return false;
        }

        if (refreshing || statusProcess.running)
            return false;

        statusLife.begin(id);
        statusStdoutSeen=false;statusStderrSeen=false;statusExitSeen=false;statusExitCode=-1;
        statusProcess.output="";statusProcess.error="";
        refreshing = true;
        lastError = "";

        try {
            statusProcess.exec(pxArgs([
                "agent",
                "status",
                id,
                "--json"
            ]));
        }catch(e){
            lastError=compactPxError(String(e),"HOSPITAL DOCTOR STATUS");
            statusLife.complete(statusLife.ticket,"failure");
            refreshing=false;statusRefreshed();
            return false;
        }
        return true;
    }

    function cancel(reasonValue) {
        const id = String(sessionId || "").trim();

        if (!id || cancelling || cancelProcess.running)
            return false;

        cancelling = true;
        lastError = "";
        lastCancelResult = null;

        cancelProcess.exec(pxArgs([
            "agent",
            "cancel",
            id,
            "--reason",
            String(reasonValue || "OPERATOR"),
            "--json"
        ]));
        return true;
    }

    function quick(commandValue) {
        const id = String(sessionId || "").trim();
        const command =
            String(commandValue || "").trim().toUpperCase();
        const allowed = [
            "GO",
            "CONTINUE",
            "STATUS",
            "REPORT",
            "CHECKLIST",
            "NEXT",
            "SUGGEST",
            "PAUSE"
        ];

        if (!id
                || quickRunning
                || quickProcess.running
                || feedbackRunning
                || feedbackProcess.running)
            return false;

        if (allowed.indexOf(command) < 0) {
            lastError =
                "HOSPITAL QUICK // UNKNOWN COMMAND // " + command;
            return false;
        }

        if (operating
                && command !== "STATUS"
                && command !== "PAUSE") {
            lastError =
                "HOSPITAL QUICK // DOCTOR ALREADY OPERATING";
            return false;
        }

        quickRunning = true;
        quickCommand = command;
        lastError = "";
        lastQuickResult = null;

        quickProcess.exec(pxArgs([
            "agent",
            "quick",
            id,
            command,
            "--json"
        ]));
        return true;
    }

    function reportFeedback(reportIdValue, feedbackValue) {
        const id = String(sessionId || "").trim();
        const reportId = String(reportIdValue || "").trim();
        const feedback = String(feedbackValue || "").trim();

        if (!id) {
            lastError = "ROOM REPORT FEEDBACK // NO ACTIVE SESSION";
            return false;
        }

        if (!reportId) {
            lastError = "ROOM REPORT FEEDBACK // NO REPORT SELECTED";
            return false;
        }

        if (!feedback) {
            lastError = "ROOM REPORT FEEDBACK // FEEDBACK IS EMPTY";
            return false;
        }

        if (operating
                || quickRunning
                || cancelling
                || feedbackRunning
                || feedbackProcess.running) {
            lastError =
                "ROOM REPORT FEEDBACK // DOCTOR ALREADY OPERATING";
            return false;
        }

        feedbackRunning = true;
        feedbackReportId = reportId;
        lastFeedbackResult = null;
        lastError = "";

        feedbackProcess.exec(pxArgs([
            "agent",
            "report-feedback",
            id,
            reportId,
            "--feedback",
            feedback,
            "--json"
        ]));
        return true;
    }

    onSessionIdChanged: {
        resetRuntime();

        if (sessionId)
            Qt.callLater(root.refresh);
    }

    function finishStatusRead() {
        if(!refreshing || !statusStdoutSeen || !statusStderrSeen || !statusExitSeen)return;
        const exact=statusLife.ticket;
        if(!exact)return;
        if(exact.scope!==String(sessionId||"").trim()){
            statusLife.invalidate(exact);refreshing=false;
            if(sessionId)Qt.callLater(root.refresh);
            return;
        }
        try{
            if(statusExitCode!==0 || String(statusProcess.error).trim())
                throw Error(String(statusProcess.error||"PX AGENT STATUS EXIT "+statusExitCode));
            const payload=JSON.parse(statusProcess.output);
            if(!SessionPolicy.statusMatches(payload,exact.scope))throw Error("EXACT SESSION STATUS MISMATCH");
            applyStatus(payload);lastError="";statusLife.complete(exact,"success");
        }catch(e){
            lastError=compactPxError(String(e),"HOSPITAL DOCTOR STATUS");
            statusLife.complete(exact,"failure");
        }
        refreshing=false;statusRefreshed();
    }
    Process {
        id:statusProcess
        property string output:""
        property string error:""
        stdout:StdioCollector{onStreamFinished:{statusProcess.output=text;root.statusStdoutSeen=true;root.finishStatusRead();}}
        stderr:StdioCollector{onStreamFinished:{statusProcess.error=text;root.statusStderrSeen=true;root.finishStatusRead();}}
        onExited:function(code,exitStatus){root.statusExitCode=Number(exitStatus)===0?Number(code):-1;root.statusExitSeen=true;root.finishStatusRead();}
    }

    Process {
        id: cancelProcess

        stdout: StdioCollector {
            onStreamFinished: {
                const body = String(this.text || "").trim();

                if (!body)
                    return;

                try {
                    root.lastCancelResult = JSON.parse(body);

                    if (root.lastCancelResult.session)
                        root.applyStatus({
                            session: root.lastCancelResult.session,
                            status:
                                root.lastCancelResult.session.status,
                            activePid:
                                root.lastCancelResult.session.activePid,
                            turnStartedAt:
                                root.lastCancelResult.session.turnStartedAt,
                            elapsedSeconds: 0,
                            operating: false
                        });
                } catch (error) {
                    root.lastError = root.compactPxError(
                        body || error,
                        "HOSPITAL DOCTOR STOP"
                    );
                }
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                const detail = String(this.text || "").trim();

                if (detail)
                    root.lastError = root.compactPxError(
                        detail,
                        "HOSPITAL DOCTOR STOP"
                    );
            }
        }

        onExited: function(code, exitStatus) {
            root.cancelling = false;

            if (Number(code) !== 0 && !root.lastError)
                root.lastError =
                    "PX AGENT CANCEL EXIT " + String(code);

            if (Number(code) === 0 && root.lastCancelResult)
                root.turnCancelled(root.lastCancelResult);

            Qt.callLater(root.refresh);
        }
    }

    Process {
        id: quickProcess

        stdout: StdioCollector {
            onStreamFinished: {
                const body = String(this.text || "").trim();

                if (!body)
                    return;

                try {
                    root.lastQuickResult = JSON.parse(body);
                    root.lastError = "";
                } catch (error) {
                    root.lastError = root.compactPxError(
                        body || error,
                        "HOSPITAL QUICK"
                    );
                }
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                const detail = String(this.text || "").trim();

                if (detail)
                    root.lastError = root.compactPxError(
                        detail,
                        "HOSPITAL QUICK"
                    );
            }
        }

        onExited: function(code, exitStatus) {
            const completedCommand = root.quickCommand;
            root.quickRunning = false;
            root.quickCommand = "";

            if (Number(code) !== 0 && !root.lastError)
                root.lastError =
                    "PX AGENT QUICK EXIT " + String(code);

            if (Number(code) === 0 && root.lastQuickResult)
                root.quickCompleted(
                    completedCommand,
                    root.lastQuickResult
                );

            Qt.callLater(root.refresh);
        }
    }

    Process {
        id: feedbackProcess

        stdout: StdioCollector {
            onStreamFinished: {
                const body = String(this.text || "").trim();

                if (!body)
                    return;

                try {
                    root.lastFeedbackResult = JSON.parse(body);
                    root.lastError = "";
                } catch (error) {
                    root.lastError = root.compactPxError(
                        body || error,
                        "ROOM REPORT FEEDBACK"
                    );
                }
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                const detail = String(this.text || "").trim();

                if (detail)
                    root.lastError = root.compactPxError(
                        detail,
                        "ROOM REPORT FEEDBACK"
                    );
            }
        }

        onExited: function(code, exitStatus) {
            const reportId = root.feedbackReportId;
            root.feedbackRunning = false;
            root.feedbackReportId = "";

            if (Number(code) !== 0 && !root.lastError)
                root.lastError =
                    "PX AGENT REPORT FEEDBACK EXIT " + String(code);

            if (Number(code) === 0 && root.lastFeedbackResult)
                root.reportFeedbackCompleted(
                    reportId,
                    root.lastFeedbackResult
                );

            Qt.callLater(root.refresh);
        }
    }

    Timer {
        id: pollTimer

        interval: root.operating ? 1000 : 3000
        repeat: true
        running:
            root.sessionId.length > 0
            && !root.cancelling

        onTriggered: root.refresh()
    }

    Component.onCompleted: {
        if (sessionId)
            refresh();
    }
}
