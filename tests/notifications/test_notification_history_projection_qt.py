#!/usr/bin/env python3
"""Native Qt varying-height ListView with exact same production projection helper."""
from pathlib import Path
import os
os.environ.setdefault('QT_QPA_PLATFORM','offscreen');os.environ.setdefault('QT_QUICK_BACKEND','software')
from PySide6.QtCore import QUrl,QPoint,Qt,QObject
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent,QQmlEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
r=Path(__file__).resolve().parents[2]
a=QGuiApplication([]);e=QQmlEngine();c=QQmlComponent(e)
qml=r'''import QtQuick
import QtQuick.Window
import "../../services/notifications/NotificationHistoryProjection.js" as P
Window{id:win;width:500;height:480;visible:true;color:"black"
 property var list:lv;property var dataModel:records;property var sourceRows:[]
 property string anchorId:"";property real anchorOffset:0;property bool modified:false
 property var trackedDelegate:null;property bool sameDelegate:false;property int currentCount:0
 function setup(){let rows=[];for(let i=0;i<20;i++)rows.push({data:{notificationId:"n"+i,body:"Card "+i,rh:55+(i%4)*37}});sourceRows=rows;for(const row of rows)records.append(row.data);}
 function readAnchor(){const a=P.capture(lv,records);anchorId=a.id;anchorOffset=a.offset;}
 function jump(){lv.positionViewAtIndex(5,ListView.Beginning);lv.forceLayout();lv.contentY+=18;readAnchor();trackedDelegate=lv.itemAtIndex(5);}
 function applyRefresh(kind){let rows=sourceRows.slice();const anchor=P.capture(lv,records),old=P.ids(records),focus=P.focusReceipt(lv,win.activeFocusItem);
  if(kind==="new")rows.unshift({data:{notificationId:"new"+rows.length,body:"New delivery",rh:93}});
  if(kind==="resize")rows[0]={data:{notificationId:rows[0].data.notificationId,body:"Expanded previous card",rh:180}};
  if(kind==="delete")rows=rows.filter(row=>row.data.notificationId!==anchor.id);
  if(kind==="revision"){const i=rows.findIndex(row=>row.data.notificationId==="n3");const row=rows.splice(i,1)[0];rows.unshift({data:{notificationId:"n3",body:"Revised event",rh:row.data.rh+20}});}
  const to=P.locate(anchor,old,rows);modified=P.reconcile(records,rows,rows.length);sourceRows=rows;
  if(modified){P.restore(lv,anchor,to,ListView.Beginning);P.restoreFocus(lv,focus);}
  readAnchor();const idx=rows.findIndex(row=>row.data.notificationId==="n5");sameDelegate=idx>=0&&lv.itemAtIndex(idx)===trackedDelegate;
 }
 ListModel{id:records}
 ListView{id:lv;anchors.fill:parent;clip:true;model:records;cacheBuffer:700;reuseItems:true
  delegate:Item{required property int index;required property string notificationId;required property string body;required property int rh;width:lv.width;height:rh
   Text {text:parent.body;color:"white"}
   property var draftEditor:editor;TextInput{id:editor;objectName:"edit-"+parent.notificationId;anchors.centerIn:parent;width:100;height:20;text:"draft";color:"white"}
  }
 }
 Component.onCompleted:setup()
}'''
c.setData(qml.encode(),QUrl.fromLocalFile(str(r/'tests/fixtures/HistoryProjectionFixture.qml')));assert c.isReady(),c.errorString();w=c.create();assert w;QTest.qWait(250)
w.jump();QTest.qWait(80);assert w.property('anchorId')=='n5';offset=w.property('anchorOffset');assert abs(offset-18)<1
edit=w.property("trackedDelegate").property("draftEditor");assert edit;edit.forceActiveFocus();QTest.keyClick(w,Qt.Key_X);assert edit.property("text")!="draft";draft=edit.property("text")
for operation in ['none','new','resize','revision']:
 w.applyRefresh(operation);QTest.qWait(150);w.readAnchor();assert w.property('anchorId')=='n5',(operation,w.property('anchorId'));assert abs(w.property('anchorOffset')-offset)<1,(operation,w.property('anchorOffset'),offset)
 assert w.property('sameDelegate'),operation
 assert edit.hasActiveFocus() and edit.property("text")==draft,operation
 if operation=='none':assert not w.property('modified')
# Deletion chooses the old following logical neighbor and preserves offset.
w.applyRefresh('delete');QTest.qWait(150);w.readAnchor();assert w.property('anchorId')=='n6';assert abs(w.property('anchorOffset')-offset)<1
# At top, new arrival stays followed.
view=w.property('list');view.setProperty('contentY',view.property('originY'));QTest.qWait(50);w.applyRefresh('new');QTest.qWait(50);assert abs(view.property('contentY')-view.property('originY'))<1
print('Native variable-height ListView: no-op, arrival, prior-card resize, reordered revision, deletion and top follow PASS')
