"""ForestW V0 source-scoped guards. Native Qt/Wayland acceptance is separate."""
from pathlib import Path
import hashlib
import struct
import subprocess
import unittest
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]


class ForestLauncherContract(unittest.TestCase):
    def test_forest_plastic_presets_preserve_material_and_default(self):
        colors = (ROOT / "components/Colors.qml").read_text()
        field = (ROOT / "components/ForestPromptComposerField.qml").read_text()
        self.assertIn('property string plasticPreset: "post-apollo-black"', field)
        self.assertIn("Colors.forestPlastic(plasticPreset)", field)
        self.assertIn("promptSurfaceColor: plasticMaterial.base", field)
        self.assertIn("promptRecessColor: plasticMaterial.recess", field)
        self.assertIn("closedFillColor: field.plasticMaterial.base", field)
        prompt = (ROOT / "components/PromptComposerField.qml").read_text()
        self.assertIn("property color promptSurfaceColor: Colors.black", prompt)
        self.assertIn("color: frame.promptRecessColor", prompt)
        for value in ("#1B0623", "#3A2146", "#60496E", "#12041A",
                      "#30143F", "#54305F", "#80558F", "#16091F",
                      "#19171F", "#3D3746", "#5E5867", "#070609"):
            self.assertIn(value, colors)
        self.assertIn('case "apollo-purple":', colors)
        self.assertIn('case "original-crt":', colors)
        self.assertIn("PlasticGrain {", field)
        for name in ("cherry-editor-audio", "cherry-preference-binding", "cherry-settings"):
            fixture = (ROOT / ".github/workflows" / (name + ".yml")).read_text()
            self.assertIn("PlasticGrain.qml", fixture)
            self.assertIn("PlasticGrain 1.0 PlasticGrain.qml", fixture)

    def test_mechanical_deck_preserves_owner_boundaries(self):
        field = (ROOT / "components/ForestPromptComposerField.qml").read_text()
        transport = (ROOT / "components/ForestCassetteTransport.qml").read_text()
        artwork = (ROOT / "components/ForestCassetteArtwork.qml").read_text()
        manifest = (ROOT / "components/qmldir").read_text()
        for name in ("ForestCassetteTransport", "ForestCassetteArtwork"):
            self.assertIn(f"{name} 1.0 {name}.qml", manifest)
        self.assertIn("bottomInset: mechanicalDeck ? deckHeight + 4 : verticalInset", field)
        self.assertIn("verticalInset: mechanicalDeck ? deckTopHeight + 4 : 4", field)
        self.assertIn("recessedDisplay: mechanicalDeck", field)
        self.assertIn("deckTopHeight: mechanicalDeck ? 6 : 0", field)
        self.assertIn("anchors.bottomMargin: field.mechanicalDeck ? Math.round((field.deckHeight - height) / 2)", field)
        self.assertIn("anchors.leftMargin: 18", transport)
        self.assertIn("anchors.rightMargin: field.mechanicalDeck ? field.deckRightInset : 0", field)
        row = (ROOT / "components/PromptComposerRow.qml").read_text()
        self.assertIn("bayWidth: Math.max(30, modelButton.x - 12)", field)
        self.assertIn("anchors.right: dial.left", field)
        self.assertIn("columns: row.mechanicalDeck ? 1 : 3", row)
        self.assertIn("row.mechanicalDeck ? 6 :", row)
        self.assertIn("row.primaryWidth + VisualLanguage.forestComposerActionGap : 0", row)
        self.assertIn("id: primaryGuide\n        z: 2".replace("\\n", "\n"), row)
        self.assertIn("onActivationRequested: field.speechActivated()", field)
        self.assertIn("if (!dial.interactive || dial.speechCaptureActive) return;", field)
        self.assertIn("transport.visible && s && s.activationEnabled", transport)
        self.assertIn("onCanceled:", transport)
        self.assertIn("running: tape.visible && tape.captureActive", artwork)
        for source in (transport, artwork):
            self.assertNotIn("Process {", source)
            self.assertNotIn("Quickshell.execDetached", source)

    def test_shared_workspace_footer_and_geometry(self):
        forest = (ROOT / "widgets/ForestW.qml").read_text()
        mini = (ROOT / "modules/HyperVoice.qml").read_text()
        cherry = (ROOT / "widgets/forest/ui2/CherryCompactSurface.qml").read_text()
        footer = (ROOT / "components/ForestWorkspaceFooter.qml").read_text()
        grammar = (ROOT / "components/VisualLanguage.qml").read_text()
        for source in (forest, mini):
            self.assertIn("ForestWorkspaceFooter {", source)
        for metric in ("forestComposerHeight", "forestComposerBottomGap",
                       "forestCoffeeComposerGap", "forestCoffeeTopGap"):
            self.assertIn("VisualLanguage." + metric, forest)
            self.assertIn("Shared.VisualLanguage." + metric, cherry)
        composer_row = (ROOT / "components/PromptComposerRow.qml").read_text()
        self.assertIn("height: row.mechanicalDeck ? row.speechModeField.deckHeight : VisualLanguage.forestPrimaryActionHeight", composer_row)
        field = (ROOT / "components/ForestPromptComposerField.qml").read_text()
        self.assertIn("forestComposerActionGap: 6", grammar)
        self.assertIn("forestSpeechDialGap: forestComposerActionGap", grammar)
        self.assertIn("anchors.rightMargin: VisualLanguage.forestSpeechDialGap", field)
        self.assertIn("anchors.rightMargin: row.primaryVisible && !row.mechanicalDeck ? row.primaryWidth + VisualLanguage.forestComposerActionGap : 0", composer_row)
        for edge in ("Left", "Right"):
            self.assertIn('objectName: "forestSpeechDial' + edge + 'Divider"', field)
        self.assertEqual(field.count("width: field.border.width"), 2)
        self.assertEqual(field.count("color: field.border.color"), 2)
        self.assertIn("VisualLanguage.forestFooterHeight", footer)
        self.assertIn("VisualLanguage.forestFooterDividerHeight", footer)
        self.assertIn("VisualLanguage.forestFooterFontSize", footer)
        self.assertIn("readonly property int forestFooterHeight: 30", grammar)
        self.assertIn("trailingComponent: previewActions", mini)
        self.assertIn("narrowActionRow: !panel.previewActionsInChrome", mini)
        self.assertIn('rightText: "TOOLS OFF"', forest)
        self.assertIn("ForestWorkspaceFooter 1.0 ForestWorkspaceFooter.qml",
                      (ROOT / "components/qmldir").read_text())

    def test_dock_uses_shared_component_and_click_toggle(self):
        text = (ROOT / "modules/Forest.qml").read_text()
        self.assertIn("DockButton {", text)
        self.assertIn("onLeftClicked: toggleRequested()", text)
        self.assertIn("open: menuOpen", text)

    def test_standalone_mapped_window_and_closed_mask(self):
        text = (ROOT / "widgets/ForestW.qml").read_text()
        for phrase in ("PanelWindow {", "ForestWorkspaceFrame {", "visible: true",
                       "root.menuOpen ? root.frameWidth : 0",
                       "root.menuOpen ? root.frameHeight : 0",
                       "WlrKeyboardFocus.OnDemand",
                       "onManagedCloseRequested: root.menuOpen = false"):
            with self.subTest(phrase=phrase):
                self.assertIn(phrase, text)
        self.assertNotIn("WlrKeyboardFocus.Exclusive", text)
        self.assertIn("managed: true", text)
        frame = (ROOT / "components/WindowPanelFrame.qml").read_text()
        chrome = (ROOT / "components/WidgetChrome.qml").read_text()
        self.assertIn("onCloseRequested: panelFrame.managedCloseRequested()", frame)
        self.assertIn("onCloseRequested: root.closeRequested()", chrome)
        # Descendant surfaces retain their own close controls; only the
        # workspace-level close is delegated to the shared header.
        self.assertNotIn("onCloseRequested: root.menuOpen = false", text)
        self.assertEqual(chrome.count("CrossCloseButton {"), 1)
        import re
        local_closes = re.findall(r"CrossCloseButton\s*\{\s*id:\s*(\w+)([^{}]*)\}", text)
        self.assertEqual(local_closes, [])
        diagnostics = (ROOT / "widgets/ForestDiagnosticsMenu.qml").read_text()
        self.assertIn("ForestDiagnosticsMenu {", text)
        self.assertIn("id: diagnosticsClose", diagnostics)
        self.assertIn("onCloseRequested: menu.closeRequested()", diagnostics)
        self.assertIn("onCloseRequested: root.diagnosticsOpen = false", text)
        model_menu = (ROOT / "widgets/ForestModelMenu.qml").read_text()
        workspace = (ROOT / "widgets/ForestModelWorkspace.qml").read_text()
        self.assertIn("ForestModelWorkspace {", text)
        self.assertIn("ForestModelMenu {", workspace)
        self.assertIn("id: closeModelPopupButton", model_menu)
        self.assertIn("onCloseRequested: root.modelPopupOpen = false", text)
        self.assertIn("if (menu.closeEnabled) menu.closeRequested();", model_menu)
        workshop = (ROOT / "widgets/ForestWorkshopMenu.qml").read_text()
        self.assertIn("ForestWorkshopMenu {", text)
        self.assertIn("ForestWorkshopButton {", text)
        self.assertIn("onCloseRequested: root.workshopOpen = false", text)
        self.assertIn("id: workshopClose", workshop)
        self.assertIn("onCloseRequested: menu.closeRequested()", workshop)

    def test_no_active_ai_or_host_mutation_in_scaffold(self):
        text = (ROOT / "widgets/ForestW.qml").read_text()
        for prohibited in ("Process {", "HttpRequest", "agent turn",
                           "agent session-create", "OllamaChat",
                           "onCompleted: run", "Quickshell.exec"):
            with self.subTest(prohibited=prohibited):
                self.assertNotIn(prohibited, text)
        self.assertIn('readonly property bool chatHostTrusted: false', text)
        self.assertIn('"CHAT HOST OFFLINE"', text)
        self.assertIn('"CHAT COVERAGE UNKNOWN"', text)
        self.assertIn('"LOCAL DRAFT ONLY // SEND LOCKED"', text)
        self.assertNotIn('"NO ACTIVE SESSION"', text)
        self.assertNotIn("OLLAMA / HERMES ADAPTER NOT CONNECTED", text)

    def test_dock_is_wired_in_shell_only_once(self):
        text = (ROOT / "shell.qml").read_text()
        self.assertEqual(text.count("id: forestHost"), 1)
        self.assertEqual(text.count("id: forestButton"), 1)
        self.assertEqual(text.count("id: forestWindow"), 1)
        self.assertIn("onToggleRequested: forestWindow.toggle()", text)
        # One Forest host inside the standard 8px left Row after To-do.
        left = text.split("// ===== LEFT MODULES", 1)[1].split(
            "// ===== CENTER MODULE", 1)[0]
        self.assertIn("spacing: 8", left)
        self.assertIn("id: forestHost", left)
        self.assertLess(left.index("id: tasksHost"), left.index("id: forestHost"))
        self.assertIn("dockCenterX: shellRoot.margins.left + leftModules.x", left)
        self.assertIn("+ forestHost.x + forestButton.width / 2", left)
        self.assertNotIn("anchors.right: apolloHubHost.left", text)
        self.assertNotIn("anchors.left: apolloHubHost.right", text)
        self.assertEqual(text.count("id: forestHost"), 1)

    def test_cherry_reuses_the_actual_shell_forest_preference_owner(self):
        shell = (ROOT / "shell.qml").read_text()
        module = (ROOT / "modules/HyperVoice.qml").read_text()
        forest = (ROOT / "widgets/ForestW.qml").read_text()
        import re
        blocks = re.findall(r"HyperVoice\s*\{([^{}]*)\}", shell)
        self.assertEqual(len(blocks), 1)
        self.assertIn("id: hyperVoiceReader", blocks[0])
        self.assertIn("preferenceOwner: forestWindow", blocks[0])
        self.assertEqual(shell.count("preferenceOwner: forestWindow"), 1)
        self.assertEqual(shell.count("id: forestWindow"), 1)
        # Explicit microphone source-custody transfer (#2161); wiring is
        # not permission to activate the device. Keep the actual host held.
        self.assertEqual(blocks[0].count("microphoneHost:"), 1)
        self.assertIn("microphoneHost: hospitalWindow.cherryMicrophoneBroker", blocks[0])
        hospital = (ROOT / "widgets/HospitalW.qml").read_text()
        self.assertIn("property bool cherryMicrophoneEnabled: false", hospital)
        self.assertIn("cherryMicrophoneEnabled: root.cherryMicrophoneEnabled", hospital)
        self.assertIn("readonly property var cherryMicrophoneBroker: workforceSpeechInputService.cherryMicrophoneBroker", hospital)
        self.assertNotIn("cherryMicrophoneEnabled: true", shell)
        self.assertNotIn("voiceConversationHost:", blocks[0])
        self.assertIn("property var preferenceOwner: null", module)
        self.assertIn("ForestUI.CherryPreferenceBinding {", module)
        self.assertIn("owner: root.preferenceOwner", module)
        self.assertEqual(forest.count("ForestPreferenceStore {"), 1)

    def test_ai_palette_and_compact_decorated_icon(self):
        text = (ROOT / "modules/Forest.qml").read_text()
        for required in ('text: "🏕"', 'text: "࣪݁✧"', 'text: "๋⭑"',
                         "GohuText {", "textFormat: Text.PlainText",
                         "readonly property int iconPadding: 10",
                         "readonly property color starColor: dock.open ? Colors.magenta : Colors.white",
                         "implicitWidth: 50", "implicitHeight: 50",
                         "width: dock.width - 2 * dock.iconPadding",
                         "height: dock.height - 2 * dock.iconPadding",
                         "anchors.centerIn: parent",
                         "contentGlowSource: tentFace",
                         "normalForegroundColor: Colors.green",
                         "normalDockGlowColor: Colors.green",
                         "normalContentGlowColor: Colors.green",
                         "openForegroundColor: Colors.magenta",
                         "openGlowColor: Colors.magenta"):
            with self.subTest(required=required):
                self.assertIn(required, text)
        self.assertNotIn("NotoText {", text)
        self.assertEqual(text.count("GohuText {"), 3)
        self.assertEqual(text.count("color: dock.starColor"), 2)
        self.assertEqual(text.count("id: tentFace"), 1)
        self.assertEqual(text.count("color: dock.foregroundColor"), 1)
        self.assertNotIn("anchors.verticalCenterOffset", text)
        # Geometry constraint: a 50px square with 10px insets yields
        # a centered 30px square on both axes. Text ink needs live review.
        dock = 50
        pad = 10
        artwork = dock - 2 * pad
        self.assertEqual((dock - artwork) / 2, pad)
        self.assertEqual(artwork, 30)

    def test_tree_selector_uses_local_outline_svg_assets(self):
        view = (ROOT / "widgets/ForestW.qml").read_text()
        nav = (ROOT / "widgets/ForestNavigationRail.qml").read_text()
        self.assertIn("ForestNavigationRail {", view)
        self.assertIn("entries: root.treeSlots", view)
        self.assertIn("selectedIndex: root.selectedTreeIndex", view)
        self.assertIn("onSelectionRequested: index => root.selectedTreeIndex = index", view)
        cherry = (ROOT / "widgets/forest/ui2/CherryCompactSurface.qml").read_text()
        self.assertIn("ForestWidgets.ForestNavigationRail {", cherry)
        self.assertIn("compact:true", cherry)
        self.assertIn("narrowIdentity:true", cherry)
        self.assertEqual(cherry.count("compactModeHeight:identityAndModes.navigationButtonHeight"), 3)
        self.assertIn('role:"GENERAL // ASSISTANT"', cherry)
        self.assertIn("height: nav.compact || nav.narrowIdentity ? nav.compactModeHeight : 59", nav)
        self.assertIn('objectName:"cherryIdentityRail"', cherry)
        self.assertIn('hoverIconPath:"../assets/forest/cherry-hover-orange.svg"', cherry)
        self.assertIn('openIconPath:"../assets/forest/cherry-open-magenta.svg"', cherry)
        self.assertIn('selectedIndex:root.surface==="CHAT"?0:-1', cherry)
        self.assertIn("selectedIndex:root.upperModes.indexOf(root.surface)", cherry)
        self.assertIn("onSelectionRequested:index=>root.selectSurface(root.upperModes[index])", cherry)
        self.assertIn('surfaces.filter(mode=>mode!=="CHAT")', cherry)
        self.assertIn('objectName:"cherryActiveChatRail"', cherry)
        self.assertNotIn('objectName:"cherryStatusToggle"', cherry)
        self.assertIn("visible: !nav.compact", nav)
        self.assertIn("enabled: !nav.compact", nav)
        view += "\n" + nav
        self.assertIn('iconPath: "../assets/forest/cherry-outline.svg"', view)
        self.assertIn('iconPath: "../assets/forest/maple-outline.svg"', view)
        self.assertIn('hoverIconPath: "../assets/forest/maple-hover-orange.svg"', view)
        self.assertIn('source: nav.compact ? "" : Qt.resolvedUrl(', nav)
        self.assertIn("modelData.hoverIconPath", view)
        self.assertIn("modelData.openIconPath", view)
        self.assertIn("fillMode: Image.PreserveAspectFit", view)
        self.assertIn("width: nav.narrowIdentity ? 16 : 26", view)
        self.assertIn("height: width", view)
        self.assertIn("text: modelData.name", view)
        self.assertIn("onLeftClicked: nav.selectionRequested(index)", nav)
        self.assertIn("open: index === nav.selectedIndex", nav)
        self.assertIn("readonly property color iconIdentityColor: modelData.identityColor", view)
        self.assertIn("normalForegroundColor: iconIdentityColor", view)
        self.assertIn("readonly property color iconIdleGlowColor: modelData.iconIdleGlowColor", view)
        self.assertIn("readonly property color spiritualIdleGlowColor: modelData.spiritualIdleGlowColor", view)
        self.assertIn("normalDockGlowColor: spiritualIdleGlowColor", view)
        self.assertIn("normalContentGlowColor: spiritualIdleGlowColor", view)
        self.assertIn("preferredGlowColor: treeRow.resolvedIconGlowColor", view)
        self.assertIn("hoverForegroundColor: Colors.orange", view)
        self.assertIn("pressedForegroundColor: Colors.magenta", view)
        self.assertIn("id: treeGradientBorder", view)
        self.assertIn("border.width: 0", view)
        self.assertIn("baseColor: treeRow.foregroundColor", view)
        self.assertIn("accentColor: treeRow.energized", view)
        self.assertIn("accentTopRight: modelData.gradientTopRight", view)
        self.assertIn("baseColor: treeRow.foregroundColor", view)
        self.assertIn("id: treeNameGlow", view)
        self.assertIn("safeSource: treeName", view)
        self.assertIn("contentGlowEnabled: false", view)
        self.assertNotIn("color: index === root.selectedTreeIndex ?", view)
        self.assertNotIn("modelData.mark", view)
        self.assertNotIn('mark: "🍁"', view)
        self.assertNotIn('mark: "✿"', view)

        # Shared DockButton governs idle, hover, pressed and open
        # consistently across the Tree artwork, title, border and glows.
        self.assertIn("TextHashGlow {", view)
        self.assertIn("id: treeGlyphGlow", view)
        self.assertIn("safeSource: treeGlyph", view)
        self.assertIn("requestedVisible: nav.menuOpen", nav)
        self.assertIn("foregroundColor: treeRow.foregroundColor", view)
        self.assertIn("preferredGlowColor: treeRow.contentGlowColor", view)
        self.assertIn("z: -1", view)
        self.assertNotIn("layer.effect: DropShadow", view)

        palette = (ROOT / "components/Colors.qml").read_text()
        self.assertIn('#C74EC7', palette)
        self.assertIn('#ED981A', palette)
        ns = "{http://www.w3.org/2000/svg}"
        # Only the two idle SVGs have gradients, using the existing palette.
        # No runtime shader, bitmap, mask or unrelated markup is permitted.
        for asset, kind, gradient_id, colors, min_paths in (
            ("cherry-outline.svg", "radialGradient", "cherry-petal-stroke",
             ("#EE76B2", "#F09AC7", "#DCF3FA"), 6),
            ("maple-outline.svg", "linearGradient", "maple-vertical-stroke",
             ("#C7482F", "#D86438", "#E78924", "#ED981A"), 2),
        ):
            with self.subTest(icon=asset):
                svg = ET.parse(ROOT / "assets/forest" / asset).getroot()
                self.assertEqual(svg.tag, ns + "svg")
                self.assertEqual(svg.attrib.get("viewBox"), "0 0 48 48")
                descendants = list(svg.iter())
                self.assertTrue(any(el.attrib.get("fill") == "none"
                                    for el in descendants))
                self.assertGreaterEqual(
                    sum(el.tag == ns + "path" for el in descendants), min_paths)
                forbidden = {"rect", "image", "foreignObject", "mask",
                             "filter", "pattern", "script", "style"}
                for el in descendants:
                    self.assertNotIn(el.tag.removeprefix(ns), forbidden)
                    self.assertEqual(el.attrib.get("fill", "none"), "none")
                gradients = [el for el in descendants
                             if el.tag in (ns + "linearGradient",
                                           ns + "radialGradient")]
                self.assertEqual(len(gradients), 1)
                gradient = gradients[0]
                self.assertEqual(gradient.tag, ns + kind)
                self.assertEqual(gradient.attrib.get("id"), gradient_id)
                self.assertEqual(gradient.attrib.get("gradientUnits"),
                                 "userSpaceOnUse")
                stops = gradient.findall(ns + "stop")
                self.assertEqual(tuple(el.attrib.get("stop-color")
                                       for el in stops), colors)
                self.assertEqual(stops[0].attrib.get("offset"), "0%")
                expected_offsets = ("0%", "52%", "100%") if kind == "radialGradient" \
                    else ("0%", "38%", "74%", "100%")
                self.assertEqual(tuple(stop.attrib.get("offset") for stop in stops),
                                 expected_offsets)
                self.assertEqual(stops[-1].attrib.get("offset"), "100%")
                self.assertIn("url(#" + gradient_id + ")",
                              [el.attrib.get("stroke") for el in descendants])

        # Variant SVGs must keep every original outline path intact while
        # carrying the shared orange hover and magenta open palette.
        for original, variant, ink in (
            ("cherry-outline.svg", "cherry-hover-orange.svg", "#ED981A"),
            ("cherry-outline.svg", "cherry-open-magenta.svg", "#C74EC7"),
            ("maple-outline.svg", "maple-hover-orange.svg", "#ED981A"),
            ("maple-outline.svg", "maple-open-magenta.svg", "#C74EC7"),
        ):
            normal = ET.parse(ROOT / "assets/forest" / original).getroot()
            colored = ET.parse(ROOT / "assets/forest" / variant).getroot()
            paths_a = [p.attrib.get("d") for p in normal.iter()
                       if p.tag == ns + "path"]
            paths_b = [p.attrib.get("d") for p in colored.iter()
                       if p.tag == ns + "path"]
            self.assertEqual(paths_a, paths_b)
            strokes = [n.attrib["stroke"] for n in colored.iter()
                       if "stroke" in n.attrib]
            self.assertTrue(strokes)
            self.assertTrue(all(color == ink for color in strokes))

        cherry = ET.parse(ROOT / "assets/forest/cherry-outline.svg").getroot()
        petals = cherry.find(".//" + ns + "g[@id='sakura-petals']")
        self.assertIsNotNone(petals)
        self.assertEqual(petals.attrib.get("stroke"),
                         "url(#cherry-petal-stroke)")
        self.assertEqual(len(petals.findall(ns + "path")), 5)
        self.assertEqual(
            [petal.attrib.get("transform") for petal in petals.findall(ns + "path")],
            [None] + [f"rotate({i} 24 24)" for i in (72, 144, 216, 288)],
        )
        stamens = cherry.find(".//" + ns + "g[@id='sakura-stamens']")
        self.assertIsNotNone(stamens)
        self.assertEqual(stamens.attrib.get("stroke"), "#EE76B2")
        self.assertGreaterEqual(len(stamens.findall(ns + "circle")), 6)
        maple = ET.parse(ROOT / "assets/forest/maple-outline.svg").getroot()
        contour = maple.find(".//" + ns + "path[@id='maple-contour']")
        veins = maple.find(".//" + ns + "path[@id='maple-veins']")
        self.assertIsNotNone(contour)
        self.assertIsNotNone(veins)
        maple_group = maple.find(".//" + ns + "g")
        self.assertEqual(maple_group.attrib.get("stroke"),
                         "url(#maple-vertical-stroke)")
        self.assertGreaterEqual(contour.attrib["d"].count("C"), 8)

    def test_five_tree_ids_assets_and_unassigned_roles(self):
        view = (ROOT / "widgets/ForestW.qml").read_text()
        self.assertIn("property var selectedTreeEquipment: ModelFormPolicy.emptyEquipment(5)", view)
        self.assertIn('text: "TREES // " + String(root.treeSlots.length).padStart(2, "0")', view)
        tree_profiles = (
            ("CHERRY", "cherry-outline.svg", "GENERAL // ASSISTANT",
             "white", "magenta", "magenta", '"#EE76B2"', False),
            ("MAPLE", "maple-outline.svg", "FILES // ORGANIZATION",
             "orange", "red", "red", '"#C7482F"', False),
            ("BRISTLECONE PINE", "bristlecone-pine.png", "TREEWRITE // CODER",
             "white", "orange", "green", "Colors.green", False),
            ("CEDAR", "cedar-outline.svg", "SECURITY // PROTECTION",
             "green", "orange", "orange", "Colors.orange", False),
            ("MACINTOSH", "macintosh-outline.svg", "TECH // SUPPORT",
             "green", "red", "red", "Colors.red", False),
        )
        for name, asset, role, foreground, icon_glow, spiritual_glow, accent, right in tree_profiles:
            with self.subTest(tree=name):
                self.assertEqual(view.count('name: "' + name + '", role:'), 1)
                self.assertIn('iconPath: "../assets/forest/' + asset + '"', view)
                block = view.split('name: "' + name + '", role:', 1)[1].split(
                    '        }', 1)[0]
                self.assertIn('identityColor: Colors.' + foreground, block)
                self.assertIn('iconIdleGlowColor: Colors.' + icon_glow, block)
                self.assertIn('spiritualIdleGlowColor: Colors.' + spiritual_glow, block)
                self.assertIn('gradientAccentColor: ' + accent, block)
                self.assertIn('gradientTopRight: ' +
                              ('true' if right else 'false'), block)
                self.assertIn('"' + role + '"', block)
                self.assertTrue((ROOT / "assets/forest" / asset).is_file())
        self.assertIn("readonly property bool chatHostTrusted: false", view)
        self.assertIn("readonly property var activeChatSessions: []", view)
        heading = (ROOT / "widgets/ForestConversationHeading.qml").read_text()
        self.assertIn(": root.activeTree.iconPath)", heading)

    def test_spiritual_tree_glow_is_independent_of_icon_glow(self):
        view = (ROOT / "widgets/ForestW.qml").read_text()
        nav = (ROOT / "widgets/ForestNavigationRail.qml").read_text()
        heading = (ROOT / "widgets/ForestConversationHeading.qml").read_text()
        tree_block = nav.split("id: treeRow", 1)[1].split(
            "onLeftClicked: nav.selectionRequested(index)", 1)[0]
        glyph_block = nav.split("id: treeGlyphGlow", 1)[1].split(
            "id: treeName", 1)[0]
        name_block = nav.split("id: treeNameGlow", 1)[1].split(
            "GohuText {", 1)[0]
        self.assertIn("readonly property color resolvedIconGlowColor:", tree_block)
        self.assertIn("treeRow.open || treeRow.pressed || treeRow.hovered", tree_block)
        self.assertIn("? treeRow.contentGlowColor : treeRow.iconIdleGlowColor",
                      tree_block)
        self.assertIn("normalDockGlowColor: spiritualIdleGlowColor", tree_block)
        self.assertIn("normalContentGlowColor: spiritualIdleGlowColor", tree_block)
        self.assertIn("preferredGlowColor: treeRow.resolvedIconGlowColor",
                      glyph_block)
        self.assertIn("preferredGlowColor: treeRow.contentGlowColor", name_block)
        self.assertIn("foregroundColor: treeRow.foregroundColor", name_block)
        self.assertIn("border.width: 0", tree_block)
        self.assertIn("id: treeGradientBorder", tree_block)
        # Chat title keeps its own Tree spiritual channel rather than
        # inheriting the selected button's magenta open state.
        self.assertIn("preferredGlowColor: root.activeTree.spiritualIdleGlowColor", heading)
        self.assertIn("preferredGlowColor: root.activeTree.iconIdleGlowColor", heading)
        self.assertNotIn("chromeIdleGlowColor", view)
        self.assertNotIn("modelData.idleGlowColor", view)

    def test_bristlecone_approved_pixel_art_and_state_variants(self):
        # Exact user-edited 48px pixel source, including the three tiny
        # foliage/branch gaps. Binary PNG, not replacement traced vectors.
        approved = {
            "bristlecone-pine.png":
                "cb7d9e4868f4b696ae78722209a806d6c0fd9c97ff710c0c409dfaf68c907798",
            "bristlecone-hover-orange.png":
                "d035c7e85115e238608d591d8fb1e27aeae0bc5dddbe51a636f7fde7f2ce2d43",
            "bristlecone-open-magenta.png":
                "50b195800d01966791bb362b2e7d71c37a8b97183dd73f7e12019e4107c12f1b",
        }
        for filename, expected_hash in approved.items():
            with self.subTest(filename=filename):
                data = (ROOT / "assets/forest" / filename).read_bytes()
                self.assertEqual(hashlib.sha256(data).hexdigest(), expected_hash)
                self.assertEqual(data[:8], b"\x89PNG\r\n\x1a\n")
                self.assertEqual(data[12:16], b"IHDR")
                width, height = struct.unpack(">II", data[16:24])
                self.assertEqual((width, height), (48, 48))
                self.assertEqual(data[25], 6)  # Truecolor + alpha
        view = (ROOT / "widgets/ForestW.qml").read_text()
        self.assertIn('hoverIconPath: "../assets/forest/bristlecone-hover-orange.png"', view)
        self.assertIn('openIconPath: "../assets/forest/bristlecone-open-magenta.png"', view)

    def test_new_line_svg_variants_preserve_geometry_and_palette(self):
        ns = "{http://www.w3.org/2000/svg}"
        for stem, gradient_count, identity_colors in (
            ("cedar", 1, ("#00F782", "#90E84F", "#ED981A")),
            ("macintosh", 2, ("#FF6154", "#EB3346", "#ED981A",
                               "#78CC57", "#00F782", "#9ECE6A")),
        ):
            original = ET.parse(ROOT / "assets/forest" /
                                (stem + "-outline.svg")).getroot()
            self.assertEqual(original.tag, ns + "svg")
            self.assertEqual(original.attrib.get("viewBox"), "0 0 48 48")
            orig_paths = [el.attrib.get("d") for el in original.iter()
                          if el.tag == ns + "path"]
            gradients = [el for el in original.iter()
                         if el.tag in (ns + "linearGradient", ns + "radialGradient")]
            self.assertEqual(len(gradients), gradient_count)
            stops = [el.attrib.get("stop-color") for el in original.iter()
                     if el.tag == ns + "stop"]
            for color in identity_colors:
                self.assertIn(color, stops)
            self.assertGreaterEqual(len(orig_paths), 5)
            for suffix, color in (("hover-orange.svg", "#ED981A"),
                                  ("open-magenta.svg", "#C74EC7")):
                with self.subTest(stem=stem, variant=suffix):
                    svg = ET.parse(ROOT / "assets/forest" /
                                   (stem + "-" + suffix)).getroot()
                    self.assertEqual(svg.attrib.get("viewBox"), "0 0 48 48")
                    self.assertEqual([p.attrib.get("d") for p in svg.iter()
                                      if p.tag == ns + "path"], orig_paths)
                    self.assertFalse(any(el.tag in
                                         (ns + "linearGradient", ns + "radialGradient")
                                         for el in svg.iter()))
                    strokes = [el.attrib["stroke"] for el in svg.iter()
                               if "stroke" in el.attrib]
                    self.assertTrue(strokes)
                    self.assertTrue(all(value == color for value in strokes))
            for el in original.iter():
                self.assertNotIn(el.tag, {ns + "image", ns + "foreignObject",
                                          ns + "script", ns + "filter", ns + "mask"})

    def test_tree_corner_gradients_reuse_identity_and_resolved_state(self):
        view = (ROOT / "widgets/ForestW.qml").read_text()
        heading = (ROOT / "widgets/ForestConversationHeading.qml").read_text()
        self.assertIn("ForestConversationHeading {", view)
        self.assertIn("activeTree: root.activeTree", view)
        nav = (ROOT / "widgets/ForestNavigationRail.qml").read_text()
        self.assertIn("ForestNavigationRail {", view)
        view += "\n" + heading + "\n" + nav
        ring = (ROOT / "widgets/ForestCornerGradientBorder.qml").read_text()
        name = (ROOT / "widgets/ForestGradientName.qml").read_text()

        rail = (ROOT / "widgets/ForestReasoningRail.qml").read_text()
        self.assertIn("ForestReasoningRail {", view)
        self.assertEqual(view.count("ForestCornerGradientBorder {") + rail.count("ForestCornerGradientBorder {"), 3)
        self.assertEqual(view.count("ForestGradientName {") + rail.count("ForestGradientName {"), 5)
        self.assertIn("baseColor: treeRow.foregroundColor", view)
        self.assertEqual(view.count("accentColor: treeRow.energized"), 3)
        self.assertEqual(view.count("? treeRow.foregroundColor : modelData.gradientAccentColor"), 3)
        self.assertIn("accentTopRight: modelData.gradientTopRight", view)
        self.assertIn('gradientAccentColor: "#C7482F", gradientTopRight: false', view)
        self.assertIn("text: modelData.name", view)
        self.assertIn("id: treeRole", view)
        self.assertIn("text: modelData.role", view)
        self.assertIn("pixelSize: 9", view)
        self.assertIn("bold: false", view)
        self.assertIn("height: 12", view)
        self.assertIn('text: root.activeTree.name + " // " + root.surfaceLabel', view)
        self.assertIn("baseColor: root.activeTree.identityColor", view)
        self.assertIn("accentColor: root.activeTree.gradientAccentColor", view)
        self.assertIn("accentTopRight: root.activeTree.gradientTopRight", view)
        self.assertIn('gradientText: root.activeTree.name + " // " + root.surfaceLabel', view)
        self.assertIn("preferredGlowColor: root.activeTree.spiritualIdleGlowColor", view)
        self.assertIn("safeSource: treeName", view)
        self.assertIn("safeSource: chatHeading", view)
        self.assertIn("foregroundColor: chatHeading.baseColor", view)
        self.assertNotIn("baseColor: root.selectedTreeButton", view)
        self.assertNotIn("accentColor: root.selectedTreeButton.contentGlowColor", view)

        # The corner border is an even-odd 1px ring, not a filled overlay.
        # It retains the existing yellow open fill and shared button input.
        self.assertIn("import QtQuick.Shapes", ring)
        self.assertIn("fillRule: ShapePath.OddEvenFill", ring)
        self.assertIn("PathMove { x: root.lineWidth; y: root.lineWidth }", ring)
        self.assertIn("strokeWidth: -1", ring)
        self.assertIn("fillGradient: RadialGradient {", ring)
        self.assertIn("centerX: root.accentTopRight ? root.width : 0", ring)
        self.assertIn("color: root.accentColor", ring)
        self.assertIn("color: root.baseColor", ring)
        # The previous 0.43-width glow stopped too early on the top edge.
        # Keep an accent spanning roughly four-fifths of the button top.
        self.assertIn("Math.max(56, Math.min(160, width * 0.78))", ring)
        self.assertNotIn("width * 0.43", ring)
        for button_width in (96, 128, 160):
            new_radius = max(56, min(160, button_width * 0.78))
            old_radius = max(42, min(100, button_width * 0.43))
            self.assertGreater(new_radius, old_radius)
        self.assertNotIn("MouseArea {", ring)
        self.assertNotIn("Process {", ring)
        self.assertNotIn("ShaderEffect {", ring)
        self.assertIn("border.width: 0", view)
        self.assertIn("open: index === nav.selectedIndex", nav)
        # All energized states are solid ink; open has precedence over
        # hover/press and must retain yellow fill, magenta ink and glow.
        dock = (ROOT / "components/DockButton.qml").read_text()
        self.assertIn("property color openFillColor: Colors.yellow", dock)
        self.assertIn("property color openForegroundColor: Colors.magenta", dock)
        self.assertIn("property color openGlowColor: Colors.magenta", dock)
        # Role labels use the identical idle corner accent and resolve to
        # solid foreground ink in hover/open, without changing button fill.
        # Cut at the label's own 12-space closing brace; 80e82c23 nested a
        # Scale transform whose 16-space brace ended the old split early.
        role_block = view.split("id: treeRole", 1)[1].split(
            "\n            }\n", 1)[0]
        self.assertIn("text: modelData.role", role_block)
        self.assertIn("baseColor: treeRow.foregroundColor", role_block)
        self.assertIn("accentColor: treeRow.energized", role_block)
        self.assertIn("? treeRow.foregroundColor : modelData.gradientAccentColor",
                      role_block)
        self.assertIn("accentTopRight: modelData.gradientTopRight", role_block)
        self.assertIn("pixelSize: nav.narrowIdentity ? 8 : 9", role_block)
        self.assertIn("bold: false", role_block)
        self.assertIn("height: 12", role_block)
        # Narrow identity squeezes the role label to fit, intentionally.
        self.assertIn("transform: Scale {", role_block)
        self.assertIn("xScale: nav.narrowIdentity ? Math.min(1,treeRole.availableWidth/treeRole.width) : 1",
                      role_block)

        # Both the button-name and the chat title use the measured GohuFont
        # glyph gradient, while the selected button still uses solid magenta.
        # TextHashGlow still samples each actual rendered label.
        # GraphicalEffects and QtQuick.Shapes both export RadialGradient,
        # but only the Shapes type provides centerX/focalY. An unqualified
        # import silently selects the wrong one and Quickshell refuses to load.
        self.assertIn("import QtQuick.Shapes", name)
        self.assertIn("import Qt5Compat.GraphicalEffects as Effects", name)
        self.assertNotIn("import Qt5Compat.GraphicalEffects" + chr(10), name)
        self.assertIn("Effects.OpacityMask {", name)
        self.assertIn("focalY: centerY", name)
        self.assertIn("import QtQuick.Shapes", ring)
        self.assertNotIn("import Qt5Compat.GraphicalEffects", ring)
        self.assertIn("GohuText {", name)
        self.assertIn("text: root.text", name)
        self.assertIn("textFormat: Text.PlainText", name)
        self.assertIn("elide: Text.ElideRight", name)
        self.assertIn("OpacityMask {", name)
        self.assertIn("source: radialInk", name)
        self.assertIn("maskSource: inkMask", name)
        self.assertIn("fillGradient: RadialGradient {", name)
        self.assertIn("centerX: root.glyphOffsetX", name)
        self.assertIn("+ (root.accentTopRight ? root.visibleGlyphWidth : 0)", name)
        self.assertIn("property int horizontalAlignment: Text.AlignLeft", name)
        self.assertIn("horizontalAlignment: root.horizontalAlignment", name)
        self.assertIn("horizontalAlignment === Text.AlignHCenter", name)
        self.assertIn("(width - visibleGlyphWidth) / 2", name)
        self.assertIn("GradientStop { position: 0.0; color: root.accentColor }", name)
        self.assertIn("GradientStop { position: 1.0; color: root.baseColor }", name)
        # Maple has red accent anchored to the upper-left and orange
        # base progressing rightward in both the name and button border.
        self.assertIn("GradientStop { position: 0.0; color: root.accentColor }", ring)
        self.assertIn("GradientStop { position: 1.0; color: root.baseColor }", ring)
        self.assertNotIn("id: rightInk", name)
        self.assertNotIn("fillGradient: LinearGradient {", name)
        self.assertIn("Math.min(width, gradientMeasure.implicitWidth)", name)
        self.assertIn("visibleGlyphWidth * 0.58", name)
        self.assertIn("Math.max(19", name)
        self.assertIn("centerY: root.height * 0.36", name)
        self.assertIn("property string gradientText: text", name)
        self.assertIn("text: root.gradientText", name)
        self.assertNotIn("visibleGlyphWidth * 0.42", name)
        self.assertIn("color: root.accentColor", name)
        self.assertIn("color: root.baseColor", name)
        self.assertNotIn("MouseArea {", name)
        self.assertNotIn("Process {", name)

    def assert_managed_diagnostics_only(self, view):
        diagnostic_toggle = "onToggleRequested: root.diagnosticsOpen = !root.diagnosticsOpen"
        self.assertEqual(view.count(diagnostic_toggle), 1)
        self.assertNotRegex(view.replace(diagnostic_toggle, ""), r"(?m)^\s*onToggleRequested\s*:")
        self.assertIn("managed: true", view)
        self.assertNotIn("managedHeaderCandidate", view)
        self.assertIn("managedHeaderExtras: forestHeaderExtras", view)
        block = view.split("id: forestHeaderExtras", 1)[1].split("id: forestResidencyStatus", 1)[0]
        self.assertEqual(block.count("DiagnosticsDockButton {"), 1)
        self.assertIn("id: forestDiagnosticsButton", block)
        self.assertIn("enabled: !root.fixtureOnly", block)
        self.assertIn("diagnosticsOpen: root.diagnosticsOpen", block)

    def test_header_rescan_reuses_reload_without_host_activation(self):
        view = (ROOT / "widgets/ForestW.qml").read_text()
        reload_button = (ROOT / "components/ReloadButton.qml").read_text()
        self.assertNotIn("ReloadButton {", view)
        self.assertIn("reloadSupported: true", view)
        self.assertIn("reloadAvailable: root.menuOpen && !root.fixtureOnly && !localInventory.scanning && !modelResidency.scanning", view)
        self.assertIn("onManagedReloadRequested: root.requestHeaderRescan()", view)
        block = view.split("function requestHeaderRescan() {", 1)[1].split(
            "function requestHeaderSize(", 1)[0]
        self.assertIn("refreshLocalModelEvidence();", block)
        self.assertIn('pendingModelScan = "";', block)
        self.assertIn('lastScannedModel = "";', block)
        self.assertIn('lastModelScanResult = "";', block)
        self.assertIn("if (!menuOpen || fixtureOnly || localInventory.scanning || modelResidency.scanning)", block)
        self.assertNotRegex(block, r"(?i)session|submit|attach|generation|voice|Process")
        self.assertEqual(view.count("function requestHeaderRescan()"), 1)
        chrome = (ROOT / "components/WidgetChrome.qml").read_text()
        frame = (ROOT / "components/WindowPanelFrame.qml").read_text()
        self.assertIn("onReloadRequested: root.reloadRequested()", chrome)
        self.assertIn("onReloadRequested: panelFrame.managedReloadRequested()", frame)
        self.assertIn('label: "⟳"', reload_button)

    def test_tree_chat_header_shows_active_icon_and_glow(self):
        view = (ROOT / "widgets/ForestW.qml").read_text()
        heading = (ROOT / "widgets/ForestConversationHeading.qml").read_text()
        self.assertIn("ForestConversationHeading {", view)
        self.assertIn("activeTree: root.activeTree", view)
        view += "\n" + heading
        self.assertIn("id: chatHeadingRow", view)
        self.assertIn("id: activeChatTreeIcon", view)
        self.assertIn(": root.activeTree.iconPath)", view)
        self.assertIn("safeSource: activeChatTreeIcon", view)
        self.assertIn("foregroundColor: root.activeTree.identityColor", view)
        self.assertIn("preferredGlowColor: root.activeTree.iconIdleGlowColor", view)
        self.assertIn('text: root.activeTree.name + " // " + root.surfaceLabel', view)
        self.assertIn('property string surfaceLabel: "CHAT"', heading)
        cherry = (ROOT / "widgets/forest/ui2/CherryCompactSurface.qml").read_text()
        self.assertIn("ForestWidgets.ForestConversationHeading {", cherry)
        self.assertIn("surfaceLabel:root.surface", cherry)
        nav = (ROOT / "widgets/ForestNavigationRail.qml").read_text()
        self.assertIn("id: treeSelectorRepeater", nav)
        self.assertIn("treeColumn.selectorRepeater.itemAt(selectedTreeIndex)", view)
        self.assertIn("id: chatHeadingGlow", view)
        self.assertIn("safeSource: chatHeading", view)
        self.assertIn("foregroundColor: chatHeading.baseColor", view)
        self.assertIn("baseColor: root.activeTree.identityColor", view)
        self.assertIn('gradientText: root.activeTree.name + " // " + root.surfaceLabel', view)
        self.assertIn("accentColor: root.activeTree.gradientAccentColor", view)
        self.assertIn("preferredGlowColor: root.activeTree.spiritualIdleGlowColor", view)
        self.assertIn('text: root.activeTree.name + " // " + root.surfaceLabel', view)
        self.assertIn('gradientText: root.activeTree.name + " // " + root.surfaceLabel', view)
        self.assertNotIn("gradientText: root.activeTree.name" + chr(10), view)
        self.assertNotIn("root.selectedTreeButton.foregroundColor", view)
        self.assertNotIn("root.selectedTreeButton.contentGlowColor", view)
        self.assertIn("radius: 7", view)
        self.assertIn("samples: 13", view)
        self.assertIn("anchors.top: chatHeadingRow.bottom", view)
        self.assertNotIn("anchors.top: chatHeading.bottom", view)

    def test_forest_chat_list_uses_social_rail_recipe_without_fake_sessions(self):
        view = (ROOT / "widgets/ForestW.qml").read_text()
        rail = (ROOT / "widgets/ForestChatList.qml").read_text()
        social = (ROOT / "widgets/messanger/ContactList.qml").read_text()
        self.assertIn("readonly property var activeChatSessions: []", view)
        self.assertIn("id: activeChatRail", view)
        self.assertIn("hostConnected: root.chatHostTrusted", view)
        self.assertIn("sessions: root.activeChatSessions", view)
        self.assertIn("anchors.left: activeChatRail.right", view)
        self.assertIn("width: root.chatListWidth", view)
        self.assertIn("visible: width > 0", view)
        self.assertIn("frameWidth >= 800 ? 184 : frameWidth >= 680 ? 148 : 0", view)
        for required in ("ListView {", "NeonScrollBar {",
                         'handleStyle: "star"', "accountForContentOrigin: true"):
            self.assertIn(required, social)
            self.assertIn(required, rail)
        self.assertIn("model: !chatListRoot.statusOnly && chatListRoot.hostConnected ? chatListRoot.matchingSessions : []", rail)
        self.assertIn("height: 55", rail)
        self.assertIn("height: 56", rail)
        self.assertIn('objectName: "forestChatRailHeaderDivider"', rail)
        self.assertIn('objectName: "forestChatRailRightDivider"', rail)
        self.assertIn('objectName: "forestChatRailLeftDivider"', rail)
        cherry = (ROOT / "widgets/forest/ui2/CherryCompactSurface.qml").read_text()
        self.assertIn("leftDivider:true", cherry)
        self.assertIn("newChatShown: true", view)
        self.assertIn("newChatAvailable: false", view)
        self.assertIn("newChatShown:true", cherry)
        self.assertIn("newChatAvailable:root.newChatAvailable", cherry)
        self.assertIn('onNewChatPressed:capturedNewChat=root.captureActiveChat("NEW","",-1)', cherry)
        self.assertIn("if(c)root.performActiveChat(c)", cherry)
        self.assertIn("property Component footerComponent: newChatShown ? sharedNewChat : null", rail)
        self.assertIn('label: "NEW CHAT"', rail)
        self.assertIn("anchors.bottomMargin: active ? VisualLanguage.forestComposerBottomGap : 0", rail)
        self.assertIn("Layout.bottomMargin:root.chatBottomGap", cherry)
        self.assertIn("id:chatComposerSupplement", cherry)
        self.assertLess(cherry.index("id:chatComposerSupplement"), cherry.index("id:composerRow"))
        self.assertEqual(cherry.count('parent:root.surface==="CHAT"?chatComposerSupplement:voiceComposerSupplement'), 3)
        self.assertIn('matchingSessions: searchText === "" ? visibleSessions : visibleSessions.filter(', rail)
        self.assertIn("property bool selectionEnabled: false", rail)
        self.assertIn("!enabled||!hostConnected||!selectionEnabled", rail)
        self.assertIn("matchingSessions.some(row=>row.session_id===id&&row.revision===revision)", rail)
        # S4-U1: unavailable coverage is not a proven empty roster.
        self.assertIn("treeName: root.activeTree.name", view)
        self.assertIn("text: chatListRoot.treeName", rail)
        self.assertIn('text: "COLONY UNAVAILABLE"', rail)
        self.assertIn('? "CHAT COVERAGE UNKNOWN"', rail)
        self.assertIn(': "CHAT HOST OFFLINE"', rail)
        self.assertNotIn('"NO ACTIVE CHATS', rail)
        self.assertNotIn('"CHATS // ', rail)
        self.assertNotIn("TRUSTED CHAT HOST NOT CONNECTED", rail)
        self.assertIn("textFormat: Text.PlainText", rail)
        self.assertIn("elide: Text.ElideRight", rail)
        self.assertIn("enabled: width > 0 && visible", rail)
        self.assertIn("Accessible.ignored: !enabled", rail)
        self.assertNotIn("ContactList {", view)
        self.assertNotIn("Process {", rail)
        self.assertNotIn("MouseArea {", rail)
        # With the rail visible, the existing locked composer stays usable.
        for frame_width in (680, 800, 930):
            side = min(204, max(144, round(frame_width * 0.31)))
            rail_width = 184 if frame_width >= 800 else 148
            prompt = frame_width - side - rail_width - 12 - 4 - 46 - 7
            send = max(54, min(86, round(prompt * 0.21)))
            box = prompt - send - 6
            # Common 40px speech dial, 8px gap and 39px flower.
            left_inset = 6 if frame_width < 800 else 38
            local_draft = box - left_inset - 6 - 40 - 6 - 39
            self.assertGreaterEqual(local_draft, 100)

    def test_forest_section_dividers_use_grassy_green(self):
        view = (ROOT / "widgets/ForestW.qml").read_text()
        rail = (ROOT / "widgets/ForestChatList.qml").read_text()
        # Only 1px section dividers change; individual status colors and
        # product-specific button borders retain their established grammar.
        self.assertEqual(view.count("height: 1\n                color: Colors.green"), 1)
        footer = (ROOT / "components/ForestWorkspaceFooter.qml").read_text()
        self.assertIn("height: VisualLanguage.forestFooterDividerHeight", footer)
        self.assertIn("color: Colors.green", footer)
        self.assertIn("ForestWorkspaceFooter {", view)
        # The third horizontal divider now belongs to the shared header.
        self.assertIn("managed: true", view)
        shared = (ROOT / "components/ForestWorkspaceFrame.qml").read_text()
        self.assertIn("ForestWorkspaceFrame {", view)
        self.assertIn("borderColor: Colors.green", view)
        self.assertIn("managedDividerColor: borderColor", shared)
        self.assertIn("WindowPanelFrame {", shared)
        frame = (ROOT / "components/WindowPanelFrame.qml").read_text()
        chrome = (ROOT / "components/WidgetChrome.qml").read_text()
        self.assertIn("dividerColor: panelFrame.managedDividerColor", frame)
        self.assertRegex(chrome, r"id: divider\s+x: root.inset\s+y: header.y \+ header.height \+ root.dividerTopGap\s+width: header.width\s+height: 1\s+color: root.dividerColor")
        self.assertEqual(view.count("width: 1\n                color: Colors.green"), 1)
        self.assertNotIn("height: 1\n                color: Colors.cyan", view)
        self.assertNotIn("width: 1\n                color: Colors.cyan", view)
        self.assertIn("height: 1\n            color: Colors.green", rail)
        self.assertIn("width: 1\n        color: Colors.green", rail)
        self.assertNotIn("height: 1\n            color: Colors.cyan", rail)
        self.assertNotIn("width: 1\n        color: Colors.cyan", rail)

    def test_reasoning_selector_slider_uses_git_hospital_shared_control(self):
        view = (ROOT / "widgets/ForestW.qml").read_text()
        rail_source = (ROOT / "widgets/ForestReasoningRail.qml").read_text()
        self.assertIn("ForestReasoningRail {", view)
        self.assertIn("onChooseTreeReasoningStep: step => root.chooseTreeReasoningStep(step)", view)
        self.assertIn("onExpandedRequested: expanded => root.reasoningRailExpanded = expanded", view)
        view += "\n" + rail_source + "\n" + (ROOT / "widgets/ForestModelWorkspace.qml").read_text()
        selector = (ROOT / "components/SelectorSlider.qml").read_text()
        git = (ROOT / "widgets/GitW.qml").read_text()
        hospital = (ROOT / "widgets/HospitalW.qml").read_text()

        # The actual shared hardware stays the same in Git/Hospital.
        # Its new gradient skin is opt-in; only Forest turns it on.
        self.assertEqual(view.count("SelectorSlider {"), 2)
        self.assertIn("id: modelFormSlider", view)
        self.assertEqual(view.count("IndexRail {"), 0)
        self.assertIn("SelectorSlider {", git)
        self.assertIn("SelectorSlider {", hospital)
        self.assertNotIn("ForestReasoningDial {", view)
        self.assertFalse((ROOT / "widgets/ForestReasoningDial.qml").exists())
        self.assertFalse((ROOT / "widgets/ForestReasoningDialPolicy.js").exists())

        self.assertIn("id: reasoningRailHost", view)
        self.assertIn("id: reasoningSelectorSlider", view)
        self.assertIn("enabled: root.menuOpen", view)
        self.assertIn("anchors.top: chatDivider.bottom", view)
        self.assertIn("anchors.bottom: promptRow.bottom", view)
        self.assertIn("anchors.right: parent.right", view)
        self.assertIn("anchors.right: reasoningRailHost.left", view)
        self.assertIn("anchors.rightMargin: 8", view)  # no external label gutter
        self.assertIn("width: VisualLanguage.forestCoffeeWidth", view) # shared composer geometry
        self.assertIn("width: 40", view)                 # real slider width
        self.assertIn('selectorProfile: "index"', view)
        self.assertIn('property string interactionMode: "legacy"', rail_source)
        self.assertIn("indexInteraction: root.interactionMode", rail_source)
        self.assertIn("count: 4", view)
        self.assertIn("currentIndex: 3 - root.selectedReasoningStep", view)
        self.assertIn("root.chooseTreeReasoningStep(3 - index);", view)
        self.assertIn('optionLabels: ["HIGH", "MED", "LOW", "NONE"]', view)
        self.assertIn('text: ["HIGH", "MED", "LOW", "NONE"][', view)
        self.assertNotIn("anchors.topMargin: 44", view)
        self.assertNotIn("anchors.top: reasoningCoffeeButton.bottom", view)
        self.assertIn("anchors.bottom: reasoningSelectorSlider.bottom", view)
        self.assertIn("anchors.top: parent.top", view)
        self.assertIn("showIndexReadout: false", view)
        self.assertNotIn("reasoningRailHost.detentCenterY(", view)
        self.assertIn('sideLabel: ""', view)
        self.assertNotIn('sideLabel: "THINK"', view)
        self.assertIn("accentColor: root.activeTree.identityColor", view)
        self.assertIn("handleColor: root.activeTree.identityColor", view)
        self.assertIn("handleGradientEnabled: true", view)
        self.assertIn("handleGradientBaseColor: root.activeTree.identityColor", view)
        self.assertIn("handleGradientAccentColor:", view)
        self.assertIn("root.activeTree.gradientAccentColor", view)
        self.assertIn("handleGradientTopRight:", view)
        self.assertIn("root.activeTree.gradientTopRight", view)
        self.assertIn("handleGlowColor:", view)
        self.assertIn("root.activeTree.spiritualIdleGlowColor", view)
        self.assertIn("activityGlowColor: root.activeTree.iconIdleGlowColor", view)
        self.assertIn('border.color: "transparent"', view)
        self.assertIn("anchors.fill: reasoningSelectorSlider", view)
        self.assertIn("lineWidth: 1", view)
        self.assertIn("id: reasoningLevelInk", view)
        self.assertIn("gradientText: text", view)
        self.assertIn("pixelSize: 9", view)
        self.assertIn("safeSource: reasoningLevelInk", view)
        self.assertIn("requestedVisible: root.menuOpen && root.reasoningRailExpanded", view)
        self.assertIn("preferredGlowColor:", view)
        self.assertIn("enabledSlider: root.menuOpen && root.reasoningRailExpanded", view)
        self.assertIn("selectedTreeReasoningSteps: [0, 0, 0, 0, 0]", view)
        self.assertIn("steps[selectedTreeIndex] = step", view)
        self.assertIn("selectedTreeReasoningSteps = steps", view)
        self.assertIn("readonly property bool chatHostTrusted: false", view)
        self.assertIn("readonly property bool voiceHostTrusted: false", view)
        self.assertEqual(view.count("onPrimaryRequested: root.requestComposerAction()"), 1)
        self.assertNotRegex(view.replace("onPrimaryRequested: root.requestComposerAction()", "", 1),
                            r"(?m)^\s*onPrimaryRequested\s*:")
        # The sole mounted diagnostics control owns only the existing diagnostics state.
        self.assert_managed_diagnostics_only(view)

        # These markers come from the real SelectorSlider implementation.
        for source in (
            "property int count: 0", "property int currentIndex: -1",
            "signal indexRequested(int index)", "function indexFromHandleY(handleY)",
            "Math.round(fraction * (count - 1))",
            "function handleYForIndex(index)",
            "width: 40",
            "property bool responsiveHardware: false",
            "readonly property real hardwareThumbWidth: responsiveHardware ? Math.min(28, Math.max(10, Math.round(width*0.78))) : 28",
            "property real responsiveThumbMinLength: 22",
            "readonly property real hardwareThumbLength: responsiveHardware ? Math.min(52, Math.max(responsiveThumbMinLength, Math.round(height*0.105))) : 52",
            "width: slider.hardwareThumbWidth",
            "height: slider.hardwareThumbLength",
            "function gripInk(hovered, pressed, resting, oldPress)",
            "property bool standardInteractionInk: true",
            "if (!standardInteractionInk) return pressed ? oldPress : resting;",
            "return pressed ? Colors.magenta : hovered ? interactionHoverColor : resting;",
            ": slider.gripInk(dragArea.containsMouse, dragArea.pressed,",
            "slider.handleGlowColor",
            "onWheel: function(wheel)",
        ):
            self.assertIn(source, selector)

        # D4c-c (#2944) makes hardware sizing opt-in; existing consumers
        # must retain the actual 28x52 default rather than a literal geometry.
        for consumer in (view, git, hospital):
            self.assertNotIn("responsiveHardware: true", consumer)

        # Legacy Git/Hospital sliders are unchanged at runtime: the
        # gradient overlay is disabled by default. Forest binds a live
        # Tree-colored skin, including matching top-left radial direction.
        self.assertIn("import QtQuick.Shapes as Shapes", selector)
        self.assertIn("property bool handleGradientEnabled: false", selector)
        self.assertIn("property color handleGradientBaseColor: handleColor", selector)
        self.assertIn("property color handleGradientAccentColor: accentColor", selector)
        self.assertIn("property bool handleGradientTopRight: false", selector)
        self.assertIn("id: thumbGradientInk", selector)
        self.assertIn("visible: slider.handleGradientEnabled && !dragArea.pressed", selector)
        self.assertIn("fillGradient: Shapes.RadialGradient {", selector)
        self.assertIn("slider.handleGradientAccentColor", selector)
        self.assertIn("slider.handleGradientBaseColor", selector)
        self.assertIn("slider.handleGradientTopRight", selector)
        self.assertIn("orientation: Gradient.Vertical", selector)
        self.assertIn("slider.handleGradientEnabled", selector)
        self.assertIn(": restingInk, Colors.yellow)", selector)
        self.assertIn("property bool showIndexReadout: true", selector)
        self.assertIn("&& (slider.numericMode || slider.showIndexReadout)", selector)
        self.assertNotIn("handleGradientEnabled: true", git)
        self.assertNotIn("handleGradientEnabled: true", hospital)
        nav = (ROOT / "widgets/ForestNavigationRail.qml").read_text()
        self.assertEqual(view.count("ForestCornerGradientBorder {") + nav.count("ForestCornerGradientBorder {"), 3)
        heading = (ROOT / "widgets/ForestConversationHeading.qml").read_text()
        self.assertEqual(view.count("ForestGradientName {") + heading.count("ForestGradientName {") + nav.count("ForestGradientName {"), 5)
        self.assertIn('gradientAccentColor: "#C7482F", gradientTopRight: false',
                      view)

        # The top is HIGH; the bottom is NONE, matching both the bound
        # currentIndex and the four fixed Gohu labels.
        levels = ["NONE", "LOW", "MED", "HIGH"]
        labels_top_to_bottom = ["HIGH", "MED", "LOW", "NONE"]
        for rail_index, label in enumerate(labels_top_to_bottom):
            step = 3 - rail_index
            self.assertEqual(levels[step], label)
            self.assertEqual(3 - step, rail_index)
        for height in (190, 245, 310):
            # Slider uses the entire host. Its built-in top 38px cap
            # is shared with coffee, with no separate 44px header row.
            slider_height = height
            track_height = slider_height - 64
            handle_height = 52
            travel = max(0, track_height - handle_height)
            self.assertGreater(travel, 0)
            centers = [38 + handle_height / 2 + travel * i / 3
                       for i in range(4)]
            self.assertEqual(centers, sorted(centers))
            self.assertGreaterEqual(centers[0], 38)
            self.assertLessEqual(centers[-1], slider_height - 26)

    def test_one_coffee_button_expands_upward_and_becomes_red_close(self):
        view = (ROOT / "widgets/ForestW.qml").read_text()
        rail_source = (ROOT / "widgets/ForestReasoningRail.qml").read_text()
        self.assertIn("ForestReasoningRail {", view)
        self.assertIn("onChooseTreeReasoningStep: step => root.chooseTreeReasoningStep(step)", view)
        self.assertIn("onExpandedRequested: expanded => root.reasoningRailExpanded = expanded", view)
        view += "\n" + rail_source
        action = (ROOT / "components/ActionButton.qml").read_text()
        close = (ROOT / "components/CloseButton.qml").read_text()
        selector = (ROOT / "components/SelectorSlider.qml").read_text()

        self.assertEqual(view.count("id: reasoningCoffeeButton"), 1)
        # One Coffee action in its own rail, not one action in all ForestW.
        rail = rail_source
        self.assertEqual(rail.count("ActionButton {"), 1)
        self.assertIn("id: reasoningCoffeeButton", rail)
        self.assertIn("property bool reasoningRailExpanded: false", view)
        self.assertIn("reasoningRailExpanded = false;", view)
        self.assertIn("y: root.reasoningRailExpanded", view)
        # Expanded y=4 preserves the close cap's slider surround.
        self.assertNotIn("0 : Math.max(0, parent.height - height)", view)
        self.assertIn("width: 40", view)
        self.assertIn("x: root.reasoningRailExpanded ? 4 : 0", view)
        self.assertIn("y: root.reasoningRailExpanded", view)
        self.assertIn("? 4 : Math.max(0, parent.height - height)", view)
        self.assertIn("width: root.reasoningRailExpanded ? 32 : 40", view)
        self.assertIn("height: root.reasoningRailExpanded ? 30 : 40", view)
        self.assertIn("Behavior on x {", view)
        self.assertIn("Behavior on width {", view)
        self.assertIn("Behavior on y {", view)
        self.assertIn("Behavior on height {", view)
        self.assertIn("duration: 170", view)
        self.assertIn("onLeftClicked:", view)
        self.assertIn(
            "root.expandedRequested(!root.reasoningRailExpanded);", rail_source)
        self.assertIn('"Close Forest reasoning slider"', view)
        self.assertIn('"Open Forest reasoning slider"', view)
        self.assertIn("visible: root.reasoningRailExpanded", view)
        self.assertIn("enabledSlider: root.menuOpen && root.reasoningRailExpanded", view)
        self.assertIn("if (root.menuOpen && root.reasoningRailExpanded && root.selectionEnabled)", rail_source)
        self.assertNotIn("anchors.topMargin: 44", view)
        self.assertNotIn("anchors.top: reasoningCoffeeButton.bottom", view)
        self.assertIn("anchors.top: parent.top", view)
        self.assertIn("anchors.bottom: parent.bottom", view)
        self.assertIn('sideLabel: ""', view)
        self.assertNotIn('sideLabel: "THINK"', view)

        # The coffee itself is the ONLY gradient text. All four ornaments
        # render as independent white stars, except during the RED cap's
        # pressed state when every symbol turns black.
        self.assertIn("id: coffeeGlyph", view)
        self.assertIn("id: coffeeGradientGlyph", view)
        self.assertIn('text: "☕︎"', view)
        self.assertNotIn('text: "☕︎๋࣭"', view)
        self.assertEqual(view.count("color: coffeeGlyph.starInk"), 4)
        self.assertIn("id: coffeeLeftStar", view)
        self.assertIn("id: coffeeRightStar", view)
        self.assertIn("id: coffeeTopStar", view)
        self.assertIn("id: coffeeBottomRightStar", view)
        for glyph in ('⊹', '⭑', '✦', '⋆'):
            self.assertIn('text: "' + glyph + '"', view)
        # Pressing EITHER the normal button or the red close cap makes
        # the cup and every star BLACK, including their sampled glow.
        self.assertIn("readonly property color starInk:", view)
        self.assertIn("reasoningCoffeeButton.pressed ? Colors.black", view)
        self.assertNotIn("root.reasoningRailExpanded && reasoningCoffeeButton.pressed", view)
        self.assertIn("? Colors.black", view)
        self.assertIn(": reasoningCoffeeButton.hovered", view)
        self.assertIn("? Colors.red", view)
        self.assertIn(": root.activeTree.gradientAccentColor", view)
        self.assertIn(": Colors.white", view)
        # Star ink, cup base/accent, and compact border-overlay gating.
        self.assertEqual(view.count("reasoningCoffeeButton.pressed"), 5)
        # Sampling the stable ActionButton host avoids a second-looking
        # cup ghost while the red cap changes size and position. The
        # source includes the cup and every independently drawn star.
        self.assertIn("contentGlowSource: contentItem", view)
        self.assertNotIn("contentGlowSource: coffeeGradientGlyph", view)
        # Reuse the actual wide FRONT-wash primitive, not a solid
        # oval gradient. Keep the sampled glyph shadow separate and
        # restrained so the red coffee does not appear duplicated.
        dock = (ROOT / "components/DockButton.qml").read_text()
        halo = (ROOT / "components/HaloGlow.qml").read_text()
        self.assertIn("property real wideGlowSpread: 10", dock)
        self.assertIn("property real wideGlowIdleOpacity: 0.07", dock)
        self.assertIn("property real wideGlowHoverOpacity: 0.09", dock)
        self.assertIn("RectangularShadow {", halo)
        self.assertIn("opacity: glowEnabled ? baseOpacity * glowStrength : 0.0", halo)
        self.assertIn("contentGlowEnabled: true", view)
        self.assertIn("contentGlowSource: contentItem", view)
        self.assertIn("contentGlowRadius: 7", view)
        self.assertIn("contentGlowSamples: 7", view)
        self.assertIn("contentGlowIdleOpacity: 0.34", view)
        self.assertIn("contentGlowHoverOpacity: 0.72", view)
        self.assertIn("contentGlowPressedOpacity: 0.0", view)
        self.assertNotIn("id: coffeeInnerGlow", view)
        self.assertEqual(view.count("id: coffeeFrontWash"), 1)
        self.assertIn("HaloGlow {", view)
        wash = view.split("id: coffeeFrontWash", 1)[1].split(
            "// The same Forest border gradient", 1)[0]
        self.assertIn("anchors.fill: reasoningCoffeeButton", wash)
        self.assertIn("z: 42", wash)
        self.assertIn("spread: 10", wash)
        self.assertIn("color: root.activeTree.iconIdleGlowColor", wash)
        self.assertIn("glowEnabled: root.menuOpen", wash)
        self.assertIn("&& !reasoningCoffeeButton.pressed", wash)
        self.assertIn("baseOpacity: reasoningCoffeeButton.hovered ? 0.09 : 0.07", wash)
        self.assertNotIn("Rectangle {", wash)
        self.assertNotIn("GradientStop {", wash)
        self.assertNotIn("MouseArea {", wash)
        self.assertIn("root.activeTree.iconIdleGlowColor", view)
        self.assertIn("property alias contentItem: contentHost", action)
        self.assertIn("contentGlowSource: contentItem", view)
        self.assertIn("width: root.reasoningRailExpanded ? 28 : 36", view)
        self.assertIn("height: root.reasoningRailExpanded ? 24 : 34", view)
        self.assertIn("width: root.reasoningRailExpanded ? 18 : 29", view)
        self.assertIn("pixelSize: root.reasoningRailExpanded ? 17 : 26", view)
        self.assertIn("anchors.verticalCenterOffset:", view)
        self.assertIn("root.reasoningRailExpanded ? 3 : 0", view)
        self.assertIn("y: root.reasoningRailExpanded ? -2 : 2", view)
        self.assertIn("anchors.leftMargin: root.reasoningRailExpanded ? 0 : 2", view)
        self.assertIn("anchors.rightMargin: root.reasoningRailExpanded ? 0 : 2", view)
        self.assertIn("anchors.rightMargin: root.reasoningRailExpanded ? 0 : 8", view)
        self.assertIn("anchors.bottomMargin: root.reasoningRailExpanded ? 0 : 4", view)
        self.assertIn("width: root.reasoningRailExpanded ? 5 : 7", view)
        self.assertIn("width: root.reasoningRailExpanded ? 5 : 8", view)
        # In the smaller 28px ornament frame, the 18px cup slot starts
        # at x=5 and ends at x=23; left/right star slots are disjoint.
        compact_red_ornament_width = 28
        compact_red_cup_width = 18
        compact_red_star_width = 5
        cup_left = (compact_red_ornament_width - compact_red_cup_width) / 2
        self.assertEqual(cup_left, compact_red_star_width)
        self.assertEqual(cup_left + compact_red_cup_width,
                         compact_red_ornament_width - compact_red_star_width)
        self.assertIn("horizontalAlignment: Text.AlignHCenter", view)
        self.assertIn("root.activeTree.gradientAccentColor", view)
        self.assertIn("root.activeTree.gradientTopRight", view)
        self.assertIn("reasoningCoffeeButton.pressed", view)
        self.assertIn("baseColor: reasoningCoffeeButton.pressed", view)
        self.assertIn("accentColor: reasoningCoffeeButton.pressed", view)
        self.assertIn("? Colors.black", view)
        # Expanded state follows the actual standard red CloseButton
        # identity without substituting an × for coffee.
        self.assertIn('idleForegroundColor: Colors.white', close)
        self.assertIn('idleBorderColor: Colors.red', close)
        self.assertIn('hoverFillColor: Colors.yellow', close)
        self.assertIn("root.reasoningRailExpanded", view)
        self.assertIn("? Colors.red : root.activeTree.identityColor", view)
        self.assertIn("? Colors.red : root.activeTree.spiritualIdleGlowColor", view)
        self.assertIn("wideGlowEnabled: root.reasoningRailExpanded", view)
        for prop in ("hoverForegroundColor", "hoverBorderColor",
                     "hoverSoftGlowColor", "hoverWideGlowColor"):
            self.assertIn(prop + ": root.reasoningRailExpanded", view)
        self.assertEqual(
            view.count("? Colors.red : root.activeTree.gradientAccentColor"),
            5)
        # Tree icon glow, not one generic red shadow or a cup-only mask.
        self.assertIn("idleContentGlowColor: root.activeTree.iconIdleGlowColor", view)
        self.assertIn("hoverContentGlowColor: root.activeTree.iconIdleGlowColor", view)
        self.assertIn("pressedContentGlowColor: root.activeTree.iconIdleGlowColor", view)
        self.assertIn("&& !reasoningCoffeeButton.hovered", view)
        self.assertIn("&& !reasoningCoffeeButton.pressed", view)
        # Compact uses accent-hued hover and red-close uses red hover.
        # Non-hover compact still uses the original Forest radial border.
        self.assertIn("visible: !root.reasoningRailExpanded", view)
        self.assertIn("ForestCornerGradientBorder {", view)
        self.assertIn("visible: !root.reasoningRailExpanded", view)
        self.assertIn("signal leftClicked(var mouseEvent)", action)

        # The numeric footer is replaced by the current Gohu level.
        self.assertIn("property bool showIndexReadout: true", selector)
        self.assertIn("showIndexReadout: false", view)
        self.assertIn('text: ["HIGH", "MED", "LOW", "NONE"][', view)
        self.assertIn("anchors.bottom: reasoningSelectorSlider.bottom", view)
        self.assertIn("anchors.horizontalCenter: reasoningSelectorSlider.horizontalCenter", view)
        self.assertIn("width: reasoningSelectorSlider.width", view)
        self.assertIn("horizontalAlignment: Text.AlignHCenter", view)
        self.assertNotIn('model: ["HIGH", "MED", "LOW", "NONE"]', view)
        self.assertNotIn("reasoningRailHost.detentCenterY(", view)
        self.assertIn("currentIndex: 3 - root.selectedReasoningStep", view)
        self.assertIn("root.chooseTreeReasoningStep(3 - index);", view)
        self.assertIn("selectedTreeReasoningSteps: [0, 0, 0, 0, 0]", view)
        self.assertIn("readonly property bool chatHostTrusted: false", view)
        self.assertIn("readonly property bool voiceHostTrusted: false", view)
        self.assertEqual(view.count("onPrimaryRequested: root.requestComposerAction()"), 1)
        self.assertNotRegex(view.replace("onPrimaryRequested: root.requestComposerAction()", "", 1),
                            r"(?m)^\s*onPrimaryRequested\s*:")
        # The sole mounted diagnostics control owns only the existing diagnostics state.
        self.assert_managed_diagnostics_only(view)

    def test_forest_prompt_reuses_voice_and_ask_send_without_permissions(self):
        view = (ROOT / "widgets/ForestW.qml").read_text()
        voice = (ROOT / "components/VoiceToTextButton.qml").read_text()
        action = (ROOT / "components/AskSendButton.qml").read_text()
        workflow = (ROOT / ".github/workflows/forestw-v0.yml").read_text()

        self.assertIn('import "../components"', view)
        self.assertIn("readonly property bool voiceHostTrusted: false", view)
        self.assertIn("readonly property bool chatHostTrusted: false", view)
        self.assertEqual(view.count("ForestPromptComposerField {"), 1)
        shared_composer = (ROOT / "components/ForestPromptComposerField.qml").read_text()
        self.assertEqual(shared_composer.count("SelectorDial {"), 1)
        self.assertEqual(shared_composer.count("ForestModelPickerButton {"), 1)
        self.assertEqual(shared_composer.count("PromptAttachmentIngress {"), 1)
        self.assertNotIn("VoiceToTextButton {", view)
        self.assertEqual(view.count("AskSendButton {"), 1)
        self.assertIn("property alias speechDial: dial", shared_composer)
        dial = (ROOT / "components/SelectorDial.qml").read_text()
        self.assertIn("forestSpeechFace: true", shared_composer)
        self.assertIn("speechActivationEnabled: false", view)
        self.assertNotRegex(view, r"(?m)^\s*onSpeechActivated\s*:")
        self.assertIn("attachmentAvailable: false", view)
        self.assertIn("attachmentDropEnabled: false", view)
        self.assertIn("property bool forestSpeechFace: false", dial)
        self.assertIn('text:"🗣︎"', dial)
        self.assertIn("property Component centerArtwork: forestSpeechFace ? forestSpeechArtwork : null", dial)
        self.assertIn('property string voiceGlyph: "🗣︎"', voice)
        button = (ROOT / "components/ActionButton.qml").read_text()
        self.assertIn("default property alias contentData: contentHost.data", button)
        self.assertIn("property alias contentItem: contentHost", button)
        self.assertIn("id: forestAskSendButton", view)
        self.assertIn("modelPickerOpen: root.modelPopupOpen", view)
        # Prompt is an idle-cyan / hover-orange / focus-magenta text field;
        # both controls remain nested inside it. SEND is adjacent and gated.
        inside = view.split("id: sendGate", 1)[1].split(
            "id: forestAskSendButton", 1)[0]
        self.assertIn('editorObjectName: "forestPromptInput"', inside)
        self.assertIn("speechInteractive: root.menuOpen", inside)
        self.assertIn("modelPickerOpen: root.modelPopupOpen", inside)
        self.assertIn("anchors.right: dial.left", shared_composer)
        self.assertNotIn("ForestReasoningDial {", inside)
        self.assertNotIn("id: reasoningStepDial", inside)
        self.assertIn("trailingControl: mechanicalDeck ? null : chatMode ? modelButton : alternateTrailingControl", shared_composer)
        self.assertIn("id: reasoningSelectorSlider", (ROOT / "widgets/ForestReasoningRail.qml").read_text())
        self.assertIn("anchors.right: reasoningRailHost.left", view)
        chassis = (ROOT / "components/PromptComposerField.qml").read_text()
        self.assertIn("ForestPromptComposerField {", view)
        self.assertIn("readonly property color promptBorderColor:", chassis)
        # Optional local specimen inputs must preserve the original exact
        # production defaults and focus/hover/idle state routing.
        for declaration in ("property color focusBorderColor: Colors.magenta",
                            "property color hoverBorderColor: Colors.orange",
                            "property color idleBorderColor: Colors.cyan",
                            "property int idleBorderWidth: 1",
                            "property int focusBorderWidth: 2"):
            self.assertIn(declaration, chassis)
        self.assertIn("editor.activeFocus ? focusBorderColor", chassis)
        self.assertIn(": promptHover.hovered ? hoverBorderColor : idleBorderColor", chassis)
        # #3858 added an opt-in flat mode; bordered behavior is unchanged.
        self.assertIn("border.width: flatPresentation ? 0 : editor.activeFocus ? focusBorderWidth : idleBorderWidth", chassis)
        self.assertIn("property bool flatPresentation: false", chassis)
        # Every composer mount stays bordered: Forest leaves the default and
        # Cherry's composer opts out explicitly. The flat Cherry workspace
        # flattens only its conversation feed (client -> panel -> feed).
        forest_view = (ROOT / "widgets/ForestW.qml").read_text()
        cherry = (ROOT / "widgets/forest/ui2/CherryCompactSurface.qml").read_text()
        self.assertIn("ForestPromptComposerField {", forest_view)
        self.assertNotIn("flatPresentation", forest_view)
        cherry_composer = cherry.split("Shared.ForestPromptComposerField {", 1)[1].split("\n                }\n", 1)[0]
        self.assertIn('objectName:"cherryComposerField"', cherry_composer)
        self.assertIn("flatPresentation:false", cherry_composer)
        flat_client = cherry.split("SharedConversationClient {", 1)[1].split("\n            }\n", 1)[0]
        self.assertIn('objectName:"cherryFlatConversation"', flat_client)
        self.assertIn("flatPresentation:true", flat_client)
        client = (ROOT / "widgets/forest/ui2/SharedConversationClient.qml").read_text()
        self.assertIn("property bool flatPresentation:false", client)
        self.assertIn("flatPresentation:root.flatPresentation", client)
        panel = (ROOT / "components/ForestConversationPanel.qml").read_text()
        self.assertIn("property alias flatPresentation: localFeed.flatPresentation", panel)
        self.assertIn("border.color: promptBorderColor", chassis)
        self.assertIn("HoverHandler {", chassis)
        self.assertIn("id: promptHover", chassis)
        self.assertIn("enabled: root.menuOpen", inside)
        field = (ROOT / "components/PromptTextEditor.qml").read_text()
        self.assertIn("PromptTextEditor {", chassis)
        self.assertIn('editorObjectName: "forestPromptInput"', inside)
        self.assertIn("property alias forestPromptInput: sendGate.editor", view)
        self.assertIn('property string fontFamily: "GohuFont 11 Nerd Font Mono"', field)
        self.assertIn("font.family: prompt.fontFamily", field)
        self.assertIn("property int fontPixelSize: 16", field)
        self.assertIn("font.pixelSize: prompt.fontPixelSize", field)
        self.assertIn("height: Math.max(prompt.height, implicitHeight)", field)
        self.assertIn("textFormat: TextEdit.PlainText", field)
        self.assertIn("wrapMode: TextEdit.Wrap", field)
        self.assertIn("verticalAlignment: TextEdit.AlignTop", field)
        self.assertIn("color: Colors.magenta", field)
        self.assertIn("selectionColor: Colors.magenta", field)
        self.assertIn("selectedTextColor: Colors.black", field)
        self.assertIn("cursorDelegate: Item { width: 0; height: 0; visible: false }", field)
        self.assertIn("onCursorRectangleChanged: if (activeFocus) prompt.revealCursor()", field)
        self.assertIn("AnimatedTextCursor {", field)
        self.assertIn("input: field", field)
        self.assertIn("multiline: true", field)
        self.assertIn("Flickable {", field)
        cherry = (ROOT / "widgets/forest/ui2/CherryCompactSurface.qml").read_text()
        self.assertIn("Shared.ForestPromptComposerField {", cherry)
        self.assertIn('editorObjectName:"cherryDraftEditor"', cherry)
        self.assertIn("property alias editor: draftField.editor", cherry)
        self.assertIn('alternateTrailingControl:cherryComposerMic', cherry)
        self.assertIn('chatMode:root.surface==="CHAT"', cherry)
        self.assertIn("speechObjectName:\"cherrySpeechModeDial\"", cherry)
        self.assertIn("forestSpeechFace: true", shared_composer)
        dial = (ROOT / "components/SelectorDial.qml").read_text()
        self.assertIn("property bool boundedDetents: forestSpeechFace", dial)
        self.assertIn('property var options: forestSpeechFace ? ["TALK","NEUTRAL","MIC"] : []', dial)
        self.assertNotIn('objectName:"cherryComposerTalk"', cherry)
        self.assertIn("anchors.right: frame.trailingControl ? frame.trailingControl.left : parent.right", chassis)
        self.assertIn("PromptComposerField 1.0 PromptComposerField.qml", (ROOT / "components/qmldir").read_text())
        self.assertIn("PromptTextEditor 1.0 PromptTextEditor.qml",
                      (ROOT / "components/qmldir").read_text())
        self.assertIn("height: viewport.height", chassis)
        self.assertIn("height: sendGate.mechanicalDeck ? sendGate.deckTopHeight + sendGate.deckHeight + Math.max(40, Math.min(Math.max(40, root.frameHeight * 0.32), forestPromptInput.implicitHeight + 8)) : VisualLanguage.forestComposerHeight(forestPromptInput.implicitHeight)", view)
        cursor = (ROOT / "components/AnimatedTextCursor.qml").read_text()
        self.assertIn("property bool multiline: false", cursor)
        self.assertIn("cursor.multiline ? cursor.input.cursorRectangle.y : 3", cursor)
        self.assertIn("cursor.multiline ? cursor.input.cursorRectangle.height : cursor.input.height", cursor)
        self.assertIn("verticalAlignment: Text.AlignVCenter", chassis)
        self.assertIn("property int placeholderPixelSize: 11", chassis)
        self.assertIn("font.pixelSize: frame.placeholderPixelSize", chassis)
        self.assertIn("property color placeholderColor: Colors.magenta", chassis)
        self.assertIn("color: frame.placeholderColor", chassis)
        self.assertIn("enabled: root.menuOpen", inside)
        self.assertIn("In-memory draft only.", inside)
        self.assertIn("anchors.left: viewport.left", chassis)
        self.assertIn("frame.text.length === 0", chassis)
        self.assertIn("if (forestPromptInput)", view)
        self.assertIn("forestPromptInput.clear();", view)
        self.assertNotRegex(view, r"(?m)^\s*onAccepted\s*:")
        self.assertIn("trailingControl: mechanicalDeck ? null : chatMode ? modelButton : alternateTrailingControl", shared_composer)
        row = (ROOT / "components/PromptComposerRow.qml").read_text()
        self.assertIn("PromptComposerRow {", view)
        self.assertIn("anchors.fill: promptRow.fieldGuide", view)
        self.assertIn("anchors.fill: promptRow.primaryGuide", view)
        self.assertIn("anchors.right: parent.right", row)
        self.assertIn("anchors.rightMargin: row.primaryVisible && !row.mechanicalDeck ? row.primaryWidth + VisualLanguage.forestComposerActionGap : 0", row)
        self.assertIn("Math.max(54, Math.min(86, Math.round(width * 0.21)))", row)
        self.assertIn("Shared.PromptComposerRow {", cherry)
        self.assertIn("anchors.fill:composerRow.fieldGuide", cherry)
        self.assertIn("anchors.fill:composerRow.primaryGuide", cherry)
        self.assertIn("height: row.mechanicalDeck ? row.speechModeField.deckHeight : VisualLanguage.forestPrimaryActionHeight", row)
        self.assertIn("property bool showInstrumentChassis: true", dial)
        self.assertIn("property bool showChassisScrews: true", dial)
        self.assertIn("speechModeDial:draftField.speechDial", cherry)
        self.assertIn("speechModeDial: sendGate.speechDial", view)
        self.assertIn("property Item speechModeDial: null", row)
        self.assertIn("speechInteractive:speechDial.visible&&!audioActive", cherry)
        self.assertIn('primaryVisible:root.surface==="CHAT"', cherry)
        self.assertIn("anchors.right: dial.left", (ROOT / "components/ForestPromptComposerField.qml").read_text())
        self.assertIn("anchors.right: parent.right", view)
        self.assertIn("speechActivationEnabled: false", view)
        self.assertIn("enabledAction: root.fixtureOnly ? root.fixtureDemoActionAvailable", view)
        self.assertIn("root.localViewWanted && (root.localRequestState.canStop", view)
        self.assertIn("speechInteractive: root.menuOpen", view)
        self.assertNotIn("onSpeechActivated:", view)
        self.assertIn("recording: false", view)
        self.assertIn("allowSecondaryAction: false", view)
        self.assertIn('askLabel: root.fixtureOnly ? (root.fixtureDemoStreaming ? "STOP" : "TEST")', view)
        self.assertIn(': root.localRequestState.canStop ? "STOP" : "SEND"', view)
        self.assertIn('sendLabel: "SEND"', view)
        self.assertIn("VOICE LOCKED // TRUSTED FOREST AUDIO HOST NOT CONNECTED", view)
        self.assertIn("SEND LOCKED // TRUSTED FOREST CHAT HOST NOT CONNECTED", view)
        self.assertIn("SEND LOCKED // HOST NOT CONNECTED", view)
        self.assertIn("SEND LOCKED // B4 TRUSTED HOST NOT CONNECTED", view)
        # The sole mounted diagnostics control owns only the existing diagnostics state.
        self.assert_managed_diagnostics_only(view)
        self.assertEqual(view.count("onPrimaryRequested: root.requestComposerAction()"), 1)
        self.assertNotRegex(view.replace("onPrimaryRequested: root.requestComposerAction()", "", 1),
                            r"(?m)^\s*onPrimaryRequested\s*:")
        self.assertNotRegex(view, r"(?m)^\s*onSecondaryRequested\s*:")
        self.assertNotIn("HospitalSpeechInputService {", view)
        self.assertNotIn("HospitalLiveDictationService {", view)
        self.assertNotIn("onClicked: root.submit", view)
        self.assertIn("signal toggleRequested()", voice)
        self.assertIn("available: !processing", voice)
        self.assertIn("signal primaryRequested()", action)
        self.assertIn("signal secondaryRequested()", action)
        self.assertIn("available: enabledAction", action)
        for path in ("components/VoiceToTextButton.qml",
                     "components/AskSendButton.qml"):
            self.assertEqual(workflow.count(path), 2)

        # First three stages retain 930px width; only the fourth expands.
        for frame_width in (930, 930, 930, 1884):
            side = min(204, max(144, round(frame_width * 0.31)))
            rail_width = 184 if frame_width >= 800 else 148
            row = frame_width - side - rail_width - 12 - 4 - 46 - 7
            send = max(54, min(86, round(row * 0.21)))
            box = row - send - 6
            # Common 40px speech dial, 8px gap and 39px flower.
            left_inset = 6 if frame_width < 800 else 38
            local_draft = box - left_inset - 6 - 40 - 6 - 39
            self.assertGreaterEqual(local_draft, 100)

    def test_b0_inventory_ui_is_explicit_and_fail_closed(self):
        view = (ROOT / "widgets/ForestW.qml").read_text()
        adapter = (ROOT / "services/forest/ForestInventoryAdapter.qml").read_text()
        policy = (ROOT / "services/forest/ForestInventoryPolicy.js").read_text()
        self.assertIn("ForestInventoryAdapter {", view)
        self.assertIn("root.refreshLocalModelEvidence();", view)
        model_menu = (ROOT / "widgets/ForestModelMenu.qml").read_text()
        self.assertIn("id: scanAllButton", model_menu)
        self.assertIn("onScanRequested: {", view)
        self.assertIn("SEND LOCKED // B4 TRUSTED HOST NOT CONNECTED", view)
        self.assertIn("LOCAL DRAFT ONLY // SEND LOCKED", view)
        self.assertNotIn("B1 / B2 / B3 READY AS CONTRACTS", view)
        self.assertIn("running: false", adapter)
        self.assertIn('Quickshell.shellPath("scripts/forest/ollama_inventory.py")', adapter)
        self.assertIn('"list-models"', adapter)
        self.assertNotIn("ollama_chat_transport", adapter)
        self.assertNotIn("session_journal_v0", adapter)
        self.assertNotIn("Quickshell.execDetached", adapter)
        self.assertIn("generation_enabled !== false", policy)
        self.assertIn("model_count !== value.models.length", policy)
        self.assertIn("id: sessionPreview", view)
        self.assertIn("anchors.top: chatDivider.bottom", view)
        self.assertIn("anchors.bottom: promptRow.top", view)
        self.assertIn("clip: true", view)
        self.assertIn("id: sendGate", view)
        self.assertIn("id: promptRow", view)
        self.assertIn('visible: root.frameHeight >= 540', view)
        for status in ("READY", "SCANNING", "NOT SCANNED", "UNAVAILABLE"):
            self.assertIn("OLLAMA INVENTORY // " + status, view)
        self.assertNotIn("MODEL LIST READY // CHAT HOST NOT CONNECTED", view)
        self.assertNotIn("OLLAMA / HERMES ADAPTER NOT CONNECTED", view)
        self.assertIn('SEND LOCKED // HOST NOT CONNECTED', view)
        self.assertIn('Accessible.name: "Scan local Ollama models, read-only"', model_menu)
        picker = (ROOT / "components/ForestModelPickerButton.qml").read_text()
        self.assertIn("ForestModelPickerButton {", (ROOT / "components/ForestPromptComposerField.qml").read_text())
        self.assertIn('Accessible.name: "Open Forest model selector"', picker)
        self.assertNotIn("id: modelStrip", view)
        self.assertNotIn("id: nextModelButton", view)
        # Popups are bounded to the local chat panel even at the 340px stage.
        for height in (610, 790, 790, 1051):
            chat_height = height - 56 - 30
            prompt_top = chat_height - 13 - 40
            popup_height = max(120, min(360, prompt_top - 42))
            popup_top = prompt_top - 6 - popup_height
            self.assertGreaterEqual(popup_top, 35)
            self.assertGreaterEqual(popup_height, 120)

        self.assertIn("InventoryPolicy.beginScan()", adapter)
        self.assertIn("InventoryPolicy.captureStdoutScan(", adapter)
        self.assertIn("InventoryPolicy.captureStderrScan(", adapter)
        self.assertIn("InventoryPolicy.captureExitScan(", adapter)
        self.assertIn("models = scanState.accepted ? scanState.models : []", adapter)
        self.assertIn("if (!s.stdoutSeen || !s.stderrSeen || !s.exitSeen)", policy)
        self.assertIn("s.exitStatus !== 0", policy)
        self.assertNotIn("Qt.callLater(function() { inventory.complete(); })", adapter)
        self.assertTrue((ROOT / "scripts/forest/ollama_inventory.py").is_file())
        self.assertNotIn("Component.onCompleted", adapter)
        self.assertNotIn("running: true", adapter)

        node = r'''
const fs=require("fs"), vm=require("vm");
const ctx={}; vm.runInNewContext(fs.readFileSync(process.argv[1], "utf8"),ctx);
const base={schema_version:1,provider:"ollama",status:"REACHABLE",
 models:[{name:"qwen3:1.7b",size_bytes:1024}],model_count:1,
 capabilities:["list_models"],generation_enabled:false,tools_enabled:false,sessions_enabled:false};
const parse=o=>ctx.parseInventory(JSON.stringify(o));
if (!parse(base).valid || parse(base).models[0].name!=="qwen3:1.7b")process.exit(1);
for(const x of [
 {...base,generation_enabled:true},{...base,sessions_enabled:true},
 {...base,tools_enabled:true},{...base,model_count:2},
 {...base,capabilities:["list_models","generate"]},
 {...base,models:[{name:"bad name",size_bytes:1}]},
 {...base,provider:"cloud"},
 {...base,models:[{name:"a",size_bytes:1},{name:"a",size_bytes:2}],model_count:2}
])if(parse(x).valid)process.exit(2);
const unavailable={...base,status:"UNAVAILABLE",models:[],model_count:0,capabilities:[],reason:"OLLAMA_UNAVAILABLE"};
if(!parse(unavailable).valid || parse(unavailable).status!=="UNAVAILABLE")process.exit(3);
if(ctx.parseInventory("not-json").valid)process.exit(4);
'''
        result = subprocess.run(
            ["node", "-e", node, str(ROOT / "services/forest/ForestInventoryPolicy.js")],
            text=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=10)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

        # All 6 event orders must defer publication until the final event.
        event_orders = r"""
const fs = require("fs"), vm = require("vm");
const ctx = {}; vm.runInNewContext(fs.readFileSync(process.argv[1], "utf8"),ctx);
const output = JSON.stringify({
  schema_version: 1, provider: "ollama", status: "REACHABLE",
  models: [{name:"qwen3:1.7b",size_bytes:100}], model_count:1,
  capabilities:["list_models"], generation_enabled:false,
  tools_enabled:false, sessions_enabled:false
});
const unavailable = JSON.stringify({
  schema_version:1, provider:"ollama", status:"UNAVAILABLE",
  models:[],model_count:0,capabilities:[],generation_enabled:false,
  tools_enabled:false,sessions_enabled:false,reason:"OLLAMA_UNAVAILABLE"
});
const events = {
  o:s=>ctx.captureStdoutScan(s,output),
  e:s=>ctx.captureStderrScan(s,""),
  x:s=>ctx.captureExitScan(s,0,0)
};
const permutations = [
  "oex","oxe","eox","exo","xoe","xeo"
];
for(const order of permutations) {
  let s = ctx.beginScan();
  for(let i=0;i<3;i++) {
    s=events[order[i]](s);
    if(i<2 && (s.complete || s.accepted || s.models.length))process.exit(10);
  }
  if(!s.complete||!s.accepted||s.status!=="REACHABLE"||s.models.length!==1)
    process.exit(11);
  if(ctx.captureStdoutScan(s,output).models.length!==1)process.exit(12);
}
const failures=[
  ["stderr",["o","e","x"],(s,k)=> k==="e" ? ctx.captureStderrScan(s,"unexpected") : events[k](s)],
  ["nonzero",["o","e","x"],(s,k)=> k==="x" ? ctx.captureExitScan(s,2,0) : events[k](s)],
  ["crash",["o","e","x"],(s,k)=> k==="x" ? ctx.captureExitScan(s,0,1) : events[k](s)],
  ["badjson",["x","o","e"],(s,k)=> k==="o" ? ctx.captureStdoutScan(s,"not-json") : events[k](s)],
  ["dup",["o","o","e","x"],(s,k)=> events[k](s)]
];
for(const [label,seq,fn] of failures) {
  let s=ctx.beginScan();
  for(const k of seq) s=fn(s,k);
  if(!s.complete||s.accepted||s.models.length||s.status!=="UNAVAILABLE")
    process.exit(20);
}
let s=ctx.beginScan();
s=ctx.captureExitScan(s,2,0);
s=ctx.captureStderrScan(s,"");
s=ctx.captureStdoutScan(s,unavailable);
if(!s.complete||!s.accepted||s.status!=="UNAVAILABLE"
   ||s.reason!=="OLLAMA_UNAVAILABLE"||s.models.length)process.exit(30);
"""
        result = subprocess.run(
            ["node", "-e", event_orders,
             str(ROOT / "services/forest/ForestInventoryPolicy.js")],
            text=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=10)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_prompt_anchored_model_popup_and_truthful_statuses(self):
        host = (ROOT / "widgets/ForestW.qml").read_text()
        workspace = (ROOT / "widgets/ForestModelWorkspace.qml").read_text()
        view = host + "\n" + workspace
        picker = (ROOT / "components/ForestModelPickerButton.qml").read_text()
        self.assertIn('text: "❦︎๋࣭"', picker)
        self.assertIn('text: "⊹"', picker)
        self.assertIn('text: "⭑"', picker)
        self.assertNotIn('text: "๋࣭⭑"', picker)
        model_menu = (ROOT / "widgets/ForestModelMenu.qml").read_text()
        self.assertIn("clip: false", model_menu)
        self.assertIn("boundsBehavior: Flickable.StopAtBounds", view)
        self.assertIn("id: modelPickerArt", picker)
        self.assertIn("id: pickerFlower", picker)
        self.assertIn("id: pickerLeftStar", picker)
        self.assertIn("id: pickerRightStars", picker)
        self.assertIn("modelPickerOpen: root.modelPopupOpen", view)
        self.assertIn("modelPickerOpen: root.modelPopupOpen", view)
        self.assertIn("acceptedButtons: Qt.LeftButton", picker)
        self.assertIn("normalForegroundColor: Colors.green", picker)
        self.assertIn("hoverForegroundColor: Colors.green", picker)
        self.assertIn("pressedForegroundColor: Colors.green", picker)
        self.assertIn("openForegroundColor: Colors.magenta", picker)
        self.assertIn("normalDockGlowColor: Colors.green", picker)
        self.assertIn("hoverDockGlowColor: Colors.green", picker)
        self.assertIn("pressedDockGlowColor: Colors.green", picker)
        self.assertIn("openGlowColor: Colors.magenta", picker)
        self.assertIn("normalContentGlowColor: Colors.green", picker)
        self.assertIn("hoverContentGlowColor: Colors.green", picker)
        self.assertIn("pressedContentGlowColor: Colors.green", picker)
        self.assertIn("contentGlowSource: pickerFlower", picker)
        self.assertIn("trackArtworkGlowLocally: true", picker)
        self.assertIn("border.color: dockGlowColor", picker)
        self.assertIn("modelPickerButton.open ? Colors.magenta : Colors.white", picker)
        self.assertEqual(picker.count("color: modelPickerButton.pickerStarColor"), 2)
        self.assertIn("color: modelPickerButton.foregroundColor", picker)
        self.assertNotIn("safeSource: pickerFlower", picker)
        dock = (ROOT / "components/DockButton.qml").read_text()
        self.assertIn("readonly property bool hovered:", dock)
        self.assertIn("readonly property color dockGlowColor: open", dock)
        self.assertIn("readonly property color foregroundColor: open", dock)
        self.assertIn("readonly property real contentGlowOpacity: open", dock)
        self.assertIn("color: open ? openFillColor : closedFillColor", dock)
        self.assertIn("textFormat: Text.PlainText", view)
        self.assertIn("modelPickerOpen: root.modelPopupOpen", view)
        self.assertIn("anchors.right: dial.left", (ROOT / "components/ForestPromptComposerField.qml").read_text())
        self.assertIn("onModelPickerRequested: root.modelPopupOpen = !root.modelPopupOpen", view)
        self.assertIn("ForestModelPickerButton {", (ROOT / "components/ForestPromptComposerField.qml").read_text())
        cherry = (ROOT / "widgets/forest/ui2/CherryCompactSurface.qml").read_text()
        self.assertIn("Shared.ForestPromptComposerField {", cherry)
        self.assertIn('onModelPickerRequested:root.setModelPopup(!modelPickerOpen)', cherry)
        self.assertIn('objectName:"cherryModelPopupHost"', cherry)
        self.assertIn('modelMenuVisible:root.preferenceScope==="MODELS"', cherry)
        self.assertIn("onModelPopupOpenChanged:", view)
        self.assertIn("if (modelPopupOpen)", view)
        # Explicit operator popup scanning remains gated off in visual-only fixtures.
        self.assertIn("if (!fixtureOnly && !localInventory.scanning && !modelResidency.scanning)", view)
        self.assertIn("root.refreshLocalModelEvidence();", view)
        self.assertNotIn("onMenuOpenChanged: localInventory.scanModels()", view)
        self.assertIn("id: closeModelPopupButton", model_menu)
        self.assertIn("CrossCloseButton {\n            id: closeModelPopupButton", model_menu)
        self.assertIn("width: 24", model_menu)
        self.assertIn("onCloseRequested: root.modelPopupOpen = false", view)
        # The popup uses the same ordinary red close control as other
        # Post-Apollo menus, at a reduced size.
        close = (ROOT / "components/CloseButton.qml").read_text()
        self.assertIn('label: "×"', close)
        self.assertIn("accentColor: Colors.red", close)
        self.assertIn("hoverFillColor: Colors.yellow", close)
        self.assertIn("idleContentGlowColor: Colors.red", close)
        self.assertIn("height: width * 16 / 17", close)
        self.assertIn("anchors.bottom: promptRow.top", view)
        self.assertIn("anchors.right: promptRow.right", view)
        self.assertIn("width: Math.min(390, chatPane.width - 24)", view)
        self.assertIn("id: dismissModelPopup", view)
        self.assertIn("id: modelPopup", view)
        self.assertIn("id: modelList", view)
        self.assertIn("clip: true", view)
        self.assertIn("boundsBehavior: Flickable.StopAtBounds", view)
        self.assertIn('property string heading: "FOREST // MODELS"', model_menu)
        self.assertIn("ForestModelWorkspace {", host)
        self.assertIn("ForestModelMenu {", workspace)
        self.assertIn("owner: root", host)
        self.assertIn("property bool autoPreviewOpen: false", workspace)
        self.assertIn("property bool benchmarkReportsOpen: false", workspace)
        self.assertIn("ForestAutoPolicyPreview {", workspace)
        self.assertIn("ForestBenchmarkReportView {", workspace)
        self.assertNotIn("ForestAutoPolicyPreview {", host)
        self.assertNotIn("ForestBenchmarkReportView {", host)
        self.assertIn("anchors.top: modelEquipmentPanel.bottom", workspace)
        self.assertIn("anchors.top: selectedModelProfilePanel.bottom", workspace)
        self.assertIn("anchors.bottom: popupFoot.top", workspace)
        self.assertIn("DiagnosticsDockButton {", view)
        self.assertIn("managedHeaderExtras: forestHeaderExtras", view)
        self.assertIn("onToggleRequested: root.diagnosticsOpen = !root.diagnosticsOpen", view)
        self.assertIn("visible: root.diagnosticsOpen", view)
        self.assertNotIn("hardwareViewOpen", view)
        inventory_card = (ROOT / "components/ForestModelInventoryCard.qml").read_text()
        self.assertIn('text: "FOUND"', inventory_card)
        self.assertIn(': "LIVE ?"', inventory_card)
        self.assertIn('text: "ACCESS ?"', inventory_card)
        self.assertIn("SCAN = OLLAMA INVENTORY + P0 RESIDENCY // ACCESS UNVERIFIED", view)
        self.assertIn("onScanRequested: name => modelPopup.owner.scanModel(name)", workspace)
        self.assertIn("modelPopup.owner.equipLocalModel(slot, name);", workspace)
        self.assertIn('modelEntry.equipRequested("small", modelEntry.modelName, context)', inventory_card)
        self.assertIn('modelEntry.equipRequested("big", modelEntry.modelName, context)', inventory_card)
        self.assertIn("delegate: ForestModelInventoryCard {", view)
        settings = (ROOT / "widgets/forest/ui2/CherrySettingsPanel.qml").read_text()
        self.assertIn("ForestWidgets.ForestModelWorkspace {", settings)
        self.assertIn("scanEnabled:root.modelScanAvailable", settings)
        self.assertIn("root.request(capturedPreference,capturedAction,null)", settings)
        self.assertIn("delegate: ForestModelInventoryCard {", workspace)
        self.assertIn("commitPreferenceContext:(c,a,v)=>root.request(c,a,v)", settings)
        self.assertIn('property string observedState: "UNKNOWN"', inventory_card)
        self.assertIn("property bool scanOffered: false", inventory_card)
        self.assertIn("property var selectedTreeEquipment:", view)
        self.assertIn("ModelFormPolicy.equip(selectedTreeEquipment, selectedTreeIndex", view)
        self.assertIn("selectedTreeEquipment = next;", view)
        self.assertNotIn("selectedTreeModels", view)
        self.assertIn("onSelectedTreeIndexChanged: modelPopupOpen = false", view)
        self.assertIn("if (root.modelPopupOpen)", view)
        self.assertIn("modelPopup.owner.lastModelScanResult", workspace)
        # No live/readiness/permission claims are set from B0 model names.
        self.assertNotIn('text: "ACCEPTED"', view)
        self.assertNotIn('text: "LIVE"', view[view.index("id: modelPopup"):])
        self.assertNotIn("modelPickerButton: true", view)
        self.assertNotIn("ollama_chat_transport", view)
        self.assertNotIn("host_admission_b4a", view)

    def test_live_status_is_between_resize_and_close(self):
        text = (ROOT / "widgets/ForestW.qml").read_text()
        chrome = (ROOT / "components/WidgetChrome.qml").read_text()
        self.assertIn("managedStatusHeaderOrder: true", text)
        self.assertIn("managedHeaderStatus: forestResidencyStatus", text)
        self.assertIn("managedHeaderStatusWidth: 60", text)
        first = chrome.index("id: statusCubeHost")
        reload = chrome.index("id: reload", first)
        middle = chrome.index("id: statusSlot", reload)
        last = chrome.index("id: close", middle)
        self.assertTrue(first < reload < middle < last)
        self.assertIn("parent: root.contextualControlsHost || (root.statusHeaderOrder ? statusCubeHost", chrome)
        self.assertIn("id: liveIndicator", text)
        self.assertIn('root.selectedModelLoadState === "LOADED" ? "LOAD"', text)
        card = (ROOT / "components/ForestModelInventoryCard.qml").read_text()
        workspace = (ROOT / "widgets/ForestModelWorkspace.qml").read_text()
        self.assertIn("delegate: ForestModelInventoryCard {", workspace)
        found = card.split('text: "FOUND"', 1)[0].rsplit("Rectangle {", 1)[-1]
        self.assertIn("border.color: Colors.green", found)
        self.assertIn("border.color: observedColor", card)
        # Header reflects only last explicit P0 model residency observation.
        self.assertIn("last Ollama residency scan, not active inference", text)
        self.assertIn('readonly property bool chatHostTrusted: false', text)
        self.assertIn('"CHAT HOST OFFLINE"', text)
        self.assertIn('"CHAT COVERAGE UNKNOWN"', text)
        self.assertIn('"LOCAL DRAFT ONLY // SEND LOCKED"', text)
        self.assertNotIn('"NO ACTIVE SESSION"', text)
        self.assertNotIn("OLLAMA / HERMES ADAPTER NOT CONNECTED", text)

    def test_chassis_has_common_top_edge(self):
        text = (ROOT / "widgets/ForestChassisPolicy.js").read_text()
        view = (ROOT / "widgets/ForestW.qml").read_text()
        self.assertIn("function topMargin(", text)
        self.assertIn("    return 0;", text)
        self.assertNotIn("topAllowance = height >= 300 ? 80", text)
        self.assertIn("readonly property int frameTopInset: 9", view)
        self.assertIn("anchors.topMargin: root.frameTopInset", view)

    def test_green_outer_frame_and_git_fullscreen_cap(self):
        view = (ROOT / "widgets/ForestW.qml").read_text()
        shell = (ROOT / "shell.qml").read_text()
        policy = (ROOT / "widgets/ForestChassisPolicy.js").read_text()
        self.assertIn("borderColor: Colors.green", view)
        self.assertIn("glowColor: Colors.green", view)
        self.assertIn("gitFullscreenReference: gitHost.window", shell)
        self.assertIn("gitFullscreenReference.visualBottomY", view)
        self.assertIn("gitFullscreenReference.glowGutter", view)
        self.assertIn("gitFullscreenWidthCap, gitFullscreenHeightCap", view)
        self.assertIn("{ width: 930, height: 610 }", policy)
        self.assertIn("{ width: 930, height: 790 }", policy)
        self.assertIn("{ width: 930, height: 99999 }", policy)
        self.assertIn("{ width: 99999, height: 99999 }", policy)
        self.assertIn("visible: root.frameHeight >= 540", view)
        self.assertIn('placeholder: root.fixtureOnly ? "DRAFT NOT SENT // SAMPLE THEN TEST"', view)
        self.assertIn(": root.frameHeight < 540", view)
        self.assertIn("gitWidth", policy)
        self.assertIn("gitHeight", policy)

    def test_public_preview_is_local_opt_in_and_bounded(self):
        view = (ROOT / "widgets/ForestW.qml").read_text()
        fixture = (ROOT / "widgets/forest/ui2/PublicConversationFixture.qml").read_text()
        gate = (ROOT / "widgets/forest/ui2/PublicPreviewGate.qml").read_text()
        toggle = view.split("id: publicPreviewButton", 1)[1].split("id: chatDivider", 1)[0]
        pane = view.split("id: sessionPreview", 1)[1].split("id: reasoningRailHost", 1)[0]
        for contract in (
            "anchors.top: chatDivider.bottom",
            "anchors.topMargin: 12",
            "anchors.bottom: promptRow.top",
            "anchors.bottomMargin: Math.max(8,promptRow.speechModeTopClearance)",
            "anchors.left: parent.left",
            "anchors.right: reasoningRailHost.left",
            "anchors.rightMargin: 8",
            "clip: true",
            "menuOpen: root.menuOpen && root.visible",
            'treeKey: root.activeTree ? root.activeTree.sessionKey : ""',
            "chatHostTrusted: root.chatHostTrusted",
            "Array.isArray(root.activeChatSessions)",
            "? root.activeChatSessions.length : -1",
            "viewportUsable: sessionPreview.width >= 300",
            "&& sessionPreview.height >= 160",
            "anchors.fill: parent",
            "active: publicPreviewGate.active",
            "visible: active && status === Loader.Ready",
            "enabled: visible",
            "sourceComponent: root.localViewWanted ? localConversationComponent : publicPreviewComponent",
            "if (status === Loader.Error)",
            "publicPreviewGate.dismissPreview()",
            "PublicPreview.PublicConversationFixture {",
            "developmentDemoMode: root.fixtureOnly",
            "visible: !publicPreviewLoader.visible",
            '"CHAT HOST OFFLINE"',
            '"CHAT COVERAGE UNKNOWN"',
            '"LOCAL DRAFT ONLY // SEND LOCKED"',
        ):
            self.assertIn(contract, pane)
        self.assertNotIn('"NO ACTIVE SESSION"', pane)
        self.assertIn("available: publicPreviewGate.eligible", toggle)
        self.assertIn("interactive: publicPreviewGate.eligible", toggle)
        self.assertIn("onLeftClicked: publicPreviewGate.togglePreview()", toggle)
        self.assertEqual(view.count("publicPreviewGate.togglePreview()"), 1)
        self.assertIn('property bool _requested: false', gate)
        self.assertIn('treeKey === "CHERRY"', gate)
        self.assertIn("!chatHostTrusted && activeSessionCount === 0 && viewportUsable", gate)
        self.assertIn("onEligibleChanged: if (!eligible) dismissPreview()", gate)
        self.assertIn("showHeader: false", fixture)
        self.assertIn("showComposer: false", fixture)
        self.assertIn("sendEnabled: false", fixture)
        self.assertIn("readonly property bool chatHostTrusted: false", view)
        self.assertIn("readonly property bool voiceHostTrusted: false", view)
        self.assertIn("readonly property var activeChatSessions: []", view)
        self.assertNotIn("PublicRuntimeStatus", pane)
        self.assertNotIn("onSendRequested:", pane)

    def test_fixture_composer_only_calls_current_public_demo(self):
        view = (ROOT / "widgets/ForestW.qml").read_text()
        handler = view.split("function requestFixtureDemoAction() {", 1)[1].split("onFixtureOnlyChanged:", 1)[0]
        for contract in ("const view = fixtureDemoView;",
                         "if (!fixtureOnly || !view || !fixtureDemoActionAvailable)",
                         'if (view.demoState === "STREAMING")',
                         "return view.stopDemo();", "return view.beginDemo();"):
            self.assertIn(contract, handler)
        self.assertNotIn("forestPromptInput", handler)
        self.assertNotIn("Process", handler)
        self.assertIn("publicPreviewGate.active && publicPreviewLoader.status === Loader.Ready", view)
        self.assertIn("onPrimaryRequested: root.requestComposerAction()", view)
        self.assertIn("developmentDemoMode: root.fixtureOnly", view)
        self.assertIn("readonly property bool chatHostTrusted: false", view)
        self.assertIn("readonly property bool voiceHostTrusted: false", view)

    def test_real_local_mount_held_by_default(self):
        view = (ROOT / "widgets/ForestW.qml").read_text()
        shell = (ROOT / "shell.qml").read_text()
        for contract in ("property var localRequestHost: null", "LocalRequest.createLocalRequestOwner()",
                         "LocalPresentation.createPresentation(item.localConversationFeed)",
                         "localRequestOwner.submit(selectedLocalModel, exactDraft, localViewEpoch)",
                         "localRequestOwner.stop()", "localRequestOwner.receive(epoch, correlation, snapshot)",
                         "if (accepted && forestPromptInput.text === exactDraft)",
                         "root.localViewWanted ? localConversationComponent : publicPreviewComponent",
                         "readonly property bool localTransportReady:",
                         "else if (localTransportReady && localRequestState.canSubmit",
                         'feedObjectName: "forestRealLocalFeed"', "ForestConversationPanel {",
                         "retireLocalRequestView()"):
            self.assertIn(contract, view)
        panel = (ROOT / "components/ForestConversationPanel.qml").read_text()
        client = (ROOT / "widgets/forest/ui2/SharedConversationClient.qml").read_text()
        for contract in ("ConversationFeed {", "showComposer: false",
                         "streamingTailEnabled: true", "sendEnabled: false",
                         "richMessageActions: false", "messageTextFormat: Text.PlainText",
                         "anchors.top: localStatus.bottom"):
            self.assertIn(contract, panel)
        self.assertIn("Shared.ForestConversationPanel {", client)
        self.assertIn("property alias feed: panel.feed", client)
        self.assertIn("statusVisible: !!root.rendered", client)
        self.assertNotIn("ownerClient", panel)
        self.assertNotIn("Process {", panel)
        self.assertNotIn("localRequestHost:", shell)
        self.assertNotIn("Process {", view)
        self.assertEqual(view.count("id: publicPreviewLoader"), 1)
        self.assertIn("readonly property bool chatHostTrusted: false", view)

    def test_geometry_script(self):
        script = ROOT / "tests/forest/forest_geometry_test.cjs"
        result = subprocess.run(["node", str(script)], text=True,
                                stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                timeout=10, check=False)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()
