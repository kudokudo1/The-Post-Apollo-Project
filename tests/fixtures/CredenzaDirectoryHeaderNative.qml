import QtQuick
import Quickshell
import "widgets"

ShellRoot {
    id: harness
    CredenzaW { id: credenza }
    property int stage: 0
    property int ticks: 0
    readonly property string home: Quickshell.env("HOME")
    function find(item, name) {
        if (item.objectName === name) return item;
        for (const child of item.children ?? []) {
            const result = find(child, name);
            if (result) return result;
        }
        return null;
    }
    function require(ok, message) {
        if (!ok) { console.error("CREDENZA_HEADER_FAIL", message); Qt.exit(1); }
        return ok;
    }
    Component.onCompleted: credenza.menuOpen = true
    Timer {
        interval: 200; running: true; repeat: true
        onTriggered: {
            if (++harness.ticks > 70) { harness.require(false, "timeout " + harness.stage); return; }
            const header = harness.find(credenza.contentItem,"credenzaDirectoryHeader");
            if (!header || !header.visible || !header.width) return;
            if (!harness.require(header.text === "CREDENZA // " + credenza.activeDirectory, "actual title bound to active directory")) return;
            if (harness.stage === 0) {
                // Verify the opt-in reaches the real mounted shared controls,
                // not a parallel demo or a painted mock of the header.
                const controls = [["managedHeaderSoul","soulPrismRim"],["managedHeaderCube","tesseractPrismRim"],["managedHeaderClose","closePrismRim"]];
                for (const [name,oldName] of controls) {
                    const button=harness.find(credenza.contentItem,name);
                    if (!button || !button.width || !button.visible) return;
                    const seam=harness.find(button,"moldedActionSeamLight"), old=harness.find(button,oldName);
                    if (!harness.require(button.moldedSeamIllumination&&seam?.active&&seam.clip&&old&&!old.visible,
                         name+" actual recessed lighting"))return;
                }
                console.info("CREDENZA_SEAM_MOUNT_PASS");
                if (!harness.require(!credenza.filesView && credenza.activeDirectory === harness.home, "media initial home")) return;
                credenza.openOrdinaryDirectory(harness.home + "/Documents");
                harness.stage = 1;
            } else if (harness.stage === 1 && credenza.activeDirectory === harness.home + "/Documents") {
                if (!harness.require(credenza.filesView, "actual Files navigation")) return;
                credenza.filesView = false; harness.stage = 2;
            } else if (harness.stage === 2 && credenza.activeDirectory === harness.home) {
                credenza.filesView = true; harness.stage = 3;
            } else if (harness.stage === 3 && credenza.activeDirectory === harness.home + "/Documents") {
                if (!harness.require(header.text.indexOf("/Documents") >= 0, "independent Files history restored")) return;
                credenza.openOrdinaryDirectory(harness.home); harness.stage = 4;
            } else if (harness.stage === 4 && credenza.activeDirectory === harness.home) {
                console.info("CREDENZA_HEADER_NATIVE_PASS"); Qt.quit();
            }
        }
    }
}
