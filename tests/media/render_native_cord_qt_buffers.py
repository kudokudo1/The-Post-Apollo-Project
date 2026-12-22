#!/usr/bin/env python3
"""Produce three disposable wl_shm ARGB8888 buffers, NOT commit/presentation ACKs."""
import json
import sys
from pathlib import Path
from PySide6.QtCore import QUrl, Qt
from PySide6.QtGui import QColor, QGuiApplication, QImage
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

WIDTH, HEIGHT = 224, 133

def main(out):
    if sys.byteorder != "little":
        raise SystemExit("Fixture expects little-endian WL_SHM ARGB8888")
    out.mkdir(exist_ok=True)
    app = QGuiApplication([])
    view = QQuickView()
    view.setColor(QColor("transparent"))
    view.setSource(QUrl.fromLocalFile(str(Path(__file__).with_name("NativeCordQtBufferFixture.qml"))))
    if view.errors():
        raise RuntimeError(view.errors())
    root = view.rootObject()
    view.show()
    pixels = []
    for step in range(3):
        root.setProperty("fixtureStep", step)
        for _ in range(40):
            QTest.qWait(16) # Disposable render test, not a live transaction.
            if root.property("paintedStep") == step:
                break
        else:
            raise AssertionError(f"Qt did not paint requested step {step}")
        grab = root.grabToImage()
        for _ in range(40):
            QTest.qWait(16)
            result = grab.image()
            if not result.isNull():
                break
        else:
            raise AssertionError("Qt item did not return an image")
        result = result.convertToFormat(QImage.Format_ARGB32_Premultiplied)
        assert result.width() == WIDTH and result.height() == HEIGHT and result.bytesPerLine() == WIDTH*4
        data = bytes(result.constBits())
        assert len(data) == WIDTH*HEIGHT*4 and data[3] == 0
        dest = out / f"cord-qt-{step}.argb"
        part = dest.with_suffix(".tmp")
        part.write_bytes(data)
        part.replace(dest)
        pixels.append(data)
    assert pixels[0] == pixels[2] and pixels[0] != pixels[1]
    def pix(step, x, y):
        offset = (y*WIDTH+x)*4
        return pixels[step][offset:offset+4]
    refs = {"old":[], "new":[], "mate":[]}
    for old in (0,1):
        label = ("old","new")[old]
        y = (62,112)[old]
        # This row crosses from the mounted port to the cable jacket, not
        # just a distant portion of the path.
        assert all(pix(old,x,y)[3]>=240 for x in range(109,127))
        for x in (109,124,126):
            p=pix(old,x,y)
            assert p[3]==255 and pix(1-old,x,y)[3]==0
            refs[label].append([x,y,*reversed(p[:3])])
        for x in (118,130,145,165,185):
            hits = [y for y in range(48,114)
                    if pix(old,x,y)[3]==255 and pix(1-old,x,y)[3]==0]
            if hits:
                y = hits[len(hits)//2]
                refs[label].append([x,y,*reversed(pix(old,x,y)[:3])])
        assert len(refs[label]) >= 3, refs
    assert all(pix(step,208,y)[3]>=240 for step in (0,1) for y in range(110,129))
    for y in (112,120,126):
        for x in range(202,215):
            if pix(0,x,y)[3]==255 and pix(0,x,y)==pix(1,x,y):
                refs["mate"].append([x,y,*reversed(pix(0,x,y)[:3])])
                break
    assert len(refs["mate"])==3, refs
    (out/"cord-qt-probes.json").write_text(json.dumps(refs)+"\n")
    print("PASS Qt rendered exact old/new/old plug + lead buffers (generated only, not presented)")

if __name__ == "__main__":
    main(Path(sys.argv[1]))
