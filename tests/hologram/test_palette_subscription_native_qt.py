#!/usr/bin/env python3
"""Actual native Qt QML bindings driven by read-only H2b process replies."""
import copy
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QProcess,QTimer,QUrl,Signal,Slot,Qt
from PySide6.QtGui import QColor,QGuiApplication
from PySide6.QtQml import QQmlEngine,QQmlComponent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
SCRIPT=ROOT/"scripts/hologram/profile_store_candidate.py"
sys.path.insert(0,str(SCRIPT.parent))
import profile_store_candidate as owner


class ReadOnlyBridge(QObject):
    """Native fixture transport; only a fixed read-only resolve command."""
    ownerReply=Signal(int,str)
    def __init__(self,root):
        super().__init__()
        self.root=root
        self.pending={}
        self.held=[]
        self.hold=False
        self.observed=[]

    @Slot(int)
    def readSelected(self,request_id):
        assert request_id not in self.pending
        process=QProcess(self)
        process.setProgram(sys.executable)
        process.setArguments(["-B",str(SCRIPT),"--fixture-root",str(self.root)])
        timer=QTimer(process)
        timer.setSingleShot(True)
        timer.timeout.connect(process.kill)
        self.pending[request_id]=(process,timer)
        def started():
            process.write(b'{"operation":"resolve"}')
            process.closeWriteChannel()
        def finish():
            if request_id not in self.pending:
                return
            timer.stop()
            self.pending.pop(request_id)
            raw=bytes(process.readAllStandardOutput())
            if len(raw)>65536:
                raw=b""
            try:
                text=raw.decode("utf-8")
            except UnicodeError:
                text=""
            self.observed.append((request_id,process.exitCode(),text))
            if self.hold:
                self.held.append((request_id,text))
            else:
                self.ownerReply.emit(request_id,text)
            process.deleteLater()
        process.started.connect(started)
        process.finished.connect(lambda *_: finish())
        process.errorOccurred.connect(lambda error:
            finish() if error==QProcess.FailedToStart else None)
        timer.start(4000)
        process.start()


def wait_for(condition,reason):
    for _ in range(300):
        if condition():
            return
        QTest.qWait(20)
    raise AssertionError(reason)


def color(obj,prop):
    return obj.property(prop).name().upper()


