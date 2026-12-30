#!/usr/bin/env node
"use strict";
// Source-only contract plus executable Finance geometry policy. No QML
// application launch or user's images/files. Native rendering is separate.
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const root = path.resolve(__dirname, "../..");
const read = name => fs.readFileSync(path.join(root, name), "utf8");
const camera = read("widgets/CameraW.qml");
const viewer = read("components/CameraImageViewer.qml");
const shell = read("shell.qml");
const finance = read("widgets/FinanceW.qml");
const financePolicy = read("widgets/FinanceChassisPolicy.js");
const policy = vm.createContext({});
vm.runInContext(financePolicy.replace(/^\s*\.pragma library\s*$/m, ""), policy);

test("Zoom-only frame fit preserves guest height without the black bottom gutter", () => {
    assert.match(camera, /property string chassisLevel: "compact"/);
    assert.match(camera, /chassisLevel === "compact"\s*\? Math\.max\(1, Math\.min\(784,/);
    assert.match(camera, /chassisLevel === "compact"\s*\? Math\.max\(1, Math\.min\(699, availableFrameHeight\)\)/);
    assert.match(camera, /FinanceChassisPolicy\.frame\(\s*chassisLevel, Math\.max\(1,\s*viewportWidth - accessoryWidth\), viewportHeight,/);
    assert.match(camera, /: financeSize\.width/);
    assert.match(camera, /: financeSize\.height/);
    assert.match(camera, /FinanceChassisPolicy\.step\(chassisLevel, 1\)/);
    assert.match(camera, /FinanceChassisPolicy\.step\(chassisLevel, -1\)/);
    const medium = policy.frame("expanded", 2560 - (50 - 12), 1440, 12, 9, 8);
    assert.equal(medium.width, 1000);
    assert.equal(medium.height, 900);
    // Camera preserves Finance's 900px *browser content* baseline when
    // there is screen room. Its fixed-height deck is reserved separately.
    for (const token of [
        'readonly property int zoomControlDeckBottom: Math.max(0, Math.round(',
        'cameraBodyColumn.y + cameraModes.y + cameraModes.height',
        'readonly property int zoomDeckReserve: Math.max(',
        'zoomControlDeckBottom + zoomDeckGap + zoomBayBottom',
        'readonly property int availableFrameHeight: Math.max(',
        'financeSize.height + zoomDeckReserve',
        'camera.activeView === "zoom"',
        'Math.min(availableFrameHeight,'
    ]) assert.ok(camera.includes(token), 'missing zoom deck budget: ' + token);
    const reserve = 12 + 34 + 6 + 1 + 10 + 42 + 3 + 1;
    const maxFrame = 1440 - 9 - 8;
    const expandedZoomFrame = Math.min(maxFrame, medium.height + reserve);
    assert.equal(reserve, 109);
    assert.equal(expandedZoomFrame, 1009);
    assert.equal(expandedZoomFrame - reserve, 900);
    // Compact's header is raised by 4px margin, 5px header, 8px spacing.
    // The 3px gap below buttons is opaque and the browser is not overlapped.
    const compactDeckEnd = 12 + 34 + 6 + 1 + 10 + 42;
    const compactBrowserTop = compactDeckEnd + 3;
    assert.equal(compactDeckEnd, 105);
    assert.equal(compactBrowserTop, 108);
    assert.equal(699 - compactBrowserTop - 1, 590);
    assert.match(camera, /readonly property int zoomDeckGap: 3/);
    assert.match(camera, /readonly property int zoomBrowserRise: 13/);
    assert.match(camera, /readonly property int zoomFrameBottomFit: 16/);
    assert.match(camera, /readonly property int zoomGuestBottomClearance: 0/);
    assert.match(camera, /readonly property int frameHeightBase:/);
    assert.match(camera, /camera\.activeView === "zoom" \? zoomFrameBottomFit : 0/);
    assert.doesNotMatch(camera, /zoomWebBottomTrim/);
    assert.match(camera, /y: camera\.zoomControlDeckBottom \+ camera\.zoomDeckGap\s*- camera\.zoomBrowserRise/);
    assert.match(camera, /frame\.height - y - camera\.zoomBayBottom\s*- camera\.zoomGuestBottomClearance/);
    assert.match(camera, /height: Math\.max\(0, camera\.zoomControlDeckBottom - y \+ 1\)/);
    // The painted black gutter came from four extra guest-only pixels.
    // Moving those pixels to the Zoom frame-fit preserves browser heights
    // while restoring the normal one-pixel Camera bottom inset.
    const raisedTop = compactBrowserTop - 13;
    const inputTop = Math.max(raisedTop, compactDeckEnd);
    const frameFit = 16;
    const clearance = 0;
    const compactZoomFrame = 699 - frameFit;
    const expandedFittedFrame = expandedZoomFrame - frameFit;
    const fullscreenFittedFrame = 1345 - frameFit;
    assert.equal(raisedTop, 95);
    assert.equal(compactZoomFrame, 683);
    assert.equal(compactZoomFrame - raisedTop - 1 - clearance, 587);
    assert.equal(inputTop, compactDeckEnd);
    assert.equal(587 - (inputTop - raisedTop), 577);
    assert.equal(expandedFittedFrame, 993);
    assert.equal(expandedFittedFrame - (reserve - 13) - clearance, 897);
    assert.equal(fullscreenFittedFrame, 1329);
    assert.equal(fullscreenFittedFrame - 95 - 1 - clearance, 1233);
    assert.equal(compactZoomFrame - (raisedTop + 587), 1);
    assert.equal(expandedFittedFrame - (95 + 897), 1);
    assert.equal(fullscreenFittedFrame - (95 + 1233), 1);
    assert.doesNotMatch(camera, /zoomTopNudge/);
    assert.equal(policy.step("compact", 1), "expanded");
    assert.equal(policy.step("expanded", 1), "fullscreen");
    assert.equal(policy.step("fullscreen", -1), "expanded");
});

test("Camera uses Finance geometry while reserving its RCA bank; Zoom extra deck is bounded to output", () => {
    assert.match(finance, /FinanceChassisPolicy\.frame\(/);
    assert.match(camera, /FinanceChassisPolicy\.frame\(/);
    assert.match(camera, /readonly property int glowGutter: 12/);
    assert.match(camera, /readonly property int rcaRightGutter: 50/);
    assert.match(camera, /readonly property int accessoryWidth: rcaRightGutter - glowGutter/);
    assert.match(camera, /implicitWidth: frameWidth \+ glowGutter \+ rcaRightGutter/);
    assert.match(camera, /readonly property int frameTopInset: 9/);
    assert.match(camera, /readonly property int bottomScreenGap: 8/);
    for (const [w,h] of [[2560,1440],[1360,768],[1920,1080],[3440,1440]]) {
        const f = policy.frame("fullscreen", w - (50 - 12), h, 12, 9, 8);
        assert.equal(f.width, w - 62);
        assert.equal(f.width + 12 + 50, w);
        assert.equal(f.height, Math.min(h - 17, 1345));
    }
    const full = policy.frame("fullscreen", 2560 - (50 - 12), 1440, 12, 9, 8);
    assert.equal(full.width, 2498);
    assert.equal(full.height, 1345);
    const reserve = 109;
    // Fullscreen retains Finance's baseline instead of growing into the
    // physical output area reserved by Sway's top panel.
    assert.match(camera, /camera.activeView === "zoom" && chassisLevel === "expanded"/);
    for (const [width, height] of [[2560,1440],[1920,1080],[1360,768]]) {
        const base = policy.frame("fullscreen", width - (50 - 12), height, 12, 9, 8);
        const available = height - 9 - 8;
        const zoomFrame = Math.max(1, base.height - 16);
        assert.equal(zoomFrame, base.height - 16);
        assert.ok(zoomFrame <= available);
    }
    const workareaTop = 82; // DP-3's operator-verified Sway workarea origin
    const baselineBrowserBottom = workareaTop + 9 + full.height - 1;
    assert.equal(baselineBrowserBottom, 1435);
    // The Zoom-only 16px frame fit makes this even safer.
    const fittedZoomBottom = workareaTop + 9 + (full.height - 16) - 1;
    assert.equal(fittedZoomBottom, 1419);
    const rejectedFrame = Math.min(1440 - 9 - 8, full.height + reserve);
    assert.equal(rejectedFrame, 1423);
    assert.equal(workareaTop + 9 + rejectedFrame - 1, 1513);
    assert.ok(fittedZoomBottom <= 1440);
    assert.match(camera, /: financeSize\.height/);
    assert.match(camera, /FinanceChassisPolicy\.leftMargin\(/);
    assert.match(camera, /top: placement.top/);
    assert.match(camera, /defaultCameraOrigin\(\)[\s\S]*?viewportWidth, implicitWidth\),0\)/);
    assert.doesNotMatch(camera, /top: 94/);
    assert.match(camera, /y: camera\.frameTopInset/);
    assert.match(camera, /anchors\.topMargin: camera\.frameTopInset/);
    assert.match(camera, /anchors\.bottomMargin: camera\.bottomScreenGap/);
    assert.match(camera, /frameHeight \+ frameTopInset \+ bottomScreenGap/);
    assert.match(shell, /id: cameraWindow[\s\S]*?dockCenterX: shellRoot\.margins\.left \+ leftModules\.x/);
});

test("Camera's transparent Zoom frame seals its inner 2px perimeter but leaves desktop outside frame untouched", () => {
    const frame = camera.split("WindowPanelFrame {", 2)[1];
    assert.ok(frame, "Camera's frame exists");
    assert.match(frame, /fillOpacity: camera\.zoomWebVisualHeld \? 0\.0 : 0\.97/);
    assert.match(frame, /clipContent: camera\.zoomWebVisualHeld/);
    for (const id of ["zoomWebLeftEdgeSeal", "zoomWebRightEdgeSeal"]) {
        assert.ok(frame.includes("id: " + id), "missing perimeter: " + id);
    }
    const left = frame.split("id: zoomWebLeftEdgeSeal", 2)[1].split("id: zoomWebRightEdgeSeal", 2)[0];
    const right = frame.split("id: zoomWebRightEdgeSeal", 2)[1].split("id: zoomViewport", 2)[0];
    assert.ok(left.includes("width: Math.max(0, camera.zoomActorLeft)"));
    assert.ok(right.includes("width: Math.max(0, frame.width - x)"));
    assert.ok(right.includes("x: camera.zoomActorLeft + camera.zoomActorWidth"));
    assert.ok(left.includes("visible: camera.zoomWebVisualHeld"));
    assert.ok(right.includes("visible: camera.zoomWebVisualHeld"));
    for (const [width, height, top] of [[784,683,95],[1000,993,95],[2498,1329,95]]) {
        const inset = 2, browserWidth = width - 2 * inset;
        const browserBottom = height - 1;
        assert.equal(inset + browserWidth + inset, width);
        assert.equal(top + (browserBottom - top) + 1, height);
    }
    assert.match(camera, /readonly property int zoomBrowserRise: 13/);
    assert.match(camera, /intersection: Intersection\.Subtract/);
});

test("Header uses one Tesseract for bounded down/up sizing and close", () => {
    const chrome = read("components/WidgetChrome.qml");
    assert.match(camera, /managed: true/);
    assert.doesNotMatch(camera, /(?:ResizeButton|ResizeCubeButton|CrossCloseButton)\s*\{/);
    assert.match(camera, /sizeOptions: FinanceChassisPolicy.levels.map/);
    assert.match(camera, /onManagedSizeRequested: level => camera.requestChassisLevel\(level\)/);
    assert.match(camera, /FinanceChassisPolicy.levels.indexOf\(level\) < 0/);
    assert.match(camera, /onManagedCloseRequested: camera.menuOpen = false/);
    assert.match(chrome, /readonly property bool useLocalTrayTools: contextualControlsHost\?\.localPopupActions === true/);
    assert.match(chrome, /managementEnabled: !root\.useLocalTrayTools/);
    assert.match(chrome, /onResizeStepRequested: delta => \{ if \(!root\.useLocalTrayTools\) root\.stepSize\(delta\); \}/);
    assert.match(chrome, /return next !== sizeIndex && requestSize\(sizeOptions\[next\]\.id\);/);
    assert.match(camera, /y: frame.managedBodyHost \? frame.managedBodyHost.y : 0/);
    assert.doesNotMatch(camera, /compactZoomDeck/);
    assert.match(camera, /visible: camera\.menuOpen/);
    assert.match(camera, /width: camera\.menuOpen \? camera\.frameWidth : 0/);
    assert.match(camera, /height: camera\.menuOpen \? camera\.frameHeight : 0/);
});

test("Viewer consumes wheel for zoom; left drag pans x and y, not wheel scroll", () => {
    assert.match(viewer, /Flickable \{/);
    assert.match(viewer, /interactive: false/);
    assert.match(viewer, /MouseArea \{/);
    assert.match(viewer, /anchors\.fill: viewport/);
    assert.match(viewer, /acceptedButtons: Qt\.LeftButton/);
    assert.match(viewer, /onWheel: function\(wheel\)/);
    assert.match(viewer, /wheel\.accepted = true/);
    assert.match(viewer, /viewer\.changeZoom\(delta > 0 \? 1\.25 : 0\.8,/);
    assert.match(viewer, /onPressed: function\(mouse\)/);
    assert.match(viewer, /onPositionChanged: function\(mouse\)/);
    assert.match(viewer, /viewport\.contentX = Math\.max/);
    assert.match(viewer, /viewport\.contentY = Math\.max/);
    assert.match(viewer, /viewer\.zoom <= 1\.001/);
    assert.match(viewer, /function reset\(\)/);
    assert.match(viewer, /onSourceChanged: reset\(\)/);
    assert.doesNotMatch(viewer, /WheelHandler \{/);
});
