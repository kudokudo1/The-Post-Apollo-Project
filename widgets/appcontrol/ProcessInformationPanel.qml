import QtQuick
import QtQuick.Layouts
import "../../components"

// Read-only information overlay. Selection and action authority remain host-owned.
SoulPopup {
    id: root
    property var task: null
    property string purpose: ""
    property string scopeText: ""
    property string virtualMemory: "?"
    contextActive: false
    title: root.semanticText("PROCESS // INFORMATION", Colors.cyan)
    titleFormat: Text.RichText
    titleColor: Colors.cyan
    resizeObjectName: "processInformationTesseract"
    closeObjectName: "processInformationClose"
    onCloseRequested: open = false
    readonly property real scopeNeed: Math.max(0, scopeValue.implicitHeight)
    readonly property real argumentsNeed: Math.max(0, argumentsValue.implicitHeight)
    readonly property real scopeMinimum: Math.min(36, scopeNeed)
    readonly property real argumentsMinimum: Math.min(28, argumentsNeed)
    // Only the two variable-length bodies consume flexible space. Titles, purpose
    // and technical fields remain stationary at every supported panel size.
    readonly property real fixedHeight: 2 * inset + headerHeight + bodyGap + 4 * gap
        + identity.implicitHeight + purposeBlock.implicitHeight
        + technicalBlock.implicitHeight + scopeFrame.chromeHeight + argumentsFrame.chromeHeight
    naturalHeight: fixedHeight + scopeNeed + argumentsNeed
    minimumReadableHeight: fixedHeight + scopeMinimum + argumentsMinimum
    readonly property real flexibleBudget: Math.max(0, height - fixedHeight)
    readonly property real baseNeed: scopeMinimum + argumentsMinimum
    readonly property real extraNeed: Math.max(0, scopeNeed + argumentsNeed - baseNeed)
    readonly property real baseFraction: baseNeed > 0 ? Math.min(1, flexibleBudget / baseNeed) : 0
    readonly property real extraFraction: extraNeed > 0
        ? Math.min(1, Math.max(0, flexibleBudget - baseNeed) / extraNeed) : 0
    readonly property real scopeAllocation: scopeMinimum * baseFraction
        + (scopeNeed - scopeMinimum) * extraFraction
    readonly property real argumentsAllocation: argumentsMinimum * baseFraction
        + (argumentsNeed - argumentsMinimum) * extraFraction
    readonly property string targetIdentity: task
        ? String(task.pid || 0) + "|" + String(task.startTicks || 0) + "|" + String(task.comm || "")
        : ""

    onTargetIdentityChanged: open = false
    onContextActiveChanged: if (!contextActive) open = false
    onOpenChanged: if (open) {
        if (!contextActive || !task) { open = false; return }
        sizeLevel = 0
        scopeScroll.contentY = 0
        argumentsScroll.contentY = 0
    }

    // Like the CAP readout, semantic text is colored, punctuation and unit
    // suffixes are white. Escape even process-supplied metadata before markup.
    function semanticText(value, ink) {
        const tokens = String(value).match(/(?:[A-Za-z0-9]+|\s+|[^A-Za-z0-9\s]+)/g) || []
        return tokens.map(function(token) {
            const neutral = /^(?:B|KiB|MiB|GiB|TiB|KB|MB|GB|TB|Hz|kHz|MHz|GHz|ms|s|ns|us|kB)$/.test(token)
                || /^[^A-Za-z0-9\s]+$/.test(token)
            const safe = token.replace(/&/g, "&amp;").replace(/</g, "&lt;")
                .replace(/>/g, "&gt;").replace(/"/g, "&quot;").replace(/'/g, "&#39;")
            return '<font color="' + (neutral ? Colors.white : ink) + '">' + safe + '</font>'
        }).join("")
    }

    function helpInk(word) {
        switch (String(word).toUpperCase()) {
        case "CPU": return Colors.orange
        case "MEM": case "MEMORY": return Colors.magenta
        case "I/O": case "FREEZE": case "THAW": case "RESUME": return Colors.cyan
        case "LIMIT": case "RESTART": case "RESET": return Colors.yellow
        case "KILL": case "END": case "TERMINATE": case "TERM": return Colors.red
        default: return Colors.white
        }
    }
    function helpText(value) {
        const tokens = String(value).match(/I\/O|[A-Za-z]+|[^A-Za-z]+/gi) || []
        return tokens.map(function(token) {
            const safe = token.replace(/&/g,"&amp;").replace(/</g,"&lt;")
                .replace(/>/g,"&gt;").replace(/"/g,"&quot;").replace(/'/g,"&#39;")
                .replace(/\n/g,"<br/>")
            return '<font color="' + helpInk(token) + '">' + safe + '</font>'
        }).join("")
    }

    visible: contextActive && open && !!task && height > 0

    Column {
        id: identity
        width: parent.width
        spacing: 3
        SoulPopupText {
            width: parent.width
            text: root.task ? root.semanticText(String(root.task.comm || "PROCESS")
                + " // PID " + String(root.task.pid || "?")
                + " • " + String(root.task.user || "?")
                + " • " + String(root.task.state || "?"), Colors.orange) : ""
            textFormat: Text.RichText
            color: Colors.orange
            font.pixelSize: 13
            wrapMode: Text.WrapAnywhere
        }
        SoulPopupText {
            objectName: "processInformationBirthIdentity"
            width: parent.width
            text: root.task ? "START TICKS " + String(root.task.startTicks || "?") + " • PID + START TICKS + NAME verify process identity. State: S sleeping, R running, L locked pages, l multithreaded." : ""
            textFormat: Text.PlainText
            color: Colors.white
            font.pixelSize: 10
            wrapMode: Text.Wrap
        }
    }
    Column {
        id: purposeBlock
        width: parent.width
        spacing: 3
        SoulPopupText {
            width: parent.width
            text: "PROCESS PURPOSE"
            color: Colors.orange
            font.pixelSize: 12
        }
        Item {
            width: parent.width
            height: purposeText.implicitHeight
            SoulPopupText {
                id: purposeText
                objectName: "processInformationPurpose"
                width: parent.width
                text: root.helpText(root.purpose || "NO DESCRIPTION AVAILABLE")
                textFormat: Text.RichText
                wrapMode: Text.Wrap
                color: Colors.white
                font.pixelSize: 12
            }
        }
    }
    Rectangle {
        id: scopeFrame
        objectName: "processInformationScope"
        width: parent.width
        readonly property real chromeHeight: scopeTitle.implicitHeight + 15
        height: chromeHeight + root.scopeAllocation
        color: Colors.black
        border.color: Colors.cyan
        clip: true
        SoulPopupText {
            id: scopeTitle
            x: 7
            y: 5
            width: Math.max(0, parent.width - 14)
            text: root.semanticText("PROCESS SCOPE //", Colors.cyan) + " " + root.helpText("LIMIT") + " " + root.semanticText("= THIS PROCESS", Colors.cyan)
            textFormat: Text.RichText
            wrapMode: Text.Wrap
            color: Colors.cyan
            font.pixelSize: 11
        }
        Flickable {
            id: scopeScroll
            objectName: "processInformationScopeScroll"
            anchors.top: scopeTitle.bottom
            anchors.topMargin: 3
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 7
            anchors.left: parent.left
            anchors.leftMargin: 7
            anchors.right: parent.right
            anchors.rightMargin: 19
            contentWidth: width
            contentHeight: scopeValue.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            interactive: contentHeight > height
            onHeightChanged: contentY = Math.max(0, Math.min(contentY, contentHeight - height))
            onContentHeightChanged: contentY = Math.max(0, Math.min(contentY, contentHeight - height))
            SoulPopupText {
                id: scopeValue
                width: scopeScroll.width
                text: root.helpText(root.scopeText || "NO LIVE PROCESS SCOPE FOUND")
                textFormat: Text.RichText
                wrapMode: Text.WrapAnywhere
                color: Colors.white
                font.pixelSize: 11
            }
        }
        NeonScrollBar {
            objectName: "processInformationScopeRail"
            flickable: scopeScroll
            geometryMode: "box"
            geometryHost: scopeFrame
            visible: scrollable
            railColor: Colors.cyan
            handleColor: Colors.magenta
            wheelEnabled: false
        }
    }
    Column {
        id: technicalBlock
        width: parent.width
        spacing: 3
        SoulPopupText {
            width: parent.width
            text: "TECHNICAL INFORMATION"
            color: Colors.magenta
            font.pixelSize: 12
        }
        Repeater {
            model: [
                ["USER", root.task ? String(root.task.user || "?") : "?", Colors.cyan],
                ["PPID", root.task ? String(root.task.ppid || "?") : "?", Colors.orange],
                ["VIRT", root.virtualMemory, Colors.magenta],
                ["STATE", root.task ? String(root.task.state || "?") : "?", Colors.cyan]
            ]
            delegate: RowLayout {
                required property var modelData
                width: technicalBlock.width
                spacing: 8
                SoulPopupText {
                    Layout.preferredWidth: 64
                    text: modelData[0]
                    color: modelData[2]
                    font.pixelSize: 11
                }
                SoulPopupText {
                    Layout.fillWidth: true
                    text: root.semanticText(modelData[1], modelData[2])
                    textFormat: Text.RichText
                    wrapMode: Text.WrapAnywhere
                    color: modelData[2]
                    font.pixelSize: 11
                }
            }
        }
    }
    Rectangle {
        id: argumentsFrame
        objectName: "processInformationCommandFrame"
        width: parent.width
        readonly property real chromeHeight: argumentsTitle.implicitHeight + 15
        height: chromeHeight + root.argumentsAllocation
        color: Colors.black
        border.color: Colors.magenta
        clip: true
        SoulPopupText {
            id: argumentsTitle
            x: 7
            y: 5
            width: Math.max(0, parent.width - 14)
            text: "COMMAND LINE"
            color: Colors.magenta
            font.pixelSize: 11
        }
        Flickable {
            id: argumentsScroll
            objectName: "processInformationArgumentsScroll"
            anchors.top: argumentsTitle.bottom
            anchors.topMargin: 3
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 7
            anchors.left: parent.left
            anchors.leftMargin: 7
            anchors.right: parent.right
            anchors.rightMargin: 19
            contentWidth: width
            contentHeight: argumentsValue.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            interactive: contentHeight > height
            onHeightChanged: contentY = Math.max(0, Math.min(contentY, contentHeight - height))
            onContentHeightChanged: contentY = Math.max(0, Math.min(contentY, contentHeight - height))
            SoulPopupText {
                id: argumentsValue
                objectName: "processInformationArguments"
                width: argumentsScroll.width
                text: root.task ? String(root.task.args || "") : ""
                textFormat: Text.PlainText
                wrapMode: Text.WrapAnywhere
                font.pixelSize: 10
                color: Colors.white
            }
        }
        NeonScrollBar {
            objectName: "processInformationArgumentsRail"
            flickable: argumentsScroll
            geometryMode: "box"
            geometryHost: argumentsFrame
            visible: scrollable
            railColor: Colors.magenta
            handleColor: Colors.magenta
            wheelEnabled: false
        }
    }
}
