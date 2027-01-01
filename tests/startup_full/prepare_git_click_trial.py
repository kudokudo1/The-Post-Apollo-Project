#!/usr/bin/env python3
"""Inject observations into a disposable source *copy* for the separate click trial.
No source changes to the no-click measurement, no replacement input/owner.
"""
from pathlib import Path
import argparse

HOOK = '''
    Scope {
        id: fullGitClickProbe
        property bool faceAnnounced: false
        property bool dockHandled: false
        property bool controlsAnnounced: false
        property bool dataAnnounced: false
        ElapsedTimer { id: fullGitClock; Component.onCompleted: restartMs() }
        function recordHandler() {
            if (dockHandled) { console.error("FULL_GIT_CLICK_FAIL duplicate handler"); return; }
            dockHandled = true;
            console.info("FULL_GIT_DOCK_HANDLER " + JSON.stringify({wallMs:Date.now(),elapsedMs:fullGitClock.elapsedMs()}));
        }
        function sample() {
            const g = gitHost.window;
            if (!dockHandled || !g || !g.menuOpen || g.activePage !== "git") return;
            if (!controlsAnnounced && g.firstOpenControlsFrame && g.visiblePageControlsReady) {
                controlsAnnounced = true;
                console.info("FULL_GIT_CONTROLS " + JSON.stringify({wallMs:Date.now(),elapsedMs:fullGitClock.elapsedMs()}));
            }
            if (!dataAnnounced && g.firstLocalDataReady && g.benchmarkLocalFixtureSelected) {
                dataAnnounced = true;
                console.info("FULL_GIT_LOCAL_READY " + JSON.stringify({wallMs:Date.now(),elapsedMs:fullGitClock.elapsedMs()}));
            }
        }
        Connections {
            target: gitHost.window
            ignoreUnknownSignals: true
            onTargetChanged: fullGitClickProbe.sample()
            function onFirstOpenControlsFrameChanged() { fullGitClickProbe.sample(); }
            function onFirstLocalDataReadyChanged() { fullGitClickProbe.sample(); }
            function onBenchmarkLocalFixtureSelectedChanged() { fullGitClickProbe.sample(); }
            function onVisiblePageControlsReadyChanged() { fullGitClickProbe.sample(); }
        }
        // Signal observation alone missed actual frame/data ready changes in a
        // native full-root run. Until both actual owner receipts arrive, sample
        // the same predicates at bounded 25ms intervals (click trial only).
        // No load/refresh/activation, and no fake frame or data event.
        Timer {
            interval: 25; repeat: true
            running: fullGitClickProbe.dockHandled
                && (!fullGitClickProbe.controlsAnnounced || !fullGitClickProbe.dataAnnounced)
            onTriggered: fullGitClickProbe.sample()
        }
        Timer {
            interval: 25; repeat: true; running: !fullGitClickProbe.faceAnnounced
            onTriggered: {
                if (!startupCoordinator.railsReported) return;
                const face = shellRoot.widgetLauncherFace(gitButton,shellRoot,false);
                if (!shellRoot.screen || face.width < 1 || face.height < 1) return;
                fullGitClickProbe.faceAnnounced = true;
                if (gitHost.menuOpen || gitHost.window !== null) {
                    console.error("FULL_GIT_CLICK_FAIL Git host was not cold"); return;
                }
                console.info("FULL_GIT_POINTER_FACE " + JSON.stringify({
                    x:Math.round(face.x+face.width/2),y:Math.round(face.y+face.height/2),
                    width:shellRoot.screen.width,height:shellRoot.screen.height
                }));
            }
        }
    }
'''


def patch_copy(root: Path):
    shell=root/"shell.qml"; git=root/"widgets/GitW.qml"
    s=shell.read_text(); g=git.read_text()
    assert "id: startupCoordinator" in s, "Requires measured coordinator from #6380"
    assert "FULL_GIT_POINTER_FACE" not in s and "benchmarkLocalFixtureSelected" not in g
    anchor='    WidgetLifecycleTiming {\n        widgetId: "appcontrol"'
    assert s.count(anchor)==1
    s=s.replace(anchor,HOOK+"\n"+anchor,1)
    handler='                    gitHost.toggle();\n                    shellRoot.reportSyntagmaToggleTime('
    assert s.count(handler)==1, "Exact actual dock toggle handler changed"
    s=s.replace(handler,'                    fullGitClickProbe.recordHandler();\n'+handler,1)
    anchor='    readonly property bool firstLocalDataReady: gitService.available'
    assert g.count(anchor)==1, "Exact actual local data owner changed"
    g=g.replace(anchor,'''    readonly property bool benchmarkLocalFixtureSelected: gitService.repoIsLocal
        && gitService.repoRoot === Quickshell.env("PA_FULL_GIT_FIXTURE_ROOT")
'''+anchor,1)
    shell.write_text(s); git.write_text(g)

if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("--copy",type=Path,required=True);args=p.parse_args()
    if not args.copy.name.startswith("git-click-"):
        raise SystemExit("Only a specifically named disposable click-trial copy may be instrumented")
    patch_copy(args.copy)
