#!/usr/bin/env python3
"""Actual QML producer with inert Quickshell transport and private receipts."""
import json
import os
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory
import time

os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
with TemporaryDirectory(prefix="app-support-native-") as tmp:
    root=Path(tmp)
    def write(name,text):
        p=root/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(text)
    write("imports/Quickshell/qmldir","module Quickshell\nScope 1.0 Scope.qml\nsingleton Quickshell 1.0 Quickshell.qml\n")
    write("imports/Quickshell/Scope.qml","import QtQuick\nItem {}\n")
    write("imports/Quickshell/Quickshell.qml","pragma Singleton\nimport QtQuick\nQtObject { function shellPath(p) { return p } }\n")
    write("imports/Quickshell/Io/qmldir","module Quickshell.Io\nProcess 1.0 Process.qml\nSplitParser 1.0 SplitParser.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    write("imports/Quickshell/Io/Process.qml",'''import QtQuick
QtObject {
    property var command:[]
    property bool running:false
    property int dispatches:0
    property QtObject stdout
    signal exited(int code,int status)
    onRunningChanged:if(running)dispatches++
    function complete(raw,code){running=false;stdout.text=raw;stdout.streamFinished();exited(code,0)}
}
''')
    write("imports/Quickshell/Io/SplitParser.qml","import QtQuick\nQtObject { signal read(string raw) }\n")
    write("imports/Quickshell/Io/StdioCollector.qml","import QtQuick\nQtObject { property string text: \"\"; signal streamFinished() }\n")
    write("imports/qs/services/notifications/qmldir","module qs.services.notifications\nsingleton NotificationsService 1.0 NotificationsService.qml\n")
    write("imports/qs/services/notifications/NotificationsService.qml",'''pragma Singleton
import QtQuick
QtObject {
    property bool historyReady:false
    property ListModel notifications:ListModel {}
    property var notices:[]
    function pushRich(row){notices=notices.concat([row]);notifications.append(row)}
}
''')
    for name in ("AppSupportHealthNotificationProducer.qml","AppSupportHealthPolicy.js"):
        shutil.copyfile(ROOT/"services/notifications"/name,root/name)
    write("Fixture.qml",'''import QtQuick
import qs.services.notifications
Window {
    width:200;height:100;visible:true
    property var notices: NotificationsService.notices
    AppSupportHealthNotificationProducer { id:p;objectName:"producer" }
    Component.onCompleted:NotificationsService.historyReady=true
}
''')
    app=QGuiApplication([])
    engine=QQmlApplicationEngine();engine.addImportPath(str(root/"imports"))
    engine.load(QUrl.fromLocalFile(str(root/"Fixture.qml")));assert engine.rootObjects()
    window=engine.rootObjects()[0];assert isinstance(window,QQuickWindow)
    QTest.qWait(100)
    producer=window.findChild(QObject,"producer")
    probe=window.findChild(QObject,"appSupportEvidenceProbe")
    watch=window.findChild(QObject,"appSupportJournalWatch")
    assert all(x is not None for x in (producer,probe,watch))
    def variant(v):return v.toVariant() if hasattr(v,"toVariant") else v
    def receipt(pending=1):
        return json.dumps(dict(schema=1,serviceId="gtk-file-picker",state="observed",active=True,
            servicePid=1247043,timeoutWindowSeconds=300,recentTimeouts=2,pendingRequests=pending,
            verifiedOwnerRequests=pending,apps=[dict(id="chatgpt",label="ChatGPT",requests=1)] if pending else [],
            observedAtMs=int(time.time()*1000)))
    assert watch.property("running") and probe.property("dispatches")==1
    assert "journalctl" in " ".join(variant(watch.property("command")))
    probe.complete(receipt(),0);QTest.qWait(30)
    notices=variant(window.property("notices"));assert len(notices)==1 and notices[0]["context"]["eventType"]=="app-support-timeout"
    assert producer.property("health")=="WARNING"
    # Matching event wakes are bounded and never dispatch another action.
    producer.requestProbe(True);producer.requestProbe(True);QTest.qWait(25)
    assert probe.property("dispatches")==1
    producer.setProperty("lastProbeAt",int(time.time()*1000)-31000)
    producer.requestProbe(True);QTest.qWait(25);assert probe.property("dispatches")==2
    probe.complete(receipt(),0);QTest.qWait(30)
    assert len(variant(window.property("notices")))==1
    producer.setProperty("lastProbeAt",int(time.time()*1000)-31000)
    producer.requestProbe(False);QTest.qWait(25);assert probe.property("dispatches")==3
    probe.complete(receipt(0),0);QTest.qWait(40)
    notices=variant(window.property("notices"))
    assert len(notices)==2 and notices[1]["context"]["eventType"]=="app-support-pending-cleared"
    assert producer.property("health")=="PENDING_CLEARED"
    assert "not prove" in notices[1]["message"]
    assert "restart" not in " ".join(variant(probe.property("command")))
    producer.setProperty("lastProbeAt",int(time.time()*1000)-6000)
    assert producer.requestReview();QTest.qWait(25);assert probe.property("dispatches")==4
    value=json.loads(receipt());stamp=value["observedAtMs"]
    value["serviceIdentity"]=dict(pid=1247043,startTicks=300,comm="xdg-desktop-por")
    value["recovery"]=dict(serviceId="gtk-file-picker",pid=1247043,startTicks=300,comm="xdg-desktop-por",
        digest="a"*64,serviceDigest="b"*64,pendingRequests=1,observedAtMs=stamp)
    probe.complete(json.dumps(value),0);QTest.qWait(30)
    assert variant(producer.property("latestObservation"))["recovery"]["digest"]=="a"*64
    assert "a"*64 not in json.dumps(variant(window.property("notices")))
    window.close()
    print("APP_SUPPORT_NATIVE_QML_PASS actual producer, inert transport, warning/dedup/clearance, explicit fresh review and volatile receipt")
