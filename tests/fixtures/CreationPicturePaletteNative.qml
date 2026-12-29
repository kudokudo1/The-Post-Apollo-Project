import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id: root
    property int phase: 0
    property int ticks: 0
    TestEvent { id: pointer }
    CreationStationPaletteDraft { id: draft }
    Window {
        visible: true; width: 900; height: 260
        CreationStationPalettePane { id: pane; anchors.fill:parent; draft:draft }
    }
    function find(item,name) {
        if (item.objectName===name) return item;
        for (const child of item.children || []) {
            const found=find(child,name);
            if (found) return found;
        }
        return null;
    }
    function check(ok,label) {
        if (!ok) { console.error("PICTURE_FAIL",label); Qt.callLater(()=>Qt.exit(1)); }
        return ok;
    }
    function click(name) {
        const item=find(pane,name);
        return !!item && pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);
    }
    property string original: ""
    property string originalPicture: ""
    property string pictureNeighbor: ""
    Timer {
        interval: 180; repeat:true; running:true
        onTriggered: {
            if (++root.ticks>65) { root.check(false,"timeout"); return; }
            const panel=root.find(pane,"creationStationPicturePalette");
            if (!panel) return;
            switch(root.phase) {
            case 0:
                root.original=JSON.stringify(draft.document);
                const old=draft.selectedHex;
                if (!root.check(draft.editHsv(.43,.6,.7) && draft.draftDirty
                        && root.click("creationStationResetSwatch") && draft.selectedHex===old
                        && draft.selectedRole==="red" && !draft.draftDirty,"pointer Original reset exact and clean")) return;
                root.original=JSON.stringify(draft.document);
                if (!root.check(root.click("creationStationPictureImport"),"pointer import")) return;
                root.phase++;
                break;
            case 1:
                if (panel.picking) return;
                if (!root.check(panel.candidate && root.find(pane,"creationStationPictureThumbnail").status===Image.Ready
                        && panel.candidate.preview.source.width===200 && !draft.draftDirty
                        && JSON.stringify(draft.document)===root.original,"real helper candidate thumbnail; no draft yet")) return;
                if (!root.check(root.click("creationStationPictureGenerate"),"pointer generate")) return;
                root.phase++;
                break;
            case 2:
                if (!root.check(draft.sourceKind==="picture" && draft.draftDirty && draft.swatchNames.length===2
                        && draft.sourceReceipt.source.imageSha256===panel.candidate.preview.source.imageSha256
                        && JSON.stringify(draft.document)===root.original,"source-only editable draft, exact receipt, no semantic mutation")) return;
                root.originalPicture=draft.selectedHex;
                root.pictureNeighbor=draft.colorFor(draft.swatchNames[1]);
                const selected=draft.selectedRole;
                if (!root.check(draft.editHsv(.2,.5,.7) && draft.draftDirty && !draft.selectCatalogEntry("original"),"editable guarded draft")) return;
                if (!root.check(root.click("creationStationResetSwatch") && draft.selectedHex===root.originalPicture
                        && draft.selectedRole===selected && draft.colorFor(draft.swatchNames[1])===root.pictureNeighbor
                        && draft.draftDirty,"picture pointer reset exact; still unsaved source; adjacent untouched")) return;
                const extra=draft.addSwatch();
                const extraColor=draft.selectedHex;
                if (!root.check(draft.editHsv(.5,.7,.8)&&root.click("creationStationResetSwatch")
                        && draft.selectedRole===extra && draft.selectedHex===extraColor && draft.draftDirty,
                        "custom initial color pointer reset preserves added swatch")) return;
                root.original=JSON.stringify(draft.customSwatches);
                if (!root.check(root.click("creationStationPictureImport"),"pointer import invalid")) return;
                root.phase++;
                break;
            case 3:
                if (panel.picking) return;
                if (!root.check(!panel.candidate && !panel.canGenerate && panel.notice==="INVALID PICTURE"
                        && JSON.stringify(draft.customSwatches)===root.original && draft.draftDirty,"invalid image refuses, dirty draft survives")) return;
                console.info("CREATION_PICTURE_PALETTE_NATIVE_PASS");
                Qt.callLater(()=>Qt.exit(0));
                break;
            }
        }
    }
}
