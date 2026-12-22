import QtQuick
import Quickshell

// Always-resident host for a widget window that is BUILT ON FIRST OPEN and
// never torn down. The host is the single source of truth for menuOpen, so
// bar buttons, IPC and other widgets can read and toggle it before the
// window exists. Code that needs the real window uses host.window (null
// until built) or host.withWindow(action), which builds it on demand.
//
// No teardown: once built, the window lives for the rest of the session.
// Shader-backed Qt5Compat effects crash QtQuick when detached on Qt 6.11
// (QQuickShaderEffectSource::itemChange), so a later unload must only be
// added for widgets whose effects are all window-guarded (Safe* wrappers).
//
// Only hosts already using this component participate. An explicit startup
// shelf/off selection may put their exact IDs in POST_APOLLO_STARTUP_COLD_WIDGETS;
// this overrides POST_APOLLO_PREWARM_WIDGETS for that launch only. It does not
// disable normal opens, change saved widget state, or unload active windows.
Scope {
    id: host

    // The window component. Declared inline in shell.qml so it keeps the
    // shell's id scope.
    property Component component: null
    // Id used by POST_APOLLO_PREWARM_WIDGETS.
    property string widgetId: ""

    property bool asynchronousFirstOpen: false
    property bool menuOpen: false
    property bool coldHandoffPending: false
    // Latches true on the first open (or the first withWindow/build call).
    // Never resets: the window is never unloaded.
    property bool everOpened: false
    function listed(id, setting) {
        return id !== "" && String(setting || "")
            .split(",").some(function(value) { return value.trim() === id; });
    }
    readonly property bool startupCold: host.listed(host.widgetId,
        Quickshell.env("POST_APOLLO_STARTUP_COLD_WIDGETS"))
    readonly property bool prewarmed: !host.startupCold && host.listed(host.widgetId,
        Quickshell.env("POST_APOLLO_PREWARM_WIDGETS"))

    readonly property var window: loader.active ? loader.item : null
    readonly property bool built: loader.active

    onMenuOpenChanged: {
        if (menuOpen && asynchronousFirstOpen && !built) {
            coldHandoffPending = true;
            loader.loading = true;
        }
        else if (menuOpen)
            everOpened = true;
    }

    // Build without opening. Returns the window (synchronous build).
    function build() {
        everOpened = true;
        return loader.item;
    }

    // Build if needed, then run action(window). Returns action's result,
    // or false if the window could not be built.
    function withWindow(action) {
        const target = build();
        if (!target) return false;
        return action(target);
    }

    // Prefer the window's own open/close/toggle so its side effects
    // (keyboard ownership requests, sub-menu resets) are unchanged.
    function open() {
        if (coldHandoffPending) {
            menuOpen = true;
            return;
        }
        if (asynchronousFirstOpen && !built) {
            menuOpen = true;
            return;
        }
        const target = build();
        if (target && typeof target.open === "function") target.open();
        else menuOpen = true;
    }

    function close() {
        if (coldHandoffPending) {
            menuOpen = false;
            return;
        }
        const target = host.window;
        if (target && typeof target.close === "function") target.close();
        else menuOpen = false;
    }

    function toggle() {
        if (menuOpen) close();
        else open();
    }

    LazyLoader {
        id: loader
        // Setting active forces a synchronous load, so build() can return
        // the item immediately.
        active: host.everOpened || host.prewarmed
        component: host.component
        onActiveChanged: {
            if (!active || !host.coldHandoffPending)
                return;
            // Never touch item until fully incubated; closing only cancels
            // the visible intent, not this one bounded warm construction.
            host.everOpened = true;
            Qt.callLater(host.completeColdHandoff);
        }
    }

    function completeColdHandoff() {
        if (!coldHandoffPending || !built)
            return;
        const target = host.window;
        if (menuOpen && target && typeof target.open === "function")
            target.open();
        coldHandoffPending = false;
    }

    // Host -> window. RestoreNone: the window's own writes stand until the
    // host value next changes, and they are mirrored back below.
    Binding {
        target: host.window
        property: "menuOpen"
        value: host.menuOpen
        when: host.built && !host.coldHandoffPending
        restoreMode: Binding.RestoreNone
    }

    // Window -> host: close buttons, Escape, and the window's own
    // open/close functions keep working through the single host value.
    Connections {
        target: host.window
        ignoreUnknownSignals: true
        function onMenuOpenChanged() {
            if (host.window && host.menuOpen !== host.window.menuOpen)
                host.menuOpen = host.window.menuOpen;
        }
    }
}
