.pragma library

// AppControl donor identity compatibility, not a new universal identity schema.
// These helpers turn existing provider-owned process/metric/monitor values into
// legacy favorite keys. They DO NOT discover processes, authorize kills,
// mutate FavoritesStore, infer current liveness, or execute commands.
//
// Preserve original byte-level key formats. In particular, HUNTER rechecks
// task|<encoded comm identity> directly against FavoritesStore.favoriteKeys.

function sourceItem(entry) {
    if (entry && entry._favoriteRecord)
        return entry._sourceItem;
    return entry;
}

function taskIdentity(entry) {
    const source = sourceItem(entry) || entry;
    if (!source)
        return "";

    const comm = String(source.comm || source.name || source.label || "").trim();
    if (comm)
        return comm.toLowerCase();

    const args = String(source.args || "").trim();
    if (!args)
        return "";

    const first = args.split(/\s+/)[0] || "";
    const pieces = first.split("/");
    return String(pieces[pieces.length - 1] || first).toLowerCase();
}

function taskKey(entry) {
    const identity = taskIdentity(entry);
    return identity ? "task|" + encodeURIComponent(identity) : "";
}

function taskIdentityFromKey(key) {
    const raw = String(key || "");
    if (raw.indexOf("task|") !== 0)
        return "";
    try { return decodeURIComponent(raw.slice(5)); }
    catch (error) { return ""; }
}

function taskMetricKey(entry, metricId) {
    const identity = taskIdentity(entry);
    const id = String(metricId || "").trim().toLowerCase();
    if (!identity || !id)
        return "";
    return "taskmetric|" + encodeURIComponent(identity)
           + "|" + encodeURIComponent(id);
}

function taskMetricData(key) {
    const raw = String(key || "");
    if (raw.indexOf("taskmetric|") !== 0)
        return null;
    const parts = raw.split("|");
    if (parts.length < 3)
        return null;
    try {
        return {
            identity: decodeURIComponent(parts[1]),
            metricId: decodeURIComponent(parts.slice(2).join("|"))
        };
    } catch (error) { return null; }
}

// The original host obtains modeName from selectedControlModeIndex, not from
// the entry. Keep that host decision external, and accept only original modes.
function monitorBoxKey(entry, boxId, modeName) {
    if (!entry || !entry.id || !boxId)
        return "";
    if (modeName !== "thermal" && modeName !== "system")
        return "";
    return "watchbox|"
           + modeName
           + "|"
           + encodeURIComponent(String(entry.id))
           + "|"
           + encodeURIComponent(String(boxId));
}

function hasMonitorBoxFavorite(entry, modeName, keys) {
    if (!entry || !entry.id)
        return false;
    if (modeName !== "thermal" && modeName !== "system")
        return false;
    const prefix = "watchbox|"
                   + modeName
                   + "|"
                   + encodeURIComponent(String(entry.id))
                   + "|";

    for (let i = 0; i < keys.length; i++) {
        if (String(keys[i] || "").indexOf(prefix) === 0)
            return true;
    }
    return false;
}

// Mode numbers and app/RUN provider identity remain host-owned.
function keyFor(entry, modeIndex, modeIds, appKey, runKey) {
    if (!entry)
        return "";

    if (entry._favoriteRecord && entry._favoriteKey)
        return entry._favoriteKey;

    if (modeIndex === modeIds.apps)
        return appKey(entry);

    if (modeIndex === modeIds.run)
        return runKey(entry);

    if (modeIndex === modeIds.thermal && entry.id)
        return "thermal|" + encodeURIComponent(String(entry.id));

    if (modeIndex === modeIds.system && entry.id)
        return "system|" + encodeURIComponent(String(entry.id));

    if (modeIndex === modeIds.kill && entry._taskRecord)
        return taskKey(entry);

    // WINDOWS and any remaining placeholders include the mode index so
    // identical temporary labels remain distinct until those modes get
    // their real stable identities.
    const label = String(entry.label || entry.name || "");

    if (!label)
        return "";

    return "mode:" + modeIndex + ":" + label;
}

// Preferred-action identities only. Provider callbacks are lazy and host-owned;
// an identity is never evidence of availability or permission to execute.
function detailContextKey(entry, isApplication, isRun, appKeyFor, runKeyFor) {

    if (!entry)
        return "";

    if (isApplication()) {
        const appEntry = sourceItem(entry) || entry;
        const appKey = appKeyFor(appEntry);

        return appKey
               ? "app|" + encodeURIComponent(appKey)
               : "";
    }

    if (isRun()) {
        const runEntry = sourceItem(entry) || entry;
        const runKey = runKeyFor(runEntry);

        return runKey
               ? "run|" + encodeURIComponent(runKey)
               : "";
    }

    return "";
}

