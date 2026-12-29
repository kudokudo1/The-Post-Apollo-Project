import QtQuick
import "../components"
import "../services/tomograph/SourceInventory.js" as Inventory

SectionFrame {
    id: root
    property var catalog: []
    property var selectedTextDraftHandoff: null
    // Source-only metadata, not live owner records. Keep native ordinary
    // text selection independent of expansion/navigation controls.
    component InventoryText: SelectableGohuText {
        textFormat: text.indexOf("<") >= 0 ? Text.AutoText : Text.PlainText
        selectedTextDraftHandoff: root.selectedTextDraftHandoff
    }
    property bool expanded: false
    property bool ownersExpanded: false
    property string selectedDomain: ""
    readonly property var audited: Inventory.audit()
    readonly property var domains: Inventory.domainRows(audited,catalog)
    readonly property var selectedGroup: domains.find(row=>row.domain===selectedDomain) || null
    readonly property bool wideLayout: width>=420
    implicitHeight: body.implicitHeight+16
    inset: 8
    fillColor: Colors.black
    borderColor: Colors.cyan
    Column {
        id: body
        width: parent.width
        spacing: 9
        InventoryText {
            width: parent.width
            text: "SOURCE INVENTORY"
            color: Colors.cyan
            font.pixelSize: root.wideLayout?18:13
        }
        InventoryText {
            width: parent.width
            text: root.audited.definitions+" QML definitions across "+root.domains.length+" source domains"
            color: Colors.white
            font.pixelSize: root.wideLayout?17:12
            wrapMode: Text.Wrap
        }
        InventoryText {
            width: parent.width
            text: "Audited revision "+root.audited.revision.slice(0,12)+". These are source files, not running services. Classification is shown where reviewed. Remaining definitions may be helpers or experimental code."
            color: Colors.white
            font.pixelSize: root.wideLayout?14:11
            wrapMode: Text.Wrap
        }
        ActionButton {
            width: parent.width
            height: 32
            label: root.ownersExpanded?"HIDE OWNER GROUPS":"INSPECT OWNER GROUPS"
            accentColor: Colors.magenta
            onLeftClicked: root.ownersExpanded=!root.ownersExpanded
        }
        Loader {
            width: parent.width
            active: root.ownersExpanded
            visible: active
            height: active && item ? item.implicitHeight : 0
            sourceComponent: Column {
                width: parent.width
                spacing: 10
                InventoryText {
                    width: parent.width
                    text: "Reviewed source ownership only. Shared child components are not separate additive resource totals."
                    color: Colors.white
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                }
                Repeater {
                    model: Inventory.ownerGroups()
                    delegate: Column {
                        id: group
                        required property var modelData
                        width: parent.width
                        spacing: 5
                        InventoryText { width: parent.width; text: group.modelData.label; color: Colors.magenta; font.pixelSize: 13; wrapMode: Text.Wrap }
                        Repeater {
                            model: group.modelData.paths
                            delegate: GohuText {
                                required property var modelData
                                width: parent.width
                                text: modelData.path.split("/").pop()+" • "+modelData.kind
                                color: Colors.white
                                font.pixelSize: 11
                                wrapMode: Text.Wrap
                            }
                        }
                        Rectangle { width: parent.width; height: 1; color: Colors.magenta; opacity: 0.4 }
                    }
                }
            }
        }
        ActionButton {
            width: parent.width
            height: 32
            label: root.expanded?"HIDE SOURCE DOMAINS":"INSPECT SOURCE DOMAINS"
            accentColor: Colors.cyan
            onLeftClicked: root.expanded=!root.expanded
        }
        Loader {
            width: parent.width
            active: root.expanded
            visible: active
            height: active && item ? item.implicitHeight : 0
            sourceComponent: Column {
                width: parent.width
                spacing: 8
                InventoryText {
                    width: parent.width
                    text: "Catalogued / QML definitions"
                    color: Colors.white
                    font.pixelSize: 12
                }
                Repeater {
                    model: root.domains
                    delegate: Column {
                        required property var modelData
                        width: parent.width
                        spacing: 4
                        ActionButton {
                            width: parent.width
                            height: 30
                            label: modelData.domain.toUpperCase()+"  "+modelData.registered+" / "+modelData.definitions
                            selected: root.selectedDomain===modelData.domain
                            accentColor: Colors.cyan
                            onLeftClicked: root.selectedDomain=root.selectedDomain===modelData.domain?"":modelData.domain
                        }
                        Loader {
                            width: parent.width
                            active: root.selectedDomain===modelData.domain
                            visible: active
                            height: active && item ? item.implicitHeight : 0
                            sourceComponent: Column {
                                width: parent.width
                                spacing: 6
                                Repeater {
                                    model: root.selectedGroup ? root.selectedGroup.paths : []
                                    delegate: Column {
                                        required property var modelData
                                        width: parent.width
                                        spacing: 3
                                        InventoryText {
                                            width: parent.width
                                            text: modelData.path
                                            color: Colors.white
                                            font.pixelSize: 11
                                            wrapMode: Text.WrapAnywhere
                                        }
                                        GohuText {
                                            width: parent.width
                                            text: (modelData.catalogued?"CATALOGUED":"NOT CATALOGUED")+(modelData.classification?" / "+modelData.classification.kind.toUpperCase():" / NOT CLASSIFIED")
                                            color: modelData.catalogued?Colors.cyan:Colors.white
                                            font.pixelSize: 11
                                            wrapMode: Text.Wrap
                                        }
                                        GohuText {
                                            width: parent.width
                                            visible: !!modelData.classification
                                            text: modelData.classification ? modelData.classification.purpose+"\nSource owner: "+modelData.classification.owner : ""
                                            color: Colors.white
                                            font.pixelSize: 11
                                            wrapMode: Text.Wrap
                                        }
                                        Rectangle { width: parent.width; height: 1; color: Colors.cyan; opacity: 0.3 }
                                    }
                                }
                                InventoryText {
                                    width: parent.width
                                    visible: root.selectedGroup && root.selectedGroup.definitions===0
                                    text: "No QML definitions in this source domain. Non-QML files are not classified here."
                                    color: Colors.white
                                    font.pixelSize: 11
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
