"""Read-only source contracts for the first bottom-left Trash launcher.

These tests never invoke Quickshell, GIO or filesystem deletion. Real visual
geometry, glyph rendering, focus and compositor behavior require operator review.
"""
from pathlib import Path
import re
import unittest


ROOT = Path(__file__).resolve().parents[2]
POWER = (ROOT / "modules" / "Power.qml").read_text(encoding="utf-8")
TRASH = (ROOT / "modules" / "Trash.qml").read_text(encoding="utf-8")
BURN_SEQUENCE = (ROOT / "components" / "EnergyProgressBurnSequence.qml").read_text(encoding="utf-8")
SHELL = (ROOT / "shell.qml").read_text(encoding="utf-8")
DOCK = (ROOT / "components" / "DockButton.qml").read_text(encoding="utf-8")
CLOSE = (ROOT / "components" / "CloseButton.qml").read_text(encoding="utf-8")


def number(source, name):
    match = re.search(r"\b" + re.escape(name) + r"\s*:\s*(\d+)", source)
    if match is None:
        raise AssertionError(f"Missing numeric QML property {name}")
    return int(match.group(1))


def default_margin(source, name):
    """The explicit fallback is the original edge geometry; custom
    menu placement is independent from its externally hosted dock."""
    expression = re.search(r"(?m)^\s*" + re.escape(name) + r"\s*:\s*(.+)$", source)
    if expression is None:
        raise AssertionError(f"Missing QML margin {name}")
    expression = expression.group(1).strip()
    if expression.isdigit():
        return int(expression)
    match = re.fullmatch(r"placement\.custom\?[^\n]+:(\d+)", expression)
    if match is None:
        raise AssertionError(f"Missing explicit default QML margin {name}: {expression}")
    return int(match.group(1))


def section(source, before, after):
    return source.split(before, 1)[1].split(after, 1)[0]


