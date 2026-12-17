.pragma library

// Presentation only: ps already provides a flattened command line. Do not
// search arbitrary arguments or read procfs again. Chromium child switches
// must lead the existing command text and agree with its recognized comm.
var browserNames = {
    brave: "Brave", "brave-browser": "Brave", chromium: "Chromium",
    "chromium-browser": "Chromium", chrome: "Chrome",
    "google-chrome": "Chrome", "google-chrome-stable": "Chrome",
    msedge: "Edge", "microsoft-edge": "Edge"
};
var childRoles = {
    renderer: "RENDERER", "gpu-process": "GPU", utility: "UTILITY", zygote: "ZYGOTE"
};
var utilityRoles = {
    "network.mojom.NetworkService": "NETWORK",
    "audio.mojom.AudioService": "AUDIO",
    "storage.mojom.StorageService": "STORAGE",
    "video_capture.mojom.VideoCaptureService": "VIDEO CAPTURE",
    "data_decoder.mojom.DataDecoderService": "DATA DECODER"
};
function lookup(values, key) {
    return Object.prototype.hasOwnProperty.call(values,key) ? values[key] : "";
}
// The managed desktop package uses this exact binary for its root and
// Electron children. Browser title, basename alone and PWA names do not qualify.
function appFamily(comm, binary) {
    if (comm === "ChatGPT")
        return binary === "/usr/lib/chatgpt/ChatGPT" ? "ChatGPT" : "";
    const family = lookup(browserNames,comm.toLowerCase());
    const exe = binary.slice(binary.lastIndexOf("/") + 1).toLowerCase();
    return family && lookup(browserNames,exe) === family ? family : "";
}
function appName(row) {
    const value = typeof row.name === "string" && row.name.trim() ? row.name
        : typeof row.comm === "string" ? row.comm : "";
    const display = value.startsWith("/") ? value.slice(value.lastIndexOf("/") + 1) : value;
    const cleaned = display.slice(0,64).replace(/[\x00-\x1f\x7f-\x9f\u202a-\u202e\u2066-\u2069]/g,"?").trim();
    if (!cleaned) return "PROCESS";
    return lookup(browserNames,cleaned.toLowerCase()) || cleaned;
}
function knownRole(row) {
    const comm = typeof row.comm === "string" ? row.comm : "";
    if (!comm || typeof row.args !== "string" || row.censusLean) return "";
    const args = row.args.slice(0,768);
    if (/[\x00-\x1f\x7f]/.test(args)) return "";
    // Only inspect the executable and the very first switches. Ordinary
    // page/profile arguments, values containing a flag, and loose substrings
    // must never become evidence. A truncated token does not count as whole.
    const fields = /^\s*([^\s"'<>]+) +--type=([a-z-]+)(?= |$)(?: +--utility-sub-type=([\w.]+)(?= |$))?/.exec(args);
    if (!fields || (row.args.length > args.length && fields[0].length === args.length)) return "";
    if (/ +-{2}(?:type|utility-sub-type)=/.test(args.slice(fields[0].length))) return "";
    if (!appFamily(comm, fields[1])) return "";
    const role = lookup(childRoles,fields[2]);
    if (fields[3] && fields[2] !== "utility") return "";
    return fields[2] === "utility" && fields[3] ? lookup(utilityRoles,fields[3]) || role : role;
}
function presentation(row, allowExistingArgs) {
    const source = row || {};
    const pid = Number.isSafeInteger(source.pid) && source.pid > 0 ? "PID " + source.pid : "PID ?";
    const role = allowExistingArgs ? knownRole(source) : "";
    const name = appName(source);
    return {label:name + " // " + (role || pid), secondary:role ? pid : ""};
}

function observedApp(row) {
    if (!row || !Number.isSafeInteger(row.pid) || row.pid <= 1
        || !Number.isSafeInteger(row.startTicks) || row.startTicks <= 0
        || typeof row.comm !== "string" || typeof row.args !== "string") return "";
    const binary = /^\s*([^\s"'<>]+)(?= |$)/.exec(row.args.slice(0,768));
    return binary ? appFamily(row.comm, binary[1]) : "";
}

// Scope family recognizers to evidence they know. No arbitrary process-name
// grouping, shell ancestry, sort by aggregated RSS, or control inheritance.
function appFolders(rows, graph, nowMs) {
    const source = Array.isArray(rows) ? rows : [];
    const topology = Array.isArray(graph) ? graph : [];
    const byPid = new Map(), recognized = new Map(), listed = new Map();
    for (const row of topology) {
        if (!row || !Number.isSafeInteger(row.pid)) continue;
        if (byPid.has(row.pid)) byPid.set(row.pid,null);
        else byPid.set(row.pid,row);
        // The existing KILL census supplies lineage and its sample time.
        // Keep lean, incomplete and stale snapshots out of grouping.
        if (!Number.isFinite(nowMs) || !Number.isFinite(row.cpuParsedAtMs)
                || row.cpuParsedAtMs <= 0 || row.cpuParsedAtMs > nowMs
                || nowMs-row.cpuParsedAtMs>12000 || row.censusLean) continue;
        const browser = observedApp(row);
        if (browser) recognized.set(row,{browser,role:knownRole(row)});
    }
    const current = new Map();
    for (const row of source) {
        if (!row || !Number.isSafeInteger(row.pid)) continue;
        if (current.has(row.pid)) current.set(row.pid,null);
        else current.set(row.pid,row);
    }
    for (const row of current.values()) {
        if (!row) continue;
        const proof = byPid.get(row.pid);
        if (recognized.has(proof) && proof.startTicks===row.startTicks
                && proof.comm===row.comm && observedApp(row)===recognized.get(proof).browser)
            listed.set(proof,row);
    }
    const rootFor = new Map(), folders = new Map();
    for (const [node,row] of listed) {
        const evidence = recognized.get(node);
        if (!evidence.role || knownRole(row)!==evidence.role) continue;
        let step = node, root = null;
        const seen = new Set([node.pid]);
        for (let depth=0; depth<24; ++depth) {
            const parent = byPid.get(step.ppid), proof = recognized.get(parent);
            if (!proof || proof.browser!==evidence.browser || seen.has(parent.pid)
                    || parent.cpuParsedAtMs!==node.cpuParsedAtMs
                    || parent.startTicks > step.startTicks) break;
            seen.add(parent.pid);
            if (!proof.role) {
                const candidate = listed.get(parent);
                if (candidate && !/(?:^|\s)--type(?:=|\s|$)/.test(parent.args)
                        && !/(?:^|\s)--type(?:=|\s|$)/.test(candidate.args)) root=candidate;
                break;
            }
            step=parent;
        }
        if (!root) continue;
        if (!folders.has(root)) folders.set(root,{_memoryGroupHeader:true,
            key:root.pid + ":" + root.startTicks, app:evidence.browser, pid:root.pid,
            listed:[root]});
        folders.get(root).listed.push(row);
        rootFor.set(row,root);
    }
    const emitted = new Set(), output = [];
    for (const row of source) {
        const root = rootFor.get(row) || row;
        const folder = folders.get(root);
        if (!folder) output.push(row);
        else if (!emitted.has(folder)) {
            emitted.add(folder);
            output.push(folder);
        }
    }
    return output;
}

/** Display process families without granting app/window ownership. */
function displayFolders(rows, graph, now) {
    const appGroups = appFolders(rows, graph, now);
    if (!Array.isArray(graph) || !Number.isFinite(now)) return appGroups;

    // A verified app folder takes precedence. Only the independently listed
    // process rows are available to the generic view, not an entire subtree.
    const listed = new Map(), census = new Map();
    for (const row of appGroups) {
        if (!row || row._memoryGroupHeader || !Number.isSafeInteger(row.pid)) continue;
        listed.set(row.pid, listed.has(row.pid) ? null : row);
    }
    for (const proof of graph) {
        if (!proof || !listed.has(proof.pid)) continue;
        census.set(proof.pid, census.has(proof.pid) ? null : proof);
    }
    function current(pid) {
        const row = listed.get(pid), proof = census.get(pid);
        if (!sameProcess(row, proof) || proof.censusLean
                || typeof proof.user !== "string" || !proof.user
                || !Number.isFinite(proof.cpuParsedAtMs) || proof.cpuParsedAtMs <= 0
                || now < proof.cpuParsedAtMs || now - proof.cpuParsedAtMs > 12000
                || (Number.isSafeInteger(row.ppid) && row.ppid !== proof.ppid))
            return null;
        return proof;
    }

    const redirects = new Map();
    for (const pid of listed.keys()) {
        const child = current(pid);
        if (!child || !Number.isSafeInteger(child.ppid) || child.ppid < 2 || child.ppid === pid)
            continue;
        const parent = current(child.ppid);
        // Strict ordering for the generic edge: equal tick resolution here
        // cannot prove ordering and also cannot be used to form a cycle.
        // Do not collapse init/session-level roots or cross-account launches.
        if (!parent || parent.startTicks >= child.startTicks || parent.ppid <= 1
                || !Number.isSafeInteger(parent.ppid) || parent.ppid === parent.pid
                || parent.cpuParsedAtMs !== child.cpuParsedAtMs || parent.user !== child.user)
            continue;
        redirects.set(pid, parent.pid);
    }

    const childrenFor = new Map(), descendants = new Map(), folderFor = new Map();
    for (const [pid, parentPid] of redirects) {
        if (!childrenFor.has(parentPid)) childrenFor.set(parentPid, []);
        childrenFor.get(parentPid).push(pid);
    }
    for (const pid of childrenFor.keys()) {
        if (redirects.has(pid)) continue;
        const root = listed.get(pid);
        const nodes = [];
        function visit(parent, depth) {
            nodes.push({row: listed.get(parent), depth});
            if (nodes.length > 10 || depth > 5) return;
            for (const child of childrenFor.get(parent) || []) {
                visit(child, depth + 1);
                if (nodes.length > 10 || nodes[nodes.length - 1].depth > 5) break;
            }
        }
        visit(pid, 0);
        // An expansive supervisory tree stays flat. A linked, compact tree
        // gets one folder; direct children appear beneath their real parent.
        if (nodes.length > 10 || nodes.some(node => node.depth > 5)) continue;
        folderFor.set(pid, {_memoryGroupHeader:true, processFamily:true,
            key:"family:" + root.pid + ":" + root.startTicks,
            app:appName(root), pid:root.pid,
            listed:nodes.map(node => node.row), processDepths:nodes.map(node => node.depth)});
        for (const entry of nodes.slice(1)) descendants.set(entry.row.pid, pid);
    }
    const seen = new Set();
    const output = [];
    for (const row of appGroups) {
        const folder = row && !row._memoryGroupHeader
            ? folderFor.get(descendants.get(row.pid) || row.pid) : null;
        if (!folder) output.push(row);
        else if (!seen.has(folder)) {
            seen.add(folder);
            output.push(folder);
        }
    }
    return output;
}

function visibleProcesses(folders, expandedKey) {
    const output=[];
    for (const item of folders) {
        output.push(item);
        if (item && item._memoryGroupHeader && item.key===expandedKey) {
            for (let i = 0; i < item.listed.length; ++i) {
                const row = item.listed[i];
                output.push(item.processFamily
                    ? Object.assign({}, row, {_memoryProcessDepth: item.processDepths[i]})
                    : row);
            }
        }
    }
    return output;
}

function windowCandidates(entry, graph, windows, now) {
    if (!entry || !Number.isSafeInteger(entry.pid) || entry.pid <= 1
        || !Number.isSafeInteger(entry.startTicks) || entry.startTicks <= 0
        || typeof entry.comm !== "string" || !entry.comm
        || !Array.isArray(graph) || !Array.isArray(windows) || !Number.isFinite(now))
        return [];
    const processes = graph.filter(row => row && row.pid === entry.pid);
    if (processes.length !== 1) return [];
    const live = processes[0];
    if (live.comm !== entry.comm || live.startTicks !== entry.startTicks
        || !Number.isFinite(live.cpuParsedAtMs) || live.cpuParsedAtMs <= 0
        || now < live.cpuParsedAtMs || now - live.cpuParsedAtMs > 12000)
        return [];
    const seen = new Set(), dupe = new Set(), candidates = [];
    for (const win of windows) {
        if (!win || !Number.isSafeInteger(win.id) || win.id <= 0) continue;
        if (seen.has(win.id)) dupe.add(win.id);
        seen.add(win.id);
        if (win.pid === entry.pid) candidates.push(win);
    }
    return candidates.filter(win => !dupe.has(win.id));
}

function escapedInk(value) {
    return String(value ?? "").replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;");
}
function inkSpan(value, ink) {
    return '<font color="' + ink + '">' + escapedInk(value) + '</font>';
}
function measurementInk(value, magenta) {
    const tokens = /(\d+|[.,](?=\d)|\/+|%|\b(?:[KMGTPE]i?B|B|RSS)\b)/g;
    return String(value ?? "").split(tokens).map((part, i) => {
        if (i % 2 === 0) return escapedInk(part);
        return inkSpan(part, /^\d+$|^RSS$/.test(part) ? magenta : "#ffffff");
    }).join("");
}
function processInk(value, magenta) {
    const raw = String(value ?? "");
    const ending = /(?:^| \/\/ )(PID) (\d+|\?)$/.exec(raw);
    const slashes = s => escapedInk(s).replace(/\/+/g, run => inkSpan(run, "#ffffff"));
    if (!ending) return slashes(raw);
    const pidStart = ending.index + ending[0].indexOf("PID");
    return slashes(raw.slice(0,pidStart)) + inkSpan("PID",magenta)
        + " " + inkSpan(ending[2],"#ffffff");
}

function sameProcess(a, b) {
    return !!a && !!b && Number.isSafeInteger(a.pid) && a.pid > 1
        && Number.isSafeInteger(a.startTicks) && a.startTicks > 0
        && typeof a.comm === "string" && !!a.comm
        && a.pid === b.pid && a.startTicks === b.startTicks && a.comm === b.comm;
}
function helperAppOwner(entry, rows, graph, now) {
    for (const folder of appFolders(rows, graph, now)) {
        if (!folder || !folder._memoryGroupHeader) continue;
        const root = folder.listed[0];
        if (!sameProcess(root, entry)
                && folder.listed.slice(1).some(child => sameProcess(child, entry)))
            return root;
    }
    return null;
}
