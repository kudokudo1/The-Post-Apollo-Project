const {test}=require("node:test");
const assert=require("node:assert/strict");
const fs=require("node:fs");
const path=require("node:path");
const file=p=>fs.readFileSync(path.resolve(__dirname,"../..",p),"utf8");
test("Tesseract management is opt-in and uses the one existing pointer owner",()=>{
    const a=file("components/ActionButton.qml"), c=file("components/ResizeCubeButton.qml");
    assert.match(a,/property bool leftHoldEnabled: false/);
    assert.match(a,/holdConsumed = true;\s*actionButton.leftHeld/);
    assert.match(a,/if \(holdConsumed \|\| !actionButton.interactive\)/);
    assert.match(c,/property bool managementEnabled: false/);
    assert.match(c,/Qt.LeftButton \| Qt.RightButton \| Qt.MiddleButton : Qt.LeftButton/);
    assert.match(c,/onLeftClicked:.*resizeStepRequested\(1\)/);
    assert.match(c,/onRightClicked:.*resizeStepRequested\(-1\)/);
    assert.match(c,/mouseEvent.button === Qt.MiddleButton\)\s*menuRequested\(\)/);
    assert.match(c,/onLeftHeld:.*menuRequested\(\)/);
    assert.match(c,/Math.abs\(wheelRemainder\) >= 120/);
    assert.doesNotMatch(c,/MouseArea\s*\{/);
});
test("Tesseract menu inherits process-information chassis without invented state",()=>{
    const m=file("components/TesseractMenu.qml"), p=file("widgets/ProjectorW.qml");
    assert.match(m,/^SoulPopup\s*\{/m);
    assert.match(m,/SoulPopupText\s*\{/);
    assert.match(m,/currentValue: root.dimensionSliderValue/);
    assert.match(m,/return setLocalSize\(index\)/);
    assert.match(m,/property bool resizeParent: false/);
    assert.match(m,/not connected for this widget yet/);
    assert.doesNotMatch(m,/\b(?:Process|FileView|PanelWindow)\s*\{/);
    assert.match(p,/visible: root.menuOpen/);
    assert.match(p,/readonly property bool tesseractOpen: prismFrame.managedManagementOpen/);
    assert.match(p,/if \(!prismFrame.dismissMenus\(\) && !prismHelpContent.closeDescendant\(\)\)/);
    assert.match(p,/TasksChassisPolicy.levels.indexOf\(level\) >= 0/);
    assert.match(file("components/qmldir"),/TesseractMenu 1.0 TesseractMenu.qml/);
});

test("Tesseract V2 uses shared STEP hardware and contextual Soul help",()=>{
    const m=file("components/TesseractMenu.qml"), s=file("components/SoulPopup.qml");
    assert.match(m,/SelectorSlider\s*\{/);
    assert.match(m,/selectorProfile: "step"/);
    assert.match(m,/horizontalStepPresentation: true/);
    assert.match(m,/rotation: 90/);
    assert.match(m,/valueStep: 1/);
    assert.match(m,/SoulButton\s*\{/);
    assert.match(m,/visible: !root\.trayPhysicalManagement && help.informationOpen/);
    assert.match(s,/id: headerDivider/);
    assert.match(s,/property bool headerManagementEnabled: false/);
    assert.match(s,/onLeftClicked: if \(!root.headerManagementEnabled\) root.cycleSize\(\)/);
});
test("nested menus load lazily, manage their immediate owner and share a scrollable stack",()=>{
    const m=file("components/TesseractMenu.qml"), p=file("widgets/ProjectorW.qml"), s=file("components/SoulPopup.qml");
    assert.match(m,/active: root.visible && root.descendantOpen/);
    assert.match(m,/source: active \? Qt.resolvedUrl\("TesseractMenu.qml"\) : ""/);
    assert.match(m,/parent: root.stackHost \? root.stackHost : stackViewport.contentItem/);
    assert.match(m,/child.hostLeft = Qt.binding\(\(\) => root.stackHost \? root.x : 0\)/);
    assert.match(m,/child.hostWidth = Qt.binding\(\(\) => root.stackHost \? root.width : stackViewport.width\)/);
    assert.match(m,/child.launchCenterX = Qt.binding\(\(\) => root.managementButtonCenterX/);
    assert.match(s,/managementButtonCenterX: header.x \+ \(cube.visible \? cube.x \+ cube.width \/ 2 : header.width \/ 2\)/);
    assert.match(file("components/WidgetChrome.qml"),/launchCenterX: root\.contextualMenuHost \? root\.contextualMenuHost.width \/ 2\s*: header.x \+ cube.parent.x \+ cube.x \+ cube.width \/ 2/);
    assert.match(m,/anchors.leftMargin: 18/);
    assert.match(m,/placement: "left"/);
    assert.match(m,/child.hostHeight = Qt.binding\(\(\) => Math.max\(child.headerClearance \+ 64, child.stackHeight\)\)/);
    assert.match(m,/child.compactTop = Qt.binding\(\(\) => root.stackHost \? root.y \+ root.headerClearance : 0\)/);
    assert.match(m,/child.expandedTop = Qt.binding\(\(\) => child.compactTop\)/);
    assert.match(m,/contentHeight: Math.max\(height, root.descendantExtent\)/);
    assert.match(m,/autoHide: false/);
    assert.doesNotMatch(m,/root.height >= 360/);
    assert.match(file("components/WidgetChrome.qml"),/if \(!delta \|\| sizeIndex < 0\) return false/);
    assert.match(s,/selectedFillColor: root.headerManagementEnabled \? Colors.black : Colors.yellow/);
    assert.match(s,/washSafePerimeter: true\s+wideGlowEnabled: false/);
    assert.match(m,/child.sizeOptions = Qt.binding\(\(\) => root.surfaceSizes\)/);
    assert.match(m,/child.currentSize = Qt.binding\(\(\) => root.surfaceSizes\[root.sizeLevel\].id\)/);
    const nestedOwner=m.slice(m.indexOf("target: nestedLoader.item"),m.indexOf("id: viewportHost"));
    assert.match(nestedOwner,/root.setLocalSize\(root.surfaceSizes.findIndex/);
    assert.doesNotMatch(nestedOwner,/root.sizeRequested\(/);
    assert.match(m,/width: embeddedViewport \? hostWidth : horizontalAllocation.width/);
    assert.match(m,/x: embeddedViewport \? hostLeft : horizontalAllocation.x/);
    assert.match(m,/fullTop: compactTop/);
    assert.match(m,/maximumHeight: Math.max\(0, hostHeight - \(stackHost \? 0 : fullTop\)\)/);
    assert.match(m,/y: Math.max\(compactTop, sizeLevel === 2 \? fullTop/);
    assert.match(s,/sizeLevel === 2 \? availableHeight/);
    assert.match(m,/nestedLoader.item.closeDescendant\(\)/);
    assert.match(m,/onVisibleChanged: if \(!visible\) descendantOpen = false/);
    assert.match(p,/width: root.frameWidth/);
    assert.match(p,/height: root.frameHeight/);
});

test("position controls are opt-in and route only to the immediate owner",()=>{
    const m=file("components/TesseractMenu.qml"), p=file("widgets/ProjectorW.qml");
    assert.match(m,/property bool positionSupported: false/);
    assert.match(m,/property bool positionAvailable: false/);
    assert.match(m,/TesseractPositionField\s*\{/);
    assert.match(m,/onMoveRequested:\(original,x,y\)=>root.positionMoveRequested\(original,x,y\)/);
    assert.doesNotMatch(m,/label: "TOP L"/);
    assert.match(m,/onLeftClicked: root.positionResetRequested\(\)/);
    assert.match(m,/available:root.positionSupported&&root.positionAvailable&&root.ownerControlsActive&&!root.positionLocked/);
    assert.match(m,/label: "RESET TO DOCK"/);
    assert.doesNotMatch(m,/child\.position(?:Supported|Available|Requested|ResetRequested)/);
    assert.match(p,/positionSupported: true/);
    assert.match(p,/geometryArea: root.positionArea/);
    assert.match(p,/root.submitSpatial\("preset", \{/);
    assert.match(p,/target.ok && requestPosition\(target.x, target.y\)/);
    assert.match(p,/if \(prismFrame.managedManagementOwnerActive\) root.submitSpatial\("reset", \{\}\)/);
});

test("lock controls reflect owner state and leave nested management independent",()=>{
    const m=file("components/TesseractMenu.qml"), p=file("widgets/ProjectorW.qml");
    assert.match(m,/property bool lockSupported: false/);
    assert.match(m,/enabledSlider: validStepDomain && root.dimensionEnabled/);
    assert.match(m,/available:root.positionSupported&&root.positionAvailable&&root.ownerControlsActive&&!root.positionLocked/);
    assert.match(m,/available: root.positionCustom .* !root.positionLocked/);
    assert.match(m,/root.locksRequested\(requested, root.dimensionLocked\)/);
    assert.match(m,/root.locksRequested\(root.positionLocked, requested\)/);
    assert.doesNotMatch(m,/label: .*LOCK BOTH/);
    assert.match(m,/LockButton\s*\{\s*id: dimensionLock/);
    assert.match(m,/LockButton\s*\{\s*id: positionLock/);
    assert.match(m,/SaveButton\s*\{\s*id: geometrySave/);
    assert.match(m,/onSaveRequested: root.geometrySaveRequested\(root.persistenceDeferred\)/);
    assert.ok(m.indexOf("id: dimensionLock") < m.indexOf("id: help") && m.indexOf("id: help") < m.indexOf("id: geometrySave"));
    assert.doesNotMatch(m,/child\.(?:lockSupported|positionLocked|dimensionLocked|locksRequested)/);
    assert.match(p,/lockSupported: true/);
    assert.match(p,/positionLocked: root.positionLocked/);
    assert.match(p,/dimensionLocked: root.dimensionLocked/);
    assert.match(p,/if \(prismFrame.managedManagementOwnerActive\) root.setGeometryLocks\(lockPosition, lockDimensions\)/);
    assert.match(p,/onManagedSizeRequested: level => root.submitSpatial\("size", \{level: level\}\)/);
    assert.match(p,/managedTitleDragSubmit: \(operation,args\)=>root\.submitSpatial\(operation,args\)/);
});

test("DW1 extends canonical frame and lazily composes shared controls",()=>{
    const f=file("components/WindowPanelFrame.qml"), s=file("components/WidgetChrome.qml");
    assert.match(f,/default property alias contentData: surface.contentData/);
    assert.match(f,/property bool managed: false/);
    assert.match(f,/active: panelFrame.managed/);
    assert.match(f,/parent: surface.contentItem/);
    assert.match(f,/bodyComponent: panelFrame.managedBody/);
    for (const name of ["SoulButton","SoulPopup","PrismButton","ReloadButton","ResizeCubeButton","CrossCloseButton","TesseractMenu"]) assert.match(s,new RegExp("\\b"+name+"\\s*\\{"));
    assert.match(s,/prismContextExplanation: root.prismExplanation/);
    assert.match(s,/id: prismInformation[\s\S]*?prismContextSurface: true/);
    assert.match(s,/visible: root.reloadSupported/);
    assert.match(s,/!contextActive \|\| !geometryReady \|\| dimensionLocked/);
    assert.match(s,/currentSize: root.currentSize/);
    assert.doesNotMatch(s,/\b(?:PanelWindow|Process|FileView|Timer|WidgetGeometryStore)\s*\{/);
    assert.doesNotMatch(file("components/qmldir"),/DefaultWidgetFrame/);
});

test("DW2 uses canonical bounded position policy and owner-only requests",()=>{
    const f=file("components/WindowPanelFrame.qml"), s=file("components/WidgetChrome.qml");
    assert.match(f,/import "\.\.\/widgets\/WidgetPositionPolicy\.js" as PositionPolicy/);
    assert.match(f,/property bool positionSupported: false/);
    assert.match(f,/PositionPolicy\.preset\(geometryArea, geometryFootprint, horizontal, vertical\)/);
    assert.match(f,/PositionPolicy\.leftBottomMargins\(geometryOutput, geometryArea, geometryFootprint, target\)/);
    assert.match(f,/if \(!managed \|\| !visible \|\| !positionAvailable \|\| positionLocked\) return false/);
    assert.match(f,/managedPositionRequested\(geometryOutputName, target\.x, target\.y\)/);
    assert.match(s,/positionAvailable: root.positionAvailable/);
    assert.match(s,/if \(ownerControlsActive && root.positionSupported && root.positionAvailable && !root.positionLocked\)/);
    assert.match(s,/if \(ownerControlsActive && root.positionSupported && root.positionCustom && !root.positionLocked\)/);
    assert.doesNotMatch(f,/\b(?:PanelWindow|Process|FileView|WidgetGeometryStore)\s*\{/);
});

test("DW3 lock requests are owner-bound and independently gate geometry",()=>{
    const f=file("components/WindowPanelFrame.qml"), s=file("components/WidgetChrome.qml");
    assert.match(f,/property bool lockSupported: false/);
    assert.match(f,/property bool positionLocked: false/);
    assert.match(f,/lockPosition && !positionLocked && !positionAvailable/);
    assert.match(f,/managedLocksRequested\(lockPosition, lockDimensions\)/);
    assert.match(f,/panelFrame.positionCustom && !panelFrame.positionLocked/);
    assert.match(s,/positionLocked: root.positionLocked/);
    assert.match(s,/dimensionLocked: root.dimensionLocked/);
    assert.match(s,/lockSupported: root.lockSupported/);
    assert.match(s,/if \(ownerControlsActive && root.lockSupported\)/);
    assert.match(s,/!contextActive \|\| !geometryReady \|\| dimensionLocked/);
    assert.doesNotMatch(f,/\b(?:positionLocked|dimensionLocked)\s*=(?!=)/);
});

test("DW4 uses acknowledged lifecycle and persistence state with explicit owner requests",()=>{
    const f=file("components/WindowPanelFrame.qml"), s=file("components/WidgetChrome.qml");
    for (const source of [f,s]) {
        for (const p of ["lifecycleSupported","keepOpen","startupReopen","persistenceSupported","persistenceAvailable","persistenceDeferred"])
            assert.match(source,new RegExp("property bool "+p+": false"));
        assert.doesNotMatch(source,/\b(?:keepOpen|startupReopen)\s*=(?!=)/);
        assert.doesNotMatch(source,/\b(?:FileView|WidgetGeometryStore|Timer|Process|PanelWindow)\s*\{/);
    }
    assert.match(f,/!managed \|\| !visible \|\| !geometryReady \|\| !lifecycleSupported/);
    assert.match(f,/!persistenceAvailable \|\| typeof replaceOtherOutput !== "boolean"/);
    assert.match(f,/replaceOtherOutput !== persistenceDeferred/);
    assert.match(f,/managedGeometrySaveRequested\(replaceOtherOutput\)/);
    assert.match(s,/if \(ownerControlsActive && root.lifecycleSupported\)/);
    assert.match(s,/replaceOtherOutput === root.persistenceDeferred/);
    for (const p of ["keepOpen","startupReopen","persistenceReadout","persistenceDeferred"])
        assert.match(s,new RegExp(p+": root\\."+p));
});

test("DW5a Tomograph uses canonical managed chrome without duplicating window or body",()=>{
    const t=file("widgets/TomographW.qml"), f=file("components/WindowPanelFrame.qml"), c=file("components/WidgetChrome.qml");
    assert.match(t,/managed: true/);
    assert.match(t,/managedBodyItem: tomographBody/);
    assert.match(t,/parent: panel.managedBodyHost/);
    assert.match(f,/externalBody: panelFrame.managedBodyItem/);
    assert.match(c,/active: !root.externalBody/);
    assert.match(t,/onManagedSizeRequested: level => root.requestChassisLevel\(level\)/);
    assert.match(t,/positionLocked: root.positionLocked/);
    assert.match(t,/dimensionLocked: root.dimensionLocked/);
    assert.match(t,/if \(!menuOpen \|\| !geometryReady \|\| dimensionLocked/);
    assert.match(t,/screen.name !== output/);
    assert.match(t,/margins \{ bottom: root.effectiveBottom; left: root.effectiveLeft \}/);
    assert.doesNotMatch(t,/\b(?:TesseractMenu|CrossCloseButton|ResizeCubeButton)\s*\{/);
    assert.equal((t.match(/PanelWindow\s*\{/g)||[]).length,1);
});

test("managed chassis signals cannot shadow legacy TimeResyncPopup close signal",()=>{
    const f=file("components/WindowPanelFrame.qml"), t=file("widgets/TimeResyncPopup.qml");
    assert.match(t,/WindowPanelFrame\s*\{/);
    assert.match(t,/signal closeRequested\(\)/);
    for (const name of ["closeRequested","reloadRequested","sizeRequested","locksRequested","positionRequested","positionResetRequested","lifecycleRequested","geometrySaveRequested"]) {
        const managed="managed"+name[0].toUpperCase()+name.slice(1);
        assert.doesNotMatch(f,new RegExp("\\bsignal "+name+"\\("));
        assert.match(f,new RegExp("\\bsignal "+managed+"\\("));
    }
    assert.match(f,/onCloseRequested: panelFrame\.managedCloseRequested\(\)/);
});

test("DW5b Cherry inherits managed chrome while preserving the fixed dock and speech lifecycle",()=>{
    const c=file("modules/HyperVoice.qml");
    assert.match(c,/managed: true/);
    assert.match(c,/managedBodyItem: cherryBody/);
    assert.match(c,/parent: panel.managedBodyHost/);
    assert.match(c,/onManagedSizeRequested: level => root.requestChassisLevel\(level\)/);
    assert.match(c,/onManagedCloseRequested: root.requestClose\(true\)/);
    assert.match(c,/if \(!panel.dismissMenus\(\)\) root.requestClose\(false\)/);
    assert.match(c,/anchors \{ bottom: true; right: true \}/);
    assert.match(c,/property int dockRightMargin: 73/);
    assert.match(c,/margins \{ bottom: 10; right: root\.dockRightMargin \}/);
    assert.match(c,/Region \{ item: cherryButton \}/);
    // Reader controls now use the shared transport deck with exact captured
    // mount/run/text checks; preserve both legacy READ and actual STOP paths.
    assert.match(c,/text:action==="START"\?\(view\?view.currentText\(\):legacyDraftEditor.text\)/);
    assert.match(c,/capture.text!==\(view\?view.currentText\(\):legacyDraftEditor.text\)/);
    assert.match(c,/!deckCanStart\(view,capture.text\)/);
    assert.match(c,/seekableReaderPreferred\?speech.speakSeekable\(capture.text\):speech.speak\(capture.text\)/);
    const stop = c.match(/if \(action==="STOP"\) \{([^{}]*)\}/);
    assert.ok(stop, "shared transport STOP retains the owner-checked path");
    assert.match(stop[1], /if \(!deckCanStop\(view\)\) return false;/);
    assert.match(stop[1], /if \(view\) return retireLocalReader\(\);/);
    assert.match(stop[1], /if \(voiceSession\.active\) voiceSession\.control\("STOP", false\);\s*else speech\.stop\(\);/);
    assert.match(c,/id:legacyTransport[\s\S]*?sourceComponent:readerTransport/);
    assert.equal((c.match(/Speech\.HyperVoiceService\s*\{/g)||[]).length,1);
    assert.equal((c.match(/PanelWindow\s*\{/g)||[]).length,2);
    assert.doesNotMatch(c,/\b(?:CrossCloseButton|ResizeCubeButton|TesseractMenu)\s*\{/);
    assert.match(c,/positionSupported: true/);
    assert.match(c,/lockSupported: true/);
    assert.match(c,/screen: dockWindow.screen/);
    assert.match(c,/margins \{ bottom: root.effectiveBottom; left: root.effectiveLeft \}/);
    assert.match(c,/screen.name !== output/);
    assert.match(c,/PositionPolicy.leftBottomMargins/);
    assert.match(c,/lifecycleSupported: true/);
    assert.match(c,/persistenceSupported: !!root.geometryStore/);
});

test("DW6a optional header slots leave the standard header and owner authority intact",()=>{
    const f=file("components/WindowPanelFrame.qml"), c=file("components/WidgetChrome.qml");
    for(const [p,n] of [["managedHeaderIdentity","identity"],["managedHeaderExtras","extras"]]){
        assert.match(f,new RegExp("property Component "+p+"\\b"));
        assert.match(f,new RegExp(n+"Component: panelFrame\\."+p));
        assert.match(c,new RegExp("sourceComponent: root\\."+n+"Component"));
        assert.match(c,new RegExp("active: !!root\\."+n+"Component"));
        assert.match(c,new RegExp(n+"Slot.visible \\? "+n+"Slot.width \\+ header.spacing : 0"));
    }
    assert.match(c,/semanticColor: root.reloadColor/);
    assert.match(c,/Accessible.name: root.reloadAccessibleName/);
    for(const n of ["SoulButton","PrismButton","ResizeCubeButton","ReloadButton","CrossCloseButton"])
        assert.equal((c.match(new RegExp("\\b"+n+"\\s*\\{","g"))||[]).length,1);
});

test("DW6c external header extras retain Finance owner-scoped diagnostics anchor and five size levels",()=>{
    const f=file("components/WindowPanelFrame.qml"), c=file("components/WidgetChrome.qml"), q=file("widgets/FinanceW.qml");
    assert.match(f,/property Item managedHeaderExtrasItem/);
    assert.match(f,/externalExtras: panelFrame.managedHeaderExtrasItem/);
    assert.match(c,/active: !!root.extrasComponent && !root.externalExtras/);
    assert.match(c,/readonly property Item extrasItem: externalExtrasHost/);
    assert.match(q,/parent: financeFrame.managedHeaderExtrasHost/);
    assert.match(q,/financeDiagnosticsButton.mapToItem\(parent,/);
    assert.match(q,/FinanceChassisPolicy.financeLevels.map/);
    assert.match(q,/onManagedSizeRequested: level => root.requestChassisLevel\(level\)/);
    assert.match(q,/onManagedReloadRequested: root.refreshFinanceVisibleSource\(\)/);
    assert.doesNotMatch(q,/\b(?:ResizeCubeButton|CrossCloseButton|ReloadButton|TesseractMenu)\s*\{/);
});


test("DW7d observation is opt-in and cannot issue requests from closed, busy or descendant contexts",()=>{
    const f=file("components/WindowPanelFrame.qml"), c=file("components/WidgetChrome.qml");
    const p=file("widgets/ProjectorW.qml"), m=file("components/TesseractMenu.qml");
    for (const source of [f,c]) {
        assert.match(source,/property bool observationSupported: false/);
        assert.match(source,/property bool observationBusy: false/);
        assert.match(source,/property string observationReadout: ""/);
        assert.doesNotMatch(source,/\b(?:SwayOutputObserver|Process|Timer|FileView)\s*\{/);
    }
    for (const name of ["observationSupported","observationBusy","observationReadout"]) {
        assert.match(f,new RegExp(name+": panelFrame\\."+name));
        assert.match(c,new RegExp(name+": root\\."+name));
    }
    assert.match(c,/observationRequestAvailable: \(tesseractPart\.instance\?\.ownerControlsActive === true\)\s*&& observationSupported && !observationBusy/);
    assert.match(m,/ownerControlsActive: contextActive && open && !descendantOpen && ownerGeometryReady/);
    assert.match(c,/onObservationRequested: if \(root.observationRequestAvailable\)\s*root.observationRequested\(\)/);
    assert.match(f,/onObservationRequested: panelFrame.requestObservation\(\)/);
    assert.match(p,/if \(root.menuOpen && root.tesseractOpen && prismFrame.managedManagementOwnerActive\s*&& !observationBusy && root.outputObserver\)\s*root.outputObserver.refresh\(\)/);
    const body=f.match(/function requestObservation\(\) \{([\s\S]*?)\n    \}/);
    assert.ok(body,"actual frame guard found");
    const run=new Function("managed","visible","geometryReady","observationSupported",
        "observationBusy","managedChrome","managedObservationRequested",body[1]);
    let calls=0;
    for(const managed of [false,true])
    for(const visible of [false,true])
    for(const ready of [false,true])
    for(const supported of [false,true])
    for(const busy of [false,true])
    for(const item of [null,{observationRequestAvailable:false},{observationRequestAvailable:true}]){
        const expected=!!(managed && visible && ready && supported && !busy && item && item.observationRequestAvailable);
        const before=calls;
        assert.equal(run(managed,visible,ready,supported,busy,{item},()=>{calls++}),expected);
        assert.equal(calls-before,expected?1:0);
    }
});


test("DW7d.2 optional title replaces only the allocated heading and adds no move authority",()=>{
    const f=file("components/WindowPanelFrame.qml"), c=file("components/WidgetChrome.qml");
    assert.match(f,/property Component managedHeaderTitle/);
    assert.match(f,/titleComponent: panelFrame.managedHeaderTitle/);
    assert.match(f,/managedTitleInteractionAvailable: managed && visible\s*&& !!managedChrome.item && managedChrome.item.titleInteractionAvailable/);
    assert.match(c,/property Component titleComponent/);
    assert.match(c,/id: defaultHeading\s*ownerGlowActive: root\.contextActive\s*punctuationGlowColor:\s*root\.headingPunctuationGlowColor\s*objectName: "managedDefaultHeading"\s*visible: !titleSlot.visible/);
    assert.match(c,/sourceComponent: root.titleComponent\s*active: !!root.titleComponent\s*visible: active && status === Loader.Ready && !!item\s*width: defaultHeading.width\s*height: header.height\s*clip: true/);
    assert.match(c,/titleInteractionAvailable: contextActive && geometryReady\s*&& \(nativeTitleMoveSupported\|\|\(positionSupported && positionAvailable && !positionLocked\)\)\s*&& !tesseractOpen && !prismOpen && !root\.contextualSoulOpen\s*&& \(titleSlot.visible \? titleSlot.width > 0 : defaultHeading.visible && defaultHeading.width > 0\)\s*&& \(!responsiveHeader \|\| \(!!responsiveAllocation && responsiveAllocation.minimumFits\)\)/);
    assert.equal((c.match(/\bMouseArea\s*\{/g)||[]).length,1);
    assert.match(c,/MouseArea\s*\{\s*id: legendPointer[\s\S]*?enabled: closeLegend.visible && closeLegend.interactiveLegend && close.available[\s\S]*?onClicked: close.closeRequested\(\)/);
    assert.doesNotMatch(c,/\b(?:DragHandler|TapHandler|PanelWindow|Process)\s*\{/);
    assert.doesNotMatch(f,/\b(?:MouseArea|DragHandler|TapHandler|PanelWindow|Process)\s*\{/);
    const expr=c.match(/readonly property bool titleInteractionAvailable: ([\s\S]*?)\n    property Component extrasComponent/);
    assert.ok(expr,"actual title gate expression");
    assert.match(c,/contextualSoulOpen: useLocalTrayTools \? trayRootSoulOpen : soul\.informationOpen/);
    const fn=new Function("contextActive","geometryReady","nativeTitleMoveSupported","positionSupported","positionAvailable","positionLocked","tesseractOpen","prismOpen","root","titleSlot","defaultHeading","responsiveHeader","responsiveAllocation","return !!("+expr[1]+")");
    for(let bits=0;bits<512;bits++){
        const b=Array.from({length:9},(_,i)=>!!(bits&(1<<i)));
        for(const width of [0,64,180]){
            const expected=b[0]&&b[1]&&b[2]&&b[3]&&!b[4]&&!b[5]&&!b[6]&&!b[7]&&b[8]&&width>0;
            assert.equal(fn(...b.slice(0,2),false,...b.slice(2,7),{contextualSoulOpen:b[7]},{visible:b[8],width},{visible:false,width:0},false,null),expected);
            assert.equal(fn(...b.slice(0,2),false,...b.slice(2,7),{contextualSoulOpen:b[7]},{visible:b[8],width},{visible:false,width:0},true,null),false);
            assert.equal(fn(...b.slice(0,2),false,...b.slice(2,7),{contextualSoulOpen:b[7]},{visible:b[8],width},{visible:false,width:0},true,undefined),false);
            assert.equal(fn(...b.slice(0,2),false,...b.slice(2,7),{contextualSoulOpen:b[7]},{visible:b[8],width},{visible:false,width:0},true,{minimumFits:false}),false);
            assert.equal(fn(...b.slice(0,2),false,...b.slice(2,7),{contextualSoulOpen:b[7]},{visible:b[8],width},{visible:false,width:0},true,{minimumFits:true}),expected);
            const defaultExpected=b[0]&&b[1]&&b[2]&&b[3]&&!b[4]&&!b[5]&&!b[6]&&!b[7]&&width>0;
            const nativeExpected=b[0]&&b[1]&&!b[5]&&!b[6]&&!b[7]&&width>0;
            assert.equal(fn(...b.slice(0,2),true,...b.slice(2,7),{contextualSoulOpen:b[7]},{visible:false,width:0},{visible:true,width},false,null),nativeExpected);
            assert.equal(fn(...b.slice(0,2),false,...b.slice(2,7),{contextualSoulOpen:b[7]},{visible:false,width:0},{visible:true,width},false,null),defaultExpected);
        }
    }
});


test("DW7d.3 opt-in width allocation preserves fixed controls, title reserve and optional accessory bounds",()=>{
    const c=file("components/WidgetChrome.qml"), f=file("components/WindowPanelFrame.qml");
    assert.match(f,/property int managedHeaderTitleReserve: 0/);
    assert.match(f,/headerTitleReserve: panelFrame.managedHeaderTitleReserve/);
    assert.match(f,/headerAccessoryComponent: panelFrame.managedHeaderAccessory/);
    assert.match(c,/responsiveHeader: headerTitleReserve > 0/);
    assert.match(c,/visible: root.contextualControlsFit/);
    assert.match(c,/onContextualControlsFitChanged: if \(!contextualControlsFit\)/);
    assert.match(c,/width: root.responsiveHeader \? \(root.responsiveAllocation \? root.responsiveAllocation.titleWidth : 0\)\s*: Math.max/);
    assert.match(c,/readonly property var responsiveAllocation: allocateResponsiveHeader\(/);
    for(const name of ["headerMinimumFits","contextualControlsFit"]){
        const expression=c.match(new RegExp("readonly property bool "+name+": ([^\\n]+)"));
        assert.ok(expression);
        const evaluate=new Function("responsiveHeader","responsiveAllocation","return !!("+expression[1]+")");
        for(const value of [null,undefined]){
            assert.equal(evaluate(false,value),true);
            assert.equal(evaluate(true,value),false);
        }
        assert.equal(evaluate(true,{minimumFits:true,contextFit:true}),true);
        assert.equal(evaluate(true,{minimumFits:false,contextFit:false}),false);
    }
    const body=c.match(/function allocateResponsiveHeader\([^)]*\) \{([\s\S]*?)\n    \}/);
    assert.ok(body);
    const allocate=new Function("available","gap","reserve","mandatoryWidths","contextWidths","accessoryMin","accessoryMax",body[1]);
    for(const gap of [4,7]) for(const mandatory of [[34,34],[34,34,35],[34,34,35,38],[34,34,80]]) {
        for(const maximum of [0,94]) for(let available=0;available<=800;available++){
            const fixed=mandatory.reduce((a,v)=>a+v+gap,0);
            const pair=32+34+2*gap;
            const a=allocate(available,gap,64,mandatory,[32,34],48,maximum);
            assert.equal(a.minimumFits,available>=fixed+64);
            assert.equal(a.contextFit,available>=fixed+64+pair);
            assert.ok(a.titleWidth>=0);
            if(a.minimumFits) assert.ok(a.titleWidth>=64);
            assert.ok(a.accessoryWidth===0 || (a.accessoryWidth>=48 && a.accessoryWidth<=maximum));
            if(a.minimumFits) assert.equal(a.titleWidth+fixed+(a.contextFit?pair:0)+(a.accessoryWidth?a.accessoryWidth+gap:0),available);
            if(!a.minimumFits) assert.equal(a.accessoryWidth,0);
        }
    }
});


test("DW7d.4a semantic presets retain owner operation and header geometry defaults",()=>{
    const f=file("components/WindowPanelFrame.qml"), c=file("components/WidgetChrome.qml");
    assert.match(f,/property bool managedSemanticPresets: false/);
    assert.match(f,/managedManagementOwnerActive: managed && visible && !!managedChrome.item\s*&& managedChrome.item.managementOwnerActive/);
    assert.match(c,/managementOwnerActive: \(tesseractPart\.instance\?\.ownerControlsActive === true\)/);
    const body=f.match(/function requestPreset\(horizontal, vertical\) \{([\s\S]*?)\n    \}/);
    assert.ok(body);
    const execute=new Function("managed","visible","positionAvailable","positionLocked","presetTarget","managedSemanticPresets","managedManagementOwnerActive","geometryOutputName","managedPresetRequested","managedPositionRequested","horizontal","vertical",body[1]);
    for(let bits=0;bits<128;bits++){
        const [managed,visible,available,locked,valid,semantic,owner]=Array.from({length:7},(_,i)=>!!(bits&(1<<i)));
        const calls=[];
        const result=execute(managed,visible,available,locked,()=>({ok:valid,x:120,y:240}),semantic,owner,"OUT",(...a)=>calls.push(["preset",...a]),(...a)=>calls.push(["move",...a]),.5,1);
        const ok=managed&&visible&&available&&!locked&&valid&&(!semantic||owner);
        assert.equal(result,ok);
        assert.deepEqual(calls,ok?[semantic?["preset","OUT",.5,1]:["move","OUT",120,240]]:[]);
    }
    for(const [name,defaultValue] of [["Gap",7],["Top",12],["DividerTopGap",6],["BodyGap",10],["PopupCompactTop",-1],["PopupExpandedTop",12]]){
        const prop=name==="Gap"||name==="Top"?"managedHeader"+name:"managed"+name;
        assert.ok(f.includes("property int "+prop+": "+defaultValue));
    }
    assert.match(c,/y: root.headerTop/);
    assert.match(c,/y: header.y \+ header.height \+ root.dividerTopGap/);
    assert.equal((c.match(/compactTop: root\.contextualMenuHost \? 0 : root\.popupCompactTop/g)||[]).length,3);
    assert.equal((c.match(/expandedTop: root\.contextualMenuHost \? 0 : root\.popupExpandedTop/g)||[]).length,3);
    assert.match(c,/objectName: "managedDividerDecoration"\s*anchors.fill: parent\s*active: !!root.dividerDecoration/);
});

test("each menu slider changes its own size, not the widget or adjacent layers",()=>{
    const m=file("components/TesseractMenu.qml");
    const body=m.match(/function setLocalSize\(index\) \{([\s\S]*?)\n    \}/);
    assert.ok(body);
    const run=new Function("index","contextActive","open","surfaceSizes","sizeLevel",body[1]+"\n");
    const simulate=new Function("state","index","contextActive","open","surfaceSizes","with (state) {"+body[1]+"}");
    const sizes=[{id:"compact"},{id:"expanded"},{id:"full"}];
    const widget={sizeLevel:2}, layers=Array.from({length:8},()=>({sizeLevel:0}));
    for(const layer of layers){
        assert.equal(simulate(layer,1,true,true,sizes),true);
        assert.equal(layer.sizeLevel,1);
        assert.equal(widget.sizeLevel,2);
        assert.equal(simulate(layer,2,false,true,sizes),false);
        assert.equal(simulate(layer,2,true,false,sizes),false);
        assert.equal(simulate(layer,3,true,true,sizes),false);
        assert.equal(simulate(layer,1.5,true,true,sizes),false);
        assert.equal(layer.sizeLevel,1);
    }
    assert.match(m,/model: root.dimensionOptions/);
    assert.match(m,/maximumValue: root.dimensionSliderMaximum/);
});

test("T3 horizontal allocation follows the trigger and stays within each immediate parent",()=>{
    const m=file("components/TesseractMenu.qml");
    const body=m.match(/function horizontalGeometry\([^)]*\) \{([\s\S]*?)\n    \}/);
    assert.ok(body);
    const allocate=new Function("span","left","center","level",body[1]);
    for(const span of [0,80,180,300,382,432,560,760,1920])
    for(const left of [0,18,140,512])
    for(const center of [0,span/2,span-40,span])
    for(let level=0;level<3;level++){
        const a=allocate(span,left,center,level);
        assert.ok(a.x>=left && a.width>=0 && a.x+a.width<=left+span+1e-8);
        if(level===2) assert.deepEqual(a,{x:left,width:span});
        if(center===span) assert.ok(Math.abs(a.x+a.width-left-span)<1e-8);
    }
    let owner={x:0,width:742};
    for(let depth=0;depth<32;depth++){
        const compact=allocate(owner.width,owner.x,owner.width-50,0);
        const full=allocate(owner.width,owner.x,owner.width-50,2);
        assert.equal(full.x+full.width,owner.x+owner.width);
        assert.ok(compact.width>=300);
        owner=compact;
    }
});

test("managed Tesseracts expose every section, without granting unsupported actions", () => {
    const m = file("components/TesseractMenu.qml"), c = file("components/WidgetChrome.qml");
    assert.match(m, /property bool showUnsupportedOwnerControls: false/);
    assert.match(c, /id: tesseract\s+parent: root\.contextualMenuHost \|\| root\s+embeddedViewport: !!root\.contextualMenuHost\s+trayBackOwnsClose: embeddedViewport && root\.contextualBackOwnsClose\s+trayPhysicalManagement: root\.useLocalTrayTools\s+trayHelpViewport: root\.contextualMenuHost\s+showUnsupportedOwnerControls: true/);
    assert.doesNotMatch(m, /child\.showUnsupportedOwnerControls/);
    const actions = [
        ["observationRequested", "observation"], ["positionRequested", "position"],
        ["positionResetRequested", "position"], ["locksRequested", "lock"],
        ["lifecycleRequested", "lifecycle"], ["geometrySaveRequested", "persistence"]
    ];
    assert.match(m,/enabled: outputSample.visible && outputSample.available && outputSample.interactive,\s*invoke: \(\) => root.observationRequested\(\)/);
    for (const [signal, capability] of actions) {
        for (const call of m.matchAll(new RegExp("root\\." + signal + "\\(", "g"))) {
            const prefix = m.slice(0, call.index);
            if (signal === "observationRequested" && prefix.endsWith("invoke: () => ")) continue; // exact guarded tray action above
            const availability = prefix.match(/available: ([^\n]+)(?:(?!available:)[\s\S])*$/);
            assert.ok(availability?.[1].includes("root." + capability + "Supported"), signal);
        }
        assert.ok(m.includes("visible: root." + capability + "Supported || root.showUnsupportedOwnerControls"), capability);
    }
});

test("owner dimensions return semantic requests and change only on owner readback",()=>{
    const m=file("components/TesseractMenu.qml");
    const chrome=file("components/WidgetChrome.qml");
    const frame=file("components/WindowPanelFrame.qml");
    assert.match(m,/dimensionIndex: resizeParent \? ownerIndex : sizeLevel/);
    assert.match(m,/ownerControlsActive && !dimensionLocked && \(incrementalDimensions \? incrementalReady : ownerIndex >= 0/);
    assert.match(chrome,/resizeParent: root.tesseractResizeParent/);
    assert.match(chrome,/onSizeRequested: level => root.requestSize\(level\)/);
    assert.match(frame,/tesseractResizeParent: panelFrame.tesseractResizeParent/);
    assert.match(frame,/onSizeRequested: level => panelFrame.managedSizeRequested\(level\)/);
    const vm=require("node:vm");
    const api=vm.runInNewContext("("+m.match(/function requestDimensionIndex\(index\) \{[\s\S]*?^    \}/m)[0]+")", {
        dimensionOptions:[{id:"compact"},{id:"full"}],
        dimensionEnabled:true, dimensionIndex:0, resizeParent:true, incrementalDimensions:false,
        sizeRequested: level=>requests.push(level),
        setLocalSize: ()=>assert.fail("owner request touched popup size"),
    });
    const requests=[];
    assert.equal(api(-1),false);
    assert.equal(api(0),false);
    assert.equal(api(1),true);
    assert.deepEqual(requests,["full"]);
});

test("incremental dimensions emit adjacent values without manufacturing acknowledgement",()=>{
    const m=file("components/TesseractMenu.qml");
    const vm=require("node:vm");
    const scope={incrementalDimensions:true, dimensionEnabled:true, ownerResizeProgress:31,
        resizeProgressRequested: progress=>requests.push(progress)};
    const requests=[];
    const api=vm.runInNewContext("("+m.match(/function requestDimensionProgress\(progress\) \{[\s\S]*?^    \}/m)[0]+")",scope);
    assert.equal(api(32),true);
    assert.equal(scope.ownerResizeProgress,31);
    scope.ownerResizeProgress=32;
    assert.equal(api(33),true);
    assert.equal(api(33.5),false);
    assert.equal(api(101),false);
    scope.dimensionEnabled=false;
    assert.equal(api(34),false);
    assert.deepEqual(requests,[32,33]);
    assert.doesNotMatch(m,/child\.ownerResizeProgress\s*=/);
});

test("progress owners step strictly to the nearest named stop in cube direction",()=>{
    const chrome=file("components/WidgetChrome.qml"), vm=require("node:vm");
    const fn=vm.runInNewContext("("+chrome.match(/function nextResizeStop\(delta, current, stops\) \{[\s\S]*?^    \}/m)[0]+")");
    const stops=[{tick:100},{tick:33},{tick:0},{tick:67},{tick:33},null,{tick:101}];
    assert.equal(fn(1,45,stops),67);
    assert.equal(fn(-1,45,stops),33);
    assert.equal(fn(1,33,stops),67);
    assert.equal(fn(-1,67,stops),33);
    assert.equal(fn(-1,0,stops),-1);
    assert.equal(fn(1,100,stops),-1);
    assert.equal(fn(1,33.5,stops),-1);
    assert.match(chrome,/requestResizeProgress\(nextResizeStop\(delta, tesseractResizeProgress, tesseractResizeStops\)\)/);
    assert.match(chrome,/if \(!contextActive \|\| !geometryReady \|\| dimensionLocked \|\| !tesseractResizeParent/);
});

test("managed root contextual parts build independently on demand and are retained", () => {
    const part = file("components/DeferredWidgetPart.qml");
    const chrome = file("components/WidgetChrome.qml");
    assert.match(part, /LazyLoader\s*\{/);
    assert.match(part, /active: requested \|\| retained/);
    assert.match(part, /onActiveChanged: if \(active\) retained = true/);
    assert.match(part, /instance: active \? item : null/);
    for (const [id, open] of [["soulPart", "contextualSoulOpen"], ["prismPart", "prismOpen"], ["tesseractPart", "tesseractOpen"]]) {
        assert.ok(chrome.includes("id: " + id + "\n            requested: root.contextActive && root." + open));
    }
});
