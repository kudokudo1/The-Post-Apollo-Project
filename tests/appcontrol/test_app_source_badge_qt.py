#!/usr/bin/env python3
"""Native source metadata ink is independent of app title and artwork."""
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
engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("app_source_badge_harness.qml").resolve())))
assert engine.rootObjects()
window=engine.rootObjects()[0];QTest.qWait(300)
def find(name,root=None):
    pending=[root if root is not None else window.contentItem()]
    while pending:
        i=pending.pop()
        if i.objectName()==name:return i
        pending.extend(i.childItems())
    raise AssertionError(name)
def grab(i):
    g=i.grabToImage();QTest.qWait(100);im=g.image()
    assert not im.isNull()
    return im
colors={"APOLLO":("#ed981a","#c74ec7"),
        "FLATPAK":("#c74ec7","#c74ec7"),
        "NORMAL":("#55cfca","#55cfca"),
        "HIDDEN":("#55cfca","#55cfca")}
def hexp(item,prop):return item.property(prop).name().lower()
for label,(ink,glow) in colors.items():
    badge=find("badge_"+label);title=find("title_"+label)
    hashmask=find("appControlAppSourceHash",badge)
    assert title.property("text")=="UNCHANGED APP TITLE" and hexp(title,"color")=="#dcf3fa"
    assert badge.property("text")==label
    assert hexp(badge,"color")==ink and hexp(badge,"sourceGlowColor")==glow
    assert hexp(hashmask,"ink")==glow and hashmask.property("glowActive")
    blur=next(c for c in hashmask.childItems() if c.property("sourceAttached") is not None)
    mask=blur.property("safeSource")
    assert blur.property("sourceAttached") and mask.parentItem()==hashmask and mask.property("text")==label and hexp(mask,"color")==glow and not mask.isVisible()
    # Actual title and crisp badge are separate direct siblings; the mask
    # owns the small label, never the title or a whole-row sample.
    assert badge.parentItem()==title.parentItem() and hashmask.property("glyph")==badge
    lit=grab(badge);title_before=grab(title)
    window.setProperty("glowActive",False);QTest.qWait(70)
    assert not hashmask.property("glowActive") and not blur.property("sourceAttached")
    plain=grab(badge);title_after=grab(title)
    assert title_before==title_after
    assert lit.size()==plain.size()
    expected=tuple(int(ink[i:i+2],16) for i in (1,3,5))
    pixels=[plain.pixelColor(x,y) for y in range(plain.height()) for x in range(plain.width()) if plain.pixelColor(x,y).alpha()>100]
    assert pixels and any(max(abs(a-b) for a,b in zip((p.red(),p.green(),p.blue()),expected))<=3 for p in pixels),label
    if os.environ.get("PA_REQUIRE_BADGE_HASH")=="1":
        halo=[]
        for y in range(lit.height()):
            for x in range(lit.width()):
                a=plain.pixelColor(x,y);b=lit.pixelColor(x,y)
                if a.alpha()<8 and b.alpha()>7:halo.append(b)
        assert halo,(label,"no independent native halo pixels")
        if glow=="#c74ec7":assert any(p.red()>p.green()*1.25 and p.blue()>p.green()*1.25 for p in halo),label
        else:assert any(p.green()>p.red()*1.2 and p.blue()>p.red()*1.2 for p in halo),label
    window.setProperty("glowActive",True);QTest.qWait(70)
    print("SOURCE_BADGE_NATIVE",label,ink,glow,"crisp native pixels and untouched title")
window.setProperty("unavailable",True);QTest.qWait(60)
for label in colors:
    badge=find("badge_"+label)
    assert hexp(badge,"color")=="#dcf3fa" and abs(badge.opacity()-.58)<.02
    assert hexp(badge,"sourceGlowColor")==colors[label][1]
print("APP_SOURCE_BADGE_NATIVE_PASS actual semantic ink, source-local hash, preserved unavailable state")
