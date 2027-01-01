#!/usr/bin/env python3
"""Run the actual owner sort/cache functions and QML bindings with an isolated
synthetic DesktopEntries snapshot. No live application inventory or launches."""
from pathlib import Path
import os
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine, QQmlComponent

ROOT=Path(__file__).resolve().parents[2]
source = (ROOT / "widgets/AppControlW.qml").read_text()
start = source.index("    function sortApplicationRows(")
end = source.index("    ScriptModel {", start)
actual = source[start:end].replace("DesktopEntries.applications", "fixtureDesktopEntries.applications")
qml = r'''
import QtQuick
import "AppControlNativeArtwork.js" as NativeArtwork
Item {
    id:appControlWindow
    property int appSourceHidden:2
    property int appSourceMode:0
    property int selectedModeIndex:0
    property int appLaunchMode:0
    property var inventory:Array.from({length:1800},(_,i)=>({
        id:"org.fixture."+i,name:"App "+i,genericName:i%7?"utility":"browser",
        comment:"Desktop application",keywords:"program tool",command:i%9?["/usr/bin/example"]:["flatpak","run","example"]}))
    property var favorites:inventory.filter((_,i)=>i%17===0).map(e=>e.id)
    property var counts:({favorite:0,labels:0})
    QtObject{id:fixtureDesktopEntries;property var applications:({values:appControlWindow.inventory})}
    QtObject{id:searchInput;property string text:""}
    function isFavorite(e){counts.favorite++;return favorites.indexOf(e.id)>=0}
    function appEntryMatchesSelectedSource(e){return appSourceMode===1?e.command[0]==="flatpak":e.command[0]!=="flatpak"}
    function appEntryKey(e){return e.id}
    function appSourceLabel(e){counts.labels++;return appLaunchMode===0&&e.id==="org.fixture.0"?"APOLLO":appPackagingSourceLabel(e)}
    function appRouteDisplayName(e,fallback){return NativeArtwork.launchDisplayName(e,"",[],fallback)}
    function appPackagingSourceLabel(e){counts.labels++;return e.command.map(x=>String(x).toLowerCase()).join(" ").includes("flatpak run")?"FLATPAK":"NORMAL"}
    property var visibleRows:searchInput.text.trim().length===0?rankedInstalledApps:
        searchRankedInstalledApps(installedAppSearchRows,searchInput.text.trim().toLowerCase())
    function legacy(q){
        return sortApplicationRows(inventory.filter(e=>!q||((e.name||"")+" "+(e.genericName||"")+" "+(e.comment||"")+" "+(e.keywords||"")+" "+appSourceLabel(e)+" "+appPackagingSourceLabel(e)).toLowerCase().includes(q)))
    }
    function insist(b,msg){if(!b)throw Error(msg)}
    function same(a,b){return a.length===b.length&&a.every((e,i)=>e===b[i])}
    function run() {
        const queries=["","a","ap","app","app ","app 1","app 10","app 100","app 10","app 1","app ","app","ap","a",""];
        searchInput.text="";
        const before=Date.now();
        const expected=queries.map(q=>legacy(q.trim()));
        const legacyMs=Date.now()-before;
        const oldFavorite=counts.favorite,oldLabels=counts.labels;
        const after=Date.now();
        for(let i=0;i<queries.length;i++){
            searchInput.text=queries[i];
            insist(same(visibleRows,expected[i]),"different rows at "+queries[i]);
        }
        const cachedMs=Date.now()-after;
        insist(counts.favorite===oldFavorite,"query re-ranked inventory");
        insist(counts.labels-oldLabels===inventory.length*3-1,"query re-projected source labels");
        // Binding dependencies and exact object identity remain current.
        favorites=["org.fixture.1700"];
        insist(visibleRows[0].id==="org.fixture.1700","favorite invalidation");
        searchInput.text="apollo";insist(visibleRows.length===1&&visibleRows[0].id==="org.fixture.0","source label");
        appLaunchMode=1;insist(visibleRows.length===0,"route label invalidation");
        searchInput.text="";
        const removed=inventory[0];inventory=inventory.slice(1);
        insist(visibleRows.length===1799&&!visibleRows.includes(removed),"installed removal invalidation");
        return {legacyMs:legacyMs,cachedMs:cachedMs,favoriteReads:oldFavorite,queryFavoriteReads:0,queryLabelReads:5399};
    }
''' + actual + "\n}"
app = QGuiApplication([])
engine = QQmlEngine()
component = QQmlComponent(engine)
component.setData(qml.encode(), QUrl.fromLocalFile(str(ROOT / "widgets/AppControlOwnerSearchCache.qml")))
assert component.isReady(), [e.toString() for e in component.errors()]
root = component.create()
assert root is not None, [e.toString() for e in component.errors()]
result = root.run().toVariant()
assert result and result["queryFavoriteReads"] == 0, result
print("APP_CONTROL_OWNER_SEARCH_CACHE_NATIVE_PASS", result)
