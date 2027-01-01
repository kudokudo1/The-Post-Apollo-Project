#!/usr/bin/env python3
"""Actual six TASKS viewport rails; only unavailable external service singletons replaced."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QPoint,QPointF,Qt,QUrl,QCoreApplication
from PySide6.QtGui import QGuiApplication,QWheelEvent
from PySide6.QtQml import QQmlEngine,QQmlComponent
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as tmp:
    def singleton(module,name,body):
        root=Path(tmp)/module.replace('.','/');root.mkdir(parents=True,exist_ok=True)
        q=root/'qmldir'
        if not q.exists():q.write_text('module '+module+'\n')
        with q.open('a') as f:f.write(f'singleton {name} 1.0 {name}.qml\n')
        (root/(name+'.qml')).write_text('pragma Singleton\nimport QtQuick\nQtObject {\n'+body+'\n}')
    singleton('qs.services.connections','ConnectionsBroker','''property string status:"unavailable"
property bool checking:false;property bool credentialActionsEnabled:false;property int calls:0
function checkAvailability(){calls++}''')
    singleton('qs.services.hub','ApolloHubTodoStore','''property bool encryptedRecoveryEnabled:false
property bool encryptedRecoveryStorageAuthorized:false;property bool encryptedRecoveryUnlockAuthorized:false
property bool encryptedDraftHostEnabled:false;property bool encryptedDraftHostWriteAuthorized:false
property string storagePath:"";property int nativeSaveRequestsM14a:0;property string storageState:"unavailable"''')
    singleton('qs.services.hub','ApolloHubNotesStore','''property int calls:0
property bool canCheckRecoveryStatus:false;property bool recoveryStatusBusy:false;property bool recoveryStatusUnconfirmed:false
property bool captureReviewBusy:false;property bool canReviewCaptureScope:false;property bool captureReviewUnconfirmed:false
property bool destinationReviewBusy:false;property bool canChooseCaptureDestination:false;property bool destinationUnconfirmed:false
property var recoveryStatus:null;property var captureReview:null;property var captureDestination:null
function requestRecoveryStatusCheck(){calls++}''')
    singleton('Quickshell','Quickshell','function shellPath(p){throw Error("unexpected external path use")}')
    io=Path(tmp)/'Quickshell/Io';io.mkdir()
    (io/'qmldir').write_text('module Quickshell.Io\nProcess 1.0 Process.qml\nSplitParser 1.0 SplitParser.qml\nStdioCollector 1.0 StdioCollector.qml\n')
    (io/'Process.qml').write_text('import QtQuick\nQtObject{property bool running:false;property bool stdinEnabled:false;property var stdout;property var stderr;signal exited(int code,int exitStatus);function exec(v){throw Error("unexpected process")}}\n')
    (io/'SplitParser.qml').write_text('import QtQuick\nQtObject{property string splitMarker;signal read(string line)}\n')
    (io/'StdioCollector.qml').write_text('import QtQuick\nQtObject{property string text:""}\n')
    engine=QQmlEngine();engine.addImportPath(tmp)
    comp=QQmlComponent(engine,QUrl.fromLocalFile(str(Path(__file__).with_name('fixtures')/'TaskVerticalRailsNative.qml')))
    assert comp.isReady(),[e.toString() for e in comp.errors()]
    w=comp.create();assert w is not None
    QTest.qWait(200);w.seedFolder();QTest.qWait(100)
    def descendants(i):
        yield i
        for c in i.childItems():yield from descendants(c)
    def find(n):return next(i for i in descendants(w.contentItem()) if i.objectName()==n)
    def settle():QTest.qWait(110)
    def pos(i,x=None,y=None):return i.mapToScene(QPointF(i.width()/2 if x is None else x,i.height()/2 if y is None else y))
    def click(i,y):QTest.mouseClick(w,Qt.LeftButton,Qt.NoModifier,pos(i,y=y).toPoint());settle()
    def wheel(i,delta,y=None):
        p=pos(i,y=y);event=QWheelEvent(p,p,QPoint(0,0),QPoint(0,delta),Qt.NoButton,Qt.NoModifier,Qt.NoScrollPhase,False)
        QCoreApplication.sendEvent(w,event);QTest.qWait(260)
    def endpoints(view,rail):
        assert rail.isVisible() and rail.property('scrollable'),rail.objectName()
        assert rail.width()>0 and rail.height()>24,rail.objectName()
        start=rail.property('contentStart');end=rail.property('contentEnd')
        click(rail,rail.height()-1)
        assert abs(view.property('contentY')-end)<.5,(rail.objectName(),view.property('contentY'),end)
        click(rail,1)
        assert abs(view.property('contentY')-start)<.5,(rail.objectName(),view.property('contentY'),start)
        # Thumb drag uses actual input and must not move the parent pane.
        p=pos(rail,y=rail.activeHandleExtent()/2).toPoint();q=pos(rail,y=rail.height()-1).toPoint()
        QTest.mousePress(w,Qt.LeftButton,Qt.NoModifier,p);QTest.mouseMove(w,q,100);QTest.mouseRelease(w,Qt.LeftButton,Qt.NoModifier,q);settle()
        assert abs(view.property('contentY')-end)<.5,rail.objectName()
        click(rail,1);assert abs(view.property('contentY')-start)<.5,rail.objectName()
    for v,r in [('taskDetailsDescriptionViewport','taskDetailsDescriptionRail'),('taskProductionReviewViewport','taskProductionReviewRail'),('folderDraftList','taskFolderDraftRail'),('taskRecoveryStatusViewport','taskRecoveryStatusRail'),('taskSyncInventoryViewport','taskSyncInventoryRail')]:
        view,rail=find(v),find(r)
        endpoints(view,rail)
        old=view.property('contentY');wheel(view,-120,y=8 if v=='taskProductionReviewViewport' else None);assert view.property('contentY')>old,(v,old,view.property('contentY'))
        click(rail,1)
    recovery=find('taskRecoveryStatusViewport');keyring=find('taskRecoveryKeyringCheck')
    # Wheel over an actual status action (not just an empty background) must
    # scroll the owning pane without invoking the action.
    recovery.setProperty('contentY',max(0,keyring.mapToItem(recovery,QPointF(0,0)).y()-25));settle()
    before=recovery.property('contentY');wheel(keyring,-120);assert recovery.property('contentY')>before,(before,recovery.property('contentY'),pos(keyring),pos(recovery),keyring.property('available'))
    click(find('taskRecoveryStatusRail'),1)
    outer=find('taskProductionReviewViewport');inner=find('taskProductionPreviewViewport');innerRail=find('taskProductionPreviewRail')
    inspect=find('productionInspect');outer.setProperty('contentY',max(0,inspect.mapToItem(outer,QPointF(0,0)).y()-25));settle()
    before=outer.property('contentY');wheel(inspect,120);assert outer.property('contentY')<before,(before,outer.property('contentY'),pos(inspect),pos(outer),inspect.property('available'))
    click(find('taskProductionReviewRail'),1)
    # Move outer only enough to expose the entire 160px preview, then ensure
    # inner scrolling and endpoint containment leave that outer pose unchanged.
    top=inner.mapToItem(outer,QPointF(0,0)).y()
    outer.setProperty('contentY',max(0,top-4));settle();outerBefore=outer.property('contentY')
    assert innerRail.property('nestedPaneDetected') and innerRail.property('protectHandleDragFromAncestor')
    endpoints(inner,innerRail);assert abs(outer.property('contentY')-outerBefore)<.5
    wheel(inner,-120);assert inner.property('contentY')>innerRail.property('contentStart') and abs(outer.property('contentY')-outerBefore)<.5
    click(innerRail,innerRail.height()-1);wheel(inner,-120)
    assert abs(inner.property('contentY')-innerRail.property('contentEnd'))<.5 and abs(outer.property('contentY')-outerBefore)<.5
    click(innerRail,1);wheel(inner,120)
    assert abs(inner.property('contentY')-innerRail.property('contentStart'))<.5 and abs(outer.property('contentY')-outerBefore)<.5
    # Editable description still selects its actual text with no new writer.
    desc=next(i for i in descendants(find('taskDetailsDescriptionViewport')) if i.inherits('QQuickTextEdit'))
    assert desc.property('text').startswith('FIRST LINE')
    QTest.mouseClick(w,Qt.LeftButton,Qt.NoModifier,pos(desc,x=8,y=8).toPoint());QTest.keyClick(w,Qt.Key_A,Qt.ControlModifier);QTest.keyClick(w,Qt.Key_C,Qt.ControlModifier);settle()
    assert app.clipboard().text().startswith('FIRST LINE') and app.clipboard().text().endswith('LAST LINE')
    assert w.property('writes')==w.property('outsideCalls')==0
    print('TASK_VERTICAL_RAILS_NATIVE_PASS six actual pointer/drag lanes, wheel containment, editor copy, no owner operations')
