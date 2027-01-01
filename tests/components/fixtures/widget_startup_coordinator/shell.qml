import QtQuick
import Quickshell

ShellRoot {
    id: fixture
    property int jobCalls: 0
    property int phase: 0
    QtObject { id: outputToken }
    QtObject { id: record; property int mounts: 0 }
    Window { id: topWindow; width: 20; height: 20; visible: true; color: "red" }
    Window { id: bottomWindow; width: 20; height: 20; visible: false; color: "blue" }
    QtObject {
        id: topPanel
        property var contentItem: topWindow.contentItem
        property var screen: outputToken
        property bool backingWindowVisible: topWindow.visible
    }
    QtObject {
        id: bottomPanel
        property var contentItem: bottomWindow.contentItem
        property var screen: outputToken
        property bool backingWindowVisible: bottomWindow.visible
    }
    AppControlColdHost {
        id: host
        sourceUrl: Qt.resolvedUrl("Mount.qml")
        shellBindings: record
    }
    AppControlColdHost {
        id: missing
        sourceUrl: Qt.resolvedUrl("Missing.qml")
        shellBindings: record
    }
    WidgetStartupCoordinator {
        id: gate
        topPanel: topPanel
        bottomPanel: bottomPanel
        targetOutput: outputToken
        prepareJobs: [function() { fixture.jobCalls++; host.prepare(); missing.prepare(); }]
    }
    WidgetLifecycleTiming {
        widgetId: "fixture"
        opened: bottomWindow.visible
        panel: bottomPanel
    }
    function check(condition, label) {
        console.info((condition ? "STARTUP_PASS " : "STARTUP_FAIL ") + label);
        if (!condition) Qt.quit();
        return condition;
    }
    Timer {
        interval: 250
        repeat: true
        running: true
        onTriggered: {
            if (fixture.phase === 0) {
                if (!fixture.check(fixture.jobCalls === 0 && !gate.released, "one rail cannot start preparation")) return;
                bottomWindow.visible = true;
                fixture.phase++; return;
            }
            if (fixture.phase === 1) {
                if (!gate.released || !host.pendingComponent || host.pendingComponent.status !== Component.Ready || missing.pendingComponent) return;
                if (!fixture.check(fixture.jobCalls === 1 && gate.topPainted && gate.bottomPainted && gate.milestones.some(row=>row.id==="event-loop") && gate.milestones.some(row=>row.id==="rails-ready"), "both submitted rails release one job; real monotonic milestones")) return;
                if (!fixture.check(!host.window && !host.pendingIncubator && record.mounts === 0, "compile-only prepare does not construct a window")) return;
                if (!fixture.check(!missing.failed, "speculative failure does not block first open")) return;
                host.toggle(); missing.toggle();
                fixture.phase++; return;
            }
            if (!host.window || !missing.failed) return;
            if (!fixture.check(host.window.menuOpen && record.mounts === 1, "real request mounts prepared component exactly once")) return;
            if (!fixture.check(missing.showPlaceholder, "real failure reports on demand")) return;
            bottomWindow.visible = false;
            host.close();
            if (!fixture.check(fixture.jobCalls === 1 && !host.window.menuOpen, "no replay on close")) return;
            Qt.quit();
        }
    }
    Timer { interval: 10000; running: true; onTriggered: { console.error("STARTUP_FAIL timeout"); Qt.quit(); } }
}