class TrashBottomLeftLauncherTests(unittest.TestCase):
    def test_shell_mounts_one_bottom_left_trash_and_preserves_power(self):
        self.assertEqual(SHELL.count("    Trash {"), 1)
        self.assertEqual(SHELL.count("    Power {"), 1)
        self.assertLess(SHELL.index("    Trash {"), SHELL.index("    Power {"))
        self.assertIn("id: trashWindow", SHELL)
        self.assertIn("cameraCleanupQueueCount: cameraWindow.batchPaths.length", SHELL)
        self.assertIn("cameraCleanupBusy: cameraWindow.busy", SHELL)
        self.assertIn("cameraCleanupController: cameraWindow", SHELL)
        self.assertNotIn("onCleanupRequested: function(technique)", SHELL)
        # The tray and the existing Trash/Power launchers share one panel.
        self.assertEqual(SHELL.count("dockHost: bottomCenterTrayWindow.contentItem"), 3)
        self.assertIn("id: bottomCenteredTray", SHELL)
        self.assertEqual(SHELL.count("        Tray {"), 1)
        self.assertIn("id: leftModules", SHELL)

    def test_mirror_power_real_geometry_not_window_size_guess(self):
        trash_anchor = section(TRASH, "    anchors {", "    margins {")
        power_anchor = section(POWER, "    anchors {", "    margins {")
        self.assertIn("bottom: true", trash_anchor)
        self.assertIn("left: true", trash_anchor)
        self.assertIn("right: false", trash_anchor)
        self.assertIn("bottom: true", power_anchor)
        self.assertIn("right: true", power_anchor)

        trash_margins = section(TRASH, "    margins {", "    implicitWidth:")
        power_margins = section(POWER, "    margins {", "    implicitWidth:")
        trash_button = section(TRASH, "        DockButton {", "            onLeftClicked:")
        power_button = section(POWER, "        DockButton {", "            onHoverEntered:")
        # The panel's geometry changes with its size mode, but the
        # Power-mirrored dock button never changes width, height or gaps.
        self.assertIn("implicitWidth: frameWidth + 30", TRASH)
        self.assertIn("implicitHeight: frameHeight + 90", TRASH)
        self.assertIn("width: trashLauncher.implicitWidth", TRASH)
        self.assertIn("height: trashLauncher.implicitHeight", TRASH)
        for key in ("width", "height"):
            self.assertEqual(number(trash_button, key), number(power_button, key))
        self.assertEqual(number(trash_button, "width"), 50)
        self.assertEqual(number(trash_button, "height"), 50)
        self.assertIn("y: trashArea.height - 60", trash_button)
        self.assertIn("height: trashLauncher.frameHeight", TRASH)
        left_gap = default_margin(trash_margins, "left") + number(trash_button, "x")
        right_gap = (default_margin(power_margins, "right")
                     + number(POWER, "implicitWidth")
                     - number(power_button, "x")
                     - number(power_button, "width"))
        self.assertEqual(left_gap, right_gap)
        self.assertEqual(left_gap, 25)

        # Bottom position follows the larger panel height; never shift dock.
        trash_bottom = default_margin(trash_margins, "bottom") + 60 - 50
        power_bottom = (default_margin(power_margins, "bottom")
                        + number(POWER, "implicitHeight")
                        - number(power_button, "y")
                        - number(power_button, "height"))
        self.assertEqual(trash_bottom, power_bottom)
        self.assertEqual(trash_bottom, 20)
        # In the real shared panel, the two launchers retain their edges
        # independently of the movable menu's saved placement.
        self.assertIn("parent: trashLauncher.dockHost ?? trashLauncher.contentItem", TRASH)
        self.assertIn("anchors.leftMargin: trashLauncher.dockHost ? 10 : 0", TRASH)
        self.assertIn("parent: powerWindow.dockHost ?? powerWindow.contentItem", POWER)
        self.assertIn("anchors.rightMargin: powerWindow.dockHost ? 10 : 0", POWER)
        host=section(SHELL,"id: bottomCenterTrayWindow","// Match the existing bottom utility")
        self.assertEqual(number(host,"bottom"), 10)
        self.assertEqual(10 + number(trash_button,"x"), left_gap)
        self.assertEqual(10 + number(POWER,"implicitWidth") - number(power_button,"x") - number(power_button,"width"), right_gap)
        self.assertEqual(number(host,"bottom") + 60 - number(trash_button,"height"), trash_bottom)
        self.assertIn("id:placement", TRASH)
        self.assertIn("id:placement", POWER)

    def test_top_row_glow_strengths_and_independent_color_planes(self):
        self.assertIn("DockButton {", TRASH)
        self.assertIn("readonly property bool hovered:", DOCK)
        self.assertIn("readonly property bool pressed:", DOCK)
        self.assertIn("readonly property bool energized:", DOCK)
        self.assertIn("open: trashLauncher.menuOpen", TRASH)

        # The white glyph stays white while closed/hovered/pressed, then
        # follows the canonical yellow/magenta selected state.
        for field in (
            "normalForegroundColor", "hoverForegroundColor",
            "pressedForegroundColor"
        ):
            self.assertIn(field + ": Colors.white", TRASH)
        self.assertIn("openForegroundColor: Colors.magenta", TRASH)
        self.assertIn("openFillColor: Colors.yellow", TRASH)

        # The sampled glyph glow is a distinct Omnitrix-green layer.
        # The chassis is ordinary green; open overrides both to magenta.
        for field in (
            "normalContentGlowColor", "hoverContentGlowColor",
            "pressedContentGlowColor"
        ):
            self.assertIn(field + ": Colors.omnitrix", TRASH)
        for field in (
            "normalDockGlowColor", "hoverDockGlowColor",
            "pressedDockGlowColor"
        ):
            self.assertIn(field + ": Colors.green", TRASH)
        self.assertIn("openGlowColor: Colors.magenta", TRASH)
        self.assertIn('text: "♻︎"', TRASH)
        self.assertIn("contentGlowSource: trashGlyph", TRASH)
        self.assertIn("color: trashButton.foregroundColor", TRASH)

        # Inherit every numerical glow setting from the same DockButton
        # component used by the top-row AppLauncher/Camera modules.
        trash_button = section(TRASH, "        DockButton {", "            onLeftClicked:")
        for field in (
            "contentGlowIdleOpacity", "contentGlowHoverOpacity",
            "contentGlowPressedOpacity", "contentGlowOpenOpacity",
            "contentGlowIdleRadius", "contentGlowActiveRadius",
            "contentGlowHoverRadius", "contentGlowPressedRadius",
            "contentGlowOpenRadius", "contentGlowIdleSamples",
            "contentGlowActiveSamples", "contentGlowHoverSamples",
            "contentGlowPressedSamples", "contentGlowOpenSamples",
            "softGlowSpread", "softGlowIdleOpacity",
            "softGlowHoverOpacity", "softGlowPressedOpacity",
            "softGlowOpenOpacity", "wideGlowSpread",
            "wideGlowIdleOpacity", "wideGlowHoverOpacity",
            "wideGlowPressedOpacity", "wideGlowOpenOpacity"
        ):
            self.assertRegex(DOCK, r"\b" + field + r"\s*:")
            self.assertNotRegex(trash_button, r"\b" + field + r"\s*:")

    def test_four_size_steps_and_appcontrol_family_glow(self):
        self.assertIn('property int sizeTick: 0', TRASH)
        self.assertIn('readonly property var chassisSizes: ["compact", "medium", "large", "full"]', TRASH)
        self.assertIn("function requestSizeTick(tick)", TRASH)
        self.assertIn("[420, 620, 900, widthBudget]", TRASH)
        self.assertIn("[450, 570, 730, heightBudget]", TRASH)
        self.assertIn('[0, 33, 67, 100][index]', TRASH)
        self.assertIn('sizeTick === 100 ? "full" : sizeTick >= 67 ? "large"', TRASH)
        self.assertIn("usableWidth - 55", TRASH)
        # Full/opening-height window must clear the 70px top widget bar,
        # 10px visual gap and bottom-anchored frame offset (85px).
        self.assertIn("fullHeightReserve: 70 + 10 + 85", TRASH)
        self.assertIn("usableHeight - fullHeightReserve", TRASH)
        self.assertNotIn("usableHeight - 120", TRASH)
        # One Tesseract replaced the down/up pair; each direction keeps its limit.
        chrome = (ROOT / "components/WidgetChrome.qml").read_text()
        self.assertIn("managed: true", TRASH)
        self.assertNotIn("ResizeCubeButton {", TRASH)
        # Shared chrome now gives a physically hosted tray its own
        # controls. Trash has no such opt-in, so the standard cube must
        # still dispatch resize steps through the exact guarded route.
        frame = (ROOT / "components/WindowPanelFrame.qml").read_text()
        self.assertIn("property Item managedContextControlsHost: null", frame)
        self.assertIn("contextualControlsHost: panelFrame.managedContextControlsHost", frame)
        self.assertNotRegex(TRASH, r"\bmanagedContextControlsHost\s*:")
        self.assertIn("readonly property bool useLocalTrayTools: contextualControlsHost?.localPopupActions === true", chrome)
        self.assertIn("onResizeStepRequested: delta => { if (!root.useLocalTrayTools) root.stepSize(delta); }", chrome)
        self.assertIn("return requestResizeProgress(nextResizeStop(delta, tesseractResizeProgress, tesseractResizeStops));", chrome)
        self.assertIn("sizeOptions: trashLauncher.chassisSizes.map", TRASH)
        self.assertIn("onManagedSizeRequested: level => trashLauncher.requestChassisSize(level)", TRASH)
        self.assertIn("onManagedResizeProgressRequested: tick => trashLauncher.requestSizeTick(tick)", TRASH)
        self.assertIn("WindowPanelFrame {", TRASH)
        self.assertIn("readonly property bool burnWarning:", TRASH)
        self.assertIn('confirmMode !== "" || pendingAction === "burn"', TRASH)
        self.assertIn('|| pendingAction === "burn-all"', TRASH)
        self.assertIn("borderColor: trashLauncher.burnWarning ? Colors.orange : Colors.green", TRASH)
        self.assertIn("glowColor: trashLauncher.burnWarning ? Colors.red : Colors.green", TRASH)
        self.assertIn("glowVisible: trashLauncher.menuOpen", TRASH)

    def test_square_frame_and_live_indicator_by_size_arrows(self):
        frame = section(TRASH, "    WindowPanelFrame {", "        Keys.onPressed:")
        self.assertIn("radius: 0", frame)
        self.assertIn('id: trashLiveIndicator', TRASH)
        self.assertIn('text: "● " + trashLauncher.liveLabel', TRASH)
        self.assertIn('readonly property string liveLabel:', TRASH)
        self.assertIn('readonly property color liveColor:', TRASH)
        self.assertIn('liveLabel === "LIVE" ? Colors.omnitrix', TRASH)
        self.assertIn('liveLabel === "STALE" ? Colors.red', TRASH)
        self.assertIn("managedHeaderExtras: Component {", TRASH)
        self.assertIn("managedBodyItem: trashBody", TRASH)
        self.assertIn("parent: trashMenu.managedBodyHost", TRASH)
        self.assertIn("border.color: trashLauncher.liveColor", TRASH)

    def test_auto_refresh_on_open_and_bounded_safe_live_poll(self):
        toggle = section(TRASH, "    function toggle() {", "    function run(")
        self.assertIn("if (menuOpen)", toggle)
        self.assertIn("refresh(true);", toggle)
        self.assertIn("function refresh(clearReceipt, passive)", TRASH)
        self.assertIn('passive === true ? "index-live" : "index"', TRASH)
        timer = section(TRASH, "    Timer {", "    Process {")
        self.assertIn("interval: 15000", timer)
        self.assertIn("repeat: true", timer)
        self.assertIn("triggeredOnStart: false", timer)
        self.assertIn("running: trashLauncher.menuOpen", timer)
        self.assertIn("!trashLauncher.busy", timer)
        self.assertIn('trashLauncher.confirmMode === ""', timer)
        # A focused search field must NOT block live updates indefinitely.
        self.assertNotIn("trashSearch.activeFocus", timer)
        self.assertIn("trashLauncher.refresh(false, true)", timer)
        self.assertNotIn('run("burn"', timer)
        self.assertNotIn('run("burn-all"', timer)
        self.assertIn('action === "index" || action === "index-live"', TRASH)
        self.assertIn("const changed = !indexReady || nextRevision !== revision;", TRASH)
        self.assertIn('if (action === "index" || changed)', TRASH)
        self.assertIn("items = Array.isArray(payload.items) ? payload.items : [];", TRASH)
        self.assertIn("indexReady = true;", TRASH)
        self.assertIn('lastError ? "STALE"', TRASH)

    def test_gio_trash_change_events_trigger_read_only_debounced_refresh(self):
        monitor = section(TRASH, "        id: trashChangeMonitor",
                          "    Process {\n        id: trashProcess")
        self.assertIn('command: ["gio", "monitor", "--dir=trash:///"]', monitor)
        self.assertIn("running: trashLauncher.menuOpen", monitor)
        self.assertIn("stdout: SplitParser {", monitor)
        self.assertIn("trashEventDebounce.restart()", monitor)
        debounce = section(TRASH, "        id: trashEventDebounce",
                           "    Process {\n        id: trashChangeMonitor")
        self.assertIn("interval: 450", debounce)
        self.assertIn("repeat: false", debounce)
        self.assertIn('trashLauncher.confirmMode === ""', debounce)
        self.assertIn("!trashLauncher.busy", debounce)
        self.assertIn("trashLauncher.refresh(false, true)", debounce)
        self.assertNotIn('trashLauncher.run("burn"', debounce)
        self.assertNotIn('trashLauncher.run("burn-all"', debounce)
        # Polling still runs if the optional event watcher is unavailable.
        timer = section(TRASH, "        id: trashLiveTimer",
                        "    Timer {\n        id: trashEventDebounce")
        self.assertIn("interval: 15000", timer)
        self.assertIn("running: trashLauncher.menuOpen", timer)
        self.assertNotIn("trashSearch.activeFocus", timer)

    def test_lifecycle_scaffold_shows_boundaries_without_granting_record_deletion(self):
        self.assertIn('property string activeMode: "trash"', TRASH)
        self.assertIn('readonly property var lifecycleModes: ["cleanup", "archive", "trash", "burn"]', TRASH)
        self.assertIn('function setMode(nextMode)', TRASH)
        self.assertIn('lifecycleModes.indexOf(requested) < 0', TRASH)
        self.assertIn('id: trashLifecycleModes', TRASH)
        for label in ("CLEANUP", "ARCHIVE", "TRASH", "BURN"):
            self.assertIn('"' + label + '"', TRASH)
        self.assertIn('onLeftClicked: trashLauncher.setMode(', TRASH)
        self.assertIn('id: lifecyclePreparation', TRASH)
        self.assertIn('visible: trashLauncher.activeMode !== "trash"', TRASH)
        self.assertIn("CameraCleanupView {", TRASH)
        self.assertIn('import "../widgets"', TRASH)
        self.assertIn("id: archiveRecordsView", TRASH)
        self.assertIn("id: archiveEntriesList", TRASH)
        self.assertIn("id: archiveFilterRow", TRASH)
        self.assertIn("Weather, Hospital or Finance records", TRASH)
        self.assertIn('onLeftClicked: trashLauncher.setMode("trash")', TRASH)
        self.assertIn('visible: trashLauncher.activeMode === "trash"', TRASH)
        self.assertIn('activeMode === "trash"', TRASH)
        # New tabs are navigation, not authorization to alter Hospital,
        # Finance, or arbitrary path records.
        self.assertNotIn("hospital-room-report-delete", TRASH)
        self.assertNotIn("remove-worktree", TRASH)
        self.assertNotIn("finance-write-transaction", TRASH)

    def test_universal_resource_hub_filter_is_read_only(self):
        self.assertIn('{id:"hub", label:"HUB"}', TRASH)
        self.assertIn('selected === "hub"', TRASH)
        self.assertIn('row.kind !== "HUB NOTE"', TRASH)
        self.assertIn('row.kind !== "HUB TASK"', TRASH)
        self.assertIn('width: (archiveFilterRow.width - 24) / 7', TRASH)
        self.assertIn('model: trashLauncher.archiveFilteredRows', TRASH)
        # Only the two separately-owned, previously approved sources may
        # offer SAVE COPY. No Hub note or task can ever hit that click path.
        self.assertIn('visible: modelData.kind === "WEB SCRAPE"', TRASH)
        self.assertIn('|| modelData.kind === "EVENT HISTORY"', TRASH)
        self.assertNotIn('modelData.kind === "HUB TASK"\n', TRASH)
        self.assertNotIn('modelData.kind === "HUB NOTE"\n', TRASH)

    def test_archive_is_real_source_owned_read_only_inventory(self):
        self.assertIn('property var archiveRows: []', TRASH)
        self.assertIn('property var archiveSources: []', TRASH)
        self.assertIn('function refreshArchive()', TRASH)
        self.assertIn('function consumeArchive(raw)', TRASH)
        self.assertIn('id: archiveProcess', TRASH)
        self.assertIn('Quickshell.shellPath("scripts/trash/record_index.py")', TRASH)
        self.assertIn('"index", Quickshell.dataDir', TRASH)
        self.assertIn('onStreamFinished: trashLauncher.consumeArchive(this.text)', TRASH)
        self.assertIn('if (trashLauncher.activeMode === "archive")', TRASH)
        self.assertIn('if (activeMode === "archive")', TRASH)
        self.assertIn('id: archiveRecordsView', TRASH)
        self.assertIn('id: archiveSearch', TRASH)
        self.assertIn('id: archiveEntriesList', TRASH)
        self.assertIn('model: trashLauncher.archiveFilteredRows', TRASH)
        for label in ('"EVENTS"', '"DOSSIERS"', '"SCRAPES"'):
            self.assertIn(label, TRASH)
        self.assertIn('SAVE COPY // WEATHER EVENTS OR DEMO SCRAPES.', TRASH)
        self.assertIn('visible: trashLauncher.activeMode === "burn"', TRASH)
        self.assertIn('Weather, Hospital or Finance records', TRASH)
        self.assertNotIn('onLeftClicked: trashLauncher.burnRecord(', TRASH)
        self.assertNotIn('onLeftClicked: trashLauncher.trashRecord(', TRASH)

    def test_research_copies_have_distinct_store_and_deletion_scope(self):
        self.assertIn('property var researchRows: []', TRASH)
        self.assertIn('property int researchRevision: 0', TRASH)
        self.assertIn('property bool researchBusy: false', TRASH)
        self.assertIn('id: researchProcess', TRASH)
        self.assertIn('function runResearch(action, args)', TRASH)
        self.assertIn('function refreshResearch()', TRASH)
        self.assertIn('function consumeResearch(raw)', TRASH)
        self.assertIn('function saveDemoCopy(row)', TRASH)
        self.assertIn('function trashResearchCopy(row)', TRASH)
        self.assertIn('function restoreResearchCopy(row)', TRASH)
        self.assertIn('Quickshell.shellPath("scripts/trash/research_records.py")', TRASH)
        self.assertIn('action, Quickshell.dataDir', TRASH)
        self.assertIn('if (trashLauncher.activeMode === "archive")', TRASH)
        self.assertIn('trashLauncher.refreshResearch();', TRASH)
        self.assertIn('onStreamFinished: trashLauncher.consumeResearch(this.text)', TRASH)
        self.assertIn('archiveRows.concat(researchRows)', TRASH)
        self.assertIn('sourceObservedAt', TRASH)
        self.assertIn('scopeCaption: "BURN COPY"', TRASH)
        # U3 now uses the shared review-only action deck instead of an
        # immediately executable per-row managed-copy button.
        self.assertIn('id: managedCopyLifecycleActions', TRASH)
        self.assertIn('resourceRevisionKind: "store-counter"', TRASH)
        self.assertIn('function reviewManagedCopyAction(', TRASH)
        self.assertIn('onTrashReviewRequested:', TRASH)
        self.assertIn('onRestoreReviewRequested:', TRASH)
        self.assertIn('label: "RECORD BIN " + (trashLauncher.researchBinRows.length', TRASH)
        self.assertIn('hospitalBin.loaded ? hospitalBin.rows.length : 0', TRASH)
        self.assertIn('visible: ["file","record"].includes(trashEntry.modelData.entryType)', TRASH)
        self.assertIn('onBurnCommitRequested:(key,token)=>trashLauncher.networkCommitBurn', TRASH)
        self.assertIn('trashLauncher.trashViewFilter = "records"', TRASH)
        self.assertIn('id: researchBurnReview', TRASH)
        self.assertIn('id: researchBurnList', TRASH)
        self.assertIn('model: trashLauncher.burnDisplayRows', TRASH)
        self.assertNotIn('onLeftClicked: trashLauncher.runResearch("burn"', TRASH)

    def test_record_copy_burn_keeps_remote_confirmation_and_revision(self):
        self.assertIn('function armResearchBurn(row)', TRASH)
        self.assertIn('function confirmResearchBurn()', TRASH)
        self.assertIn('function clearResearchBurn()', TRASH)
        self.assertIn('researchBurnRevision !== researchRevision', TRASH)
        self.assertIn('!researchBurnPointerRelocated', TRASH)
        self.assertIn('"BURN_SAVED_COPY_CONFIRMED"', TRASH)
        self.assertIn('id: managedResearchBurnConfirm', TRASH)
        self.assertIn('visible: trashLauncher.burnConfirmationOpen', TRASH)
        self.assertIn('id: managedResearchRemoteTarget', TRASH)
        self.assertIn('id: managedResearchArrival', TRASH)
        self.assertIn('trashLauncher.researchBurnPointerRelocated = true;', TRASH)
        self.assertIn('id: confirmManagedResearchBurn', TRASH)
        self.assertIn('id: cancelManagedResearchBurn', TRASH)
        self.assertIn('onLeftClicked: trashLauncher.dismissBurnReceipt()', TRASH)
        self.assertIn('onLeftClicked: trashLauncher.advanceResearchBurn()', TRASH)
        self.assertIn('SCOPE // ONE TRASH++ MANAGED COPY', TRASH)
        self.assertIn('researchBurnId !== ""', TRASH)
        self.assertIn('burnUiStage !== "working"', TRASH)
        self.assertIn('id: burnResultContent', TRASH)
        self.assertIn('id: burnReceiptList', TRASH)
        self.assertIn('model: trashLauncher.burnReceiptItems', TRASH)
        self.assertIn('id: burnReceiptDone', TRASH)
        self.assertIn('DONE // RETURN TO BURN', TRASH)

    def test_weather_event_copy_and_red_remove_button(self):
        self.assertIn('function saveWeatherEventCopy(row)', TRASH)
        self.assertIn('runResearch("archive-event"', TRASH)
        self.assertIn('row.sourceEventKey', TRASH)
        self.assertIn('row.sourceLastCapturedAtMs', TRASH)
        self.assertIn('modelData.kind === "EVENT HISTORY"', TRASH)
        self.assertIn('modelData.kind === "SAVED EVENT"', TRASH)
        self.assertIn('trashLauncher.saveWeatherEventCopy(modelData)', TRASH)
        self.assertIn('? Colors.red : Colors.cyan', TRASH)
        self.assertIn('Original Weather events, research sources', TRASH)

    def test_copy_burn_requires_two_clicks_and_visible_loading(self):
        self.assertIn('function advanceResearchBurn()', TRASH)
        self.assertIn('researchBurnClickArmed = true;', TRASH)
        self.assertIn('!researchBurnClickArmed || !researchBurnLoadComplete', TRASH)
        self.assertIn('researchBurnArmAnimation.restart();', TRASH)
        self.assertIn('id: researchBurnArmAnimation', TRASH)
        self.assertIn('duration: 850', TRASH)
        # Verify the approved shared presentation rather than the retired
        # orange rectangle and clipped duplicate label.
        self.assertIn('EnergyProgressBurnSequence {', TRASH)
        self.assertIn('id: researchBurnFace', TRASH)
        self.assertIn('armed: trashLauncher.researchBurnClickArmed', TRASH)
        self.assertIn('armReady: trashLauncher.researchBurnLoadComplete', TRASH)
        self.assertIn('armProgress: trashLauncher.researchBurnLoadProgress', TRASH)
        self.assertIn('operationStage: trashLauncher.burnUiStage', TRASH)
        self.assertIn('verified: trashLauncher.burnReceiptVerified', TRASH)
        self.assertIn('fireMode: "ash-trail"', BURN_SEQUENCE)
        self.assertIn('progress: sequence.armProgress', BURN_SEQUENCE)
        self.assertIn('sequence.armReady ? "ready" : "running"', BURN_SEQUENCE)
        self.assertIn('fireMode: "burn-away"', BURN_SEQUENCE)
        self.assertIn('remainingAsh: true', BURN_SEQUENCE)
        self.assertIn('operationStage === "result" && verified', BURN_SEQUENCE)
        self.assertIn('terminal && !verifiedResult ? "failure"', BURN_SEQUENCE)
        self.assertIn('burnFace.fireState.repair >= 1', BURN_SEQUENCE)
        self.assertIn('visible: !researchBurnFace.receiptReady', TRASH)
        self.assertIn('visible: researchBurnFace.receiptReady', TRASH)
        self.assertNotIn('burnReceiptProgressSlot', TRASH)
        self.assertNotIn('id: researchBurnLoadFill', TRASH)
        self.assertNotIn('onLeftClicked:', BURN_SEQUENCE)
        self.assertNotIn('confirmBurn(', BURN_SEQUENCE)
        self.assertNotIn('runResearch(', BURN_SEQUENCE)
        self.assertIn('&& trashLauncher.burnUiStage === ""', TRASH)
        self.assertNotIn('&& !trashLauncher.researchBurnLoadComplete', TRASH)
        self.assertIn('component BurnReviewButton: BurnButton', TRASH)
        self.assertIn('hoverFillColor: Colors.black', TRASH)
        self.assertIn('legacyOwnerConfirmation: true', TRASH)
        self.assertIn('immediateBurnAllowed: false', TRASH)
        self.assertIn('color: Colors.black', TRASH)
        self.assertIn('color: Colors.white', TRASH)
        self.assertIn('anchors.left: confirmManagedResearchBurn.right', TRASH)
        self.assertIn('idleBorderColor: Colors.red', TRASH)
        self.assertIn('"CLICK AGAIN // BURN"', TRASH)
        self.assertIn('"CLICK TO ARM"', TRASH)
        self.assertIn('onLeftClicked: trashLauncher.advanceResearchBurn()', TRASH)
        self.assertNotIn('onLeftClicked: trashLauncher.confirmResearchBurn()', TRASH)

    def test_burn_confirm_button_has_one_selected_border_binding(self):
        # QML fails the entire Trash type when a property is assigned twice
        # on one ActionButton. Check the exact native startup failure seam.
        button = section(TRASH,
                         'id: confirmManagedResearchBurn',
                         'id: researchBurnFace')
        self.assertEqual(button.count('selectedBorderColor:'), 1)
        self.assertIn('selectedBorderColor: trashLauncher.burnUiStage === "clicked" ? Colors.magenta : Colors.red', button)
        self.assertIn('idleBorderColor: Colors.red', button)
        self.assertIn('keyboardSelectedBorderColor: Colors.red', button)
        self.assertNotIn('selectedBorderColor: Colors.magenta', button)

    def test_trash_filters_show_files_and_trashed_managed_copies(self):
        self.assertIn('property string trashViewFilter: "all"', TRASH)
        self.assertIn('readonly property var trashDisplayRows:', TRASH)
        self.assertIn('fileRows.concat(copyRows)', TRASH)
        self.assertIn('model: trashLauncher.trashDisplayRows', TRASH)
        self.assertIn('id: trashSourceFilters', TRASH)
        for key in ('all','files','records','events','research'):
            self.assertIn('{id:"' + key + '", label:', TRASH)
        self.assertIn('trashLauncher.trashViewFilter = "records"', TRASH)
        self.assertIn('modelData.entryType === "record"', TRASH)
        self.assertIn('trashLauncher.restoreResearchCopy(', TRASH)
        self.assertIn('trashLauncher.armResearchBurn(', TRASH)
        self.assertIn('function reviewGioFileRestore(', TRASH)
        self.assertIn('id: gioRestoreReviewDeck', TRASH)
        self.assertIn('resourceRevision: String(trashLauncher.revision)', TRASH)
        self.assertIn('onRestoreReviewRequested:', TRASH)
        self.assertIn('return restoreItem(item, expectedRevision, resourceId) === true;', TRASH)
        self.assertIn('trashLauncher.armBurn(', TRASH)
        self.assertIn('trashLauncher.trashShowsFiles', TRASH)
        self.assertIn('"BURN COPY" : "BURN"', TRASH)

    def test_bulk_burn_separate_backends_but_one_screen_and_one_confirmation(self):
        self.assertIn('function armResearchBurnAll()', TRASH)
        self.assertIn('function armBurnAll()', TRASH)
        self.assertIn('researchBurnCount !== researchBinCount', TRASH)
        self.assertIn('researchBurnDigest !== researchBinDigest', TRASH)
        self.assertIn('"BURN_ALL_MANAGED_COPIES_CONFIRMED"', TRASH)
        self.assertIn('"BURN_ALL_CONFIRMED"', TRASH)
        self.assertIn('id: burnAllManagedCopiesButton', TRASH)
        self.assertIn('id: burnSourceFilters', TRASH)
        self.assertIn('scopeCaption: "BURN ALL"', TRASH)
        self.assertIn('trashLauncher.armResearchBurnAll();', TRASH)
        self.assertIn('trashLauncher.armBurnAll();', TRASH)
        self.assertIn('model: trashLauncher.burnDisplayRows', TRASH)
        self.assertIn('id: managedResearchBurnConfirm', TRASH)
        self.assertNotIn('id: burnAllConfirmMenu', TRASH)
        self.assertNotIn('id: confirmAllRemoteButton', TRASH)
        self.assertNotIn('onLeftClicked: trashLauncher.runResearch("burn-all"', TRASH)

    def test_all_burns_require_displaced_two_click_confirmation(self):
        self.assertIn('property bool burnAllPointerRelocated: false', TRASH)
        self.assertIn('function advanceResearchBurn()', TRASH)
        self.assertIn('researchBurnPointerRelocated', TRASH)
        self.assertIn('researchBurnClickArmed', TRASH)
        self.assertIn('researchBurnLoadComplete', TRASH)
        self.assertIn('id: researchBurnArmAnimation', TRASH)
        self.assertIn('id: burnCommitDelay', TRASH)
        self.assertIn('interval: 420', TRASH)
        self.assertIn('burnUiStage = "clicked";', TRASH)
        self.assertIn('onLeftClicked: trashLauncher.advanceResearchBurn()', TRASH)
        self.assertIn('selectedBorderColor: trashLauncher.burnUiStage === "clicked" ? Colors.magenta : Colors.red', TRASH)
        self.assertIn('id: burnResultContent', TRASH)
        self.assertIn('onLeftClicked: trashLauncher.dismissBurnReceipt()', TRASH)
        self.assertIn('acceptedButtons: Qt.LeftButton | Qt.RightButton', TRASH)
        self.assertIn('onClicked: function(mouse) { mouse.accepted = true; }', TRASH)
        self.assertIn('SCOPE // SYSTEM TRASH', TRASH)
        self.assertIn('SCOPE // MANAGED BIN', TRASH)
        self.assertNotIn('onLeftClicked: trashLauncher.confirmBurn()', TRASH)
        self.assertNotIn('onLeftClicked: trashLauncher.confirmResearchBurn()', TRASH)

    def test_finance_red_close_button_family_and_no_destructive_shortcut(self):
        chrome = (ROOT / "components/WidgetChrome.qml").read_text()
        self.assertNotIn('CrossCloseButton {', TRASH)
        self.assertEqual(chrome.count('CrossCloseButton {'), 1)
        self.assertIn('onManagedCloseRequested: trashLauncher.toggle()', TRASH)
        for value in (
            'label: "×"', 'destructive: false',
            'idleFillColor: Colors.black', 'hoverFillColor: Colors.yellow',
            'hoverForegroundColor: Colors.red',
            'pressedFillColor: Colors.magenta', 'pressedForegroundColor: Colors.black',
            'idleSoftGlowColor: Colors.red', 'hoverSoftGlowColor: Colors.red',
            'idleWideGlowColor: Colors.red', 'hoverWideGlowColor: Colors.red',
            'contentGlowPressedOpacity: 1.0',
            'softGlowPressedOpacity: 1.0',
            'wideGlowPressedOpacity: 1.0',
        ):
            self.assertIn(value, CLOSE)
        self.assertNotIn('onLeftClicked: trashLauncher.run("burn"', TRASH)

    def test_ipc_handler_type_is_imported_before_use(self):
        # IpcHandler is exported by Quickshell.Io, not base Quickshell.
        # Missing this import prevents the entire shell from starting.
        self.assertIn("import Quickshell.Io", TRASH.split("PanelWindow {", 1)[0])
        self.assertIn("IpcHandler {", TRASH)
        self.assertIn("import Quickshell.Io", POWER.split("PanelWindow {", 1)[0])

    def test_open_close_mask_keyboard_and_placeholder_are_safe(self):
        self.assertIn("function toggle()", TRASH)
        self.assertIn("onLeftClicked: trashLauncher.toggle()", TRASH)
        self.assertIn('target: "trash"', TRASH)
        self.assertNotIn("WlrKeyboardFocus.Exclusive", TRASH)
        self.assertIn("WlrKeyboardFocus.OnDemand", TRASH)
        self.assertIn("WlrKeyboardFocus.None", TRASH)
        self.assertIn("focusable: menuOpen", TRASH)
        self.assertNotIn("trashMenu.forceActiveFocus()", TRASH)
        self.assertIn("mask: Region {", TRASH)
        self.assertIn("item: trashLauncher.dockHost ? null : trashButton", TRASH)
        self.assertIn("width: trashMenu.visible ? trashMenu.width : 0", TRASH)
        self.assertIn("height: trashMenu.visible ? trashMenu.height : 0", TRASH)
        self.assertIn("event.key === Qt.Key_Escape", TRASH)
        self.assertIn("trashLauncher.menuOpen = false", TRASH)
        self.assertIn('label: "×"', CLOSE)
        self.assertIn('widgetHeading: "TRASH++ // " + trashLauncher.activeMode.toUpperCase()', TRASH)
        self.assertIn('Quickshell.shellPath("scripts/trash/trash_cli.py")', TRASH)
        self.assertIn('stdout: StdioCollector {', TRASH)
        self.assertIn("function consume(raw)", TRASH)
        self.assertIn("function refresh(clearReceipt, passive)", TRASH)
        self.assertIn("function restoreItem(item, expectedRevision, expectedReviewId)", TRASH)
        self.assertIn("function armBurn(item)", TRASH)
        self.assertIn("function armBurnAll()", TRASH)
        self.assertIn("function confirmBurn()", TRASH)
        self.assertIn('scopeCaption: "BURN ALL"', TRASH)
        self.assertIn('id: confirmManagedResearchBurn', TRASH)
        self.assertIn("run(\"burn\", [\"burn\", confirmUri, confirmOriginal,", TRASH)
        self.assertIn('run("burn-all", ["burn-all", confirmRevision,', TRASH)
        self.assertNotIn('onLeftClicked: trashLauncher.run("burn"', TRASH)
        self.assertNotIn('onLeftClicked: trashLauncher.run("burn-all"', TRASH)


if __name__ == "__main__":
    unittest.main()
