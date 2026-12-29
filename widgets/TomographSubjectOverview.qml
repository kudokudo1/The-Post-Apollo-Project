import QtQuick
import "../components"
import "../services/tomograph/ServiceCatalog.js" as Catalog

Item {
    id: root
    property string subjectId: ""
    property var subject: null
    property var catalog: []
    property var selectedTextDraftHandoff: null
    // Only catalog/static explanatory text is admitted to handoff. Raw
    // provider-reported state below remains on its original renderer.
    component CatalogText: SelectableGohuText {
        textFormat: text.indexOf("<") >= 0 ? Text.AutoText : Text.PlainText
        selectedTextDraftHandoff: root.selectedTextDraftHandoff
    }
    property string observationText: ""
    property int retainedEvents: 0
    signal instrumentRequested(string mode)
    readonly property bool wideLayout: width >= 760
    readonly property var coverage: Catalog.coverage(subjectId)
    readonly property var totals: Catalog.coverageSummary(catalog)
    NeonScrollPaneV2 {
        anchors.fill: parent
        contentExtent: body.implicitHeight
        Grid {
            id: body
            width: Math.max(0,parent.width-22)
            columns: root.wideLayout ? 2 : 1
            spacing: 12
            readonly property real cardWidth: Math.max(0,(width-spacing*(columns-1))/columns)
            SectionFrame {
                width: body.cardWidth
                height: purpose.implicitHeight+16
                inset: 8
                borderColor: Colors.cyan
                fillColor: Colors.black
                Column {
                    id: purpose
                    width: parent.width
                    spacing: 7
                    Item {
                        width: parent.width
                        height: purposeTitle.implicitHeight
                        CatalogText {
                            id: purposeTitle
                            width: parent.width
                            text: root.subjectId==="" ? "INVENTORY" : "PURPOSE"
                            color: Colors.cyan
                            font.pixelSize: root.wideLayout ? 18 : 13
                        }
                        TextHashGlow { safeSource: purposeTitle; foregroundColor: purposeTitle.color }
                    }
                    CatalogText {
                        width: parent.width
                        text: root.subject ? root.subject.detail : root.subjectId==="tomograph-self"
                            ? "Records reported service activity and measures selected diagnostic operations."
                            : "A curated list of monitored subjects. Open Source Inventory to inspect the audited source definitions and missing catalog coverage."
                        color: Colors.white
                        font.pixelSize: root.wideLayout ? 16 : 12
                        wrapMode: Text.Wrap
                    }
                    CatalogText {
                        width: parent.width
                        visible: root.subjectId===""
                        text: root.totals.catalogued+" catalogued / "+root.totals.activity+" activity interfaces / "+root.totals.resources+" resource interfaces"
                        color: Colors.white
                        font.pixelSize: root.wideLayout ? 16 : 12
                        wrapMode: Text.Wrap
                    }
                }
            }
            Loader {
                width: body.cardWidth
                active: root.subjectId===""
                visible: active
                height: active && item ? item.implicitHeight : 0
                sourceComponent: TomographSourceInventory {
                    catalog: root.catalog
                    selectedTextDraftHandoff: root.selectedTextDraftHandoff
                }
            }
            SectionFrame {
                width: body.cardWidth
                height: instruments.implicitHeight+16
                inset: 8
                borderColor: Colors.cyan
                fillColor: Colors.black
                Column {
                    id: instruments
                    width: parent.width
                    spacing: 8
                    Item {
                        width: parent.width
                        height: instrumentHeading.implicitHeight
                        CatalogText {
                            id: instrumentHeading
                            width: parent.width
                            text: "AVAILABLE INSTRUMENTS"
                            color: Colors.cyan
                            font.pixelSize: root.wideLayout ? 18 : 13
                        }
                        TextHashGlow { safeSource: instrumentHeading; foregroundColor: instrumentHeading.color }
                    }
                    Repeater {
                        model: [
                            {label:"ACTIVITY",mode:"ACTIVITY",connected:root.coverage.activity||root.subjectId==="",description:"See reported state changes over time."},
                            {label:"RESOURCES",mode:"RESOURCES",connected:root.coverage.resources,description:"Inspect retained data and measured execution counts, where available."},
                            {label:"COMPARE",mode:"RESOURCES",connected:root.coverage.comparison,description:"Compare manual readings inside Resources; a dedicated workspace is not yet implemented."}
                        ]
                        delegate: Column {
                            required property var modelData
                            width: instruments.width
                            spacing: 5
                            ActionButton {
                                width: parent.width
                                height: root.wideLayout ? 40 : 30
                                labelPixelSize: root.wideLayout ? 14 : 11
                                label: modelData.label+(modelData.connected?"":" / NOT CONNECTED")
                                accentColor: modelData.connected?Colors.cyan:Colors.white
                                available: modelData.connected
                                acceptedButtons: Qt.LeftButton
                                onLeftClicked: root.instrumentRequested(modelData.mode)
                            }
                            CatalogText {
                                width: parent.width
                                text: modelData.connected?modelData.description:"No corresponding measurement interface is wired for this subject."
                                color: Colors.white
                                font.pixelSize: root.wideLayout ? 14 : 11
                                wrapMode: Text.Wrap
                            }
                        }
                    }
                }
            }
            SectionFrame {
                visible: root.subjectId!==""
                width: body.cardWidth
                height: visible ? stateBody.implicitHeight+16 : 0
                inset: 8
                borderColor: Colors.cyan
                fillColor: Colors.black
                Column {
                    id: stateBody
                    width: parent.width
                    spacing: 7
                    Item {
                        width: parent.width
                        height: stateHeading.implicitHeight
                        CatalogText {
                            id: stateHeading
                            width: parent.width
                            text: "REPORTED STATE"
                            color: Colors.cyan
                            font.pixelSize: root.wideLayout ? 18 : 13
                        }
                        TextHashGlow { safeSource: stateHeading; foregroundColor: stateHeading.color }
                    }
                    Repeater {
                        model: root.subject ? root.observationText.split("\n") : []
                        delegate: Column {
                            required property string modelData
                            width: stateBody.width
                            spacing: 5
                            GohuText {
                                width: parent.width
                                text: modelData.split(" // ")[0]
                                color: Colors.cyan
                                font.pixelSize: root.wideLayout ? 14 : 11
                                wrapMode: Text.Wrap
                            }
                            GohuText {
                                width: parent.width
                                text: modelData.split(" // ").slice(1).join(" // ") === "UNKNOWN"
                                    ? "Not established by the available reports."
                                    : modelData.split(" // ").slice(1).join(" // ")
                                color: Colors.white
                                font.pixelSize: root.wideLayout ? 16 : 12
                                wrapMode: Text.Wrap
                            }
                            Rectangle { width: parent.width; height: 1; color: Colors.cyan; opacity: 0.35 }
                        }
                    }
                    CatalogText {
                        visible: !root.subject
                        width: parent.width
                        text: root.retainedEvents+" of 256 activity slots occupied."
                        color: Colors.white
                        font.pixelSize: root.wideLayout ? 16 : 12
                        wrapMode: Text.Wrap
                    }
                    CatalogText {
                        width: parent.width
                        text: "A reported state does not establish process liveness, health, CPU usage or RAM usage."
                        color: Colors.white
                        font.pixelSize: root.wideLayout ? 14 : 11
                        wrapMode: Text.Wrap
                    }
                }
            }
            SectionFrame {
                visible: !!root.subject
                width: body.cardWidth
                height: visible?sourceBody.implicitHeight+16:0
                inset: 8
                borderColor: Colors.cyan
                fillColor: Colors.black
                Column {
                    id: sourceBody
                    width: parent.width
                    spacing: 8
                    CatalogText {
                        width: parent.width
                        text: "SOURCE AND OWNERSHIP"
                        color: Colors.cyan
                        font.pixelSize: root.wideLayout ? 18 : 13
                    }
                    Repeater {
                        model: root.subject ? [
                            ["Domain",root.subject.domain],["Kind",root.subject.kind],
                            ["Owner",root.subject.owner],["Relationships",Catalog.relationshipText(root.subject)],
                            ["Source",root.subject.source]
                        ] : []
                        delegate: Column {
                            required property var modelData
                            width: sourceBody.width
                            spacing: 4
                            CatalogText { width: parent.width; text: modelData[0]; color: Colors.cyan; font.pixelSize: root.wideLayout ? 14 : 11 }
                            CatalogText { width: parent.width; text: modelData[1]; color: Colors.white; font.pixelSize: root.wideLayout ? 14 : 11; wrapMode: Text.WrapAnywhere }
                        }
                    }
                }
            }
        }
    }
}
