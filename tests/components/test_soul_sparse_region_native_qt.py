#!/usr/bin/env python3
"""Actual native Qt Canvas tile RGBA readback, no source image or board raster."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
app=QGuiApplication([])
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).resolve().parents[1]/"fixtures"/"SoulSparseRegionNative.qml")))
assert engine.rootObjects()
root=engine.rootObjects()[0]
for _ in range(400):
    if root.property("complete"):break
    QTest.qWait(50)
assert root.property("complete") and root.property("result").startswith("PASS"),root.property("result")
print("SOUL_SPARSE_REGION_NATIVE",root.property("result"))
