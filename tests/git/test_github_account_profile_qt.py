"""Native Qt pointer/geometry test for actual GitW Account Profile view.

Quickshell is not required for this isolated view; the shared visual
components and view are unmodified. The account/other Git owners are
synthetic, deliberately no auth or external activity.
"""
from pathlib import Path
import os
import shutil
import tempfile
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QPoint,Qt,QObject
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView,QQuickItem
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
COMPONENTS=["Colors","GohuText","SectionFrame","SurfaceFrame","InteriorStrokeGlow","CutoutBackdrop","NeonScrollBar","SafeDropShadow","SettingsArtwork"]
HARNESS='''import QtQuick
Item {
    width:450;height:290
    property var view:profile
    property var account:accountOwner
    QtObject {
        id:accountOwner
        property bool busy:false
        property bool loading:false
        property bool saving:false
        property bool verifiedAccount:false
        property string login:""
        property string displayName:""
        property string bio:""
        property string email:""
        property bool primaryEmailAvailable:false
        property string primaryEmail:""
        property string primaryEmailMessage:"PRIMARY EMAIL // NOT LOADED"
        property string authHandoffStatus:"GH CLI // USER-INITIATED BROWSER SIGN-IN"
        property string notificationScope:"NOT VERIFIED"
        property string lastError:""
        property string stateText:"READY"
        property string lastAction:""
        property int calls:0
        signal profileLoaded()
        signal profileSaved(bool success)
        function openAuthentication(a){calls++;lastAction=a;verifiedAccount=false;authHandoffStatus="OPEN REQUESTED";profileLoaded();return true}
        function refreshProfile(){calls++;lastAction="refresh";verifiedAccount=true;login="fixture";displayName="Fixture";notificationScope="SCOPE REPORTED // FEED CHECK REQUIRED";profileLoaded();return true}
        function saveProfile(a,b,c){calls++;lastAction="save";profileSaved(true)}
    }
    QtObject{id:gitOwner;property int repoCount:0;property bool discoveringRepos:false;function repoAt(i){return null}}
    QtObject{id:store;property int queueCount:0;property var queue:[];property var savedSets:[];signal setLoaded(var record);function setIndex(n){return -1}}
    QtObject{id:service;property bool busy:false;property bool reviewBusy:false;property bool reviewReady:false;property string lastError:"";property string reviewText:"";property string resultText:"";signal batchFinished(bool ok)}
    RepositoryProfileView {
        id:profile;anchors.fill:parent;profileMode:"account"
        gitService:gitOwner;profileService:service;profileStore:store;accountService:accountOwner;keyboardHost:null
    }
}
'''
app=QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="github-profile-native-") as temp:
    path=Path(temp); module=path/"qs/components";module.mkdir(parents=True)
    for name in COMPONENTS:shutil.copyfile(ROOT/"components"/(name+".qml"),module/(name+".qml"))
    shutil.copyfile(ROOT/"components/SurfaceContourGeometry.js",module/"SurfaceContourGeometry.js")
    (path/"qs/assets/icons").mkdir(parents=True)
    for f in ("settings-board.svg","settings-board-compact.svg","settings-board-weighted.svg"):shutil.copyfile(ROOT/"assets/icons"/f,path/"qs/assets/icons"/f)
    (module/"qmldir").write_text("module qs.components\n"+"\n".join(("singleton " if name=="Colors" else "")+f"{name} 1.0 {name}.qml" for name in COMPONENTS)+"\n")
    dummy=path/"Quickshell";dummy.mkdir();(dummy/"qmldir").write_text("module Quickshell\nDummy 1.0 Dummy.qml\n");(dummy/"Dummy.qml").write_text("import QtQuick\nQtObject{}\n")
    shutil.copyfile(ROOT/"widgets/RepositoryProfileView.qml",path/"RepositoryProfileView.qml")
    (path/"Harness.qml").write_text(HARNESS)
    view=QQuickView()
    view.engine().addImportPath(str(path))
    view.setSource(QUrl.fromLocalFile(str(path/"Harness.qml")))
    assert view.status()==QQuickView.Ready,[e.toString() for e in view.errors()]
    view.show();QTest.qWait(180)
    root=view.rootObject();account=root.property("account");profile=root.property("view")
    def item(name):
        got=root.findChild(QQuickItem,name)
        assert got is not None,name
        return got
    def click(name):
        i=item(name);p=i.mapToScene(i.boundingRect().center())
        QTest.mouseClick(view,Qt.LeftButton,Qt.NoModifier,QPoint(round(p.x()),round(p.y())));QTest.qWait(100)
    sign=item("githubAccountSignin");switch=item("githubAccountSwitch");scroll=item("githubAccountScroll")
    assert scroll.property("contentHeight")>scroll.height()
    assert sign.isVisible() and switch.isVisible() and sign.width()>60 and switch.width()>60
    click("githubAccountSignin");assert account.property("lastAction")=="signin"
    click("githubAccountSwitch");assert account.property("lastAction")=="switch"
    click("githubAccountRefresh");assert account.property("verifiedAccount") and account.property("login")=="fixture"
    assert "SCOPE REPORTED" in item("githubAccountNotificationScope").property("text")
    profile.setProperty("accountDirty",True);QTest.qWait(80);before=account.property("calls")
    click("githubAccountSignin");click("githubAccountSwitch");click("githubAccountRefresh")
    assert account.property("calls")==before
    profile.setProperty("accountDirty",False)
    scroll.setProperty("contentY",scroll.property("contentHeight")-scroll.height());QTest.qWait(100)
    assert scroll.property("contentY")>0
    view.setWidth(600);view.setHeight(600);QTest.qWait(120)
    assert item("githubAccountSignin").width()<=136
    print("GITHUB_ACCOUNT_PROFILE_QT_PASS // actual view pointer sign-in/switch/refresh, dirty guard, compact scroll, scope")
    view.close()
