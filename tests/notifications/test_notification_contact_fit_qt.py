#!/usr/bin/env python3
"""Real shared contact satellite: complete waves inside framed dimensions."""
from pathlib import Path
import os
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtGui import QGuiApplication
from PySide6.QtCore import QUrl, QPointF
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest

root=Path(__file__).resolve().parents[2]
# Ensure both actual card locations mount this same bounded artwork.
for path,name in [("widgets/notifications/NotificationsHubW.qml","hubMessageSignalFallback"),
                  ("modules/Notifications.qml","popupMessageSignalFallback")]:
    body=(root/path).read_text().split('objectName:"'+name+'"',1)[1].split('visible:',1)[0]
    assert 'fitBoxWidth:' in body and 'fitBoxHeight:' in body
    assert 'coreOutlineStar:true' in body and 'stateName:"medium"' in body
app=QGuiApplication([]);engine=QQmlEngine();component=QQmlComponent(engine)
component.setData(b'''import QtQuick
import QtQuick.Window
import "../../components"
Window {width:170;height:90;visible:true;color:"#000000"
    Rectangle {id:frame;objectName:"frame";x:30;y:20;width:36;height:36;color:"#111111"
        NetworkSatelliteIcon {objectName:"contact";anchors.centerIn:parent;width:implicitWidth;height:implicitHeight
            stateName:"medium";coreGlyph:"\xe2\x9c\xa6";coreOutlineStar:true;glyphSize:9;coreGlyphSize:18;markSpacing:1;slotSize:26
            fitBoxWidth:parent.width-6;fitBoxHeight:parent.height-6
        }
    }
    NetworkSatelliteIcon {objectName:"unbounded";x:100;y:20;width:implicitWidth;height:implicitHeight;stateName:"medium";coreGlyph:"\xe2\x9c\xa6";coreOutlineStar:true;glyphSize:9;coreGlyphSize:18;markSpacing:1;slotSize:26}
}''',QUrl.fromLocalFile(str(root/"tests/fixtures/ContactFit.qml")))
assert component.isReady(),component.errorString()
window=component.create();assert window;QTest.qWait(150)
frame=window.findChild(QQuickItem,"frame");icon=window.findChild(QQuickItem,"contact")
unbounded=window.findChild(QQuickItem,"unbounded")
assert unbounded.scale()==1
def visual_children(item,name):
    return [v for c in item.childItems() for v in ([c] if c.objectName()==name else [])+visual_children(c,name)]
for size in [36,42,26,48]:
    frame.setWidth(size);frame.setHeight(size);QTest.qWait(120)
    assert 0<icon.scale()<=1
    assert abs(icon.scale()-min(1,(size-7)/icon.implicitWidth(),(size-7)/icon.implicitHeight()))<1e-5
    children=visual_children(icon,"networkWaveGlyph")
    assert len(children)==4
    for child in children+[next(c for c in visual_children(icon,"networkOutlineStar") if c.isVisible())]:
        assert child is not None
        a=child.mapToItem(frame,QPointF(0,0));b=child.mapToItem(frame,QPointF(child.width(),child.height()))
        assert a.x()>=2.99 and a.y()>=2.99 and b.x()<=size-2.99 and b.y()<=size-2.99,(size,a,b)
    im=window.grabWindow();assert not im.isNull()
    # No bright artwork outside the three-pixel frame interior despite
    # variable font advances; independently require luminous painted pixels.
    def bright(x,y):
        c=im.pixelColor(x,y);return max(c.red(),c.green(),c.blue())>80
    assert any(bright(x,y) for x in range(33,30+size-3) for y in range(23,20+size-3))
    assert not any(bright(x,y) for x in range(24,30+size+5) for y in range(14,20+size+5)
                   if not (33<=x<30+size-3 and 23<=y<20+size-3)),size
    print("CONTACT_FIT",size,round(icon.implicitWidth(),2),round(icon.scale(),3))
print("NOTIFICATION_CONTACT_FIT_NATIVE_PASS")
