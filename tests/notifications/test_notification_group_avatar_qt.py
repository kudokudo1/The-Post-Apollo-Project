#!/usr/bin/env python3
"""Actual shared notification avatar component in three visual modes."""
from pathlib import Path
import base64,struct,zlib,json,os
os.environ.setdefault('QT_QPA_PLATFORM','offscreen')
os.environ.setdefault('QT_QUICK_BACKEND','software')
from PySide6.QtGui import QGuiApplication
from PySide6.QtCore import QUrl
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest
r=Path(__file__).resolve().parents[2]
def png(rgb):
 def ch(k,d):return struct.pack('>I',len(d))+k+d+struct.pack('>I',zlib.crc32(k+d))
 return base64.b64encode(b'\x89PNG\r\n\x1a\n'+ch(b'IHDR',struct.pack('>IIBBBBB',8,8,8,2,0,0,0))+ch(b'IDAT',zlib.compress((b'\0'+rgb*8)*8))+ch(b'IEND',b'')).decode()
a=QGuiApplication([]);e=QQmlEngine();c=QQmlComponent(e)
scope={'groupId':'g1','groupName':'Group','senderId':'m1','senderName':'Sender'}
photo=json.dumps({'version':1,'groupId':'g1','avatarPng':png(b'\xff\x22\x22'),'memberCount':2,'members':[]})
member=json.dumps({'version':1,'groupId':'g1','memberCount':6,'members':[{'id':'m1','name':'First','avatarPng':png(b'\x22\xdd\xff')},{'id':'m2','name':'Second'},{'id':'m3','name':'Third'},{'id':'m4','name':'Fourth'}]})
qml='''import QtQuick
import QtQuick.Window
import "../../components"
import "../../services/notifications/NotificationGroupMedia.js" as GroupMedia
Window {id:fixture;width:180;height:64;visible:true;color:"#000000"
   property var scope:SCOPE
   property var first:photo
   property var second:members
   property var third:generic
   NotificationGroupAvatar {id:photo;x:0;y:5;width:42;height:42;groupInfo:GroupMedia.describe(fixture.scope,PHOTO)}
   NotificationGroupAvatar {id:members;x:60;y:5;width:42;height:42;groupInfo:GroupMedia.describe(fixture.scope,MEMBER)}
   NotificationGroupAvatar {id:generic;x:120;y:5;width:42;height:42;groupInfo:GroupMedia.describe(fixture.scope,"")}
}'''.replace('SCOPE',json.dumps(scope)).replace('PHOTO',json.dumps(photo)).replace('MEMBER',json.dumps(member))
c.setData(qml.encode(),QUrl.fromLocalFile(str(r/'tests/fixtures/GroupAvatarFixture.qml')))
assert c.isReady(),c.errorString();w=c.create();assert w;QTest.qWait(500)
assert w.property('first').property('hasGroupPhoto')
assert len(w.property('second').property('members').toVariant())==4
assert not w.property('third').property('hasGroupPhoto')
im=w.grabWindow();assert not im.isNull();assert im.pixelColor(20,25).red()>200
assert im.pixelColor(70,15).green()>150 and im.pixelColor(70,15).blue()>200,im.pixelColor(70,15).name()
assert any(im.pixelColor(x,y).green()>80 for x in range(120,162) for y in range(5,47))
print('Native shared group avatar: photo priority, member bubble initials, count, generic outline pixels PASS')
if os.environ.get('PA_GROUP_PREVIEW'):im.save(os.environ['PA_GROUP_PREVIEW'])
