#!/usr/bin/env python3
"""Standalone interactive Creation Station palette preview; no shell launch."""
import argparse
from pathlib import Path
import tempfile
import subprocess
import sys

from PySide6.QtCore import QObject, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--capture",type=Path,help="Capture and exit (for verification)")
    options=parser.parse_args()
    app=QGuiApplication([])
    # Only the fixture's existing deferred-component adapter. Do not start
    # Quickshell, mount real layer windows, load user data, audio or services.
    with tempfile.TemporaryDirectory(prefix="creation-palette-preview-") as temp:
        stub=Path(temp)/"Quickshell";stub.mkdir()
        (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
        (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
        (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
        engine=QQmlApplicationEngine();engine.addImportPath(temp)
        engine.load(QUrl.fromLocalFile(str(ROOT/"tests/components/creation_station_mode_rail_native_harness.qml")))
        assert engine.rootObjects()
        window=engine.rootObjects()[0]
        assert isinstance(window,QQuickWindow)
        window.setTitle("Creation Station // isolated Palette preview")
        window.resize(920,380)
        # Read the actual bundled source catalog through the same limited bridge.
        answer=subprocess.run([sys.executable,"-B",str(ROOT/"scripts/hologram/creation_catalog_read.py")],
                              capture_output=True,check=True,timeout=8)
        window.setProperty("paletteCatalogJson",answer.stdout.decode("utf-8"))
        window.setProperty("creationOpen",True)
        if options.capture:
            QTest.qWait(350)
            assert window.findChild(QObject,"creationStationPalettePane")
            return 0 if window.grabWindow().save(str(options.capture)) else 1
        return app.exec()


if __name__=="__main__":
    raise SystemExit(main())
