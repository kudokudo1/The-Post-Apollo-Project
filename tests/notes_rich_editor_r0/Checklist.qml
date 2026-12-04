import QtQuick
import QtQuick.Window
import QtQuick.Controls
import "ChecklistPolicy.js" as Policy
Window {
    id: root
    width: 640
    height: 420
    visible: true
    property string sourceText: ""
    readonly property var rows: Policy.project(sourceText)
    readonly property int completed: rows.filter(r => r.checked).length
    property bool lastAccepted: false
    readonly property int rowCount: rows.length
    property string testExpected: ""
    property int testOffset: -1
    property int testSerial: 0
    onTestSerialChanged: apply(testExpected, testOffset, true)
    function apply(expected, offset, checked) {
        const result = Policy.toggle(sourceText, expected, offset, checked)
        lastAccepted = result.ok
        if (result.ok) sourceText = result.source
    }
    property int probeIndex: -1
    readonly property var probeItem: probeIndex >= 0 && probeIndex < repeater.count ? repeater.itemAt(probeIndex) : null
    readonly property bool probeReady: probeItem !== null
    readonly property point probeCenter: probeReady ? probeItem.mapToItem(null, probeItem.width / 2, probeItem.height / 2) : Qt.point(-1,-1)
    Column {
        x: 12; y: 12; spacing: 4
        Text { text: root.completed + " / " + root.rows.length }
        Repeater {
            id: repeater
            model: root.rows
            delegate: CheckBox {
                required property var modelData
                objectName: "checkRow"
                property string expectedSource: root.sourceText
                x: modelData.indent * 8
                width: 480
                height: 36
                text: modelData.label
                checked: modelData.checked
                onClicked: root.apply(expectedSource, modelData.offset, checked)
            }
        }
    }
}
