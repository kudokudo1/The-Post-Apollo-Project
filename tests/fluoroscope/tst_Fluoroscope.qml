import QtQuick
import QtTest
import "../../components" as Components

Item {
    width: 372
    height: 200

    Components.Fluoroscope {
        id: scope
        anchors.fill: parent
        semanticColor: "#ff0000"
    }

    SignalSpy { id: diagnosticSpy; target: scope; signalName: "diagnosticRequested" }
    SignalSpy { id: refreshSpy; target: scope; signalName: "refreshRequested" }

    TestCase {
        name: "FluoroscopeF37T7A"
        when: windowShown
        function init() {
            scope.visible = true
            scope.powered = true
            scope.evidenceAvailable = false
            scope.diagnosticState = "unverified"
            scope.illustrativePreview = false
            scope.signalPoints = []
            scope.signalIdentity = ""
            scope.telemetryLabel = ""
            scope.telemetryValue = ""
            scope.diagnosticEnabled = false
            scope.refreshEnabled = false
            diagnosticSpy.clear()
            refreshSpy.clear()
        }
        function test_defaultIsUnverifiedAndIdle() {
            compare(scope.railText, "UNVERIFIED")
            compare(scope.canTrace, false)
            wait(150)
            compare(scope.sweepPhase, 0)
        }
        function test_explicitPreviewAndStop() {
            scope.illustrativePreview = true
            compare(scope.railText, "PREVIEW // EXAMPLE")
            tryCompare(scope, "canTrace", true)
            tryVerify(function() { return scope.sweepPhase > 0 })
            scope.visible = false
            compare(scope.canTrace, false)
            compare(scope.sweepPhase, 0)
            scope.visible = true
            tryVerify(function() { return scope.sweepPhase > 0 })
            scope.powered = false
            compare(scope.railText, "OFFLINE")
            compare(scope.canTrace, false)
            compare(scope.sweepPhase, 0)
        }
        function test_phosphorDoesNotPrelight() {
            scope.signalColor = "#00f782"
            scope.signalPoints = [{x:25,y:44},{x:135,y:44}]
            scope.evidenceAvailable = true
            scope.diagnosticState = "live"
            tryVerify(function() { return scope.sweepPhase > 0.05 && scope.sweepPhase < 0.35 })
            wait(50)
            let early = grabImage(scope)
            let nearStart = early.pixel(82,108)
            let untraced = early.pixel(280,108)
            verify(nearStart.g > nearStart.r)
            verify(untraced.g <= untraced.r)
            tryVerify(function() { return scope.sweepPhase > 0.95 && scope.sweepPhase < 1.2 })
            wait(40)
            let late = grabImage(scope)
            let reached = late.pixel(280,108)
            verify(reached.g > reached.r)
            scope.signalColor = scope.semanticColor
        }
        function test_realOwnerSignal() {
            scope.signalPoints = [{x:25,y:44},{x:80,y:65},{x:135,y:44}]
            scope.diagnosticState = "live"
            scope.telemetryLabel = "TEST"
            scope.telemetryValue = "1"
            compare(scope.railText, "TEST // UNVERIFIED")
            compare(scope.canTrace, false)
            scope.evidenceAvailable = true
            compare(scope.railText, "TEST // 1")
            tryCompare(scope, "canTrace", true)
            tryVerify(function() { return scope.sweepPhase > 1 })
            scope.diagnosticState = "stalled"
            compare(scope.canTrace, false)
            compare(scope.sweepPhase, 0)
            scope.diagnosticState = "offline"
            compare(scope.railText, "TEST // 1")
        }
        function test_subjectSwitchClearsOldTrace() {
            scope.signalIdentity = "memory"
            scope.telemetryLabel = "MEM"
            scope.telemetryValue = "LIVE"
            scope.signalPoints = [{x:25,y:55},{x:135,y:25}]
            scope.evidenceAvailable = true
            scope.diagnosticState = "live"
            tryVerify(function() { return scope.sweepPhase > 0.15 })
            scope.signalIdentity = "network"
            scope.telemetryLabel = "NET"
            scope.telemetryValue = "ONLINE"
            scope.signalPoints = []
            compare(scope.railText, "NET // ONLINE")
            compare(scope.canTrace,false)
            compare(scope.sweepPhase,0)
            scope.signalPoints = [{x:25,y:44},{x:135,y:44}]
            scope.signalIdentity = "other"
            tryVerify(function() { return scope.sweepPhase > 0.1 })
            scope.signalIdentity = "new subject"
            compare(scope.sweepPhase,0)
        }
        function test_invalidSignalDoesNotTrace() {
            scope.signalPoints = [{x:25,y:44},{x:100,y:99}]
            scope.diagnosticState = "live"
            scope.evidenceAvailable = true
            compare(scope.canTrace, false)
        }
        function test_optInCuffsIndependent() {
            mouseClick(scope,45,100)
            mouseClick(scope,326,100)
            compare(diagnosticSpy.count, 0)
            compare(refreshSpy.count, 0)
            scope.diagnosticEnabled = true
            scope.refreshEnabled = true
            mouseClick(scope,45,100)
            compare(diagnosticSpy.count, 1)
            compare(refreshSpy.count, 0)
            mouseClick(scope,326,100)
            compare(diagnosticSpy.count, 1)
            compare(refreshSpy.count, 1)
        }
        function test_renderedChassisAndFrame() {
            waitForRendering(scope)
            wait(100)
            let image=grabImage(scope)
            compare(image.width,372)
            compare(image.height,200)
            // Red semantic frame at x=22 in original coordinate system;
            // cyan/orange cuff centers preserved at their original positions.
            let cyan=image.pixel(45,100)
            let orange=image.pixel(327,100)
            verify(cyan.g>cyan.r && cyan.b>cyan.r)
            verify(orange.r>orange.b && orange.g>orange.b)
            let frame=image.pixel(70,87)
            verify(frame.r>frame.g && frame.r>frame.b)
        }
    }
}
