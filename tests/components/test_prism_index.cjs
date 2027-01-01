const {test}=require("node:test");
const assert=require("node:assert/strict");
const fs=require("node:fs");
const path=require("node:path");
const vm=require("node:vm");

const repo=path.resolve(__dirname,"../..");
const file=p=>fs.readFileSync(path.join(repo,p),"utf8");
const widget=file("widgets/ProjectorW.qml");
const dock=file("modules/ProjectorDock.qml");
const shell=file("shell.qml");
const registrySource=file("services/prism/PrismIndex.js");
const context=vm.createContext({});
vm.runInContext(registrySource.replace(/^\s*\.pragma library\s*/,""),context);

test("widget color identity is directly bound to Prism's real fixed border",()=>{
    const button=file("components/PrismButton.qml");
    assert.match(button,/idleBorderColor: Colors\.white/);
    assert.match(button,/hoverBorderColor: Colors\.white/);
    assert.match(button,/idleBorderWidth: 1/);
    assert.match(dock,/readonly property color projectorBorderColor: projectorButton\.idleBorderColor/);
    assert.match(shell,/projectorBorderColor: projectorDock\.projectorBorderColor/);
    assert.match(widget,/property color projectorBorderColor: Colors\.white/);
    assert.match(widget,/borderColor: root\.projectorBorderColor/);
    assert.match(file("components/ProjectorPanelFrame.qml"),/glowVisible: false/);
    assert.match(widget,/color: root\.projectorBorderColor/);
    assert.match(widget,/border\.color: root\.projectorBorderColor/);
    assert.doesNotMatch(widget,/borderColor: Colors\.cyan/);
});

test("managed header preserves original right-edge order and fixed control sizes",()=>{
    const chrome=file("components/WidgetChrome.qml");
    assert.match(widget,/managedSpecialistHeaderOrder: true/);
    assert.match(widget,/managedHeaderGap: 4/);
    assert.match(widget,/managedHeaderTop: 11/);
    assert.match(widget,/managedDividerTopGap: 11/);
    assert.match(widget,/managedHeaderTitleReserve: 64/);
    assert.match(widget,/font.pixelSize: 17/);
    assert.match(widget,/managedHeaderAccessoryMinimum: 48/);
    assert.match(widget,/managedHeaderAccessoryMaximum: 94/);
    assert.match(widget,/managedHeaderAccessory: root.helpPage === "prism" \? projectorSourceBadge : null/);
    assert.match(widget,/managedHeaderExtras: root.helpPage === "prism" \? projectorIndexControl : null/);
    for(const id of ["specialistCubeHost","extrasSlot","accessorySlot","reload","close"]){
        assert.ok(chrome.indexOf("id: "+id)>=0);
    }
    const order=["specialistCubeHost","extrasSlot","accessorySlot","reload","close"].map(id=>chrome.indexOf("id: "+id));
    assert.deepEqual(order,[...order].sort((a,b)=>a-b));
    assert.match(chrome,/parent: root\.contextualControlsHost \|\| \(root\.statusHeaderOrder \? statusCubeHost\s*: \(root\.specialistHeaderOrder \? specialistCubeHost : standardCubeHost\)\)/);
    for(const type of ["CrossCloseButton","ReloadButton","ResizeCubeButton"]){
        assert.equal((chrome.match(new RegExp("\\b"+type+"\\s*\\{","g"))||[]).length,1);
        assert.doesNotMatch(widget,new RegExp("\\b"+type+"\\s*\\{"));
    }
    const cube=file("components/ResizeCubeButton.qml");
    assert.match(cube,/implicitWidth: 34/);
    assert.match(cube,/implicitHeight: 32/);
    assert.match(cube,/height: width \* 16 \/ 17/);
    assert.match(cube,/property real iconScale: 1.0/);
    assert.match(cube,/width: root.artworkSize/);
    assert.match(cube,/Math\.min\(artworkFaceWidth,artworkFaceHeight\)/);
});

