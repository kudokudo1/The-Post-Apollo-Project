"""CPU++ Settings icon selector and staged keyboard lock controls."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
SOURCE = (ROOT / "widgets/CpuPlusW.qml").read_text(encoding="utf-8")


class InputCategoryNavigation(unittest.TestCase):
    def test_existing_and_new_settings_routes(self):
        for key in ("LOCATION", "TIME", "CONNECTIONS",
                    "KEYBOARD", "MOUSE", "TABLET", "ACCESSIBILITY", "LIGHTING", "AUDIO", "SCREENS"):
            self.assertIn('key: "' + key + '"', SOURCE)
        self.assertIn('function selectSettingsSubMode(key)', SOURCE)
        self.assertIn('cpuPlusWindow.selectSettingsSubMode(modelData.key)', SOURCE)
        self.assertIn('cpuPlusWindow.settingsSubModes', SOURCE)

    def test_non_keyboard_categories_remain_navigation_only(self):
        model = SOURCE.split("readonly property var settingsSubModes:", 1)[1].split(
            "// Rail-face animation state", 1)[0]
        for title in ("KEYBOARD", "MOUSE & TOUCHPAD", "ACCESSIBILITY", "LIGHTING / RGB"):
            self.assertIn(title, model)
        self.assertIn("read-only placeholders", model)
        self.assertIn('text: "SECTION RESERVED"', SOURCE)
        self.assertIn('text: "NO DEVICE CHANGES"', SOURCE)
        self.assertIn("settingsInputPreviewSelected", SOURCE)
        for forbidden in ("setxkbmap", "numlockx", "OpenRGB", "libinput", "swaymsg"):
            self.assertNotIn(forbidden, model)

    def test_settings_strip_grows_for_more_than_eight_buttons(self):
        self.assertIn("Math.max(88, settingsTargetFlow.implicitHeight)", SOURCE)
        self.assertIn("(targetSubModeStrip.width - 12) / 4", SOURCE)
        self.assertIn('settingsInputPreviewTitle + " // SELECT"', SOURCE)
        self.assertIn('settingsInputPreviewTitle + " // OVERVIEW"', SOURCE)
        self.assertIn('settingsInputPreviewTitle + " // CONTROL"', SOURCE)
        self.assertIn("&& !(cpuPlusWindow.selectedModeIndex === 6", SOURCE)
        self.assertIn("visible: cpuPlusWindow.selectedModeIndex !== 6", SOURCE)
        self.assertIn('=== "LOCATION"', SOURCE)
        self.assertIn('=== "KEYBOARD"', SOURCE)

    def test_settings_icons_do_not_depend_on_sampled_font_glyphs(self):
        icon = (ROOT / "widgets/cpuplus/CpuPlusSettingsCategoryIcon.qml").read_text(encoding="utf-8")
        for key in ("LOCATION", "TIME", "CONNECTIONS", "KEYBOARD",
                    "MOUSE", "TABLET", "ACCESSIBILITY", "LIGHTING", "AUDIO", "SCREENS"):
            self.assertIn(key + ': "M', icon)
        self.assertIn("PathSvg", icon)
        self.assertIn("anchors.centerIn: parent", icon)
        self.assertNotIn("layer.enabled", icon)
        self.assertNotIn("DropShadow", icon)
        self.assertIn("CpuPlusSettingsCategoryIcon {", SOURCE)
        self.assertIn("height: subModeButton.height", SOURCE)
        self.assertIn("category: String(subModeButton.modelData.key)", SOURCE)

    def test_header_uses_wash_safe_perimeter_and_centered_status(self):
        self.assertIn("managedWashSafePerimeter: true", SOURCE)
        header = SOURCE.split("id: cpuHeaderExtras", 1)[1].split("id: modeButtonRow", 1)[0]
        self.assertIn('objectName: "cpuHeaderFluoroscopeSeat"', header)
        self.assertNotIn("DiagnosticsDockButton {", header)
        self.assertIn("id: cpuPlusFluoroscope", header)
        self.assertIn("cpuHeaderExtras.mapToItem(cpuPlusWindow.contentItem,0,0)", header)
        self.assertIn("width: cpuHeaderExtras.width", header)
        self.assertIn("height: width*100/186", header)
        self.assertIn("telemetryLabel: cpuPlusWindow.cpuFluoroscopeObservation.label", header)
        self.assertIn("telemetryValue: cpuPlusWindow.cpuFluoroscopeObservation.value", header)
        self.assertNotIn("SafeDropShadow", header)

    def test_sound_mounts_one_demand_scoped_owner_and_three_panes(self):
        self.assertEqual(SOURCE.count("sourceComponent: CpuPlusAudioEndpointOwner {}"), 1)
        self.assertIn('cpuPlusWindow.menuOpen && cpuPlusWindow.selectedModeIndex === 6\n'
                      '            && cpuPlusWindow.settingsSubMode === "AUDIO"', SOURCE)
        for area in ("overview", "subjects", "details"):
            self.assertIn('CpuPlusSettingsSoundPane {\n            area: "' + area + '"\n'
                          '            owner: cpuPlusWindow.soundEndpointState', SOURCE)
        pane = (ROOT / "widgets/cpuplus/CpuPlusSettingsSoundPane.qml").read_text(encoding="utf-8")
        self.assertIn('category: "audio-candidate"', pane)
        self.assertIn('active: pane.panelVisible && pane.hardware', pane)

    def test_screens_only_uses_shell_display_owner(self):
        pane = (ROOT / "widgets/cpuplus/CpuPlusSettingsScreensPane.qml").read_text(encoding="utf-8")
        self.assertEqual(SOURCE.count("displaySettings: cpuPlusWindow.shellDisplaySettings"), 3)
        self.assertIn("property var shellDisplaySettings: null", SOURCE)
        self.assertIn('pane.choose("")', pane)
        self.assertIn("displaySettings.selectOutput(name)", pane)
        self.assertIn("displaySettings.outputs", pane)
        self.assertIn("displaySettings.effectiveOutput", pane)
        self.assertIn("displaySettings.preferredOutputName", pane)
        for forbidden in ("Process {", "swaymsg", "execDetached", "PersistentProperties"):
            self.assertNotIn(forbidden, pane)

    def test_screen_subject_does_not_move_bars_or_apply_sway(self):
        pane = (ROOT / "widgets/cpuplus/CpuPlusSettingsScreensPane.qml").read_text(encoding="utf-8")
        middle, left = pane.split("    Flickable {", 1)[1].split("    Loader {", 1)
        self.assertIn("pane.subjectRequested(label)", middle)
        self.assertNotIn("pane.choose(", middle)
        self.assertNotIn("AUTOMATIC", middle)
        self.assertIn("USE THIS DISPLAY FOR BARS", left)
        self.assertIn("pane.choose(pane.subject.name)", left)
        self.assertIn('pane.choose("")', left)
        self.assertIn('outputName: pane.subject ? pane.subject.name : ""', left)

    def test_sway_display_is_separate_and_explicit(self):
        editor = (ROOT / "widgets/cpuplus/CpuPlusSwayOutputEditor.qml").read_text(encoding="utf-8")
        self.assertEqual(SOURCE.count("swayDisplayControl: cpuPlusWindow.swayDisplayControl"), 3)
        self.assertIn('area: "overview"\n            displaySettings: cpuPlusWindow.shellDisplaySettings\n'
                      '            swayDisplayControl: cpuPlusWindow.swayDisplayControl', SOURCE)
        self.assertIn('"SWAY // DISPLAY"', editor)
        self.assertIn("modes.find(mode => keyFor(mode) === modeKey)", editor)
        self.assertIn("editor.controller.previewMode(editor.outputName, editor.selectedMode)", editor)
        self.assertIn("controller.previewAvailable === true", editor)
        self.assertIn("controller.previewRemainingSeconds", editor)
        self.assertNotIn("TextField", editor)
        self.assertIn("!controller.busy && controller.previewActive", editor)
        self.assertIn("editor.controller.keep()", editor)
        self.assertIn("editor.controller.revert()", editor)
        self.assertIn("Component.onCompleted: resetDraft()", editor)
        self.assertIn("draftOutputName === outputName", editor)
        for forbidden in ("Process {", "swaymsg", "execDetached"):
            self.assertNotIn(forbidden, editor)


if __name__ == "__main__":
    unittest.main()
