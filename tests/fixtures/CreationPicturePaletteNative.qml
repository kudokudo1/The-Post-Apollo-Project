import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components"

ShellRoot {
    id: root
    // This isolated authoring fixture supplies explicit synthetic selections
    // after the actual import pointer. The separate common-picker native test
    // exercises the genuine Credenza browser and selection owner.
    QtObject {
        id: fixturePicker
        property var lease:null
        property int count:0
        function ownsGeneralPicker(owner){return !!lease&&lease.owner===owner}
        function cancelGeneralPick(owner,notify=true){
            if(!ownsGeneralPicker(owner))return false;
            const q=lease;lease=null;if(notify)q.canceled();return true;
        }
        function beginGeneralPick(owner,spec,accepted,canceled){
            if(lease||spec.mode!=="file"||!spec.extensions.includes("png"))return false;
            const n=count++,q={owner,accepted,canceled};lease=q;
            const directory=Quickshell.env("PA_CREATION_PICKER_ROOT")||Quickshell.env("HOME");
            const path=directory+"/"+(n===0?"selected.png":"invalid.png");
            const uri="file://"+path.split("/").map(encodeURIComponent).join("/");
            Qt.callLater(()=>{
                if(lease!==q)return;lease=null;
                if(n>=2)q.canceled();else q.accepted([uri]);
            });
            return true;
        }
    }
    Component.onCompleted:CredenzaFilePicker.endpoint=fixturePicker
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
                // Reset is itself one reversible edit.
                if (!root.check(root.click("creationStationUndoSwatch") && draft.selectedHex!==old && draft.draftDirty
                        && root.click("creationStationRedoSwatch") && draft.selectedHex===old && !draft.draftDirty,
                        "pointer undo reset and redo exact")) return;
                const wheel=root.find(pane,"creationStationColorWheel");
                const historyBefore=draft.undoActions.length;
                const beforeHue=JSON.stringify(draft.hsv);
                const cx=wheel.centerX,cy=wheel.centerY,rr=wheel.ringMarkerRadius;
                pointer.mousePress(wheel,cx+rr,cy,Qt.LeftButton,Qt.NoModifier,0);
                pointer.mouseMove(wheel,cx,cy+rr,20,Qt.LeftButton,Qt.NoModifier);
                pointer.mouseMove(wheel,cx-rr,cy,20,Qt.LeftButton,Qt.NoModifier);
                pointer.mouseMove(wheel,cx,cy-rr,20,Qt.LeftButton,Qt.NoModifier);
                pointer.mouseRelease(wheel,cx,cy-rr,Qt.LeftButton,Qt.NoModifier,0);
                const afterHue=JSON.stringify(draft.hsv);
                if (!root.check(draft.undoActions.length===historyBefore+1 && beforeHue!==afterHue
                        && root.click("creationStationUndoSwatch") && JSON.stringify(draft.hsv)===beforeHue
                        && root.click("creationStationRedoSwatch") && JSON.stringify(draft.hsv)===afterHue,
                        "actual wheel drag coalesces into one exact HSV history action")) return;
                const slider=root.find(pane,"creationStationHsvSlider_1");
                const sliderStart=JSON.stringify(draft.hsv), sliderCount=draft.undoActions.length;
                pointer.mousePress(slider,slider.width*.8,slider.height/2,Qt.LeftButton,Qt.NoModifier,0);
                pointer.mouseMove(slider,slider.width*.5,slider.height/2,20,Qt.LeftButton,Qt.NoModifier);
                pointer.mouseMove(slider,slider.width*.2,slider.height/2,20,Qt.LeftButton,Qt.NoModifier);
                pointer.mouseRelease(slider,slider.width*.2,slider.height/2,Qt.LeftButton,Qt.NoModifier,0);
                if (!root.check(draft.undoActions.length===sliderCount+1 && JSON.stringify(draft.hsv)!==sliderStart
                        && root.click("creationStationUndoSwatch") && JSON.stringify(draft.hsv)===sliderStart,
                        "shared slider drag is one committed history action")) return;
                if (!root.check(root.click("creationStationResetSwatch") && !draft.canRedoEdit && !draft.draftDirty
                        && draft.selectedHex===old,"new pointer branch invalidates redo")) return;
                // A clean source transition must not replay history across catalogs.
                draft.catalogSnapshot=({ok:true,catalogSha256:"a".repeat(64),bundled:[{
                    id:"fixture",kind:"bundled",name:"Fixture",entrySha256:"b".repeat(64),provenance:{},swatches:[{name:"Test",hex:"#AB1234"}]}]});
                if (!root.check(draft.selectCatalogEntry("bundled:fixture") && !draft.canUndoEdit,
                        "source history boundary "+draft.catalogEntries.length+" "+draft.catalogNotice)) return;
                if (!root.check(draft.editHsv(.1,.4,.8) && root.click("creationStationResetSwatch"),
                        "bundled edit and pointer reset")) return;
                if (!root.check(draft.selectedHex==="#AB1234" && !draft.draftDirty,
                        "catalog exact baseline "+draft.selectedHex+" "+draft.draftDirty)) return;
                if (!root.check(draft.selectCatalogEntry("original") && !draft.canUndoEdit,
                        "return to original source boundary")) return;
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
                const extraId=draft.selectedRole;
                const afterCustom=JSON.stringify(draft.customSwatches);
                if (!root.check(root.click("creationStationRemoveSwatch") && draft.swatchNames.indexOf(extraId)<0
                        && root.click("creationStationUndoSwatch") && draft.selectedRole===extraId
                        && JSON.stringify(draft.customSwatches)===afterCustom
                        && root.click("creationStationRedoSwatch") && draft.swatchNames.indexOf(extraId)<0
                        && root.click("creationStationUndoSwatch") && draft.selectedRole===extraId,
                        "pointer remove undo/redo restores exact custom identity and baseline")) return;
                for(let i=0;i<40;i++) draft.editHsv(i/41,.55,.75);
                if (!root.check(draft.undoActions.length===draft.historyLimit && draft.channelState("h").undo.length===draft.historyLimit && !draft.canRedoEdit,
                        "bounded session history")) return;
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
