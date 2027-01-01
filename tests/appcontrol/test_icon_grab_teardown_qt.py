#!/usr/bin/env python3
"""Native Qt lifecycle witness for both actual AppControl Canvas cleanup closures."""
import os
import tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl, QObject
from PySide6.QtGui import QGuiApplication, QImage, QColor
from PySide6.QtQml import QQmlEngine, QQmlComponent
from PySide6.QtTest import QTest

source=(Path(__file__).resolve().parents[2]/"widgets/AppControlW.qml").read_text()
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as d:
    png=Path(d)/"sample.png"
    img=QImage(4,4,QImage.Format_ARGB32);img.fill(QColor("#ff0000"));assert img.save(str(png))
    for sampler,owner in (("selectorIconColorSampler","selectorAppIconBox"),("selectedIconColorSampler","selectedAppIconBox")):
        start=source.index(f"const sampler = {sampler};")
        end=source.index("});",start)+3
        closure=source[start:end]
        qml='''import QtQuick
import QtQuick.Window
Window {
    id:w;width:200;height:100;visible:true
    property int cleanupCount:0
    property bool releasedExact:false
    property string sourceUrl:"'''+QUrl.fromLocalFile(str(png)).toString()+'''"
    Loader {
        id:load;anchors.fill:parent;active:true
        sourceComponent:Item {
            id:'''+owner+'''
            property var iconGrabResult:({url:w.sourceUrl})
            property string samplingSource:w.sourceUrl
            function scheduleResample() {
                w.cleanupCount++;
                w.releasedExact=iconGrabResult===null&&samplingSource===""&&
                    '''+sampler+'''.sampleSource===""&&!'''+sampler+'''.isImageLoaded(w.sourceUrl);
            }
            Canvas{
                id:'''+sampler+'''
                width:50;height:50
                property string sampleSource:w.sourceUrl
                Component.onCompleted:loadImage(sampleSource)
                function queueCleanup(){
                    const finishedSource=sampleSource;
                    '''+closure+'''
                }
            }
            function ready(){return '''+sampler+'''.isImageLoaded(w.sourceUrl)}
            function queue(){'''+sampler+'''.queueCleanup()}
        }
    }
    function ready(){return load.item?.ready()??false}
    function keep(){load.item.queue()}
    function retire(){load.item.queue();load.active=false}
    function reopen(){load.active=true}
    function drop(){load.active=false}
}'''
        engine=QQmlEngine();warnings=[]
        engine.warnings.connect(lambda ws:warnings.extend(str(w.toString()) for w in ws))
        comp=QQmlComponent(engine);comp.setData(qml.encode(),QUrl("file:///IconTeardown.qml"))
        assert comp.isReady(),[e.toString() for e in comp.errors()]
        window=comp.create();assert window is not None
        for i in range(100):
            QTest.qWait(15)
            if window.ready():break
        assert window.ready(),sampler
        window.keep();QTest.qWait(50)
        assert window.property("cleanupCount")==1 and window.property("releasedExact"),sampler
        # New real Canvas/owner, then retire before the deferred callback.
        window.drop();QTest.qWait(20);window.reopen()
        for i in range(100):
            QTest.qWait(15)
            if window.ready():break
        assert window.ready(),sampler
        count=window.property("cleanupCount")
        window.retire();QTest.qWait(80)
        assert window.property("cleanupCount")==count,(sampler,warnings)
        assert not any("TypeError" in x or "ReferenceError" in x for x in warnings),(sampler,warnings)
        window.close();window.deleteLater();QTest.qWait(10)
        print("APP_CONTROL_ICON_TEARDOWN_NATIVE_PASS",sampler)
