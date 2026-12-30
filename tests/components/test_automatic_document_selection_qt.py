#!/usr/bin/env python3
"""Canonical managed chassis + raw GohuText and actual Tomograph reader."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt
from PySide6.QtGui import QGuiApplication,QFontMetricsF
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem,QQuickWindow
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as t:
    q=Path(t)/"Quickshell";q.mkdir()
    (q/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\nScope 1.0 Scope.qml\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Scope.qml").write_text("import QtQuick\nQtObject {default property list<QtObject> data}\n")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {function shellPath(p){return p}}\n")
    io=q/"Io";io.mkdir()
    (io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"Process.qml").write_text("import QtQuick\nQtObject{property bool running:false;property var stdout;signal exited(int code,int status);function exec(args){throw 'NO LIVE PROVIDER'}}\n")
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text:'';signal streamFinished()}\n")
    (q/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (q/"LazyLoader.qml").write_text("import QtQuick\nLoader {id:deferred;default property alias body:deferred.sourceComponent}\n")
    engine=QQmlApplicationEngine();engine.addImportPath(t)
    engine.load(QUrl.fromLocalFile(str(ROOT/"tests/fixtures/AutomaticDocumentSelectionFixture.qml")))
    assert engine.rootObjects()
    window=engine.rootObjects()[0];QTest.qWait(250)
    s=window.property("firstScope");tomo=window.property("secondScope")
    assert s and tomo
    def fragments(scope):return [f for f in scope.property("fragments").toVariant() if f and f.property("admitted")]
    def f(scope,prefix):return next(x for x in fragments(scope) if x.property("renderedValue").startswith(prefix))
    def p(f,left=False,right=False):
        a=f.property("source")
        return a.mapToScene(QPointF(1 if left else a.width()-1 if right else a.width()/2,a.height()/2)).toPoint()
    def drag(a,b):
        QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,a)
        QTest.mouseMove(window,(a+b)/2,20);QTest.mouseMove(window,b,30)
        QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,b);QTest.qWait(80)
    def click(q):
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,q);QTest.qWait(60)
    def key(k,m=Qt.NoModifier):QTest.keyClick(window,k,m);QTest.qWait(40)
    raw=f(s,"ORDINARY RAW HEADING")
    body=f(s,"A plain ordinary")
    action=f(s,"ORDINARY ACTION")
    mode=f(s,"ORDINARY MODE")
    # Shared ordinary renderer auto joins, with no permanent TextEdit.
    assert all(x.property("automatic") for x in (raw,body,action,mode))
    assert raw.property("preciseEditor") is None
    # Plain partial endpoint using real mouse press (not a preactivated editor).
    src=raw.property("source")
    metrics=QFontMetricsF(src.property("font"))
    a=src.mapToScene(QPointF(1,src.height()/2)).toPoint()
    b=src.mapToScene(QPointF(metrics.horizontalAdvance("ORDINARY"),src.height()/2)).toPoint()
    drag(a,b)
    assert s.property("selectedText")=="ORDINARY",repr(s.property("selectedText"))
    key(Qt.Key_Escape);QTest.qWait(50)
    before=window.grabWindow()
    s.setProperty("sessionEnabled",False);QTest.qWait(80)
    assert before==window.grabWindow()
    s.setProperty("sessionEnabled",True);QTest.qWait(100)
    raw=f(s,"ORDINARY RAW HEADING");body=f(s,"A plain ordinary");action=f(s,"ORDINARY ACTION");mode=f(s,"ORDINARY MODE")
    drag(p(raw,left=True),p(mode,right=True))
    selected=s.property("selectedText")
    for v in ("ORDINARY RAW HEADING","A plain ordinary GohuText","ORDINARY ACTION","ORDINARY MODE"):assert v in selected,(v,selected)
    assert window.property("actionCalls")==0 and window.property("modeCalls")==0
    key(Qt.Key_C,Qt.ControlModifier);assert app.clipboard().text()==selected
    assert not s.property("selectionDraftEligible") and before!=window.grabWindow()
    blank=window.findChild(QObject,"blankDismissSurface")
    click(blank.mapToScene(QPointF(blank.width()/2,blank.height()/2)).toPoint());assert not s.property("selectedText")
    drag(p(raw,left=True),p(mode,right=True));assert s.property("selectedText")
    native=window.findChild(QObject,"actualInput")
    click(native.mapToScene(QPointF(native.width()/2,native.height()/2)).toPoint());assert not s.property("selectedText") and native.hasActiveFocus()
    key(Qt.Key_A,Qt.ControlModifier);assert native.property("selectedText")=="PRIVATE EDITOR"
    drag(p(raw,left=True),p(mode,right=True));assert s.property("selectedText")
    click(p(action));assert window.property("actionCalls")==1 and not s.property("selectedText")
    click(p(mode));assert window.property("modeCalls")==1
    click(p(raw));key(Qt.Key_A,Qt.ControlModifier)
    all_text=s.property("selectedText")
    assert "༒" not in all_text
    assert "ORDINARY RAW FOOTER" in all_text and "EXISTING SELECTABLE WRAPPER" in all_text
    for forbidden in ("PROTECTED OUTPUT","PRIVATE EDITOR","OWNED READER","TOMOGRAPH"):
        assert forbidden not in all_text,(forbidden,all_text)
    assert not any(x.property("renderedValue").startswith("PROTECTED OUTPUT") for x in fragments(s))
    key(Qt.Key_Escape);QTest.qWait(100)
    # Actual second Tomograph component joins the same shared chassis policy,
    # including earlier SelectableGohuText wrappers and unconverted action labels.
    title=f(tomo,"PURPOSE")
    node=title.property("source").parentItem()
    while node is not None and not node.inherits("QQuickFlickable"):node=node.parentItem()
    assert node is not None and node.property("acceptedButtons")==Qt.NoButton
    explanation=f(tomo,"Records reported service activity")
    instrument=f(tomo,"AVAILABLE INSTRUMENTS")
    drag(p(title,left=True),p(instrument,right=True))
    actual=tomo.property("selectedText")
    assert "PURPOSE" in actual and "Records reported service activity" in actual and "AVAILABLE INSTRUMENTS" in actual
    key(Qt.Key_C,Qt.ControlModifier);assert app.clipboard().text()==actual
    assert not s.property("selectedText")
    key(Qt.Key_Escape)
    # Original control remains a native action, not a document writer.
    active=f(tomo,"ACTIVITY");click(p(active));assert window.property("instrumentCalls")==1
    window.setProperty("showFinance",True);QTest.qWait(150)
    finance=window.property("financeScope");assert finance
    title=f(finance,"POLYMARKET // EXPLORER")
    status=f(finance,"Market feed is not connected")
    drag(p(title,left=True),p(status,right=True))
    finance_text=finance.property("selectedText")
    assert "POLYMARKET // EXPLORER" in finance_text and "Market feed is not connected" in finance_text,repr(finance_text)
    key(Qt.Key_C,Qt.ControlModifier);assert app.clipboard().text()==finance_text
    stock=f(finance,"STOCKS");click(p(stock))
    market=window.findChild(QObject,"actualUnconvertedFinanceMarket")
    assert market.property("activeTool")=="stocks" and not finance.property("selectedText")
    window.setProperty("showPanel",False);QTest.qWait(100)
    assert not window.property("firstScope")
print("PASS global canonical managed frame, automatic raw/legacy text, shared action clicks, protected/manual/input exclusions and actual Tomograph and previously unconverted Finance Market reading")
