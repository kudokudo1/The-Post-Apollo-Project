#!/usr/bin/env python3
"""Native Qt Finance mode rail and precise Budget glyph composition.

Mount the actual production navigation blocks (not a rewritten lookalike)
and actual FinanceBudgetGlyph from FinanceW. Ledger/service and outer
Quickshell window are the only stand-ins; no account or writer is accessed.
"""
from pathlib import Path
import os, tempfile
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView,QQuickItem
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
source=(ROOT/"widgets/FinanceW.qml").read_text()
def block(key,opener="{",closer="}"):
    start=source.index(key);first=source.index(opener,start);depth=0
    for i in range(first,len(source)):
        if source[i]==opener:depth+=1
        elif source[i]==closer:
            depth-=1
            if depth==0:return source[start:i+1]
    raise AssertionError(key)
def funcs(*names):
    return "\n".join(block("function "+n+"(") for n in names)

main=block("Column {\n            id: mainModeRail")
sub=block("Row {\n                id: budgetSubRail")
arrays="\n".join(block("readonly property var "+name+": [","[","]")
                 for name in ("mainModes","budgetSubModes"))
lifecycle=block("onMenuOpenChanged: {")
controller=funcs("activeMainModes","cycleMainMode","cycleBudgetSubMode","selectMainMode",
                 "observeModeRailPointer","synchronizeMainNavigation",
                 "budgetSubColor","budgetSubGlow")
