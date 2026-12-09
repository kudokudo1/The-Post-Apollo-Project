#!/usr/bin/env python3
"""Experimental one-pass halo versus accepted native shadows; never modifies live UI."""
import os
import tempfile
from pathlib import Path
from itertools import product
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication, QColor
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest

app = QGuiApplication([])
with tempfile.TemporaryDirectory() as tmp:
    stub = Path(tmp) / "Quickshell"
    stub.mkdir()
    (stub / "qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\n")
    (stub / "Stub.qml").write_text("import QtQuick\nItem {}\n")
    engine = QQmlEngine()
    engine.addImportPath(tmp)
    component = QQmlComponent(engine, QUrl.fromLocalFile(str(
        Path(__file__).resolve().with_name("comparison.qml"))))
    assert not component.isError(), component.errorString()
    window = component.create()
    assert isinstance(window, QQuickWindow), component.errorString()

    def grab(combined):
        assert window.setProperty("combined", combined)
        window.requestUpdate()
        QTest.qWait(150)
        image = window.grabWindow()
        assert image.width() == 280 and image.height() == 180
        return image

    cases = [
        ("idle", .40, .07, 3, False),
        ("hover", .50, .09, 3, False),
        ("pressed", .60, .12, 3, False),
        ("open", .86, .22, 3, True),
        ("power-idle", .50, 0., 1, False),
        ("power-hover", .70, 0., 1, False),
        ("power-pressed", .90, 0., 1, False),
        ("power-open", .86, .22, 1, True),
        ("wide-only", 0., .22, 3, False),
        ("tight-only", .60, 0., 3, False),
    ]
    failures = []
    try:
        for (name, tight, wide, spread, opened), size, framed, tint in product(
            cases, ((50, 50), (120, 50), (150, 48)), (False, True),
            ("#00ffff", "#ff00ff", "#ff8800"),
        ):
            for prop, value in dict(tight=tight, wide=wide, tightSpread=spread,
                                    opened=opened, framed=framed, haloColor=QColor(tint),
                                    dockWidth=size[0], dockHeight=size[1]).items():
                assert window.setProperty(prop, value), prop
            legacy, candidate = grab(False), grab(True)
            x0, y0 = (280-size[0])//2, (180-size[1])//2
            max_delta, total, count, interior_delta = 0, 0, 0, 0
            for y in range(y0-21, y0+size[1]+21):
                for x in range(x0-21, x0+size[0]+21):
                    a, b = legacy.pixelColor(x,y).getRgb(), candidate.pixelColor(x,y).getRgb()
                    delta = max(abs(a[i]-b[i]) for i in range(3))
                    max_delta = max(max_delta, delta)
                    total += delta
                    count += 1
                    if x0 <= x < x0+size[0] and y0 <= y < y0+size[1]:
                        interior_delta = max(interior_delta, delta)
            # Experimental parity gate, deliberately strict. Quantization of two
            # blends versus one may differ slightly; no allowance inside face.
            if interior_delta or max_delta > 3 or total/count > .5:
                failures.append((name, size, framed, tint, max_delta, total/count, interior_delta))
        print("Compared", len(cases)*3*2*3, "state/size/border/color combinations")
        for failure in failures[:20]:
            print("PARITY FAILURE:", failure)
        assert not failures, f"{len(failures)} cases exceeded parity tolerance"
    finally:
        window.close()
        window.deleteLater()
        app.processEvents()
print("Compound rear halo parity: PASS")
