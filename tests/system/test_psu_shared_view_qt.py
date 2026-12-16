#!/usr/bin/env python3
"""Real shared SYSTEM detail mounted as both hosts; synthetic telemetry only."""
import os
from pathlib import Path
from tempfile import TemporaryDirectory
from shutil import copytree, copy

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtTest import QTest

repo = Path(__file__).resolve().parents[2]
app = QGuiApplication([])
engine = QQmlEngine()
with TemporaryDirectory() as tmp:
    root = Path(tmp)
    copytree(repo / "components", root / "components")
    copytree(repo / "assets/prism", root / "assets/prism")
    (root / "widgets/appcontrol").mkdir(parents=True)
    for name in ("SystemMonitorView.qml", "PsuMonitorPane.qml"):
        copy(repo / "widgets/appcontrol" / name, root / "widgets/appcontrol")
    stub = root / "Quickshell"
    stub.mkdir()
    (stub / "qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\n")
    (stub / "Stub.qml").write_text("import QtQuick\nItem {}\n")
    engine.addImportPath(str(root))
    path = root / "Harness.qml"
    path.write_text("""
import QtQuick
import "widgets/appcontrol" as Views
Window {
    width: 700
    height: 560
    visible: true
    property bool cpuOpen: false
    property bool appOpen: false
    property string category: "PSU"
    readonly property string leases: source.tokens.slice().sort().join(",")
    readonly property int anchors: source.psuCalibrationCount
    QtObject {
        id: source
        property var tokens: []
        property int psuCalibrationCount: 0
        property string psuModel: ""
        property int psuRatedWatts: 0
        property var psuReading: ({
            measuredAcWatts:null, measuredDcWatts:129.2, source:"FIXTURE DC",
            estimatedAcWatts:null, estimateState:"uncalibrated", basis:"gpu_only", basisWatts:23
        })
        function acquirePsuDemand(token) {
            if (typeof token !== "string" || !token || tokens.includes(token))
                throw Error("Expected unique non-empty string demand token");
            tokens = tokens.concat([token]);
        }
        function releasePsuDemand(token) { tokens = tokens.filter(x => x !== token); }
        function capturePsuCalibration(watts) {
            if (tokens.length < 1 || watts !== 140) return false;
            ++psuCalibrationCount;
            return true;
        }
        function clearPsuCalibration() { psuCalibrationCount = 0; return true; }
        function setPsuIdentity() { return true; }
    }
    QtObject {
        id: host
        property bool detailFocused: false
        property int selectedDetailActionIndex: -1
        property bool systemRebootArmed: false
        property string savedSystemWatchSourceId: ""
        property string savedSystemWatchBoxId: ""
        function selectedResultIsSystemComponent() { return true; }
        function selectedResult() {
            return {id:"psu:system",category:category,name:"PSU",usage:-1,contributors:[]};
        }
        function favoriteSourceItem(entry) { return entry; }
        function systemAccent() { return "yellow"; }
        function isMonitorBoxFavorite() { return false; }
        function systemRateMetricParts() { return []; }
        function systemIconFor() { return "PSU"; }
        function systemComponentWarning() { return ""; }
        function contributorRows() { return []; }
    }
    Item {
        anchors.fill: parent
        Views.SystemMonitorView {
            id: cpu
            width: 310
            height: 420
            controller: host
            psuTelemetry: source
            psuActive: cpuOpen
            pinnedInstrument: true
        }
        Views.SystemMonitorView {
            id: app
            x: 350
            width: 310
            controller: host
            psuTelemetry: source
            psuActive: appOpen
        }
    }
    function find(item, key, value) {
        if (item[key] === value && item.visible) return item;
        for (const child of item.children) {
            const found = find(child, key, value);
            if (found) return found;
        }
        return null;
    }
    function press(view, label) {
        const button = find(view, "label", label);
        if (!button) throw Error("Missing button " + label);
        button.leftClicked(null);
    }
    function openBothCalibration() {
        press(cpu, "CALIBRATE");
        press(app, "CALIBRATE");
    }
    function enterMeter() {
        const meter = find(cpu, "accessibleName", "Meter input watts");
        meter.text = "140";
        press(cpu, "CAPTURE WALL WATTS");
    }
    function bothShareAnchor() {
        return !!find(cpu, "plainValue", "MANUAL // METER ANCHORS 1/2")
            && !!find(app, "plainValue", "MANUAL // METER ANCHORS 1/2");
    }
    function appMeasured() {
        return !!find(app, "text", "129.2 W") && !!find(app, "text", "UNAVAILABLE")
            && !find(app, "objectName", "systemMonitorFixedInstrument");
    }
    function cpuFixedPsu() {
        const fixed = find(cpu, "objectName", "systemMonitorFixedInstrument");
        const details = find(cpu, "objectName", "systemMonitorPsuDetails");
        const actions = find(cpu, "objectName", "systemMonitorFixedActions");
        const measured = find(cpu, "objectName", "systemMonitorUtilizationValue");
        const estimate = find(cpu, "objectName", "systemMonitorMetricValue");
        return !!(fixed && details && actions && measured && estimate
            && details.y >= fixed.y + fixed.height
            && measured.plainValue === "129.2 W" && estimate.plainValue === "NOT CALIBRATED"
            && find(actions, "label", "DISCONNECT").available === false
            && find(actions, "label", "RECONNECT").available === false
            && find(actions, "label", "REBOOT PC").available === false);
    }
    function supplyAcAndEstimate() {
        source.psuReading = Object.assign({}, source.psuReading, {measuredAcWatts:143.2,
            estimatedAcWatts:141.0, estimateState:"estimated"});
    }
    function cpuDistinctReadings() {
        const measured = find(cpu, "objectName", "systemMonitorUtilizationValue");
        const estimate = find(cpu, "objectName", "systemMonitorMetricValue");
        return measured.plainValue === "143.2 W" && estimate.plainValue === "141.0 W"
            && !!find(cpu, "text", "MEASURED DC 129.2 W");
    }
}
""")
    comp = QQmlComponent(engine, QUrl.fromLocalFile(str(path)))
    assert not comp.isError(), [str(e) for e in comp.errors()]
    window = comp.create()
    assert window is not None, [str(e) for e in comp.errors()]
    try:
        QTest.qWait(80)
        assert window.property("leases") == ""
        window.setProperty("cpuOpen", True)
        QTest.qWait(100)
        assert window.property("leases") == "cpuplus-system-psu"
        window.setProperty("appOpen", True)
        QTest.qWait(100)
        assert window.property("leases") == "appcontrol-system-psu,cpuplus-system-psu"
        assert window.appMeasured()
        assert window.cpuFixedPsu(), "CPU++ PSU must reuse fixed cards/actions above its quick controls"
        window.supplyAcAndEstimate()
        QTest.qWait(100)
        assert window.cpuDistinctReadings(), "AC, DC and estimate must remain distinct observations"
        window.openBothCalibration()
        QTest.qWait(100)
        window.enterMeter()
        QTest.qWait(100)
        assert window.property("anchors") == 1 and window.bothShareAnchor()
        window.setProperty("cpuOpen", False)
        QTest.qWait(100)
        assert window.property("leases") == "appcontrol-system-psu"
        window.setProperty("category", "MEMORY")
        QTest.qWait(100)
        assert window.property("leases") == ""
        print("Shared PSU UI: independent leases, shared calibration and unavailable AC PASS")
    finally:
        window.close()