test("structural glows reuse the Prism button spectrum",()=>{
    const halo=file("components/PrismBorderGlow.qml");
    assert.match(halo,/Artwork\.prismGeometry\(\)/);
    assert.match(halo,/recipe\.spectrumStops/);
    assert.match(halo,/recipe\.spectrumIndices/);
    assert.match(halo,/Colors.orange, Colors.yellow, Colors.green, Colors.cyan/);
    assert.match(halo,/Colors.blue, Colors.purple, Colors.magenta/);
    assert.match(halo,/c\.createLinearGradient\(p,p\+h,p\+2\/w\/norm,p\+h-2\/h\/norm\)/);
    assert.match(halo,/c\.strokeRect/);
    assert.doesNotMatch(halo,/ctx\.putImageData\(/);
    // The exact Projector border and its header divider now live in the
    // shared optical chassis; page-specific borders remain in this owner.
    const chassis=file("components/ProjectorPanelFrame.qml");
    const creation=file("widgets/CreationStationSurface.qml");
    const music=file("widgets/MusicCreationStationSurface.qml");
    assert.match(widget,/ProjectorPanelFrame\s*\{\s*id: prismFrame/);
    assert.match(creation,/ProjectorPanelFrame\s*\{/);
    assert.match(music,/CreationStationSurface\s*\{/);
    assert.match(chassis,/borderWidth: 1/);
    assert.match(chassis,/borderVisible: false/);
    assert.match(chassis,/property bool flameSpectrum:false/);
    assert.match(chassis,/border\.width: frame\.borderWidth/);
    assert.match(chassis,/border\.color: frame\.borderColor/);
    assert.match(chassis,/objectName: "projectorFamilyOuterGlow"\s*flameMode:frame.flameSpectrum\s*parent: frame\s*anchors.fill: parent\s*z: -1/);
    assert.match(chassis,/objectName: "projectorFamilyInnerGlow"\s*flameMode:frame.flameSpectrum\s*parent: frame\.contentItem/);
    assert.equal((chassis.match(/PrismBorderGlow\s*\{/g)||[]).length,3);
    assert.equal((widget.match(/PrismBorderGlow\s*\{/g)||[]).length,4);
    assert.equal((chassis.match(/divider: true/g)||[]).length,1);
    assert.equal((widget.match(/divider: true/g)||[]).length,2);
    const soulDivider=widget.slice(widget.indexOf('objectName: "prismSoulModeDivider"'),widget.indexOf("id: prismBody"));
    assert.match(soulDivider,/visible: !root.indexOpen && root.helpPage === "soul"/);
    assert.match(soulDivider,/color: Colors.cyan/);
    assert.match(soulDivider,/PrismBorderGlow\s*\{ anchors.fill: parent; divider: true \}/);
    assert.match(file("components/qmldir"),/PrismBorderGlow 1.0 PrismBorderGlow.qml/);
});

test("ordinary buttons keep their own glow rules; only structure and text use Prism",()=>{
    const header=widget.slice(widget.indexOf("id: projectorTitle"),widget.indexOf("id: projectorBody"));
    assert.doesNotMatch(header,/(?:softGlowEnabled|wideGlowEnabled|perimeterGlowEnabled)\s*:/);
    assert.equal((header.match(/PrismBorderGlow\s*\{/g)||[]).length,1);
    const badge=header.slice(header.indexOf("id: prismSourceIndicator"),header.indexOf("id: projectorIndexControl"));
    assert.match(badge,/border.width: 1/);
    assert.match(badge,/border.color: Colors.white/);
    assert.match(badge,/PrismBorderGlow \{ anchors.fill: parent \}/);
    assert.match(header,/PrismTextGlow \{ labelItem: prismTitleText \}/);
    assert.match(badge,/PrismTextGlow \{ labelItem: prismSourceText/);
    const glow=file("components/PrismTextGlow.qml");
    assert.match(glow,/Artwork\.prismGeometry\(\)/);
    assert.match(glow,/recipe\.spectrumStops/);
    assert.match(glow,/c\.strokeText\(text,x,y\)/);
    assert.match(glow,/metrics\.elidedText/);
    assert.doesNotMatch(glow,/\b(?:Timer|Process|ShaderEffectSource)\s*\{/);
    assert.match(file("components/qmldir"),/PrismTextGlow 1.0 PrismTextGlow.qml/);
});

test("Prism grows upward from Trash's shared bottom baseline",()=>{
    assert.match(widget,/frameBottomClearance: Math\.max\(0, fullHeightReserve - chassisTopY\)/);
    assert.match(widget,/top: false\s+bottom: true/);
    assert.match(widget,/defaultBottomMargin: Math\.max\(0, frameBottomClearance - bottomScreenGap\)/);
    assert.match(widget,/positionBottom: manualPositionActive \? resolvedPosition\.bottom : defaultBottomMargin/);
    assert.match(widget,/bottom: root\.positionBottom/);
    assert.match(widget,/height: root\.frameHeight/);
    assert.match(shell,/chassisTopY: 80/);
    const reserve=165, top=80, bottom=reserve-top;
    assert.equal(bottom,85);
    for(const screenHeight of [900,1080,1440,2000])
        for(const targetHeight of [790,1020,1345]) {
            const h=Math.min(targetHeight,screenHeight-reserve);
            assert.ok(screenHeight-bottom-h>=top);
        }
});

test("reload is a visible disabled shared control with no fake refresh",()=>{
    assert.match(widget,/reloadSupported: true/);
    assert.match(widget,/reloadAvailable: false/);
    assert.match(widget,/managedReloadUnavailableOpacity: 0.80/);
    assert.match(widget,/Reload Prism index not yet available/);
    assert.doesNotMatch(widget,/onManagedReloadRequested\s*:/);
    assert.doesNotMatch(widget,/onReloadRequested\s*:/);
    assert.doesNotMatch(widget,/\b(?:Process|FileView|Http|Timer)\s*\{/);
});

test("diagnostics button opens and closes an actual index within this widget",()=>{
    assert.match(widget,/DiagnosticsDockButton\s*\{/);
    assert.match(widget,/diagnosticsOpen: root\.indexOpen/);
    assert.match(widget,/onToggleRequested: root\.indexOpen = !root\.indexOpen/);
    assert.match(widget,/objectName: "prismPlacementIndex"/);
    assert.match(widget,/visible: root\.helpPage === "prism" && root\.indexOpen/);
    assert.match(widget,/onMenuOpenChanged: if \(!menuOpen\) \{\s*indexOpen = false;/);
    assert.match(widget,/model: root\.registeredLocations/);
    assert.match(widget,/text: modelData\.name/);
    assert.match(widget,/text: modelData\.location/);
    assert.match(widget,/text: modelData\.definitions/);
});

test("placement index includes exactly the currently installed Prism contexts",()=>{
    assert.match(widget,/import "\.\.\/services\/prism\/PrismIndex\.js" as PrismIndex/);
    assert.match(widget,/PrismIndex\.registered\(\)/);
    const entries=context.registered();
    assert.equal(entries.length,1);
    assert.equal(entries[0].id,"soul-popup");
    assert.equal(entries[0].source,"components/SoulPopup.qml");
    assert.equal(entries[0].definitions,0);
    assert.ok(fs.existsSync(path.join(repo,entries[0].source)));
    assert.match(shell,/ProjectorDock\s*\{/);
    assert.match(shell,/ProjectorW\s*\{/);
    const changed=context.registered();
    changed[0].name="NOT THE REGISTERED VALUE";
    assert.equal(context.registered()[0].name,"SOUL // INFORMATION");
    assert.doesNotMatch(widget,/\b(?:serviceAvailable|healthReady|isLive|scanRunning)\s*:/);
});

test("Projector owns global navigation and retains Prism references under its Prism section",()=>{
    assert.match(widget,/property string helpPage: "overview"/);
    assert.match(widget,/\{ id: "overview", label: "OVERVIEW" \},\s*\{ id: "hologram", label: "HOLOGRAM" \},\s*\{ id: "light", label: "LIGHT" \},\s*\{ id: "prism", label: "PRISM" \},\s*\{ id: "soul", label: "SOUL" \}/);
    const nav=widget.slice(widget.indexOf("id: prismMainModes"),widget.indexOf('objectName: "prismSoulModeDivider"'));
    assert.match(nav,/model: root\.helpModes/);
    assert.match(nav,/selected: !root\.indexOpen && root\.helpPage === modelData\.id/);
    assert.match(nav,/onTriggered: root\.selectHelpPage\(modelData\.id\)/);
    assert.match(widget,/selectPrismHelpPage\(page\)/);
    assert.match(widget,/id: prismSubModes/);
    assert.match(widget,/visible: root\.helpPage === "prism"/);
    assert.match(widget,/item\.page = Qt\.binding\(\(\) => root\.helpPage === "soul" \? "soul" : root\.prismHelpPage\)/);
    assert.match(widget,/if\(!ref \|\| Knowledge\.KnowledgeExecution\.busy \|\| prismHelpContent\.knowledgeBusy\) return false;/);
    assert.match(widget,/widgetName: "PROJECTOR"/);
    assert.match(widget,/ProjectorLanding\s*\{[\s\S]*?id: projectorLanding[\s\S]*?anchors.fill: parent[\s\S]*?visible: root.helpPage !== "prism" && root.helpPage !== "soul"[\s\S]*?page: root.helpPage[\s\S]*?structuralColor: root.projectorBorderColor/);
    const landing=file("widgets/ProjectorLanding.qml");
    assert.match(landing,/PROJECTOR coordinates the system-wide presentation layers/);
    assert.match(landing,/NOT CONNECTED \/\/ NO BACKEND OR GLOBAL SETTING IS CHANGED/);
    const help=file("widgets/PrismHelpContent.qml");
    assert.match(help,/help\.page === "syntagma"/);
    assert.match(help,/help\.page === "atlas"/);
    assert.match(help,/PrismKnowledgeReader\s*\{[\s\S]*?rules: true[\s\S]*?visible: help\.page === "syntagma"/);
    assert.match(help,/help\.atlasZones\.slice\(0, 3\)/);
    assert.match(help,/help\.atlasZones\.slice\(3, 6\)/);
    assert.doesNotMatch(help,/\b(?:Process|FileView|PanelWindow|MouseArea|Timer)\s*\{/);
});
test("Atlas maps mounted shell groups in their actual order, not Prism installation status",()=>{
    const atlas=vm.createContext({});
    vm.runInContext(file("services/prism/PrismAtlas.js").replace(/^\s*\.pragma library\s*/,""),atlas);
    const zones=atlas.mapZones();
    assert.deepEqual(Array.from(zones,z=>z.id),["top-left","top-center","top-right","bottom-left","bottom-center","bottom-right"]);
    const bounds=[
        ["// ===== LEFT MODULES","// ===== CENTER MODULE"],
        ["// ===== CENTER MODULE","// ===== RIGHT MODULES"],
        ["// ===== RIGHT MODULES","// ===== BOTTOM-CENTER SYSTEM TRAY"],
        ["// ===== BOTTOM UTILITIES","// ===== POWER"],
        ["// ===== BOTTOM-CENTER SYSTEM TRAY","// ===== BOTTOM UTILITIES"],
        ["// ===== POWER",null]
    ];
    const seen=new Set();
    for(let i=0;i<zones.length;i++){
        const [start,end]=bounds[i];
        const from=shell.indexOf(start),to=end?shell.indexOf(end):shell.length;
        assert.ok(from>=0&&to>from,zones[i].id);
        const group=shell.slice(from,to);
        let last=-1;
        for(const entry of zones[i].entries){
            // Keep the public help key stable after the App Control
            // window moved out of the eagerly parsed shell.
            let pos;
            if(entry.mount==="AppControlW"){
                pos=group.search(/\bApplauncher\s*\{/);
                assert.match(group,/Applauncher\s*\{[\s\S]*?appControlWindow: appControlHost/);
                assert.match(group,/AppControlColdHost\s*\{\s*id: appControlHost\s*sourceUrl: Qt\.resolvedUrl\("widgets\/AppControlShellMount.qml"\)/);
                assert.match(file("widgets/AppControlShellMount.qml"),/AppControlW\s*\{[\s\S]*?owner: appControlWindow\s+widgetId: "appcontrol"/);
                assert.doesNotMatch(group,/\bAppControlW\s*\{/);
            }else pos=group.search(new RegExp("\\b"+entry.mount+"\\s*\\{"));
            assert.ok(pos>last,entry.mount+" is mounted in source order");
            assert.ok(!seen.has(entry.mount),entry.mount+" is unique");
            seen.add(entry.mount);
            last=pos;
        }
    }
    assert.equal(seen.size,27);
    assert.deepEqual(Array.from(zones[4].entries,e=>e.mount),["Tray","TomographDock","ProjectorDock","CreationStationDock","MusicCreationStationDock","SoulDock","CredenzaDock"]);
    const copy=atlas.mapZones();
    copy[0].entries[0].name="EDIT";
    assert.equal(atlas.mapZones()[0].entries[0].name,"APP CONTROL");
    assert.equal(context.registered().length,1,"Atlas does not fabricate contextual Prism registrations");
});

test("Atlas is a functional guide with normal navigation buttons, not just a dock schematic",()=>{
    const help=file("widgets/PrismHelpContent.qml");
    assert.match(help,/property bool showLocations: false/);
    assert.match(help,/property string guideKey: ""/);
    assert.match(help,/labelText: "GUIDE"/);
    assert.match(help,/labelText: "LOCATIONS"/);
    assert.match(help,/label: guideRow\.modelData\.title/);
    assert.match(help,/onLeftClicked: help\.openGuide\(guideRow\.modelData\.key\)/);
    assert.match(help,/onLeftClicked: help\.openGuide\(modelData\.mount\)/);
    assert.match(help,/model: help\.selectedGuide \? help\.selectedGuide\.related : \[\]/);
    assert.match(help,/onLeftClicked: help\.openGuide\(modelData\)/);
    assert.match(help,/BackDaggerButton\s*\{[\s\S]*?objectName: "prismAtlasBack"[\s\S]*?onBackRequested: help\.backGuide\(\)/);
    assert.match(help,/text: "HOW TO GET THERE"/);
    assert.match(help,/text: "CONNECTED FEATURES"/);
    assert.doesNotMatch(help,/(?:softGlowEnabled|wideGlowEnabled|perimeterGlowEnabled)\s*:/);
    assert.doesNotMatch(help,/\b(?:Process|FileView|PanelWindow|MouseArea|Timer)\s*\{/);
    const atlas=vm.createContext({});
    vm.runInContext(file("services/prism/PrismAtlas.js").replace(/^\s*\.pragma library\s*/,""),atlas);
    const rows=atlas.guideEntries();
    assert.equal(rows.length,27);
    assert.ok(!atlas.mapZones()[2].entries.some(e=>e.mount==="Bluetooth"),"no phantom standalone Bluetooth launcher");
    assert.equal(atlas.guideFor("Bluetooth").path,"TOP DOCK > NETWORK > BLUETOOTH");
    assert.ok(atlas.guideFor("Network").related.includes("Bluetooth"));
    assert.match(file("widgets/NetworkW.qml"),/\{id:"bluetooth",label:"Bluetooth"\}/);
    for (const mount of ["CreationStationDock","MusicCreationStationDock","SoulDock"])
        assert.ok(atlas.guideFor(mount),mount+" real mounted workshop guide");
    assert.ok(atlas.guideFor("TomographDock"));
    assert.ok(atlas.guideFor("CredenzaDock"));
    const px7=atlas.guideFor("px7-formats");
    assert.ok(atlas.guideFor("Mediaplayer").related.includes("px7-formats"));
    assert.ok(px7.related.includes("Mediaplayer"));
    assert.match(px7.path,/OPEN PX-7 > TOP-RIGHT SCREEN > FORMATS/);
    assert.match(px7.detail,/Examples are not loaded media/);
    assert.match(px7.detail,/AAC-LC DataPlay capture\/playback/);
    assert.match(px7.detail,/neither CD-R size implies physical optical burning/);
    assert.match(px7.detail,/MIDI event files, M3U\/PLS reference lists/);
    assert.match(file("widgets/MediaDeckW.qml"),/prismExplanation: "[^"\n]*click FORMATS[^"\n]*PX-7 FORMATS/);
    for(const row of rows){
        assert.ok(row.key&&row.title&&row.purpose&&row.path&&row.detail);
        for(const key of row.related) assert.ok(atlas.guideFor(key));
    }
    assert.equal(atlas.guideFor("not-a-guide"),null);
    assert.equal(atlas.guideFor("__proto__"),null);
    assert.ok(atlas.guideFor("AppControlW").related.includes("app-kill"));
    assert.ok(atlas.guideFor("app-kill").related.includes("cpu-kill"));
    assert.ok(atlas.guideFor("CpuPlusW").related.includes("cpu-kill"));
    assert.ok(atlas.guideFor("cpu-kill").related.includes("app-kill"));
    assert.match(atlas.guideFor("ForestW").purpose,/assistant/);
    assert.match(atlas.guideFor("HospitalW").purpose,/worker assignments/);
    assert.match(atlas.guideFor("ProjectorDock").detail,/global presentation manager/);
    const copy=atlas.guideFor("app-kill");
    copy.related.length=0;
    assert.ok(atlas.guideFor("app-kill").related.length>0);
    assert.match(file("widgets/CpuPlusW.qml"),/collectionSource: KillBackend\.KillStore/);
    assert.match(file("widgets/cpuplus/CpuPlusKillWorkspace.qml"),/TaskManagerView\s*\{/);
    assert.match(file("widgets/appcontrol/AppControlTaskHost.qml"),/controller\.killModeIndex/);
});

test("Soul header opens contextual Prism help locally and never toggles Projector",()=>{
    const popup=file("components/SoulPopup.qml");
    const info=file("widgets/appcontrol/ProcessInformationPanel.qml");
    assert.match(popup,/PrismButton\s*\{/);
    assert.match(popup,/objectName: "soulPopupPrism"/);
    assert.match(popup,/available: root\.visible/);
    assert.match(popup,/selected: root\.prismHelpOpen/);
    assert.match(popup,/onLeftClicked: root\.prismHelpOpen = !root\.prismHelpOpen/);
    assert.match(popup,/active: root\.visible && root\.prismHelpOpen/);
    assert.match(popup,/objectName: "contextualPrismHelp"/);
    assert.match(file("components/PrismContext.js"),/NO CONTEXT-SPECIFIC DEFINITIONS YET/);
    assert.match(popup,/onVisibleChanged: if \(!visible\) \{\s*trayClearFocus\(\);\s*traySoulHelpOpen = false;\s*closePrismHelp\(\);\s*\}/);
    assert.match(popup,/onCloseRequested: if \(!root\.closePrismHelp\(\)\) root\.closeRequested\(\)/);
    assert.doesNotMatch(popup,/PrismPopupRoute/);
    assert.doesNotMatch(shell,/PrismPopupRoute/);
    assert.match(file("components/TesseractMenu.qml"),/if \(!descendantOpen\) return closePrismHelp\(\)/);
    assert.doesNotMatch(file("components/qmldir"),/PrismPopupRoute/);
    assert.ok(popup.indexOf("PrismButton {")<popup.indexOf("ResizeCubeButton {"));
    assert.match(popup,/parent.width - prism.width - parent.spacing - \(cube.visible \? cube.width \+ parent.spacing : 0\)\s*- \(root.trayBackOwnsClose \? 0 : close.width \+ parent.spacing\)/);
    assert.match(popup,/Math.round\(header.height \* 12 \/ 56\)/);
    assert.match(popup,/Math.round\(header.height \* 6 \/ 56\)/);
    assert.match(popup,/Math.round\(header.height \* 8 \/ 56\)/);
    assert.match(popup,/Math.round\(header.height \* 2 \/ 56\)/);
    assert.match(popup,/y: headerDivider.y \+ headerDivider.height \+ root.bodyGap/);
    assert.match(info,/2 \* inset \+ headerHeight \+ bodyGap \+ 4 \* gap/);
});


test("DW7d.4b mounted Projector has one shared header and keeps spatial authority",()=>{
    assert.match(shell,/\bProjectorW\s*\{/);
    assert.doesNotMatch(shell,/\bPrismW\s*\{/);
    assert.equal((widget.match(/\bProjectorPanelFrame\s*\{/g)||[]).length,1);
    assert.match(file("components/ProjectorPanelFrame.qml"),/\bWindowPanelFrame\s*\{/);
    assert.match(widget,/managed: true/);
    assert.match(widget,/readonly property bool tesseractOpen: prismFrame.managedManagementOpen/);
    assert.match(widget,/onManagedCloseRequested: root.requestClose\(true\)/);
    assert.match(widget,/onManagedObservationRequested: \{/);
    assert.match(widget,/onManagedGeometrySaveRequested: replaceOtherOutput =>/);
    assert.match(widget,/managedTitleDragSubmit: \(operation,args\)=>root\.submitSpatial\(operation,args\)/);
    assert.match(file("components/WindowPanelFrame.qml"),/enabled:panelFrame\.managedTitleInteractionAvailable&&panelFrame\.managedTitleDragSupported/);
    assert.match(widget,/root.submitSpatial\("preset", \{output: output, horizontal: horizontal, vertical: vertical\}\)/);
    assert.match(widget,/geometryStore.save\("prism",/);
    assert.match(widget,/if \(!prismFrame.dismissMenus\(\) && !prismHelpContent.closeDescendant\(\)\)/);
    assert.match(widget,/managedBodyItem: projectorBody\s+Item\s*\{\s*id: projectorBody/);
    const mountedBody=widget.slice(widget.indexOf("id: projectorBody"),widget.indexOf("id: prismMainModes"));
    assert.match(mountedBody,/parent: prismFrame\.managedBodyHost/);
    assert.match(mountedBody,/\by: 0\b/);
    assert.match(mountedBody,/height: parent \? Math\.max\(0, prismFrame\.contentItem\.height - prismFrame\.managedBodyTop\) : 0/);
    assert.doesNotMatch(mountedBody,/\bz:\s*-/);
    const frame=file("components/WindowPanelFrame.qml");
    assert.match(frame,/managedBodyHost: managedChrome\.item \? managedChrome\.item\.bodyItem : null/);
    assert.doesNotMatch(widget,/\b(?:TesseractMenu|SoulPopup|SoulButton|PrismButton)\s*\{/);
    const chrome=file("components/WidgetChrome.qml");
    assert.match(chrome,/readonly property Item bodyItem: body/);
    assert.match(chrome,/id: body\s+x: root\.inset\s+y: divider\.y \+ divider\.height \+ root\.bodyGap/);
    const body=chrome.match(/function allocateResponsiveHeader\([^)]*\) \{([\s\S]*?)\n    \}/);
    assert.ok(body);
    const allocate=new Function("available","gap","reserve","mandatoryWidths","contextWidths","accessoryMin","accessoryMax",body[1]);
    for(const width of [260,300,349,432,560,760])for(const index of [false,true]){
        const result=allocate(width-24,4,64,index?[34,35,38,34]:[34,35,34],[32,34],48,index?94:0);
        assert.ok(result.minimumFits&&result.titleWidth>=64);
        assert.ok(result.accessoryWidth===0||result.accessoryWidth>=48&&result.accessoryWidth<=94);
    }
});

test("each Prism header opens a physical child surface with its own page and controls",()=>{
    const popup=file("components/SoulPopup.qml");
    const chrome=file("components/WidgetChrome.qml");
    const ctx=vm.createContext({});
    vm.runInContext(file("components/PrismContext.js").replace(/^\s*\.pragma library\s*/,""),ctx);
    const first=ctx.initial("PROJECTOR","White edge identifies Projector.",false,[]);
    assert.equal(first.title,"PROJECTOR");
    assert.equal(first.text,"White edge identifies Projector.");
    assert.equal(first.rows.length,0);
    assert.equal(ctx.initial("UNKNOWN","",false,[]).text,"NO CONTEXT-SPECIFIC DEFINITIONS YET");
    assert.ok(ctx.initial("TESSERACT","",true,[]).rows.some(r=>r.token==="magenta"));
    let page=first;
    for(const key of ["reader","palette","relationships","limits"]){
        const parent=page;
        page=ctx.next(parent);
        assert.notEqual(page,parent);
        assert.equal(page.key,key);
        assert.ok(page.rows.length>0);
    }
    for(let i=0;i<64;i++)page=ctx.next(page);
    assert.match(page.text,/No further distinct authored definition/);
    assert.match(popup,/import "PrismContext\.js" as PrismContext/);
    assert.equal((popup.match(/\bPrismButton\s*\{/g)||[]).length,1,"only the standard header Prism");
    assert.equal((popup.match(/\bResizeCubeButton\s*\{/g)||[]).length,1);
    assert.equal((popup.match(/\bCrossCloseButton\s*\{/g)||[]).length,1);
    assert.doesNotMatch(popup,/recursiveContextPrism|recursiveContextBack|property var frames|reader\.deeper/);
    assert.match(popup,/source: active \? Qt.resolvedUrl\("SoulPopup.qml"\) : ""/);
    assert.match(popup,/parent: root.prismStackHost \? root.prismStackHost : stackViewport.contentItem/);
    assert.match(popup,/child.prismPage = Qt.binding\(\(\) => root.displayedPrismPage\s*\? PrismContext.next\(root.displayedPrismPage\)/);
    assert.match(popup,/y: root.prismStackHost \? root.prismStackTop \+ root.prismHeaderClearance : 0/);
    assert.match(popup,/child.prismDepth = root.prismDepth \+ 1/);
    assert.match(popup,/child.open = true/);
    assert.match(popup,/if \(visible && prismHelpLoader.item && prismHelpLoader.item.closePrismHelp\(\)\) return true/);
    assert.match(popup,/function onCloseRequested\(\) \{ root.prismHelpOpen = false \}/);
    assert.match(chrome,/id: prismInformation[\s\S]*?prismContextSurface: true/);
    assert.doesNotMatch(chrome,/onPrismHelpOpenChanged: if \(!prismHelpOpen\) root.prismOpen = false/);
    assert.match(chrome,/if \(!prismPart\.instance\?\.closePrismHelp\(\)\) prismOpen = false/);
    assert.match(chrome,/if \(soulPart\.instance\?\.closePrismHelp\(\)\) return true/);
    assert.doesNotMatch(popup,/\b(?:PanelWindow|Process|Timer)\s*\{/);
    for(const span of [0,80,180,280,292,310,432,760,1920])
    for(const left of [0,18,140])
    for(const center of [0,span/2,span-40,span])
    for(let level=0;level<3;level++){
        const a=ctx.childGeometry(span,left,center,level);
        assert.ok(a.x>=left && a.width>=0 && a.x+a.width<=left+span+1e-8);
        if(level===2){assert.equal(a.x,left);assert.equal(a.width,span);}
        const h=ctx.childHeight(span,level);
        assert.ok(h>=160 && h<=Math.max(160,span));
    }
    let parent={x:0,width:742};
    for(let depth=0;depth<64;depth++){
        const child=ctx.childGeometry(parent.width,parent.x,parent.width-60,0);
        assert.ok(child.width>=280);
        assert.ok(child.x>=parent.x && child.x+child.width<=parent.x+parent.width+1e-8);
        parent=child;
    }
});


test("Apollo Console title is the existing CPU owner and not a renamed metric or spatial identity",()=>{
    const cpu=fs.readFileSync(path.join(__dirname,"../../widgets/CpuPlusW.qml"),"utf8");
    const shell=fs.readFileSync(path.join(__dirname,"../../shell.qml"),"utf8");
    assert.match(cpu,/readonly property string displayName: "APOLLO CONSOLE"/);
    assert.match(cpu,/widgetName: cpuPlusWindow\.displayName/);
    assert.match(cpu,/widgetHeading: cpuPlusWindow\.displayName/);
    assert.match(shell,/widgetId: "cpu"\s+displayName: cpuPlusWindow\.displayName/);
});
