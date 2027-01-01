#!/usr/bin/env python3
"""Real Qt pointer dispatch through production card and owner methods.

The Quickshell notification server, Sway, provider process and phone reader
are replaced only at their call boundaries; no account or live bus is used.
The separate Social Wayland fixture exercises the actual compositor pair.
"""
import os
from pathlib import Path
import tempfile
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QPoint, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

ROOT = Path(__file__).resolve().parents[2]

def read(path):
    return (ROOT/path).read_text()

def block(text, key):
    start=text.index(key)
    first=text.index("{", start)
    depth=0
    for i in range(first,len(text)):
        if text[i]=="{": depth+=1
        elif text[i]=="}":
            depth-=1
            if depth==0: return text[start:i+1]
    raise AssertionError(key)

def methods(text, *names):
    return "\n".join(block(text,"function "+n+"(") for n in names)

service=read("services/notifications/NotificationsService.qml")
social=read("widgets/messanger/MessagingW.qml")
hub=read("widgets/notifications/NotificationsHubW.qml")
popup=read("modules/Notifications.qml")
shell=read("shell.qml")
policy=ROOT/"services/notifications/ApolloNotificationRoute.js"
# Actual Hub double-click entry, exact popup two-click entry, not replicas.
hub_area=block(hub,"MouseArea {\n                                id: cardClickArea")
popup_area=block(popup,"MouseArea {\n                    id: nativeDefaultClickArea")
# Exercise the actual core default action and archived destination code.
svc=methods(service,"invokeExternalAction","invokeExternalDefaultAction",
    "hasExternalDefaultAction","apolloDestinationFor","hasApolloDestination",
    "requestApolloDestination")
owner=block(social,"function openDiscordFromTray() {")+"\n"+methods(social,"openPhoneFromNotification",
    "showDiscord","continueDiscordDock","hideDiscord")
