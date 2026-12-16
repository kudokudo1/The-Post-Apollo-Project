pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "KnowledgeRequestPolicy.js" as Policy
import "KnowledgeAccounting.js" as Accounting
import "../tomograph" as TomographReports

// Local shell owner only. No remote dispatch, grants, cache or startup work.
Scope {
    id: owner
    readonly property string xdgDataHome: String(Quickshell.env("XDG_DATA_HOME") || "")
    readonly property string homeDirectory: String(Quickshell.env("HOME") || "")
    readonly property string dataHome: xdgDataHome.startsWith("/") ? xdgDataHome
        : homeDirectory.startsWith("/") ? homeDirectory + "/.local/share" : ""
    readonly property string snapshotPath: dataHome ? dataHome + "/quickshell/knowledge-snapshot" : ""
    property var requestState: null
    property var parameters: null
    property var launchArgs: []
    property double sequence: 0
    readonly property bool busy: requestState !== null
    readonly property bool workerPresent: workerLoader.item !== null
    property string lastOutcome: "NOT REQUESTED"
    onLastOutcomeChanged: TomographReports.OwnerReports.publishKnowledge(lastOutcome)
    property var accounting: Accounting.create()
    property double admittedAt: 0
    readonly property string accountingLifetime: Date.now().toString(36) + "-" + (Math.random().toString(36).slice(2) || "0")
    function accountingReport() { return Object.assign(Accounting.report(accounting), {lifetime:accountingLifetime}); }
    function publishAccounting() { TomographReports.OwnerReports.publishKnowledgeAccounting(accountingReport()); }
    property double launches: 0
    property double settlements: 0
    property int lastBytes: 0
    // Local trusted shell listeners only; not a protected delivery channel.
    signal completed(string client, string requestId, var receipt)

    function request(client, op, p) {
        if (busy || workerLoader.active) return "";
        const args = Policy.command(client,op,p,snapshotPath);
        if (!args) return "";
        const token = String(++sequence);
        parameters = Object.assign({},p);
        launchArgs = args;
        admittedAt = Date.now();
        accounting.admitted++;
        publishAccounting();
        requestState = Policy.begin(token,client,op);
        lastOutcome = "RUNNING"; lastBytes = 0;
        // Return the correlation ID before any completion can be published.
        Qt.callLater(function() {
            if (!owner.requestState || owner.requestState.id !== token) return;
            if (owner.requestState.cancel) owner.finishWithoutWorker(token,owner.requestState.cancel);
            else { deadline.restart(); workerLoader.active = true; }
        });
        return token;
    }
    function cancel(client, token) {
        const next = Policy.cancel(requestState,client,token,"CANCELLED");
        if (next === requestState) return false;
        requestState = next;
        lastOutcome = "DRAINING";
        // Keep the existing deadline as a bounded second stop request.
        if (workerLoader.item) workerLoader.item.stop();
        return true;
    }
    function observe(token, kind, value) {
        const next = Policy.event(requestState,token,kind,value);
        if (next === requestState) return;
        requestState = next;
        if (Policy.ready(next)) {
            deadline.stop();
            Qt.callLater(function() { owner.finish(token); });
        }
    }
    function finishWithoutWorker(token, result) {
        if (!requestState || requestState.id !== token || workerLoader.item) return;
        publish(token,{status:result,exitCode:-1,stdoutComplete:false,stderrComplete:false,bytes:0,error:"",data:null});
    }
    function finish(token) {
        if (!requestState || requestState.id !== token || !Policy.ready(requestState) || !workerLoader.item) return;
        const s = requestState;
        let result = Policy.outcome(s), data = null, bytes = 0, error = "";
        // Discarded jobs drain but never deliver their collected text.
        if (!s.cancel) {
            const text = workerLoader.item.collectedOutput();
            bytes = Policy.byteCount(text);
            error = workerLoader.item.collectedError().slice(0,4096);
            if (result === "READY") {
                data = Policy.validate(s.client,s.op,parameters,text);
                if (!data) result = "INVALID_RESPONSE";
            }
        }
        publish(token,{status:result,exitCode:s.code,stdoutComplete:s.stdout,stderrComplete:s.stderr,
                       bytes:bytes,error:error,data:data});
    }
    function publish(token, receipt) {
        if (!requestState || requestState.id !== token) return;
        const client = requestState.client;
        deadline.stop();
        // No worker or collector survives the completed request.
        workerLoader.active = false;
        launchArgs = []; parameters = null;
        Accounting.settle(accounting,receipt.status,receipt.bytes,admittedAt,Date.now());
        admittedAt = 0;
        publishAccounting();
        lastOutcome = receipt.status; lastBytes = receipt.bytes; settlements++;
        requestState = null;
        completed(client,token,receipt);
    }
    Timer {
        id: deadline
        interval: 10000
        repeat: false
        onTriggered: {
            const s = owner.requestState;
            if (!s) return;
            owner.requestState = Policy.cancel(s,s.client,s.id,"TIMED_OUT");
            owner.lastOutcome = "DRAINING";
            if (workerLoader.item) workerLoader.item.stop();
            else owner.finishWithoutWorker(s.id,owner.requestState.cancel || "TIMED_OUT");
        }
    }
    Item {
        visible: false
        Loader {
        id: workerLoader
        active: false
        onLoaded: {
            const s = owner.requestState;
            if (!s) { active = false; return; }
            item.token = s.id;
            // A request cancelled before loading must not launch a process.
            if (s.cancel) {
                const token = s.id, reason = s.cancel;
                Qt.callLater(function() {
                    if (!owner.requestState || owner.requestState.id !== token) return;
                    workerLoader.active = false;
                    owner.finishWithoutWorker(token,reason);
                });
                return;
            }
            owner.launches++;
            owner.accounting.launchAttempts++;
            owner.publishAccounting();
            item.launch(["/usr/bin/python3","-I","-B",
                Quickshell.shellPath("services/knowledge/snapshot.py")].concat(owner.launchArgs));
        }
        onStatusChanged: {
            if (status === Loader.Error && owner.requestState) {
                const token = owner.requestState.id;
                Qt.callLater(function() { owner.finishWithoutWorker(token,"FAILED"); });
            }
        }
        sourceComponent: Component {
            Item {
                property string token: ""
                function launch(args) { worker.exec({command:args}); }
                function stop() { worker.running = false; }
                function collectedOutput() { return String(out.text || ""); }
                function collectedError() { return String(err.text || ""); }
                Process {
                    id: worker
                    stdout: StdioCollector {
                        id: out
                        onStreamFinished: owner.observe(parentToken.token,"stdout",null)
                    }
                    stderr: StdioCollector {
                        id: err
                        onStreamFinished: owner.observe(parentToken.token,"stderr",null)
                    }
                    onExited: function(code,exitStatus) {
                        owner.observe(parentToken.token,"exit",{code:Number(code),normal:Number(exitStatus)===0});
                    }
                }
                id: parentToken
            }
        }
        }
    }
}
