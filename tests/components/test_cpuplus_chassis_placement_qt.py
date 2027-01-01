#!/usr/bin/env python3
"""Exercise the actual owner and physical margin bindings for an overhanging CPU++ instrument."""
import os
from pathlib import Path
os.environ.setdefault('QT_QPA_PLATFORM','offscreen')
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine, QQmlComponent
from PySide6.QtTest import QTest
root=Path(__file__).resolve().parents[2]
source=(root/'widgets/CpuPlusW.qml').read_text()
minimum=next(s.strip() for s in source.splitlines() if 'readonly property int minimumChassisTop:' in s)
default=next(s.strip() for s in source.splitlines() if 'readonly property int defaultChassisTop:' in s)
area=next(s.strip() for s in source.splitlines() if 'usableArea:cpuPlusWindow.screen?' in s)
origin=next(s.strip() for s in source.splitlines() if 'defaultOrigin:Qt.point(' in s)
margin=next(s.strip().split('top: ',1)[1] for s in source.splitlines() if 'top: Math.max(-cpuPlusWindow.rcaTopReservation' in s)
qml=f'''import QtQuick
import "{(root/'widgets').as_uri()}" as Widgets
Item{{id:cpuPlusWindow
property var screen:({{name:"test-output",width:1366,height:768}})
property int rcaFullscreenGutter:38
property int chassisRightMargin:220
property int instrumentTopReservation:29
property real rcaTopReservation:0
property int respectedDockTop:70
property int sizeTick:33
implicitWidth:600
{minimum}
{default}
property real physicalTop:({margin})+instrumentTopReservation
Widgets.ManagedTopLeftPlacement{{id:placement;widgetId:"cpu";outputScreen:cpuPlusWindow.screen;open:true;footprint:({{width:600,height:400}});{area};{origin}}}
function request(y){{return placement.request(screen.name,200,y)}}
function reset(){{return placement.reset()}}
property real ownerTop:placement.top
}}'''
app=QGuiApplication([]);engine=QQmlEngine();comp=QQmlComponent(engine)
comp.setData(qml.encode(),QUrl.fromLocalFile(str(root/'cpuPlacementTest.qml')))
assert comp.isReady(),[x.toString() for x in comp.errors()]
w=comp.create();assert w is not None
QTest.qWait(30)
assert w.property('ownerTop')==w.property('physicalTop')==29
assert w.request(0);assert w.property('ownerTop')==w.property('physicalTop')==29
assert w.request(90);assert w.property('ownerTop')==w.property('physicalTop')==90
w.setProperty('rcaTopReservation',70);assert w.reset()
assert w.property('ownerTop')==w.property('physicalTop')==-3
assert w.request(0);assert w.property('ownerTop')==w.property('physicalTop')==0
assert w.request(90);assert w.property('ownerTop')==w.property('physicalTop')==90
print('CPU_CHASSIS_PLACEMENT_NATIVE_PASS zero/adequate dock clearance and exact owner requests')
