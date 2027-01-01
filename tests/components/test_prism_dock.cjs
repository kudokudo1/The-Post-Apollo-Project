// Projector's native dock and panel use the existing source of truth for sizing.
const {test}=require("node:test");
const assert=require("node:assert/strict");
const fs=require("node:fs");
const path=require("node:path");
const vm=require("node:vm");
const base=path.resolve(__dirname,"../..");
const dock=fs.readFileSync(path.join(base,"modules/ProjectorDock.qml"),"utf8");
const panel=fs.readFileSync(path.join(base,"widgets/ProjectorW.qml"),"utf8");
const chrome=fs.readFileSync(path.join(base,"components/WidgetChrome.qml"),"utf8");
const shelf=fs.readFileSync(path.join(base,"widgets/CredenzaW.qml"),"utf8");
const deck=fs.readFileSync(path.join(base,"widgets/MediaDeckW.qml"),"utf8");
const resizeCube=fs.readFileSync(path.join(base,"components/ResizeCubeButton.qml"),"utf8");
const frame=fs.readFileSync(path.join(base,"components/WindowPanelFrame.qml"),"utf8");
const shell=fs.readFileSync(path.join(base,"shell.qml"),"utf8");
const tomograph=fs.readFileSync(path.join(base,"modules/TomographDock.qml"),"utf8");
const trash=fs.readFileSync(path.join(base,"modules/Trash.qml"),"utf8");
const tasks=fs.readFileSync(path.join(base,"widgets/TasksW.qml"),"utf8");
const sizing=fs.readFileSync(path.join(base,"widgets/TasksChassisPolicy.js"),"utf8");
const policy=vm.createContext({});
vm.runInContext(sizing.replace(/^\s*\.pragma library\s*/,""),policy);

