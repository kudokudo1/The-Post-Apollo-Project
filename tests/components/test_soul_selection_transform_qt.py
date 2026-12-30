#!/usr/bin/env python3
"""Render actual Qt Canvas pixel sample and region mask; no compositor guide."""
from pathlib import Path
import os
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest

app=QGuiApplication([])
engine=QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(Path(__file__).resolve().parents[1]/"fixtures"/"SoulSelectionTransformNative.qml")))
assert engine.rootObjects(),"Qt selection transform fixture failed to load"
window=engine.rootObjects()[0]
for _ in range(40):
    if window.property("complete"):
        break
    QTest.qWait(100)
result=window.property("result")
assert window.property("complete") and result.startswith("PASS"),result
print("SOUL_SELECTION_TRANSFORM_NATIVE",result)
