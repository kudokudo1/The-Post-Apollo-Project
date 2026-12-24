import QtQuick
import Quickshell

// Keep the native window (and its shader-backed objects) after the first
// successful mount. Only this owner can start or publish a pending mount.
Scope {
    id: host

    required property url sourceUrl
    required property var shellBindings

    property bool menuOpen: false
    readonly property var window: mountedWindow
    readonly property bool presenting: menuOpen || queuedRoutes.length > 0
    readonly property bool showPlaceholder: !mountedWindow && presenting
    readonly property bool failed: loadFailed

    property var mountedWindow: null
    property var queuedRoutes: []
    // At most one mode choice; choosing again replaces it, never queues work.
    property string earlyModeIntent: ""
    function requestEarlyMode(mode) {
        if (!menuOpen || mountedWindow || loadFailed || queuedRoutes.length > 0
                || (mode !== "APPS" && mode !== "FAVORITES"))
            return false;
        earlyModeIntent = mode;
        return true;
    }
    property bool loadFailed: false
    property int buildVersion: 0
    property int presentationVersion: 0
    property var pendingComponent: null
    property var pendingIncubator: null
    property bool mountRequested: false
    property double preparationStarted: 0
    property double mountStarted: 0
    readonly property bool startupCold: String(Quickshell.env("POST_APOLLO_STARTUP_COLD_WIDGETS") || "")
        .split(",").some(value => value.trim() === "appcontrol")
    // Compile-only warm-up: no native window, delegates, or service demand.
    function prepare() {
        if (mountedWindow || pendingComponent || (startupCold && !mountRequested))
            return false;
        loadFailed = false;
        const version = ++buildVersion;
        preparationStarted = Date.now();
        const source = Qt.createComponent(sourceUrl, Component.Asynchronous, host);
        if (!source) {
            fail(version, "could not create component");
            return false;
        }
        pendingComponent = source;
        if (source.status === Component.Loading)
            source.statusChanged.connect(function() { advanceComponent(version, source); });
        else
            advanceComponent(version, source);
        return true;
    }

    onMenuOpenChanged: {
        if (menuOpen) {
            if (!loadFailed)
                build();
        } else {
            cancelRoutes();
            loadFailed = false;
        }
    }

    // Build requests are accepted without opening, including CPU++ and
    // diagnostic prewarm. During a cold mount callers use window or withWindow.
    function build() {
        if (mountedWindow) return mountedWindow;
        mountRequested = true;
        loadFailed = false;
        if (pendingComponent)
            advanceComponent(buildVersion, pendingComponent);
        else
            prepare();
        return mountedWindow;
    }

    function advanceComponent(version, source) {
        if (version !== buildVersion || pendingComponent !== source || pendingIncubator)
            return;
        if (source.status === Component.Error) {
            fail(version, source.errorString());
            return;
        }
        if (source.status !== Component.Ready)
            return;
        if (preparationStarted) {
            console.info("WIDGET_LIFECYCLE // appcontrol // component-ready // ms=" + (Date.now() - preparationStarted));
            preparationStarted = 0;
        }
        if (!mountRequested) return;
        mountStarted = Date.now();
        const incubator = source.incubateObject(host, { shellBindings: shellBindings }, Qt.Asynchronous);
        if (!incubator) {
            fail(version, "could not start incubation");
            return;
        }
        pendingIncubator = incubator;
        incubator.onStatusChanged = function() { advanceIncubator(version, incubator); };
        advanceIncubator(version, incubator);
    }

    function advanceIncubator(version, incubator) {
        if (version !== buildVersion || pendingIncubator !== incubator)
            return;
        if (incubator.status === Component.Error) {
            fail(version, "could not mount window");
            return;
        }
        if (incubator.status !== Component.Ready)
            return;
        const target = incubator.object;
        if (!target) {
            fail(version, "missing mounted window");
            return;
        }
        const routes = queuedRoutes;
        const requestedPresentation = presentationVersion;
        queuedRoutes = [];
        mountedWindow = target;
        console.info("WIDGET_LIFECYCLE // appcontrol // mounted // ms=" + (Date.now() - mountStarted));
        clearPending();
        for (const route of routes) {
            if (requestedPresentation !== presentationVersion)
                break;
            runRoute(route, target);
        }
    }

    function clearPending() {
        const source = pendingComponent;
        pendingComponent = null;
        pendingIncubator = null;
        mountRequested = false;
        preparationStarted = 0;
        if (source)
            source.destroy();
    }

    function fail(version, error) {
        if (version !== buildVersion)
            return;
        // Keep the explicit UI intent so a failed first open has a closeable
        // error surface. Failed routes are not silently replayed on retry.
        const showError = menuOpen || queuedRoutes.length > 0;
        // A speculative compilation failure cannot block a later real open.
        loadFailed = showError;
        cancelRoutes();
        if (showError)
            menuOpen = true;
        clearPending();
        console.warn("APP CONTROL MOUNT FAILED // " + error);
    }

    function runRoute(action, target) {
        try {
            return action(target);
        } catch (error) {
            console.warn("APP CONTROL ROUTE FAILED // " + error);
            return false;
        }
    }

    // On a cold mount true means queued, not that the real window has
    // accepted a saved selection. The callback still performs that check.
    function withWindow(action) {
        if (mountedWindow)
            return runRoute(action, mountedWindow);
        if (queuedRoutes.length >= 16)
            return false;
        // Saved Favorites / CPU routes own exact selections and take precedence.
        earlyModeIntent = "";
        queuedRoutes = queuedRoutes.concat([action]);
        build();
        return !loadFailed;
    }

    function cancelRoutes() {
        earlyModeIntent = "";
        presentationVersion++;
        if (queuedRoutes.length > 0)
            queuedRoutes = [];
    }

    function close() {
        // Hiding only cancels presentation, not this one bounded construction.
        if (menuOpen)
            menuOpen = false;
        else
            cancelRoutes();
    }

    function toggle() {
        if (presenting)
            close();
        else
            menuOpen = true;
    }

    Component.onCompleted: {
        if (!startupCold && String(Quickshell.env("POST_APOLLO_PREWARM_WIDGETS") || "")
                .split(",").some(value => value.trim() === "appcontrol"))
            build();
    }

    Binding {
        target: host.window
        property: "menuOpen"
        value: host.menuOpen
        when: host.window !== null
        restoreMode: Binding.RestoreNone
    }

    Connections {
        target: host.window
        function onMenuOpenChanged() {
            if (host.menuOpen !== host.window.menuOpen)
                host.menuOpen = host.window.menuOpen;
        }
    }
}
