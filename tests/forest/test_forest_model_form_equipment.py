"""Local model-form controls do not execute or authorize models."""
from pathlib import Path
import shutil
import subprocess
import textwrap
import unittest

ROOT = Path(__file__).resolve().parents[2]


class ForestModelFormEquipmentTests(unittest.TestCase):
    def test_local_equipment_form_and_reasoning_are_independent(self):
        view = (ROOT / "widgets/ForestW.qml").read_text() + "\n" + (ROOT / "widgets/ForestModelWorkspace.qml").read_text()
        self.assertIn("ModelFormPolicy.emptyEquipment(5)", view)
        self.assertIn("ModelFormPolicy.selectedModel(", view)
        self.assertIn("ModelFormPolicy.equip(selectedTreeEquipment, selectedTreeIndex", view)
        self.assertIn("ModelFormPolicy.clearSlot(selectedTreeEquipment, selectedTreeIndex", view)
        self.assertIn("ModelFormPolicy.chooseForm(selectedTreeEquipment, selectedTreeIndex", view)
        self.assertIn('model: ["SMALL", "AUTO", "BIG"]', (ROOT / "components/ForestModelFormRow.qml").read_text())
        slots = (ROOT / "components/ForestModelEquipmentSlots.qml").read_text()
        self.assertIn('model: ["small", "big"]', slots)
        self.assertIn("ForestModelEquipmentSlots {", view)
        self.assertIn("onClearRequested: slot => modelPopup.owner.clearLocalModel(slot)", view)
        self.assertIn("property bool clearOffered: false", slots)
        self.assertIn("property bool clearEnabled: false", slots)
        cherry = (ROOT / "widgets/forest/ui2/CherrySettingsPanel.qml").read_text()
        self.assertIn("ForestWidgets.ForestModelWorkspace {", cherry)
        self.assertIn('clearAllowed:root.ready&&clearOffered', cherry)
        self.assertNotIn("clearOffered: true", cherry)
        self.assertNotIn("onClearRequested:", cherry)
        self.assertIn("id: modelEquipmentPanel", view)
        card = (ROOT / "components/ForestModelInventoryCard.qml").read_text()
        self.assertIn("id: equipSmallButton", card)
        self.assertIn("id: equipBigButton", card)
        self.assertIn("delegate: ForestModelInventoryCard {", view)
        self.assertIn("PROFILE // AUTO ROUTER NOT CONNECTED", view)
        self.assertIn('property var selectedTreeReasoningSteps: [0, 0, 0, 0, 0]', view)
        self.assertIn('readonly property bool chatHostTrusted: false', view)
        self.assertIn('readonly property bool voiceHostTrusted: false', view)
        self.assertIn("InventoryPolicy.diskComparison(localInventory.status, localInventory.models)", view)
        self.assertIn("selectedModelName: modelPopup.owner.selectedLocalModel", view)
        self.assertIn("modelResidency.status, modelResidency.models, selectedLocalModel", view)
        self.assertEqual(view.count("ForestInventoryAdapter {"), 1)
        self.assertEqual(view.count("ForestResidencyAdapter {"), 1)
        diagnostics = (ROOT / "widgets/ForestDiagnosticsMenu.qml").read_text()
        self.assertEqual(view.count("ForestDiagnosticsMenu {"), 1)
        self.assertEqual(diagnostics.count("ForestHardwareCapacityView {"), 1)
        equipment = view[view.index("function equipLocalModel("):view.index("function scanModel(")]
        self.assertNotIn("selectedTreeReasoningSteps", equipment)
        self.assertNotIn("scanModels(", equipment)
        self.assertNotIn("scanResidency(", equipment)
        self.assertNotIn("refreshLocalModelEvidence(", equipment)
        self.assertNotIn("Process", equipment)
        self.assertNotIn("exec", equipment)

    def test_model_form_slider_shares_owner_state_and_keeps_compact_fallback(self):
        view = (ROOT / "widgets/ForestW.qml").read_text() + "\n" + (ROOT / "widgets/ForestModelWorkspace.qml").read_text()
        slider = (ROOT / "components/SelectorSlider.qml").read_text()
        rail = view.split("id: modelFormSlider", 1)[1].split(
            "visible: !modelPopup.autoPreviewOpen && !modelPopup.benchmarkReportsOpen && localInventory.modelCount === 0", 1)[0]
        self.assertEqual(view.count("SelectorSlider {"), 1)
        self.assertEqual((ROOT / "widgets/ForestReasoningRail.qml").read_text().count("SelectorSlider {"), 1)
        self.assertIn('indexInteraction: "preview-release"', rail)
        self.assertIn('optionLabels: ["BIG", "AUTO", "SMALL"]', rail)
        self.assertIn('currentIndex: modelPopup.owner.selectedModelForm === "BIG" ? 0', rail)
        self.assertIn(': modelPopup.owner.selectedModelForm === "SMALL" ? 2 : 1', rail)
        self.assertIn("modelPopup.owner.chooseModelForm(optionLabels[index]);", rail)
        self.assertIn("enabledSlider: modelPopup.owner.menuOpen && modelPopup.owner.modelPopupOpen && visible", rail)
        self.assertIn("if (!visible)", rail)
        self.assertIn("cancelIndexPreview();", rail)
        self.assertIn("&& modelPopup.owner.visible && modelPopup.formAllowed", rail)
        self.assertIn("onEnabledSliderChanged:", rail)
        for transition in ("onSelectedTreeIndexChanged()", "onMenuOpenChanged()",
                           "onModelPopupOpenChanged()", "onVisibleChanged()",
                           "onBusyChanged()", "onCommittedChanged()"):
            self.assertIn(transition + " { modelFormSlider.cancelIndexPreview(); }", rail)
        self.assertIn("modelPopup.owner.modelPopupOpen && modelPopup.width >= 320", rail)
        self.assertIn("&& modelPopup.height >= 320", rail)
        self.assertEqual(view.count("anchors.rightMargin: modelFormSlider.visible ? 53 : 7"), 2)
        self.assertIn('model: ["SMALL", "AUTO", "BIG"]', (ROOT / "components/ForestModelFormRow.qml").read_text())
        self.assertIn("&& modelPopup.owner.chooseModelForm(form)", view)
        self.assertIn("onSelectedTreeIndexChanged: modelPopupOpen = false", view)
        self.assertNotIn("equipLocalModel(", rail)
        self.assertNotIn("clearLocalModel(", rail)
        self.assertNotIn("selectedTreeReasoningSteps", rail)
        self.assertNotIn("scanResidency(", rail)
        self.assertNotIn("scanModels(", rail)
        # Horizontal STEP is opt-in. Forest's INDEX rail must retain the
        # original vertical ruler insets and usable thumb travel.
        self.assertIn('selectorProfile: "index"', rail)
        self.assertNotIn("horizontalStepPresentation: true", rail)
        self.assertNotIn("horizontalLayout: true", rail)
        self.assertNotIn("compactVerticalStep: true", rail)
        self.assertIn("property bool horizontalStepPresentation: false", slider)
        self.assertIn("property bool horizontalLayout: false", slider)
        self.assertIn("property bool compactVerticalStep: false", slider)
        self.assertIn('readonly property bool stepMode: selectorProfile === "step"', slider)
        self.assertIn("readonly property bool horizontalStep: stepMode && (horizontalStepPresentation || horizontalLayout)", slider)
        scale = slider.split("id: scaleArea", 1)[1].split("Repeater {", 1)[0]
        # An external STEP readout now includes compact vertical STEP, not
        # only horizontal STEP. Forest opts into INDEX, so both STEP flags
        # remain false and the original 38/26 ruler margins are retained.
        self.assertIn("readonly property bool externalStepReadout: horizontalStep || (stepMode && compactVerticalStep)", slider)
        self.assertIn("property real compactVerticalRailInset: 8", slider)
        self.assertIn("topMargin: slider.externalStepReadout ? slider.compactVerticalRailInset : 38", scale)
        self.assertIn("bottomMargin: slider.externalStepReadout ? slider.compactVerticalRailInset : 26", scale)
        # Responsive hardware is opt-in (#2944). The model-form INDEX
        # consumer retains the original thumb geometry and travel.
        self.assertNotIn("responsiveHardware: true", rail)
        self.assertIn("property bool responsiveHardware: false", slider)
        self.assertIn(
            "readonly property real hardwareThumbWidth: responsiveHardware ? Math.min(28, Math.max(10, Math.round(width*0.78))) : 28",
            slider)
        self.assertIn("property real responsiveThumbMinLength: 22", slider)
        self.assertIn(
            "readonly property real hardwareThumbLength: responsiveHardware ? Math.min(52, Math.max(responsiveThumbMinLength, Math.round(height*0.105))) : 52",
            slider)
        self.assertIn("width: slider.hardwareThumbWidth", slider)
        self.assertIn("height: slider.hardwareThumbLength", slider)
        for height in (320, 340, 360):
            rail_height = height - 33 - 19 - 62 - 2 - 2 - 17 - 4 - 3
            self.assertGreaterEqual(rail_height - 38 - 26 - 52, 60)
        # At the width threshold the list still has room for its buttons.
        self.assertGreaterEqual(320 - 53 - 7 - 43 - 32 - 45 - 20, 100)

    def test_direct_model_form_has_explicit_gesture_custody(self):
        view = (ROOT / "widgets/ForestW.qml").read_text() + "\n" + (ROOT / "widgets/ForestModelWorkspace.qml").read_text()
        button = (ROOT / "components/ForestModelFormRow.qml").read_text()
        for witness in ("GestureLatch.createTargetLatch()", "gestureLatch.observe(target)",
                        "gestureLatch.begin(target)", "gestureLatch.finish(ticket, formTarget())",
                        "gestureLatch.cancel(ticket)", "onPressed: beginFormGesture()",
                        "onClicked: commitFormGesture()", "onCanceled: invalidateFormGesture()",
                        "onVisibleChanged: invalidateFormGesture()", "onEnabledChanged: invalidateFormGesture()",
                        "onTargetKeyChanged()", "onInvalidateGestures()", "Qt.callLater"):
            self.assertIn(witness, button)
        self.assertLess(button.index("gestureLatch.finish(ticket, formTarget())"),
                        button.index("formRow.commitContext(context, parent.modelData)"))
        row = view.split("id: modelFormRow", 1)[1].split("ForestModelEquipmentSlots {", 1)[0]
        for witness in ("onSelectedTreeIndexChanged()", "onSelectedTreeEquipmentChanged()",
                        "onSelectedTreeReasoningStepsChanged()", "onMenuOpenChanged()",
                        "onModelPopupOpenChanged()", "onVisibleChanged()", "onBusyChanged()",
                        "onCommittedChanged()", "modelPopup.formAllowed"):
            self.assertIn(witness, row)
        self.assertIn("modelFormRow.invalidateGestures()", row)
        self.assertIn("&& modelPopup.owner.chooseModelForm(form)", row)
        cherry = (ROOT / "widgets/forest/ui2/CherrySettingsPanel.qml").read_text()
        self.assertIn("ForestWidgets.ForestModelWorkspace {", cherry)
        self.assertIn('commitPreferenceContext:(c,a,v)=>root.request(c,a,v)', cherry)
        self.assertNotIn("preferenceStore.save(", button)
        self.assertNotIn("scanModels(", button)

    @unittest.skipUnless(shutil.which("node"), "Node.js unavailable")
    def test_equipment_preserves_both_slots_and_tree_isolation(self):
        js = textwrap.dedent(r"""
            const fs = require("fs"), vm = require("vm"), assert = require("assert");
            const ctx = vm.createContext({});
            vm.runInContext(fs.readFileSync(process.argv[1], "utf8"), ctx);
            const p = ctx;
            const models = [
                {name:"small:model",size_bytes:100},
                {name:"big:model",size_bytes:400},
                {name:"alternate:model",size_bytes:200}
            ];
            const ready = "REACHABLE";
            let s = p.emptyEquipment(5);
            assert.strictEqual(s.length,5);
            for(const c of s) {
                assert.strictEqual(c.small,"");
                assert.strictEqual(c.big,"");
                assert.strictEqual(c.form,"AUTO");
                assert.strictEqual(p.selectedModel(c,ready,models),"");
            }
            const initial=s;
            s=p.equip(s,0,"small","small:model",ready,models);
            assert.strictEqual(initial[0].small,"");
            const smallOnly=s;
            s=p.equip(s,0,"big","big:model",ready,models);
            assert.strictEqual(smallOnly[0].big,"");
            assert.strictEqual(s[0].small,"small:model");
            assert.strictEqual(s[0].big,"big:model");
            assert.strictEqual(s[1].small,"");
            assert.strictEqual(s[1].big,"");
            assert.strictEqual(s[0].form,"AUTO");
            assert.strictEqual(p.selectedModel(s[0],ready,models),"");
            s=p.chooseForm(s,0,"SMALL");
            assert.strictEqual(p.selectedModel(s[0],ready,models),"small:model");
            s=p.chooseForm(s,0,"BIG");
            assert.strictEqual(p.selectedModel(s[0],ready,models),"big:model");
            s=p.chooseForm(s,0,"SMALL");
            assert.strictEqual(p.selectedModel(s[0],ready,models),"small:model");
            assert.strictEqual(s[0].big,"big:model");
            s=p.equip(s,0,"small","alternate:model",ready,models);
            assert.strictEqual(s[0].big,"big:model");
            assert.strictEqual(p.selectedModel(s[0],ready,models),"alternate:model");
            assert.strictEqual(p.selectedModel(s[0],"CHECKING",models),"");
            assert.strictEqual(p.selectedModel(s[0],"UNAVAILABLE",models),"");
            assert.strictEqual(p.selectedModel(s[0],ready,models.slice(0,2)),"");
            assert.strictEqual(p.slotLabel(s[0],"small","UNAVAILABLE",models),"alternate:model // UNVERIFIED");
            assert.strictEqual(p.slotLabel(s[0],"small",ready,models.slice(0,2)),"alternate:model // NOT FOUND");
            assert.strictEqual(s[0].small,"alternate:model");
            s=p.chooseForm(s,0,"BIG");
            assert.strictEqual(p.selectedModel(s[0],ready,models.slice(0,2)),"big:model");
            s=p.clearSlot(s,0,"small");
            assert.strictEqual(s[0].small,"");
            assert.strictEqual(s[0].big,"big:model");
            assert.strictEqual(p.slotLabel(s[0],"small",ready,models),"EMPTY");
            s=p.chooseForm(s,0,"SMALL");
            assert.strictEqual(p.selectedModel(s[0],ready,models),""); // no silent fallback
            s=p.chooseForm(s,0,"AUTO");
            assert.strictEqual(p.selectedModel(s[0],ready,models),""); // no fake routing
            s=p.equip(s,4,"big","alternate:model",ready,models);
            assert.strictEqual(s[4].big,"alternate:model");
            assert.strictEqual(s[0].big,"big:model");
            for(const bad of [
                p.equip(s,0,"large","big:model",ready,models),
                p.equip(s,-1,"big","big:model",ready,models),
                p.equip(s,5,"big","big:model",ready,models),
                p.equip(s,0,"big","BIG:model",ready,models),
                p.equip(s,0,"big","big:model","CHECKING",models),
                p.equip(s,0,"big","missing:model",ready,models),
                p.clearSlot(s,5,"small"),
                p.chooseForm(s,0,"DEEP")
            ]) assert.strictEqual(bad,null);
        """)
        result = subprocess.run(
            ["node", "-e", js, str(ROOT / "services/forest/ForestModelFormPolicy.js")],
            capture_output=True, text=True, check=False)
        self.assertEqual(result.returncode, 0, result.stderr)


    def test_inventory_has_own_scrollbar_separate_from_form_selector(self):
        workspace = (ROOT / "widgets/ForestModelWorkspace.qml").read_text()
        self.assertIn("width: Math.max(1, modelList.width - modelInventoryRail.reservedExtent)", workspace)
        self.assertIn("anchors.rightMargin: modelFormSlider.visible ? 53 : 7", workspace)
        self.assertRegex(workspace, r"NeonScrollBar\s*\{\s*id: modelInventoryRail\s*flickable: modelList")
        self.assertIn("accountForContentOrigin: true", workspace)
        self.assertIn("visible: modelList.visible && scrollable", workspace)
        self.assertRegex(workspace, r"SelectorSlider\s*\{\s*id: modelFormSlider")


if __name__ == "__main__":
    unittest.main()
