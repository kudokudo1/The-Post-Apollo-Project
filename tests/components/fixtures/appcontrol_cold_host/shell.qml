import QtQuick
import Quickshell

ShellRoot {
    id: root
    property int phase: 0
    property var routed: []
    QtObject { id: record; property int mounts: 0 }

    AppControlColdHost {
        id: cancelled
        sourceUrl: Qt.resolvedUrl("Mount.qml")
        shellBindings: record
    }
    AppControlColdHost {
        id: retained
        sourceUrl: Qt.resolvedUrl("OtherMount.qml")
        shellBindings: record
    }
    AppControlColdHost {
        id: missing
        sourceUrl: Qt.resolvedUrl("Missing.qml")
        shellBindings: record
    }
    function must(value, label) {
        if (value) { console.info("APP_COLD_PASS " + label); return true; }
        console.error("APP_COLD_FAIL " + label);
        Qt.quit();
        return false;
    }
    Timer {
        interval: 25
        repeat: true
        running: true
        onTriggered: {
            if (root.phase === 0) {
                if (!root.must(record.mounts === 0 && !cancelled.pendingComponent
                            && !retained.pendingComponent, "closed startup")) return;
                cancelled.toggle();
                if (!root.must(cancelled.showPlaceholder && cancelled.window === null,
                               "cold dock demand presents placeholder")) return;
                if (!root.must(!cancelled.requestEarlyMode("RUN")
                        && cancelled.requestEarlyMode("APPS")
                        && cancelled.requestEarlyMode("FAVORITES")
                        && cancelled.earlyModeIntent === "FAVORITES",
                        "cold mode choice is allowlisted and last choice wins")) return;
                if (!root.must(cancelled.requestEarlyQuery("example")
                        && cancelled.requestEarlyApplication("org.example.App",true)
                        && cancelled.earlyActivation, "explicit early launch is queued")) return;
                const pending = cancelled.pendingComponent;
                cancelled.build();
                if (!root.must(cancelled.withWindow(function(w) {
                    root.routed = root.routed.concat(["cancelled"]); w.menuOpen = true; return true;
                }) && cancelled.pendingComponent === pending, "all cold demand shares owner")) return;
                if (!root.must(cancelled.earlyModeIntent === ""
                        && !cancelled.earlyActivation && cancelled.earlyDesktopId === ""
                        && !cancelled.requestEarlyMode("FAVORITES"),
                        "exact route supersedes early mode choice")) return;
                cancelled.close();
                if (!root.must(!cancelled.showPlaceholder && cancelled.earlyModeIntent === "", "close cancels presentation and mode")) return;
                root.phase++; return;
            }
            if (root.phase === 1) {
                if (!cancelled.window) return;
                if (!root.must(!cancelled.window.menuOpen && !root.routed.length
                            && record.mounts === 1, "late window stays closed and route does not replay")) return;
                const instance = cancelled.window;
                cancelled.toggle();
                if (!root.must(cancelled.window === instance && instance.menuOpen, "warm reopen reuses object")) return;
                instance.menuOpen = false;
                if (!root.must(!cancelled.menuOpen, "native close mirrors to host")) return;
                if (!root.must(retained.withWindow(function(w) {
                    root.routed = root.routed.concat(["one"]);
                    return false;
                }) && retained.withWindow(function(w) {
                    root.routed = root.routed.concat(["two"]);
                    retained.menuOpen = true;
                    return true;
                }), "routes accepted without dropping earlier request")) return;
                retained.build();
                missing.toggle();
                root.phase++; return;
            }
            if (!retained.window || !missing.failed) return;
            if (!root.must(retained.window.menuOpen && root.routed.join(",") === "one,two"
                        && record.mounts === 2, "queued routes execute once in order")) return;
            if (!root.must(missing.showPlaceholder && !missing.window, "failure is visible and no object is published")) return;
            missing.close();
            if (!root.must(!missing.showPlaceholder, "failure surface closes")) return;
            Qt.quit();
        }
    }
}