connections=block("Connections {\n        target: root\n        function onSelectedMainModeChanged()")
qml=f'''import QtQuick
import "{(ROOT/'components').as_uri()}"
import "{(ROOT/'widgets').as_uri()}"
Item {{
 id: root
 width: 432; height: 720
 property bool menuOpen: false
 property bool keyboardActive: true
 property bool diagnosticsOpen: false
 property bool standardKeysAvailable: menuOpen&&keyboardActive
 property bool modeRailKeyboardPrimary:false
 property point modeRailPointerScene:Qt.point(-10000,-10000)
 property string selectedMainMode:"budget"
 property string selectedBudgetSubMode:"budget"
 property string budgetSection:"budget"
 property string navigationZone:"main"
 property int navigationIndex:1
 function keyboardOwnershipRequested(){{}}
 function restoreFinanceContentFocus(){{}}
 QtObject{{id:financeBudget;function refresh(){{}}}}
 QtObject{{id:transactionDraftPane;function clear(){{}}}}
 QtObject{{id:envelopeMovePreviewPane;function clear(){{}}}}
 QtObject{{id:expenseCategoryPreviewPane;function clear(){{}}}}
 QtObject{{id:financeContentKeys;property bool navigationActive:false;function reset(){{}} function selectInitial(){{}}}}
 {arrays}
 {controller}
 {connections}
 {lifecycle}
 Rectangle{{anchors.fill:parent;color:"#16051F"}}
 {main}
 Item{{
   x:120;y:0;width:root.width-125;height:root.height
   Item{{id:sectionTitle;x:0;y:0;width:parent.width;height:20}}
   {sub}
 }}
}}
'''
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as scratch:
    path=Path(scratch)/"FinanceModeHarness.qml";path.write_text(qml)
    view=QQuickView();view.setResizeMode(QQuickView.ResizeMode.SizeRootObjectToView)
    view.setSource(QUrl.fromLocalFile(str(path)))
    assert view.status()==QQuickView.Status.Ready,view.errors()
    view.show();QTest.qWait(150);QTest.mouseMove(view,QPoint(400,400));QTest.qWait(100)
    root=view.rootObject()
    def search(item,name):
        if item.objectName()==name:return item
        if isinstance(item,QQuickItem):
            for child in item.childItems():
                result=search(child,name)
                if result is not None:return result
        return None
    def obj(name):
        result=search(root,name)
        assert result is not None,name
        return result
    def pt(item,x=None,y=None):
        p=item.mapToScene(QPointF(item.width()/2 if x is None else x,item.height()/2 if y is None else y))
        return QPoint(round(p.x()),round(p.y()))
    def click(item):
        QTest.mouseClick(view,Qt.MouseButton.LeftButton,pos=pt(item));QTest.qWait(80)
    def prop(item,key):return item.property(key)
    def rgb(color):return color.name().upper()
    def selected(id):return obj("financeMainMode_"+id).property("selected")
    bank=obj("financeMainMode_banking");budget=obj("financeMainMode_budget");market=obj("financeMainMode_market")
    root.setProperty("menuOpen",True);QTest.qWait(90)
    assert selected("budget") and not selected("banking") and not prop(bank,"hovered"),(selected("budget"),selected("banking"),prop(bank,"hovered"),prop(bank,"pointerInside"),root.property("modeRailKeyboardPrimary"))
    assert root.property("navigationIndex")==1 and not prop(bank,"keyboardSelected")
    assert rgb(prop(bank,"color"))=="#1B0623" and rgb(prop(budget,"color"))=="#F2BE4E"
    QTest.mouseMove(view,pt(bank));QTest.qWait(70)
    assert prop(bank,"primaryHovered") and not selected("banking")
    root.cycleMainMode(1);QTest.qWait(90)
    assert selected("market") and not selected("budget") and prop(market,"keyboardSelected")
    assert not prop(bank,"primaryHovered") and prop(bank,"secondaryHovered")
    assert rgb(prop(bank,"color"))=="#1B0623"
    QTest.mouseMove(view,pt(bank,bank.width()/2+4,bank.height()/2));QTest.qWait(90)
    assert not root.property("modeRailKeyboardPrimary") and prop(bank,"primaryHovered")
    click(bank);assert selected("banking") and not selected("market")
    root.setProperty("menuOpen",False);root.setProperty("menuOpen",True);QTest.qWait(70)
    assert selected("banking") and root.property("navigationIndex")==0 and not root.property("modeRailKeyboardPrimary")
    click(budget);QTest.mouseMove(view,QPoint(420,400));QTest.qWait(70)
    assert selected("budget") and not selected("banking") and not prop(bank,"hovered")
    assert root.property("navigationIndex")==1
    def verify_icons(width):
        view.resize(width,720);QTest.qWait(130)
        for ident,ink,halo in [("budget","#00F782","#00F782"),("reports","#DCF3FA","#00F782"),("schedules","#9ECE6A","#9ECE6A")]:
            button=obj("financeBudgetSubMode_"+ident)
            foreground=obj("financeBudgetIcon_"+ident)
            mask=obj("financeBudgetMask_"+ident)
            glow=obj("financeBudgetIconGlow_"+ident)
            assert foreground.isVisible() and not mask.isVisible()
            assert prop(glow,"safeSource")==mask and prop(glow,"sourceAttached")
            assert not prop(button,"contentGlowEnabled") and prop(button,"contentGlowSource") is None
            assert rgb(prop(foreground,"ink"))==ink and rgb(prop(mask,"ink"))==halo
            assert foreground.parentItem()==mask.parentItem()==glow.parentItem()
            assert foreground.position()==mask.position()==glow.position()
            assert foreground.width()==mask.width()==glow.width() and foreground.height()==mask.height()==glow.height()
            # The crisp original foreground remains rendered when the soft
            # mask effect is disabled. It is not a DropShadow source copy.
            before=view.grabWindow()
            glow.setProperty("requestedVisible",False);QTest.qWait(80)
            assert not prop(glow,"sourceAttached") and foreground.isVisible()
            shot=view.grabWindow();p=pt(foreground,0,0)
            count=0;changed=0;greenHalo=0
            for y in range(int(foreground.height())):
                for x in range(int(foreground.width())):
                    px=shot.pixelColor(p.x()+x,p.y()+y)
                    lit=before.pixelColor(p.x()+x,p.y()+y)
                    delta=[a-b for a,b in zip(lit.getRgb()[:3],px.getRgb()[:3])]
                    if max(abs(v) for v in delta)>4:
                        changed+=1
                        if delta[1]>max(delta[0],delta[2])+3:greenHalo+=1
                    rgb_expected=tuple(bytes.fromhex(ink[1:]))
                    if max(abs(a-b) for a,b in zip(px.getRgb()[:3],rgb_expected))<=20:
                        count+=1
            assert count>4,(ident,width,count)
            if os.environ.get("QT_QUICK_BACKEND")!="software" and ident in ("reports","schedules"):
                assert changed>8 and greenHalo>5,(ident,width,changed,greenHalo)
            glow.setProperty("requestedVisible",True);QTest.qWait(60)
            assert prop(glow,"sourceAttached")
        report=obj("financeBudgetSubMode_reports");schedule=obj("financeBudgetSubMode_schedules")
        click(report);assert root.property("selectedBudgetSubMode")=="reports" and prop(report,"selected") and not prop(schedule,"selected")
        click(schedule);assert root.property("selectedBudgetSubMode")=="schedules" and prop(schedule,"selected") and not prop(report,"selected")
        click(obj("financeBudgetSubMode_budget"));assert root.property("selectedBudgetSubMode")=="budget"
        QTest.mouseMove(view,QPoint(width-8,400));QTest.qWait(80)
        if os.environ.get("PA_FINANCE_MODE_GRABS"):
            view.grabWindow().save(str(Path(os.environ["PA_FINANCE_MODE_GRABS"])/f"finance-{width}.png"))
    verify_icons(432);verify_icons(1000)
    root.cycleBudgetSubMode(1);QTest.qWait(60)
    assert root.property("selectedBudgetSubMode")=="reports" and not root.property("modeRailKeyboardPrimary")
    print("FINANCE_MODE_INK_NATIVE_PASS real production rail pointer/keyboard selection, compact and expanded single-ink icons and co-registered hidden blur")
