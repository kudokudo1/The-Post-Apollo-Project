#!/usr/bin/env python3
"""Actual shared QML preview, synthetic local image only, typed media priority."""
from pathlib import Path
import os, json, base64, struct, zlib, tempfile, subprocess, sys
os.environ.setdefault('QT_QPA_PLATFORM','offscreen')
os.environ.setdefault('QT_QUICK_BACKEND','software')
from PySide6.QtGui import QGuiApplication
from PySide6.QtCore import QUrl, QObject
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
root=Path(__file__).resolve().parents[2]
def png(w,h,rgb):
    def ch(k,d):return struct.pack('>I',len(d))+k+d+struct.pack('>I',zlib.crc32(k+d))
    return b'\x89PNG\r\n\x1a\n'+ch(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0))+ch(b'IDAT',zlib.compress((b'\0'+bytes(rgb)*w)*h))+ch(b'IEND',b'')
app=QGuiApplication([]); engine=QQmlEngine(); comp=QQmlComponent(engine)
with tempfile.TemporaryDirectory() as td:
    path=Path(td)/'fictional-upload.png';path.write_bytes(png(32,18,(20,220,70)))
    video=base64.b64encode(png(32,18,(220,30,30))).decode()
    qml='''import QtQuick
import QtQuick.Window
import "../../components"
Window {id:w;width:220;height:100;visible:true;color:"#000000"
 property alias stack:preview
 property int readyCount:0
 NotificationAttachmentStack {id:preview;x:4;y:4;nativeSource:SOURCE;onNativeArtworkReady:artwork=>w.readyCount++}
 Text{x:preview.x+preview.width+8;y:10;color:"white";text:"Fictional text"}
}'''.replace('SOURCE',json.dumps(path.as_uri()))
    comp.setData(qml.encode(),QUrl.fromLocalFile(str(root/'tests/fixtures/NativeMediaPreviewFixture.qml')))
    assert comp.isReady(),comp.errorString();win=comp.create();assert win
    QTest.qWait(500);stack=win.findChild(QObject,'notificationAttachmentStack');assert stack.property('nativeAvailable') and stack.property('visible') and win.property('readyCount')==1
    image=win.grabWindow();pixel=image.pixelColor(52,31);assert pixel.green()>190 and pixel.red()<60,pixel.name()
    stack.setProperty('videoPng',video);QTest.qWait(400);assert not stack.property('nativeAvailable') and stack.property('videoAvailable')
    pixel=win.grabWindow().pixelColor(52,31);assert pixel.red()>190 and pixel.green()<60,pixel.name()
    stack.setProperty('videoPng','');stack.setProperty('nativeSource','');QTest.qWait(150);assert not stack.property('visible')
    win.close()
print('Actual shared QML native supplied preview pixels, typed priority and absent-media fallback: PASS')

with tempfile.TemporaryDirectory() as td:
    runtime=Path(td);runtime.chmod(0o700);env=dict(os.environ,XDG_RUNTIME_DIR=td)
    for i,(w,h,valid) in enumerate([(40,40,True),(64,36,True),(65,36,False)]):
        token=f"apollo-1234567890123-{i+1}-deadbeef";path=runtime/("post-apollo-notification-"+token+".png");data=png(w,h,(20,220,70));path.write_bytes(data)
        result=subprocess.run([sys.executable,str(root/'scripts/notification_history_thumbnail.py'),token],env=env,capture_output=True)
        assert (result.returncode==0)==valid and not path.exists()
        if valid:assert base64.b64decode(result.stdout)==data
print('Private bounded native artwork import exact square/wide size, reject others and clean temp file: PASS')

# Cold history proof: exact retained bytes and distinct archived roles. Use
# actual source and preview components; no original path can be opened.
with tempfile.TemporaryDirectory() as td:
    records=[
        {"nativeBodyMedia":True,"messageAvatarProvided":False,"imagePreview":base64.b64encode(png(64,36,(20,220,70))).decode()},
        {"nativeBodyMedia":False,"messageAvatarProvided":True,"imagePreview":base64.b64encode(png(40,40,(45,85,220))).decode()},
        {"nativeBodyMedia":True,"messageAvatarProvided":False,"imagePreview":"","image":"/nonexistent/legacy-name.png"}
    ]
    path=Path(td)/"history.json";path.write_text(json.dumps(records))
    cold=json.loads(path.read_text())
    comp=QQmlComponent(engine)
    qml='''import QtQuick
import QtQuick.Window
import "../../components"
import "../../services/notifications/NotificationNativeIcon.js" as NativeIcon
Window{id:w;width:300;height:345;visible:true;color:"black"
    property var records: RECORDS
    Column {
      width:parent.width;spacing:5
      Repeater {
        model:w.records
        delegate:Item {
          required property var modelData
          required property int index
          width:parent.width;height:110;objectName:"row-"+index
          Image{objectName:"avatar-"+index;x:4;y:4;width:32;height:32
             source:modelData.messageAvatarProvided?NativeIcon.historyImage("",modelData.image||"",false,modelData.imagePreview):""
             fillMode:Image.PreserveAspectFit}
          Text{id:title;x:4;y:38;width:parent.width;height:16;text:"Synthetic heading";color:"white"}
          NotificationAttachmentStack{id:preview;objectName:"media-"+index
             anchors.top:title.bottom;anchors.left:title.left
             nativeSource:NativeIcon.bodyMediaSource(modelData.nativeBodyMedia,modelData.image||"",false,modelData.imagePreview)}
          Text{objectName:"body-"+index;anchors.top:title.bottom
             anchors.left:preview.visible?preview.right:title.left;anchors.leftMargin:preview.visible?8:0
             anchors.right:parent.right;text:"Synthetic text";color:"white"}
        }
      }
    }
}'''.replace('RECORDS',json.dumps(cold))
    comp.setData(qml.encode(),QUrl.fromLocalFile(str(root/'tests/fixtures/NativeMediaColdFixture.qml')))
    assert comp.isReady(),comp.errorString();win=comp.create();assert win;QTest.qWait(500)
    def visual(item,name):
        if item.objectName()==name:return item
        for child in item.childItems():
            match=visual(child,name)
            if match:return match
    item=win.contentItem()
    real=visual(item,"media-0");body=visual(item,"body-0")
    assert real.isVisible() and real.property("nativeAvailable") and body.x()>=real.x()+real.width()+7
    assert not visual(item,"media-1").isVisible() and visual(item,"body-1").x()==4
    assert not visual(item,"media-2").isVisible() and visual(item,"body-2").x()==4
    image=win.grabWindow();green=image.pixelColor(52,84);blue=image.pixelColor(19,134)
    assert green.green()>190 and green.red()<60,green.name()
    assert blue.blue()>190 and blue.red()<70,blue.name()
    win.close()
print("Cold history retained body PNG left, avatar-only PNG remains avatar, expired path never reopened: PASS")
