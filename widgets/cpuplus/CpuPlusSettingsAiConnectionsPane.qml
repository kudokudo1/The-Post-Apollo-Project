import QtQuick
import "../../components"

// III.3: static, reviewed presentation of the III.2 candidate.
// Not a runtime inventory, broker, discovery endpoint or provider health probe.
// CI checks the operation names against the Python catalog. No owner I/O.
Item {
    id: aiPane
    readonly property var capabilityRows: ["knowledge.list", "knowledge.search", "knowledge.read", "notes.list", "notes.search", "notes.read"]
    readonly property var providerRows: [
        {name: "CLAUDE CODE", evidence: "PHASE II // PILOT VERIFIED"},
        {name: "CHATGPT", evidence: "INTEGRATION PENDING"},
        {name: "GEMINI", evidence: "INTEGRATION PENDING"},
        {name: "FOREST", evidence: "NATIVE INTEGRATION PENDING"}
    ]

    Flickable {
        id: scroll
        objectName: "cpuplusScrollSettingsAiConnectionsPane"
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: Math.max(height, body.y + body.implicitHeight + 12)

        Column {
            id: body
            x: 5
            y: 7
            width: Math.max(0, scroll.width - 13 - scrollRail.reservedExtent)
            spacing: 8

            GohuText {
                width: parent.width
                text: "AI // CONNECTIONS"
                font.pixelSize: 12
                color: Colors.cyan
                wrapMode: Text.WordWrap
            }
            GohuText {
                width: parent.width
                text: "PRODUCTION ACCESS // HOLD"
                font.pixelSize: 11
                color: Colors.orange
                wrapMode: Text.WordWrap
            }
            GohuText {
                width: parent.width
                text: "DEFINED // " + aiPane.capabilityRows.length + "   ENABLED // 0"
                font.pixelSize: 10
                color: Colors.white
                wrapMode: Text.WordWrap
            }
            QuietText {
                width: parent.width
                text: "CATALOG PREVIEW // NO LIVE ASSISTANT STATUS OR GRANTS"
                color: Colors.white
                font.pixelSize: 10
                wrapMode: Text.WordWrap
            }
            CpuPlusSettingsAiPermissionPreview {
                width: parent.width
            }
            Rectangle { width: parent.width; height: 1; color: Colors.cyan }
            GohuText {
                width: parent.width
                text: "ASSISTANTS // INTEGRATION EVIDENCE"
                color: Colors.magenta
                font.pixelSize: 10
                wrapMode: Text.WordWrap
            }
            Repeater {
                model: aiPane.providerRows
                delegate: Column {
                    required property var modelData
                    width: body.width
                    spacing: 3
                    GohuText {
                        width: parent.width
                        text: parent.modelData.name
                        color: Colors.white
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                    }
                    QuietText {
                        width: parent.width
                        text: parent.modelData.evidence
                        color: Colors.cyan
                        font.pixelSize: 10
                        wrapMode: Text.WordWrap
                    }
                    QuietText {
                        width: parent.width
                        text: "LIVE ENROLLMENT // UNVERIFIED"
                        color: Colors.orange
                        font.pixelSize: 9
                        wrapMode: Text.WordWrap
                    }
                }
            }
            Rectangle { width: parent.width; height: 1; color: Colors.cyan }
            GohuText {
                width: parent.width
                text: "CAPABILITIES // CANDIDATE V0"
                color: Colors.magenta
                font.pixelSize: 10
                wrapMode: Text.WordWrap
            }
            Repeater {
                model: aiPane.capabilityRows
                delegate: GohuText {
                    required property string modelData
                    width: body.width
                    text: modelData + " // HOLD"
                    color: Colors.white
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
                }
            }
            Rectangle { width: parent.width; height: 1; color: Colors.cyan }
            QuietText {
                width: parent.width
                text: "NEXT // VERIFIED ENROLLMENT AND OWNER-MEDIATED RESOURCE PERMISSIONS"
                color: Colors.white
                font.pixelSize: 10
                wrapMode: Text.WordWrap
            }
            GohuText {
                width: parent.width
                text: "GRANT / CONNECT // UNAVAILABLE"
                color: Colors.orange
                font.pixelSize: 10
                wrapMode: Text.WordWrap
            }
        }
    }
    NeonScrollBar {
        id: scrollRail
        objectName: "cpuplusRailSettingsAiConnectionsPane"
        flickable: scroll
        geometryMode: "viewport"
        gutterContent: body
        visible: scroll.visible && scrollable
    }
}
