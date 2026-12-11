#!/usr/bin/env python3
"""Launch the real TASKS hierarchy pane against a disposable synthetic DB.

No production store, network, local task path or migration option.
Requires a preinstalled PySide6 6.10/6.11 environment.
"""
import argparse
import os
from pathlib import Path
import sys
import tempfile

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--smoke",action="store_true",help="Headless startup/readback/close check")
    args=parser.parse_args()
    if args.smoke:
        os.environ["QT_QPA_PLATFORM"]="offscreen"
        os.environ["QT_QUICK_BACKEND"]="software"
    tests=Path(__file__).resolve().parents[1]
    sys.path[:0]=[str(tests/"fixtures"),str(tests)]
    with tempfile.TemporaryDirectory(prefix="tasks-r3f-preview-") as sandbox:
        root=Path(sandbox)
        # Isolate application-owned config, cache, data and state.
        # Keep XDG_RUNTIME_DIR intact for the actual Wayland connection.
        for key,name in (("XDG_CONFIG_HOME","config"),("XDG_CACHE_HOME","cache"),
                         ("XDG_DATA_HOME","data"),("XDG_STATE_HOME","state")):
            directory=root/name;directory.mkdir(mode=0o700)
            os.environ[key]=str(directory)
        try:
            from PySide6.QtCore import QUrl
            from PySide6.QtGui import QGuiApplication
            from PySide6.QtQml import QQmlComponent,QQmlEngine
            from PySide6.QtQuick import QQuickWindow
        except ImportError as e:
            print("PREVIEW NOT STARTED // PySide6 Qt bindings required:",e,file=sys.stderr)
            return 2
        from TaskHierarchyEditHostR3d4 import Host
        from TaskHierarchyQtBridgeR3f import Bridge
        from test_task_hierarchy_sqlite_r3c2 import baseline
        app=QGuiApplication([])
        app.setApplicationName("Post Apollo TASKS disposable hierarchy preview")
        stub=root/"Quickshell";stub.mkdir()
        (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\n")
        (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
        engine=QQmlEngine();engine.addImportPath(sandbox)
        host=Host(baseline())
        bridge=Bridge(host);engine.rootContext().setContextProperty("fixtureHost",bridge)
        component=QQmlComponent(engine,QUrl.fromLocalFile(str(tests/"fixtures/HierarchyR3d4Harness.qml")))
        window=None
        try:
            window=component.create()
            if not isinstance(window,QQuickWindow):
                raise RuntimeError("QML preview creation failed: "+"; ".join(map(str,component.errors())))
            window.setTitle("POST APOLLO // TASKS HIERARCHY // DISPOSABLE FIXTURE")
            window.setMinimumWidth(280);window.setMinimumHeight(440)
            window.resize(420,720)
            window.show()
            app.processEvents()
            print("TASKS R3f // SYNTHETIC DATABASE ONLY // NO LIVE SAVE",flush=True)
            if args.smoke:
                snapshot=window.property("snapshot")
                snapshot=snapshot.toVariant() if hasattr(snapshot,"toVariant") else snapshot
                assert snapshot==host.snapshot()
                assert window.property("armed") is False
                assert snapshot["writeReady"] is False
                assert snapshot["overall"]["total"]==3
                print("R3f standalone startup and SQLite readback: PASS",flush=True)
                return 0
            return app.exec()
        finally:
            if window is not None:
                window.close();window.deleteLater()
            engine.deleteLater();app.processEvents()
            host.close()

if __name__=="__main__":sys.exit(main())
