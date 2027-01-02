import QtQuick
import Quickshell
import Quickshell.Io
import qs.components

Scope {
    id: root

    property var specialists: []
    property bool loaded: false
    property bool probing: false
    property bool probeRetiring:false
    readonly property bool refreshAvailable: loaded && !probing && !probeRetiring && !probeProcess.running
    readonly property alias refreshLifecycle: probeLife
    property string probeScope:""
    RepeatOperationLifecycle {id:probeLife}
    function currentProbeScope(){return JSON.stringify(specialists.map(row=>[String(row.id||""),String(row.command||"")]));}
    property string lastError: ""
    property string lastRefreshedAt: ""

    property bool exitSeen: false
    property bool stdoutSeen: false
    property bool stderrSeen: false
    property int exitCode: -1
    property string stdoutText: ""
    property string stderrText: ""

    signal registryLoaded()
    signal presenceRefreshed()

    readonly property int specialistCount: specialists.length
    readonly property int readyCount:
        specialists.filter(function(row) {
            return String((row || {}).presence || "") === "READY";
        }).length
    readonly property int offlineCount:
        specialists.filter(function(row) {
            return String((row || {}).presence || "") === "OFFLINE";
        }).length
    readonly property int unknownCount:
        specialists.filter(function(row) {
            return String((row || {}).presence || "") === "UNKNOWN";
        }).length
    readonly property int callableCount:
        specialists.filter(function(row) {
            const item = row || {};
            return !!item.callable
                && String(item.presence || "") === "READY";
        }).length

    function normalizeRecord(record) {
        const row = record || {};
        const capabilities =
            Array.isArray(row.capabilities)
            ? row.capabilities.map(function(value) {
                  return String(value || "").trim();
              }).filter(function(value) {
                  return value.length > 0;
              })
            : [];

        return {
            id: String(row.id || "").trim(),
            name: String(row.name || row.id || "SPECIALIST").trim(),
            provider: String(row.provider || "UNSPECIFIED").trim(),
            role: String(row.role || "SPECIALIST").trim(),
            kind: String(row.kind || "AGENT").trim(),
            transport: String(row.transport || "UNKNOWN").trim(),
            command: String(row.command || "").trim(),
            assignment: String(row.assignment || "UNASSIGNED").trim(),
            callable: !!row.callable,
            capabilities: capabilities,
            intercomArgs:
                Array.isArray(row.intercomArgs)
                ? row.intercomArgs.map(function(value) {
                      return String(value || "").trim();
                  }).filter(function(value) {
                      return value.length > 0;
                  })
                : [],
            presence: "UNKNOWN",
            endpoint: "",
            lastSeen: ""
        };
    }

    function persistedRecord(record) {
        const row = record || {};

        return {
            id: String(row.id || ""),
            name: String(row.name || ""),
            provider: String(row.provider || ""),
            role: String(row.role || ""),
            kind: String(row.kind || ""),
            transport: String(row.transport || ""),
            command: String(row.command || ""),
            assignment: String(row.assignment || "UNASSIGNED"),
            callable: !!row.callable,
            capabilities:
                Array.isArray(row.capabilities)
                ? row.capabilities.slice()
                : [],
            intercomArgs:
                Array.isArray(row.intercomArgs)
                ? row.intercomArgs.slice()
                : []
        };
    }

    function loadRegistryFromDisk() {
        const raw = String(registryFile.text() || "").trim();

        if (!raw) {
            specialists = [];
            loaded = true;
            lastError = "SPECIALIST REGISTRY EMPTY";
            registryLoaded();
            return;
        }

        try {
            const parsed = JSON.parse(raw);
            const rows =
                parsed && Array.isArray(parsed.specialists)
                ? parsed.specialists
                : [];

            specialists = rows.map(function(row) {
                return root.normalizeRecord(row);
            }).filter(function(row) {
                return String(row.id || "").length > 0;
            });
            loaded = true;
            lastError = "";
            registryLoaded();
        } catch (error) {
            specialists = [];
            loaded = true;
            lastError = "SPECIALIST REGISTRY PARSE ERROR // " + String(error);
            registryLoaded();
        }
    }

    function persistRegistry() {
        registryFile.setText(JSON.stringify({
            version: 1,
            specialists: specialists.map(function(row) {
                return root.persistedRecord(row);
            })
        }, null, 2));
    }

    function specialistAt(index) {
        const requested = Number(index);

        if (requested < 0 || requested >= specialists.length)
            return null;

        return specialists[requested] || null;
    }

    function specialistById(value) {
        const id = String(value || "");

        for (let i = 0; i < specialists.length; ++i) {
            if (String((specialists[i] || {}).id || "") === id)
                return specialists[i];
        }

        return null;
    }

    function updateAssignment(idValue, assignmentValue) {
        const id = String(idValue || "");
        const assignment = String(assignmentValue || "UNASSIGNED").trim();
        const next = specialists.slice();
        let changed = false;

        for (let i = 0; i < next.length; ++i) {
            const row = next[i] || {};

            if (String(row.id || "") !== id)
                continue;

            next[i] = Object.assign({}, row, {
                assignment: assignment || "UNASSIGNED"
            });
            changed = true;
            break;
        }

        if (!changed)
            return false;

        specialists = next;
        persistRegistry();
        return true;
    }

    function refreshPresence() {
        if (!refreshAvailable)
            return false;

        probeScope=currentProbeScope();
        probeLife.begin(probeScope);
        if (specialists.length === 0) {
            probeLife.complete(probeLife.ticket,lastError?"failure":"success");
            lastRefreshedAt = new Date().toLocaleString();
            presenceRefreshed();
            return true;
        }

        probing = true;
        lastError = "";
        exitSeen = false;
        stdoutSeen = false;
        stderrSeen = false;
        exitCode = -1;
        stdoutText = "";
        stderrText = "";

        const args = [
            "bash",
            "-lc",
            [
                'while [ "$#" -ge 2 ]; do',
                '  id="$1"',
                '  cmd="$2"',
                '  shift 2',
                '  if [ -z "$cmd" ]; then',
                '    printf "%s\\tUNKNOWN\\t\\n" "$id"',
                '    continue',
                '  fi',
                '  if resolved="$(command -v "$cmd" 2>/dev/null)"; then',
                '    printf "%s\\tREADY\\t%s\\n" "$id" "$resolved"',
                '  else',
                '    printf "%s\\tOFFLINE\\t\\n" "$id"',
                '  fi',
                'done'
            ].join("\n"),
            "hospital-specialist-probe"
        ];

        for (let i = 0; i < specialists.length; ++i) {
            const row = specialists[i] || {};
            args.push(String(row.id || ""));
            args.push(String(row.command || ""));
        }

        probeProcess.exec(args);
        probeWatchdog.restart();
        return true;
    }

    function maybeFinishProbe() {
        if(!exitSeen || !stdoutSeen || !stderrSeen)return;
        if(probeRetiring){probeRetiring=false;return;}
        if(!probing)return;

        probing = false;
        probeWatchdog.stop();
        const exact=probeLife.ticket;
        if(!exact)return;
        if(exact.scope!==currentProbeScope()){probeLife.invalidate(exact);return;}

        if (exitCode !== 0 || String(stderrText).trim()) {
            lastError = String(
                stderrText
                || stdoutText
                || ("SPECIALIST PROBE EXIT " + exitCode)
            ).trim();
            probeLife.complete(exact,"failure");
            return;
        }

        const presenceById = Object.create(null);
        const rows = String(stdoutText || "").split(/\r?\n/);

        for (let i = 0; i < rows.length; ++i) {
            const line = String(rows[i] || "");

            if (!line)
                continue;

            const parts = line.split("\t");
            const id = String(parts[0] || "").trim();

            if(!id || Object.prototype.hasOwnProperty.call(presenceById,id)
                    || !["READY","OFFLINE","UNKNOWN"].includes(String(parts[1]||"").trim())){
                lastError="SPECIALIST PROBE INVALID ROW";probeLife.complete(exact,"failure");return;
            }

            presenceById[id] = {
                presence: String(parts[1] || "UNKNOWN").trim(),
                endpoint: String(parts[2] || "").trim()
            };
        }

        if (Object.keys(presenceById).length !== specialists.length
                || specialists.some(row=>!Object.prototype.hasOwnProperty.call(presenceById,String(row.id||"")))) {
            lastError="SPECIALIST PROBE INCOMPLETE";probeLife.complete(exact,"failure");return;
        }
        const stamp = new Date().toLocaleString();

        specialists = specialists.map(function(record) {
            const row = record || {};
            const probe =
                presenceById[String(row.id || "")]
                || {
                    presence: "UNKNOWN",
                    endpoint: ""
                };

            return Object.assign({}, row, {
                presence: probe.presence,
                endpoint: probe.endpoint,
                lastSeen: stamp
            });
        });

        lastRefreshedAt = stamp;
        lastError = "";
        probeLife.complete(exact,"success");
        presenceRefreshed();
    }

    FileView {
        id: registryFile

        path: Qt.resolvedUrl("../../hospital-specialists.json")
        blockWrites: true
        atomicWrites: true
        printErrors: false

        onLoaded: root.loadRegistryFromDisk()
    }

    Process {
        id: probeProcess

        stdout: StdioCollector {
            onStreamFinished: {
                root.stdoutText = this.text;
                root.stdoutSeen = true;
                root.maybeFinishProbe();
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                root.stderrText = this.text;
                root.stderrSeen = true;
                root.maybeFinishProbe();
            }
        }

        onExited: function(code, exitStatus) {
            root.exitCode = Number(exitStatus)===0?Number(code):-1;
            root.exitSeen = true;
            root.maybeFinishProbe();
        }
    }

    Timer {
        id: probeWatchdog

        interval: 8000
        repeat: false

        onTriggered: {
            if (!root.probing)
                return;

            root.probeRetiring=probeProcess.running||root.exitSeen||root.stdoutSeen||root.stderrSeen;
            probeLife.complete(probeLife.ticket,"failure");
            root.probing = false;
            root.lastError = "SPECIALIST PRESENCE PROBE TIMEOUT";

            if (probeProcess.running)
                probeProcess.running = false;
        }
    }
}