# QtObject stand-ins provide only external transport/geometry entrypoints.
qml=f'''import QtQuick
import "{policy.as_uri()}" as ApolloNotificationRoute
Item {{
 id: root
 width: 380; height: 100
 property int eventRevision: 1
 property int nativeCalls: 0
 property int launches: 0
 property int docks: 0
 property int phoneOpens: 0
 property int popupClicks: 0
 property bool menuOpen: false
 property bool discordSelected: false
 property bool externalSelected: discordSelected
 property bool socialReady: false
 property bool discordReady: false
 property bool discordDocked: false
 property bool discordConfigured: false
 property int discordWindowConId:0
 property int discordRaisedSplashConId:0
 property real ignoreDiscordGeometryUntil:0
 property bool swayGeometryReady:false
 property bool discordActivationStarted:false
 property bool discordDockRequestSent:false
 property bool discordExternalActivationPending:false
 property bool restoreSelectorAfterDiscordShow:false
 property alias phoneOpen: appSelector.phoneOpen
 property alias phoneSection: phonePane.selectedSection
 property var messagingWindow: root
 QtObject {{id:appSelector; property bool phoneOpen:false; property bool settingsOpen:false; property bool publisherOpen:false}}
 QtObject {{id:phonePane;property string selectedSection:"DEVICE"}}
 QtObject {{id:socialWindow;function requestActivate(){{root.phoneOpens++}}}}
 QtObject {{id:swayGeometryProcess;property bool running:false}}
 QtObject {{id:discordLaunchProcess;property bool running:false;function exec(args){{if(args[0]!=="bash")throw Error("wrong launch");root.launches++}}}}
 QtObject {{id:discordRaiseDelay;function stop(){{}}}}
 function afterHeader(cb){{return false}}
 function activateApp(index,retain){{if(index===0){{hideDiscord();discordSelected=false}}else{{discordSelected=true;showDiscord()}}}}
 function focusAppSelector(){{}}
 function refreshSwayGeometry(){{}}
 function requestGroupGeometry(){{}}
 function helperShowDiscord(focus){{docks++;return true}}
 function helperHideDiscord(){{}}
 function raiseDiscord(){{}}
 onSocialReadyChanged: if(socialReady&&menuOpen&&discordSelected&&!discordReady)continueDiscordDock()
 {owner}
 {methods(shell,"openApolloNotificationRoute")}
 {methods(hub,"openNotificationDestination")}
 property var BrowserSiteIdentity: ({{iconKindFor:()=>"",chromiumFamily:()=>false}})
 property var ZoomIdentity: ({{notificationSurface:()=>""}})
 function takeMeToApp(id,source){{nativeCalls+=100}}
 QtObject {{
  id:NotificationsService
  property int notificationsRevision:1
  property int externalActionsRevision:1
  property var notifications:({{get:i=>rows[i]}})
  property var rows:[{{id:"phone",source:"BlueFerry",sourceId:"",websiteHost:"",appIcon:"phone-symbolic"}},
     {{id:"other",source:"Other",sourceId:"org.other",websiteHost:"",appIcon:"icon"}},
     {{id:"discord",source:"Vesktop",sourceId:"dev.vencord.Vesktop.desktop",websiteHost:""}}]
  property var liveExternalNotifications:({{
    phone:{{expiresAt:Date.now()+100000,notification:{{actions:[{{identifier:"default",invoke:()=>root.nativeCalls++}}]}}}},
    other:{{expiresAt:Date.now()+100000,notification:{{actions:[{{identifier:"default",invoke:()=>root.nativeCalls++}}]}}}}
  }})
  function indexOfNotification(model,id){{return rows.findIndex(x=>x.id===id)}}
  function githubFeedDestination(id){{return ""}}
  function requestYoutubeVideoDestination(id){{return false}}
  function hasYoutubeVideoDestination(id){{return false}}
  signal apolloNavigationRequested(var destination)
  onApolloNavigationRequested: destination=>root.openApolloNotificationRoute(destination)
  {svc}
 }}
 Item {{
  id:notificationEntry
  x:0;y:0;width:120;height:100
  property string notificationId:"phone"
  property string sourceId:""
  property string source:"BlueFerry"
  property string websiteHost:""
  property int eventRevision:root.eventRevision
  property bool isReport:false
  property bool isUpdateOffer:false
  {hub_area}
 }}
 Item {{
  id:notificationCard
  x:130;y:0;width:120;height:100
  property string notificationId:"phone"
  // The already-covered production popup intent policy is stubbed only at
  // this boundary. Actual click handler and service dispatch are unchanged.
  function confirmOpenIntent(intent){{root.popupClicks++;return root.popupClicks===2}}
  {popup_area}
 }}
 function setHistoryId(id){{notificationEntry.notificationId=id}}
 function setPopupId(id){{notificationCard.notificationId=id}}
}}
'''
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as tmp:
    path=Path(tmp)/"Route.qml"
    # QML uses a local import path, not a file URL imported as a module.
    qml=qml.replace(policy.as_uri(),str(policy)).replace("NotificationsService","notificationService").replace("BrowserSiteIdentity","browserSiteIdentity").replace("ZoomIdentity","zoomIdentity")
    path.write_text(qml)
    view=QQuickView()
    view.setSource(QUrl.fromLocalFile(str(path)))
    assert view.status()==QQuickView.Status.Ready, view.errors()
    view.show()
    QTest.qWait(40)
    root=view.rootObject()
    # Explicit double click, production card uses revision witness from first click.
    QTest.mouseClick(view, Qt.MouseButton.LeftButton, pos=QPoint(50,50))
    QTest.mouseDClick(view, Qt.MouseButton.LeftButton, pos=QPoint(50,50))
    QTest.qWait(40)
    assert root.property("phoneOpen") and root.property("phoneSection")=="MESSAGES"
    assert root.property("nativeCalls")==0
    assert root.property("phoneOpens")>=1
    root.setProperty("menuOpen",False)
    QTest.mouseClick(view, Qt.MouseButton.LeftButton, pos=QPoint(180,50))
    assert not root.property("menuOpen")
    QTest.mouseClick(view, Qt.MouseButton.LeftButton, pos=QPoint(180,50))
    assert root.property("menuOpen") and root.property("nativeCalls")==0
    # Archived exact Vesktop: launch now, no docking until host acknowledgement.
    root.openApolloNotificationRoute({"widget":"social","view":"discord"})
    QTest.qWait(40)
    assert root.property("launches")==1 and root.property("docks")==0
    root.openDiscordFromTray()
    QTest.qWait(40)
    assert root.property("launches")==1
    root.setProperty("socialReady",True)
    QTest.qWait(20)
    assert root.property("docks")==1 and root.property("launches")==1
    root.openNotificationDestination("other","org.other","Other","")
    assert root.property("nativeCalls")==1
    print("SOCIAL_NOTIFICATION_QT_PASS real history/popup pointer, local phone owner, unrelated native callback, provider start before exact docking")