app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="hologram-h3-native-") as d:
    root=Path(d)/"profiles-owner"
    root.mkdir(mode=0o700)
    def call(request):
        completed=subprocess.run([sys.executable,"-B",str(SCRIPT),"--fixture-root",str(root)],
                                 input=owner.encode(request),capture_output=True,timeout=8,check=True)
        reply=json.loads(completed.stdout)
        assert reply["ok"],reply
        return reply

    state=call({"operation":"initialize"})
    original=copy.deepcopy(state["state"]["activeAppearance"])
    def token():
        return {"expectedGeneration":state["state"]["generation"],"expectedStateSha256":state["stateSha256"]}
    def publish(domain,ident,draft):
        global state
        state=call({"operation":"publish","domain":domain,"id":ident,"draft":draft,
                    "expectedRevision":None,**token()})
        return state["published"]
    def select(ref):
        global state
        state=call({"operation":"select","ref":ref,**token()})
    def theme(name,cyan,version=2):
        doc=copy.deepcopy(owner.seed_palette(version));doc["palette"]["cyan"]=cyan
        ref=publish("colors",name,doc)
        return publish("appearance",name,{"version":1,"id":name,"revision":0,"sections":{"color":ref}})

    first=theme("first","#E4A913")
    second=theme("second","#26B74F",1)
    seed=owner.seed_palette(2)
    expected_original=seed["palette"]["cyan"]
    bridge=ReadOnlyBridge(root)
    engine=QQmlEngine();engine.rootContext().setContextProperty("nativeResolveBridge",bridge)
    stub=Path(d)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    engine.addImportPath(d)
    component=QQmlComponent(engine,QUrl.fromLocalFile(str(ROOT/"tests/hologram/palette_subscription_native_harness.qml")))
    assert not component.isError(),component.errorString()
    window=component.create()
    assert isinstance(window,QQuickWindow),component.errorString()
    subscription=window.findChild(QObject,"paletteSubscription")
    surface=window.findChild(QObject,"realSurface")
    action=window.findChild(QObject,"realAction")
    unrelated=window.findChild(QObject,"unsubscribedSurface")
    preview=window.findChild(QObject,"previewSurface")
    assert subscription and surface and action and unrelated and preview
    QTest.mouseMove(window,QPoint(440,220));QTest.qWait(200)
    assert subscription.property("status")=="ORIGINAL_FALLBACK"

    def verify(expected,button=True):
        assert color(surface,"borderColor")==expected
        assert color(action,"idleBorderColor")==expected
        assert color(unrelated,"borderColor")==expected_original
        image=window.grabWindow();assert not image.isNull()
        assert image.pixelColor(16,40).name().upper()==expected
        if button:
            assert image.pixelColor(230,40).name().upper()==expected
        assert image.pixelColor(16,175).name().upper()==expected_original
        return image

    baseline=verify(expected_original)
    def refresh(status="SELECTED_READBACK"):
        assert subscription.requestSelected()
        wait_for(lambda:subscription.property("pendingRequest")==0,"real owner readback timed out")
        assert subscription.property("status")==status,subscription.property("status")

    # Native startup uses the exact existing Colors fallback, then the
    # actual selected original readback yields identical visible pixels.
    refresh()
    assert verify(expected_original)==baseline
    select(first)
    # A storage selection is not a visual change until the explicit readback.
    verify(expected_original)
    refresh()
    first_image=verify("#E4A913")
    assert first_image!=baseline
    assert subscription.property("hasSelected")

    # Preview remains a separate surface and does not publish or apply.
    draft=copy.deepcopy(seed);draft["palette"]["cyan"]="#A37BD1"
    exact_state=(root/"state.json").read_bytes()
    assert window.showPreview(json.dumps(draft))
    assert color(preview,"borderColor")=="#A37BD1"
    verify("#E4A913")
    assert (root/"state.json").read_bytes()==exact_state
    subscription.clearPreview()

    # Existing button still owns actual click/selection. Changing a theme
    # cannot reset its selected state or alter the state's magenta semantics.
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(270,45))
    QTest.mouseMove(window,QPoint(440,220));QTest.qWait(80)
    assert window.property("clicks")==1 and action.property("selected")
    selected_ink=color(action,"activeBorderColor")
    select(second)
    refresh()
    assert action.property("selected") and window.property("clicks")==1
    assert color(action,"activeBorderColor")==selected_ink
    verify("#26B74F",button=False)
    assert QColor(subscription.color("rose")).name().upper()==seed["palette"]["rose"]
    # v1 stored record is not silently upgraded by the fallback color.
    assert not owner.seed_palette(1)["palette"].get("rose")
    assert call({"operation":"resolve"})["palette"]["version"]==1
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(270,45))
    QTest.mouseMove(window,QPoint(440,220));QTest.qWait(80)
    assert not action.property("selected") and window.property("clicks")==2
    second_image=verify("#26B74F")

    state=call({"operation":"rollback",**token()})
    refresh()
    verify("#E4A913")

    # Real process response from a previous request is delayed and replayed
    # only after a newer selected revision has been read.
    bridge.hold=True
    assert subscription.requestSelected()
    wait_for(lambda:len(bridge.held)==1,"held readback missing")
    old_reply=bridge.held.pop(0)
    select(original)
    bridge.hold=False
    refresh()
    bridge.ownerReply.emit(*old_reply)
    QTest.qWait(60)
    assert subscription.property("status")=="SELECTED_READBACK"
    restored=verify(expected_original)
    # Selected state is unchanged from initial baseline; exact pixels return.
    assert restored==baseline

    # Actual damaged owner storage yields refusal; prior valid visual
    # selection remains last-known-good, and a cold instance uses fallback.
    select(first)
    refresh()
    verify("#E4A913")
    # Wrongly correlated content in the actual transport's next response
    # cannot replace a valid subscription even if its request ID matches.
    bridge.hold=True
    assert subscription.requestSelected()
    wait_for(lambda:len(bridge.held)==1,"held exact readback missing")
    malformed_id,exact_reply=bridge.held.pop(0)
    malformed=json.loads(exact_reply)
    malformed["colorRef"]["revision"]+=1
    bridge.hold=False
    bridge.ownerReply.emit(malformed_id,json.dumps(malformed))
    assert subscription.property("status")=="LAST_KNOWN_GOOD"
    verify("#E4A913")
    path=root/"state.json"
    raw=path.read_bytes();path.write_bytes(b"corrupt")
    refresh("LAST_KNOWN_GOOD")
    verify("#E4A913")
    assert bridge.observed[-1][1]!=0
    # Create a fresh native window/subscription against the same failed owner.
    cold=component.create();assert isinstance(cold,QQuickWindow)
    cold_sub=cold.findChild(QObject,"paletteSubscription")
    cold_surface=cold.findChild(QObject,"realSurface")
    assert cold_sub.requestSelected()
    wait_for(lambda:cold_sub.property("pendingRequest")==0,"cold refusal timed out")
    assert cold_sub.property("status")=="ORIGINAL_FALLBACK" and not cold_sub.property("hasSelected")
    assert color(cold_surface,"borderColor")==expected_original
    cold.close()
    path.write_bytes(raw)

    capture=os.environ.get("HOLOGRAM_NATIVE_CAPTURE_DIR")
    if capture:
        folder=Path(capture)
        for name,img in (("original",baseline),("first",first_image),("second",second_image),("restored",restored)):
            assert img.save(str(folder/(name+".png")))
    window.close()
print("PASS: actual QProcess owner readback, two real Qt consumers, explicit distinct preview, two saved selections and original pixel restore, click state preserved, stale and corrupt refusal")
