import QtQuick
import Quickshell

ShellRoot {
    id: rootShell
    property int built: 0
    LazyWidgetHost {
        id: host
        widgetId: "fx"
        component: Component {
            QtObject {
                id: win
                property bool menuOpen: false
                property int opens: 0
                Component.onCompleted: rootShell.built++
                function open() { opens++; menuOpen = true }
                function close() { menuOpen = false }
            }
        }
    }
    LazyWidgetHost { id: prewarmHost; widgetId: "warm"
        component: Component { QtObject { property bool menuOpen: false } } }
    LazyWidgetHost {
        id: asyncHost
        asynchronousFirstOpen: true
        component: Component { QtObject {
            property bool menuOpen: false
            property int opens: 0
            function open() { opens++; menuOpen = true }
            function close() { menuOpen = false }
        } }
    }
    LazyWidgetHost {
        id: firstOpenHost
        asynchronousFirstOpen: true
        component: Component { QtObject {
            property bool menuOpen: false
            property int opens: 0
            function open() { opens++; menuOpen = true }
        } }
    }
    LazyWidgetHost {
        id: coldNamedHost
        widgetId: "shelved"
        component: Component { QtObject {
            property bool menuOpen: false
            function open() { menuOpen = true }
            function close() { menuOpen = false }
        } }
    }
    Timer {
        id: settle
        interval: 50; repeat: true
        onTriggered: {
            if (!asyncHost.built || asyncHost.coldHandoffPending || !firstOpenHost.built || firstOpenHost.coldHandoffPending) return;
            stop();
            rootShell.check("cold open invokes actual window open exactly once", firstOpenHost.menuOpen && firstOpenHost.window.menuOpen && firstOpenHost.window.opens === 1);
            rootShell.check("close survives natural async completion", !asyncHost.menuOpen && !asyncHost.window.menuOpen && asyncHost.window.opens === 0);
            asyncHost.open();
            rootShell.check("reopen calls window open exactly once", asyncHost.menuOpen && asyncHost.window.opens === 1);
            Qt.quit();
        }
    }
    function check(name, ok) { console.warn((ok ? "PASS " : "FAIL ") + name) }
    Component.onCompleted: check("unbuilt at startup", host.window === null && rootShell.built === 0 && !host.everOpened)
    Timer { interval: 200; running: true; onTriggered: rootShell.runChecks() }
    function runChecks() {
        check("still unbuilt before first open", host.window === null && rootShell.built === 0 && !host.everOpened)
        check("prewarm env builds", prewarmHost.window !== null)
        check("named startup cold wins over prewarm", coldNamedHost.startupCold && !coldNamedHost.prewarmed && coldNamedHost.window === null)
        check("partial ID does not override prewarm", !prewarmHost.startupCold)
        coldNamedHost.toggle()
        const previouslyColdWindow = coldNamedHost.window
        check("normal dock toggle opens prewarm-suppressed host", previouslyColdWindow !== null && previouslyColdWindow.menuOpen)
        coldNamedHost.close()
        check("cold override never unloads an opened window", !coldNamedHost.menuOpen && coldNamedHost.window === previouslyColdWindow)
        host.menuOpen = true
        check("open by menuOpen builds synchronously", host.window !== null && rootShell.built === 1)
        check("host->window sync", host.window.menuOpen === true)
        host.window.close()
        check("window->host sync on close", host.menuOpen === false)
        host.toggle()
        check("toggle uses window open()", host.menuOpen === true && host.window.opens === 1)
        host.window.menuOpen = false
        check("window write mirrors to host", host.menuOpen === false)
        host.menuOpen = true; host.menuOpen = false
        check("never torn down", host.window !== null && rootShell.built === 1 && host.everOpened)
        const r = host.withWindow(function(w) { return w.opens })
        check("withWindow returns action result", r === 1 && rootShell.built === 1)
        asyncHost.open()
        check("cold click records intent", asyncHost.menuOpen)
        asyncHost.close()
        firstOpenHost.open()
        settle.start()
    }
}
