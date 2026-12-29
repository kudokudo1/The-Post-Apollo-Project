import QtQuick
import "../components"

// Read-only, binding-driven view. No native placement claims, no execution.
Column {
    id: root
    property var rows: []
    property color structuralColor: Colors.white
    readonly property var outputs: {
        const result = [];
        for (const row of rows) {
            if (!row.output || !row.outputRect || result.some(o => o.name === row.output)) continue;
            result.push({name: row.output, rect: row.outputRect});
        }
        return result;
    }
    spacing: 8
    GohuText {
        width: parent.width
        text: root.rows.length + " REGISTERED WIDGETS // "
            + root.rows.filter(row => row.open).length + " OPEN"
        color: Colors.cyan
        font.pixelSize: 11
        wrapMode: Text.Wrap
    }
    GohuText {
        width: parent.width
        text: "REQUESTED GEOMETRY // NOT NATIVE PLACEMENT PROOF"
        color: Colors.orange
        font.pixelSize: 10
        wrapMode: Text.Wrap
    }
    Repeater {
        model: root.outputs
        delegate: Column {
            id: outputGroup
            required property var modelData
            width: root.width
            spacing: 4
            GohuText {
                width: parent.width
                color: Colors.cyan
                font.pixelSize: 11
                text: outputGroup.modelData.name + " // "
                    + outputGroup.modelData.rect.width + " × " + outputGroup.modelData.rect.height
                wrapMode: Text.Wrap
            }
            Rectangle {
                id: miniature
                width: parent.width
                height: Math.max(48, Math.min(200, width * outputGroup.modelData.rect.height / outputGroup.modelData.rect.width))
                color: Colors.black
                border.width: 1
                border.color: root.structuralColor
                clip: true
                Repeater {
                    model: root.rows.filter(row => row.visible && (row.nativeConfiguredRect || row.rect) && row.output === outputGroup.modelData.name)
                    delegate: Rectangle {
                        required property var modelData
                        readonly property var displayRect: modelData.nativeConfiguredRect || modelData.rect
                        x: (displayRect.x - outputGroup.modelData.rect.x) * miniature.width / outputGroup.modelData.rect.width
                        y: (displayRect.y - outputGroup.modelData.rect.y) * miniature.height / outputGroup.modelData.rect.height
                        width: Math.max(1, displayRect.width * miniature.width / outputGroup.modelData.rect.width)
                        height: Math.max(1, displayRect.height * miniature.height / outputGroup.modelData.rect.height)
                        color: Qt.rgba(0, 0.7, 0.9, 0.12)
                        border.width: 1
                        border.color: modelData.nativeConfiguredRect ? Colors.green : Colors.cyan
                        clip: true
                        GohuText {
                            anchors.fill: parent
                            anchors.margins: 2
                            text: modelData.name
                            color: Colors.white
                            font.pixelSize: 9
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
    Repeater {
        model: root.rows
        delegate: Rectangle {
            id: widgetRow
            required property var modelData
            width: root.width
            height: details.implicitHeight + 16
            color: Colors.dark
            border.width: 1
            border.color: root.structuralColor
            Column {
                id: details
                x: 8
                y: 8
                width: Math.max(0, parent.width - 16)
                spacing: 4
                GohuText {
                    width: parent.width
                    text: widgetRow.modelData.name + " // "
                        + (widgetRow.modelData.source === "ambiguous" ? "AMBIGUOUS ID"
                            : widgetRow.modelData.visible ? "OPEN" : widgetRow.modelData.open ? "HIDDEN" : "CLOSED")
                    color: root.structuralColor
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                }
                GohuText {
                    width: parent.width
                    visible: widgetRow.modelData.visible
                    text: widgetRow.modelData.rect
                        ? (widgetRow.modelData.output || "OUTPUT UNKNOWN") + " // X " + widgetRow.modelData.rect.x
                            + " / Y " + widgetRow.modelData.rect.y + " // "
                            + widgetRow.modelData.rect.width + " × " + widgetRow.modelData.rect.height
                            + "\n" + widgetRow.modelData.source.toUpperCase()
                        : "GEOMETRY UNAVAILABLE"
                    color: Colors.cyan
                    font.pixelSize: 10
                    wrapMode: Text.Wrap
                }
                GohuText {
                    objectName: "nativeSpatialAtlasReceipt"
                    width: parent.width
                    visible: widgetRow.modelData.visible && !!widgetRow.modelData.nativeConfiguredRect
                    text: {
                        const r = widgetRow.modelData.nativeConfiguredRect;
                        const c = widgetRow.modelData.nativeCommittedSize;
                        if (!r || !c) return "";
                        return "NATIVE CONFIGURED // X " + r.x + " / Y " + r.y
                            + " // " + r.width + " × " + r.height
                            + "\nCLIENT COMMITTED // " + c.width + " × " + c.height
                            + "\nPRESENTATION UNVERIFIED";
                    }
                    color: Colors.green
                    font.pixelSize: 10
                    wrapMode: Text.Wrap
                }
            }
        }
    }
}
