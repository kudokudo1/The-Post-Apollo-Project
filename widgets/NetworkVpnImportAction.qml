import QtQuick
import Quickshell
import Quickshell.Io
import "../components"

// The local picker/review process owns the sensitive candidate. QML sees
// only the fixed status code, never a path, provider credentials or settings.
Column {
    id: root
    objectName: "networkVpnImportAction"
    property bool available: true
    property bool hold: false
    property bool busy: picker.running || awaiting
    property bool awaiting: false
    property bool exited: false
    property bool received: false
    property bool exitOk: false
    property string status: ""
    property string resultCode: ""
    signal saved()
    spacing: 4
    function begin() {
        if (!available || busy || hold) return false
        awaiting = true; exited = false; received = false; exitOk = false
        resultCode = ""; status = "CHOOSE FILE // REVIEW"
        picker.running = true
        return true
    }
    function settle() {
        if (!awaiting || !exited || !received) return
        awaiting = false
        const codes = {
            SAVED_INACTIVE: "SAVED // INACTIVE",
            CANCELLED: "IMPORT CANCELLED",
            EXTERNAL_MATERIAL: "UNSUPPORTED MATERIAL // USE ADVANCED EDITOR",
            PLUGIN_UNAVAILABLE: "NO SUPPORTED PLUGIN INSTALLED",
            ISOLATION_UNAVAILABLE: "SAFE IMPORT UNAVAILABLE",
            PICKER_UNAVAILABLE: "FILE PICKER UNAVAILABLE",
            INVALID_FILE: "LOCAL CONFIG FILE REQUIRED",
            INVALID_MATERIAL: "INVALID CERTIFICATE / KEY MATERIAL",
            MATERIAL_STORAGE_REFUSED: "PRIVATE MATERIAL STORAGE REFUSED",
            IMPORT_REFUSED: "CONFIG REFUSED // CHECK PROVIDER",
            OUTCOME_UNKNOWN: "OUTCOME UNKNOWN // CHECK SAVED PROFILES"
        }
        const code = exitOk && Object.prototype.hasOwnProperty.call(codes,resultCode) ? resultCode : "OUTCOME_UNKNOWN"
        status = codes[code]
        hold = code === "OUTCOME_UNKNOWN"
        if (code === "SAVED_INACTIVE") saved()
    }
    Process {
        id: picker
        command: ["/usr/bin/python3","-B",Quickshell.shellPath("scripts/network/vpn_import.py")]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.resultCode = String(JSON.parse(text).code ?? "") }
                catch (_) { root.resultCode = "" }
                root.received = true; root.settle()
            }
        }
        onExited: (code,signal) => {
            root.exitOk = code === 0 && signal === 0
            root.exited = true; root.settle()
        }
    }
    ModeButton {
        id: importButton
        objectName: "networkImportSavedVpn"
        width: parent.width; height: 43
        labelText: "IMPORT SAVED\nVPN CONFIG"
        labelFontSize: 9
        bordered: true
        enabled: root.available && !root.busy && !root.hold
        customArtwork: true
        primaryGlowEnabled:false;labelGlowEnabled:false
        idlePrimaryColor:Colors.blue
        Item{
            anchors.centerIn:parent;width:caption.implicitWidth;height:caption.implicitHeight
            GohuText{id:caption;objectName:"networkImportSavedVpnLabel";anchors.fill:parent;text:importButton.labelText;font.pixelSize:9;horizontalAlignment:Text.AlignHCenter;color:importButton.primaryColor}
            TextHashInkMask{objectName:"networkImportSavedVpnHash";anchors.fill:caption;z:-1;glyph:caption;markup:caption.text;ink:importButton.primaryGlowColor;glowActive:importButton.visible&&!importButton.pressed}
        }
        Accessible.name: "Import Saved VPN Configuration"
        onTriggered: root.begin()
    }
    NetworkHashText {
        width: parent.width
        visible: root.status.length > 0
        text: root.status
        font.pixelSize: 9
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        color: root.hold ? Colors.orange : Colors.cyan
    }
}
