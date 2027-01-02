import QtQuick
import Quickshell
import "widgets/cpuplus"
import qs.services.connections

ShellRoot {
    id: root
    property int ids: 0
    property int telegrams: 0
    property int stage: 0
    property int ticks: 0
    FloatingWindow {
        id: win
        visible: true
        title: "CONNECTIONS-CAPTION-FIXTURE"
        implicitWidth: 920
        implicitHeight: 760
        Rectangle {
            anchors.fill: parent
            color: "#1b0623"
            CpuPlusUniversalSignInHeaderPane {
                id: header
                x: 10; y: 10; width: 470; height: implicitHeight
                panelActive: false
                onIdManagementRequested: root.ids++
            }
            CpuPlusSettingsConnectionsDetailsPane {
                id: details
                x: 490; y: 10; width: 410; height: 730
                selectedId: "telegram"
                onTelegramOpenRequested: root.telegrams++
            }
        }
    }
    function find(item, predicate) {
        if (predicate(item)) return item
        for (const kid of item.children || []) {
            const result = find(kid, predicate)
            if (result) return result
        }
        return null
    }
    function openLabels(item, out) {
        if (item.openArtworkEnabled === true) out.push(item.label)
        for (const kid of item.children || []) openLabels(kid,out)
    }
    function ready(pane, name, marker) {
        const btn = find(pane, i => i.label === name && i.openArtworkEnabled === true)
        // Inspect the actual selected control through the loaded visual hierarchy,
        // not a model or caption-only fixture. Emit precise diagnostics if the
        // window/geometry/formatting differs on a native runner.
        const art = btn ? find(btn,i => i.objectName === "openControlArtwork") : null
        const label = btn ? btn.labelItem : null
        if (root.ticks % 10 === 0 && !btn) {
            const labels=[]
            openLabels(pane,labels)
            console.info("CAPTION_OPEN_LABELS "+JSON.stringify(labels))
        }
        if (root.ticks % 10 === 0)
            console.info("CAPTION_GEOMETRY "+JSON.stringify({
                name:name, paneVisible:pane.visible, paneWidth:pane.width,
                paneHeight:pane.height, windowVisible:win.visible, windowWidth:win.width,
                buttonFound:!!btn, buttonVisible:btn?btn.visible:false,
                buttonWidth:btn?btn.width:0, buttonHeight:btn?btn.height:0,
                available:btn?btn.available:false, fits:btn?btn.captionFits:false,
                caption:btn?btn.actionCaption:"",
                labelVisible:label?label.visible:false, labelText:label?label.text:"",
                rawText:label?label.documentSelectionValue:"",
                artFound:!!art, artVisible:art?art.visible:false,
                artHorizontal:art?art.horizontal:false, artWidth:art?art.width:0
            }))
        if (!btn || !btn.visible || !btn.available || !btn.captionFits
                || btn.actionCaption !== "OPEN " + name || !label || !label.visible
                || label.documentSelectionValue !== name
                || label.text.indexOf("OPEN") >= 0 || label.text.indexOf(name) < 0
                || !art || !art.visible || !art.horizontal || art.width < 10) return false
        for (let p=btn.parent; p; p=p.parent) {
            if (p.contentY === undefined || p.contentItem === undefined) continue
            const pt=btn.mapToItem(p,btn.width/2,btn.height/2)
            if (pt.y < 15 || pt.y > p.height-15) {
                const next=btn.mapToItem(p.contentItem,0,0)
                p.contentY=Math.max(0,Math.min(p.contentHeight-p.height,next.y-50))
                return false
            }
            break
        }
        const pt=btn.mapToItem(win.contentItem,btn.width/2,btn.height/2)
        console.info(marker+" // x="+Math.round(pt.x)+" y="+Math.round(pt.y))
        return true
    }
    Timer {
        interval: 150; repeat: true; running: true
        onTriggered: {
            if (++root.ticks > 60 || root.ids>1 || root.telegrams>1
                    || ConnectionsBroker.credentialActionsEnabled
                    || ConnectionsRequestStatus.hostAuthenticated) {
                console.error("CAPTION_FAIL stage="+root.stage+" ticks="+root.ticks+" ids="+root.ids+" telegrams="+root.telegrams+" broker="+ConnectionsBroker.credentialActionsEnabled+" host="+ConnectionsRequestStatus.hostAuthenticated); Qt.quit(); return
            }
            if (root.stage===0 && root.ticks>5
                    && root.ready(header,"ID MANAGEMENT","ID_READY")) root.stage=1
            else if (root.stage===1 && root.ids===1
                    && root.ready(details,"TELEGRAM","TELEGRAM_READY")) root.stage=2
            else if (root.stage===2 && root.telegrams===1) {
                console.info("CONNECTIONS_OPEN_CAPTION_NATIVE_PASS // exact destination signals only")
                Qt.quit()
            }
        }
    }
}