test("Projector dock binds its open state to one real widget, not a cosmetic preview",()=>{
    assert.match(dock,/^Item\s*\{/m);
    assert.doesNotMatch(dock,/PanelWindow\s*\{/);
    assert.match(dock,/ProjectorButton\s*\{/);
    assert.match(dock,/objectName: "postApolloProjectorButton"/);
    assert.match(dock,/selected: projectorDock\.menuOpen/);
    assert.match(dock,/onLeftClicked: projectorDock\.toggleRequested\(\)/);
    assert.match(shell,/menuOpen: projectorEntry\.menuOpen/);
    assert.match(shell,/onToggleRequested: projectorEntry\.toggle\(\)/);
    assert.match(shell,/ProjectorEntryFacade\s*\{\s*id: projectorEntry\s*localOwner: projectorWindow/);
    assert.match(shell,/ProjectorW\s*\{/);
    assert.ok(shell.indexOf("ProjectorW {")>shell.indexOf("ProjectorDock {"));
    assert.match(panel,/function toggle\(\) \{[\s\S]*?if \(menuOpen && keepOpen\) return false;\s*menuOpen = !menuOpen;/);
    assert.match(panel,/onManagedCloseRequested: root\.requestClose\(true\)/);
    assert.match(frame,/onCloseRequested: panelFrame.managedCloseRequested\(\)/);
    assert.match(chrome,/onCloseRequested: root.closeRequested\(\)/);
    assert.match(panel,/Keys\.onEscapePressed/);
});

test("Trash, Tomograph and Projector retain eight-pixel gaps and masked dock input",()=>{
    assert.match(trash,/margins\s*\{\s*top: 0\s*bottom: placement.custom\?[\s\S]*?:10\s*left: placement.custom\?placement.left:10/);
    // Check geometry inside the actual button, independent of property order.
    const trashFace=trash.split("id: trashButton")[1].split("onLeftClicked: trashLauncher.toggle()")[0];
    for(const expected of [/^\s*x: 15\s*$/m,/^\s*y: trashArea\.height - 60\s*$/m,/^\s*width: 50\s*$/m,/^\s*height: 50\s*$/m])
        assert.match(trashFace,expected);
    assert.match(trash,/DockButton\s*\{\s*id: trashButton/);
    assert.match(trash,/item: trashLauncher\.dockHost \? null : trashButton/);
    assert.match(shell,/TomographDock\s*\{\s*id: tomographDock\s*x: 73/);
    assert.match(tomograph,/x: 10\s+y: 10\s+width: 50\s+height: 50/);
    assert.match(shell,/Region \{ item: tomographDock\.buttonItem \}/);
    assert.match(shell,/ProjectorDock\s*\{\s*id: projectorDock\s*x: 131/);
    assert.match(dock,/width: 70\s+height: 70/);
    assert.match(dock,/x: 10\s+y: 10\s+width: 50\s+height: 50/);
    assert.equal((73+10)-(10+15+50),8);
    assert.equal((131+10)-(73+10+50),8);
    assert.equal(10+(70-(10+50)),20);
    assert.match(shell,/Region \{ item: projectorDock\.buttonItem \}/);
    assert.match(panel,/visible: true/);
    assert.match(panel,/mask: Region\s*\{/);
    assert.match(panel,/width: root\.menuOpen \? root\.frameWidth : 0/);
    assert.match(panel,/height: root\.menuOpen \? root\.frameHeight : 0/);
    assert.match(panel,/focusable: menuOpen/);
    assert.match(panel,/WlrKeyboardFocus\.OnDemand : WlrKeyboardFocus\.None/);
});

test("To-do's exact portrait levels and sizing function owns Projector geometry",()=>{
    assert.match(panel,/import "TasksChassisPolicy\.js" as TasksChassisPolicy/);
    assert.match(panel,/TasksChassisPolicy\.frame\(/);
    assert.match(panel,/TasksChassisPolicy\.step\(chassisLevel, 1\)/);
    assert.match(panel,/TasksChassisPolicy\.step\(chassisLevel, -1\)/);
    assert.match(tasks,/TasksChassisPolicy\.frame\(/);
    assert.deepEqual(Array.from(policy.levels),["compact","expanded","large"]);
    for(const [level,w,h] of [
        ["compact",432,790],["expanded",560,1020],["large",760,1345]
    ]) {
        const target=policy.frame(level,2560,2000,12,9,12);
        assert.equal(target.width,w,level+" width");
        assert.equal(target.height,h,level+" height");
    }
    assert.match(panel,/managed: true/);
    assert.match(panel,/managedSpecialistHeaderOrder: true/);
    assert.equal((chrome.match(/\bResizeCubeButton\s*\{/g)||[]).length,1);
    assert.doesNotMatch(panel,/\b(?:ResizeCubeButton|ResizeButton)\s*\{/);
    const cube=chrome.slice(chrome.indexOf("ResizeCubeButton {"),chrome.indexOf("CrossCloseButton {"));
    assert.match(cube,/width: root\.roundTrayActions \? 33 : root\.enlargedPlasticKeys \? 42 : implicitWidth/);
    assert.match(cube,/height: root\.roundTrayActions \? width : root\.enlargedPlasticKeys \? 40 : width \* 16 \/ 17/);
    // Shared normal keys keep the 34x32 cube. Shelf opts into the 42x40
    // plastic key; Media Deck's material expressly keeps normal geometry.
    assert.match(resizeCube,/implicitWidth: 34/);
    assert.match(resizeCube,/implicitHeight: 32/);
    assert.match(chrome,/enlargedPlasticKeys:\s*!!headerPlasticMaterial && !headerPlasticKeepsGeometry/);
    assert.match(frame,/headerPlasticKeepsGeometry: panelFrame\.managedHeaderPlasticKeepsGeometry/);
    assert.match(frame,/property bool managedHeaderPlasticKeepsGeometry: false/);
    assert.doesNotMatch(panel,/managedHeaderPlasticMaterial\s*:/);
    assert.match(shelf,/managedHeaderPlasticMaterial: Object\.assign\(\{\}, shelfMaterial, \{seamIllumination: true, carvedContextArtwork: true\}\)/);
    assert.doesNotMatch(shelf,/managedHeaderPlasticKeepsGeometry:\s*true/);
    assert.match(deck,/managedHeaderPlasticMaterial:\s*Object\.assign\(\{\},\s*deck\.housingMaterial,\s*\{\s*deepIconCut:\s*true,\s*closeLegendOnChassis:\s*true,[^\n]*closeTopOrigin:\s*Qt\.point\(deck\.framePaintLeft,\s*deck\.castTop\)\}\)/);
    assert.match(deck,/managedHeaderPlasticKeepsGeometry: true/);
    assert.doesNotMatch(cube.slice(0,cube.indexOf("onResizeStepRequested:")),/\biconScale\s*:/);
    assert.match(cube,/managementEnabled: !root\.useLocalTrayTools/);
    assert.match(cube,/onResizeStepRequested: delta => \{ if \(!root\.useLocalTrayTools\) root\.stepSize\(delta\); \}/);
    assert.match(cube,/parent: root\.contextualControlsHost \|\| \(root\.statusHeaderOrder \? statusCubeHost\s*: \(root\.specialistHeaderOrder \? specialistCubeHost : standardCubeHost\)\)/);
    // Parent header resize remains available while descendants are open.
    // Evaluate the real methods, including the owner's independent lock guard.
    const step = chrome.match(/function stepSize\(delta\) \{([\s\S]*?)\n    \}/);
    const request = chrome.match(/function requestSize\(level\) \{([\s\S]*?)\n    \}/);
    assert.ok(step && request);
    assert.doesNotMatch(step[1], /descendantOpen/);
    const levels = Array.from(policy.levels, id => ({id}));
    // Legacy selector owners still use the shared three-size path tested
    // below, while Projector opts into progress with exact legacy end sizes.
    assert.match(frame,/property bool tesseractResizeParent: false/);
    assert.match(panel,/tesseractResizeParent:\s*true/);
    assert.match(panel,/tesseractResizeProgress:\s*root\.sizeTick/);
    assert.match(panel,/tesseractResizeStops:\s*root\.sizeStops/);
    assert.match(panel,/onManagedResizeProgressRequested: tick => root\.submitSpatial\("size_tick", \{tick: tick\}\)/);
    assert.match(panel,/function requestSizeTick\(tick\)[\s\S]*?dimensionLocked[\s\S]*?ResizeCurve\.validTick\(tick\)/);
    const stepSize = new Function("delta", "sizeIndex", "sizeOptions", "requestSize",
        "tesseractResizeParent", step[1]);
    const requestSize = new Function("level", "contextActive", "geometryReady", "dimensionLocked", "sizeOptions", "sizeRequested", request[1]);
    for (const descendantOpen of [false, true])
    for (const contextActive of [false, true])
    for (const geometryReady of [false, true])
    for (const dimensionLocked of [false, true])
    for (let sizeIndex = 0; sizeIndex < levels.length; sizeIndex++)
    for (const delta of [-1, 0, 1]) {
        const calls = [];
        const next = Math.max(0, Math.min(levels.length - 1, sizeIndex + delta));
        const expected = contextActive && geometryReady && !dimensionLocked && next !== sizeIndex;
        const run = new Function("tesseract", "stepSize", "delta", "sizeIndex", "sizeOptions", "requestSize", "return stepSize(delta, sizeIndex, sizeOptions, requestSize, false)");
        const result = run({descendantOpen}, stepSize, delta, sizeIndex, levels,
            level => requestSize(level, contextActive, geometryReady, dimensionLocked, levels, id => calls.push(id)));
        assert.equal(result, expected);
        assert.deepEqual(calls, expected ? [levels[next].id] : []);
    }
    assert.match(frame,/onSizeRequested: level => panelFrame.managedSizeRequested\(level\)/);
    assert.match(panel,/onManagedSizeRequested: level => root.submitSpatial\("size", \{level: level\}\)/);
    assert.deepEqual(Array.from(policy.levels).map(level => policy.step(level,1)),["expanded","large","large"]);
    assert.deepEqual(Array.from(policy.levels).map(level => policy.step(level,-1)),["compact","compact","expanded"]);
    assert.equal((chrome.match(/\bTesseractMenu\s*\{/g)||[]).length,1);
    assert.doesNotMatch(panel,/\bTesseractMenu\s*\{/);
    assert.match(cube,/onMenuRequested: if \(root.contextActive\) \{[\s\S]*?root.tesseractOpen = !root.tesseractOpen/);
    assert.match(panel,/currentSize: root\.chassisLevel/);
    assert.match(frame,/currentSize: panelFrame.currentSize/);
    assert.match(chrome,/currentSize: root.currentSize/);
    assert.match(chrome,/onCloseRequested: root\.tesseractOpen = false/);
    assert.match(panel,/readonly property bool tesseractOpen: prismFrame.managedManagementOpen/);
});

test("Projector inherits Trash's actual 165-pixel vertical reserve",()=>{
    assert.match(trash,/readonly property int fullHeightReserve: 70 \+ 10 \+ 85/);
    assert.match(shell,/fullHeightReserve: trashWindow\.fullHeightReserve/);
    assert.match(panel,/Math\.max\(1, usableScreenHeight - fullHeightReserve\)/);
    assert.match(panel,/Math\.min\(tasksChassisFrame\.height, maximumFrameHeight\)/);
    assert.match(panel,/Math\.floor\(frameHeight \* 0\.58\)/);
    for(const screenHeight of [900,1080,1440,2000]) {
        for(const level of Array.from(policy.levels)) {
            const target=policy.frame(level,2560,screenHeight,12,9,12);
            const height=Math.min(target.height,Math.max(1,screenHeight-165));
            const width=Math.min(target.width,Math.floor(height*.58));
            assert.ok(height<=screenHeight-165);
            assert.ok(width<=height*.58);
        }
    }
});

test("Full Projector uses standard controls and source-backed help navigation",()=>{
    assert.match(panel,/ProjectorPanelFrame\s*\{/);
    assert.match(fs.readFileSync(path.join(base,"components/ProjectorPanelFrame.qml"),"utf8"),/WindowPanelFrame\s*\{/);
    assert.match(panel,/managed: true/);
    assert.equal((panel.match(/\bProjectorPanelFrame\s*\{/g)||[]).length,1);
    assert.equal((chrome.match(/\bResizeCubeButton\s*\{/g)||[]).length,1);
    assert.equal((chrome.match(/\bCrossCloseButton\s*\{/g)||[]).length,1);
    assert.doesNotMatch(panel,/\b(?:ResizeCubeButton|CrossCloseButton|CloseButton)\s*\{/);
    assert.match(fs.readFileSync(path.join(base,"components/ProjectorPanelFrame.qml"),"utf8"),/borderWidth: 1/);
    assert.match(panel,/source: active \? Qt\.resolvedUrl\("PrismHelpContent\.qml"\) : ""/);
    assert.match(panel,/active: retained\b/);
    assert.match(panel,/onWantedChanged: if\(wanted\) retained=true/);
    assert.match(panel,/Component\.onCompleted: if\(wanted\) retained=true/);
    assert.match(panel,/objectName: "projectorCreatorDocumentSelection"/);
    const help=fs.readFileSync(path.join(base,"widgets/PrismHelpContent.qml"),"utf8");
    assert.match(help,/import "\.\.\/services\/prism\/PrismAtlas\.js" as PrismAtlas/);
    assert.match(help,/readonly property var selectedGuide: PrismAtlas\.guideFor\(guideKey\)/);
    assert.match(help,/if \(!PrismAtlas\.guideFor\(key\) \|\| key === guideKey\) return;/);
    assert.match(help,/text: help\.selectedGuide \? help\.selectedGuide\.detail : ""/);
    const atlas=vm.createContext({});
    vm.runInContext(fs.readFileSync(path.join(base,"services/prism/PrismAtlas.js"),"utf8").replace(/^\s*\.pragma library\s*/,""),atlas);
    assert.equal(atlas.guideFor("__unknown__"),null);
    assert.equal(atlas.guideFor("constructor"),null);
    const entries=atlas.guideEntries();
    assert.ok(entries.length>0);
    for(const entry of entries) {
        assert.ok(entry && entry.key && entry.title && entry.path && entry.purpose && entry.detail);
        for(const key of entry.related) assert.ok(atlas.guideFor(key),"missing related guide "+key);
    }
    assert.doesNotMatch(help,/\b(?:PanelWindow|Process|FileView|Popup|Timer)\s*\{/);
    assert.doesNotMatch(panel,/\b(?:Process|FileView|Popup|Timer)\s*\{/);
    assert.doesNotMatch(dock,/(?:save|remove|delete|trash|burn)\s*\(/);
});

test("Projector dock reuses Prism spectral perimeter in independent front and rear layers",()=>{
    const spectrum=fs.readFileSync(path.join(base,"components/PrismBorderGlow.qml"),"utf8");
    const rear=dock.split('objectName: "projectorDockSpectralRear"')[1].split("\n    }")[0];
    const front=dock.split('objectName: "projectorDockSpectralFront"')[1].split("\n    }")[0];
    assert.equal((dock.match(/PrismBorderGlow\s*\{/g)||[]).length,2);
    for(const plane of [rear,front]) assert.match(plane,/anchors.fill: projectorButton/);
    assert.match(rear,/z: -2/);
    assert.match(rear,/rearDock: true/);
    assert.doesNotMatch(front,/rearDock: true/);
    assert.match(front,/z: 3/);
    assert.match(front,/compact: true/);
    assert.match(dock,/rearOpacities:\s*\(\{idle:\.40,hover:\.50,press:\.60,selected:\.86\}\)/);
    assert.match(dock,/frontOpacities:\s*\(\{idle:\.70,hover:\.80,press:\.90,selected:1\.0\}\)/);
    for(const [plane,key] of [[rear,"rearOpacities"],[front,"frontOpacities"]]) {
        for(const state of ["idle","hover","press","selected"])
            assert.ok(plane.includes("projectorDock."+key+"."+state));
        assert.ok(plane.includes("menuOpen ? projectorDock."+key+".selected"));
    }
    assert.match(dock,/idleBorderColor: Colors.white/);
    for(const flag of ["softGlowEnabled","wideGlowEnabled","perimeterGlowEnabled"])
        assert.ok(dock.includes(flag+": false"));
    assert.match(spectrum,/property bool compact: false/);
    assert.match(spectrum,/property bool rearDock: false/);
    assert.match(spectrum,/halo\.rearDock \? \[19,15,11,7,3,1\]/);
    assert.match(spectrum,/halo\.rearDock \? \[0\.12,0\.22,0\.36,0\.55,0\.78,0\.95\]/);
    assert.match(spectrum,/Artwork\.prismGeometry\(\)/);
    assert.match(spectrum,/g\.addColorStop\(recipe\.spectrumStops\[i\],halo\.palette\[recipe\.spectrumIndices\[i\]\]\)/);
    assert.match(spectrum,/halo\.compact \? \[9,7,5,3,1\] : \[21,17,13,9,5,3,1\]/);
    assert.doesNotMatch(spectrum,/\bTimer\s*\{/);
});


test("Projector mounts its existing body inside the canonical managed body host",()=>{
    assert.match(panel,/managedBodyItem: projectorBody\s+Item\s*\{\s*id: projectorBody/);
    const body=panel.slice(panel.indexOf("id: projectorBody"),panel.indexOf("id: prismMainModes"));
    assert.match(body,/parent: prismFrame\.managedBodyHost/);
    assert.match(body,/visible: !!prismFrame\.managedBodyHost/);
    assert.match(body,/x: parent \? -parent\.x : 0/);
    assert.match(body,/width: parent \? prismFrame\.contentItem\.width : 0/);
    assert.match(body,/height: parent \? Math\.max\(0, prismFrame\.contentItem\.height - prismFrame\.managedBodyTop\) : 0/);
    assert.doesNotMatch(body,/\bz:\s*-/);
    assert.match(frame,/managedBodyHost: managedChrome\.item \? managedChrome\.item\.bodyItem : null/);
    assert.match(frame,/externalBody: panelFrame\.managedBodyItem/);
    assert.match(chrome,/readonly property Item bodyItem: body/);
    assert.match(chrome,/id: body[\s\S]*?Loader \{ anchors\.fill: parent; active: !root\.externalBody; sourceComponent: root\.bodyComponent \}/);
    assert.ok(chrome.indexOf("id: body\n") < chrome.indexOf("id: information\n"));
    assert.ok(chrome.indexOf("id: body\n") < chrome.indexOf("id: tesseract\n"));
});