function detailActionId(entry, actionIndex, desktopActions, isRun, isApplication, actionsFor) {

    if (!entry || actionIndex < 0)
        return "";

    if (isRun()) {
        if (actionIndex === 0)
            return "run";
        if (actionIndex === 1)
            return "kitty";
        if (actionIndex === 2)
            return "float";
        if (actionIndex === 3)
            return "fullscreen";
        if (actionIndex === 4)
            return "toolbox";
        if (actionIndex === 5)
            return "kill";

        return "";
    }

    if (!isApplication())
        return "";

    const appEntry = sourceItem(entry) || entry;
    const actions = desktopActions === undefined
        ? actionsFor(appEntry) : desktopActions;
    const desktopCount = actions.length;

    if (actionIndex === 0)
        return "launch";

    if (appEntry._hiddenCommand) {
        if (actionIndex === 1) return "hidden-kitty";
        if (actionIndex === 2) return "hidden-float";
        if (actionIndex === 3) return "hidden-fullscreen";
        if (actionIndex === 4) return "hidden-bottles";
        if (actionIndex === 5) return "hidden-toolbox";
        if (actionIndex === 6) return "hidden-kill";
        return "";
    }

    if (actionIndex === desktopCount + 1)
        return "bottles";

    if (actionIndex === desktopCount + 2)
        return "toolbox";

    if (actionIndex === desktopCount + 3)
        return "mute-app";

    if (actionIndex === desktopCount + 4)
        return "restart-app";

    if (actionIndex === desktopCount + 5)
        return "freeze-app";

    if (actionIndex === desktopCount + 6)
        return "kill";

    const desktopIndex = actionIndex - 1;

    if (desktopIndex < 0 || desktopIndex >= desktopCount)
        return "";

    const action = actions[desktopIndex];

    if (action && action._appControlBuiltin)
        return "builtin|" + String(action._appControlBuiltin);

    return "desktop|"
           + encodeURIComponent(
                 String(
                     action && action.name
                     ? action.name
                     : desktopIndex
                 )
             );
}

function detailKey(context, actionId) {

    if (!context || !actionId)
        return "";

    return context + "|" + actionId;
}

// Local membership queries. Lazy key readers preserve the original QML
// dependencies: no general-membership read when a watch already exists.
function hasTaskMetricFavorite(identity, keysFor) {
    if (!identity)
        return false;
    const prefix = "taskmetric|" + encodeURIComponent(identity) + "|";
    const keys = keysFor();
    for (let i = 0; i < keys.length; i++) {
        if (String(keys[i] || "").indexOf(prefix) === 0)
            return true;
    }
    return false;
}

function hasTaskFavorites(metricKeys, keysFor) {
    if (metricKeys.length > 0)
        return true;
    const keys = keysFor();
    for (let i = 0; i < keys.length; i++) {
        if (String(keys[i] || "").indexOf("task|") === 0)
            return true;
    }
    return false;
}

function hasMonitorFavorites(monitorKeys, keysFor) {
    if (monitorKeys.length > 0)
        return true;
    const keys = keysFor();
    for (let i = 0; i < keys.length; i++) {
        const key = String(keys[i] || "");
        if (key.indexOf("thermal|") === 0 || key.indexOf("system|") === 0)
            return true;
    }
    return false;
}

// Selection only. A stored preferred identity is not permission to execute.
// Snapshot callbacks run only for a relevant context; duplicate actions retain
// the first matching action index, with availability checked by the host.
function preferredActionIndex(context, keys, knownCount, countFor, actionsFor, idFor) {
    if (!context)
        return -1;
    const prefix = context + "|";
    let relevant = false;
    for (let i = 0; i < keys.length; i++) {
        if (String(keys[i]).indexOf(prefix) === 0) {
            relevant = true;
            break;
        }
    }
    if (!relevant)
        return -1;
    const count = knownCount === undefined ? countFor() : knownCount;
    const actions = actionsFor();
    for (let i = 0; i < count; i++) {
        const id = idFor(i, actions);
        if (id && keys.indexOf(prefix + id) !== -1)
            return i;
    }
    return -1;
}
