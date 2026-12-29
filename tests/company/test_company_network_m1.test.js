// Native Quickshell/compositor testing remains a separate acceptance gate.
// This suite validates deterministic geometry/geography and the UI source wiring.
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const root = path.resolve(__dirname,"../..");
function source(relative) {
    return fs.readFileSync(path.join(root,relative),"utf8");
}
function policy(relative) {
    const context={};
    const js=source(relative).replace(/^\s*\.pragma library\s*/,"");
    vm.runInNewContext(js,context,{filename:relative});
    return context;
}
const coverage=policy("widgets/CompanyCoveragePolicy.js");
const chassis=policy("widgets/CompanyChassisPolicy.js");

test("all states and DC exist exactly once and have region-specific capital markers",()=>{
    assert.equal(coverage.states.length,51);
    assert.equal(new Set(coverage.states.map(x=>x[0])).size,51);
    assert.equal(coverage.visibleStates("lower48","").length,49);
    assert.equal(coverage.visibleStates("alaska","").length,1);
    assert.equal(coverage.visibleStates("hawaii","").length,1);
    for(const record of coverage.states) {
        assert.equal(record.length,6);
        assert.ok(record[3]>=-180 && record[3]<=180);
        assert.ok(record[4]>=-90 && record[4]<=90);
        assert.ok(coverage.regions[record[5]]);
    }
});

test("search and marker selection are geometric only",()=>{
    const maryland=coverage.stateForCode("MD");
    assert.equal(maryland[1],"Maryland");
    assert.equal(coverage.visibleStates("lower48","annapolis").length,1);
    const p=coverage.project(maryland[3],maryland[4],800,500,
        "lower48",1,-96,37);
    assert.ok(p.valid && p.visible);
    const picked=coverage.nearestState("lower48",p.x,p.y,800,500,1,-96,37,4);
    assert.equal(picked[0],"MD");
    const projectedBack=coverage.unproject(p.x,p.y,800,500,"lower48",1,-96,37);
    assert.ok(Math.abs(projectedBack.lon-maryland[3])<1e-6);
    assert.ok(Math.abs(projectedBack.lat-maryland[4])<1e-6);
    assert.equal(coverage.nearestState("lower48",-100,-100,800,500,1,-96,37,4),null);
});

test("pan and zoom stay within the selected region, no infinite coordinates",()=>{
    for(const region of ["lower48","alaska","hawaii"]) {
        let v=coverage.defaultView(region);
        v=coverage.zoomAt(region,v.zoom,v.centerLon,v.centerLat,
            250,180,800,500,1);
        assert.ok(v.zoom>1);
        v=coverage.pan(region,v.zoom,v.centerLon,v.centerLat,9999,-9999,800,500);
        const limits=coverage.regions[region];
        assert.ok(v.centerLon>=limits.west && v.centerLon<=limits.east);
        assert.ok(v.centerLat>=limits.south && v.centerLat<=limits.north);
        assert.ok(v.zoom>=1 && v.zoom<=6);
    }
});

test("1000×700 Weather default and Finance-style compact/fullscreen steps",()=>{
    const standard=chassis.frame("standard",2560,1440,12,9,12);
    assert.equal(standard.width+24,1000);
    assert.equal(standard.height+9+12,700);
    const compact=chassis.frame("compact",2560,1440,12,9,12);
    assert.equal(compact.width+24,640);
    assert.equal(compact.height+9+12,490);
    const fullscreen=chassis.frame("fullscreen",2560,1440,12,9,12);
    assert.equal(fullscreen.width+24,2560);
    assert.equal(fullscreen.height+9+12,1440);
    assert.equal(chassis.step("standard",-1),"compact");
    assert.equal(chassis.step("standard",1),"fullscreen");
    assert.equal(chassis.step("fullscreen",1),"fullscreen");
    assert.equal(chassis.step("compact",-1),"compact");
});

test("smaller screens clamp geometry and placement",()=>{
    const narrow=chassis.frame("standard",800,600,12,9,12);
    assert.ok(narrow.width+24<=800);
    assert.ok(narrow.height+21<=600);
    assert.equal(chassis.leftMargin("fullscreen",500,800,800),0);
    assert.equal(chassis.topMargin("fullscreen",200,600,600,12),0);
    assert.ok(chassis.leftMargin("standard",9999,800,800)<=800);
});

test("decorated dock keeps white stars/yellow city closed and fully magenta on yellow when open",()=>{
    const qml=source("modules/CompanyNetwork.qml");
    assert.match(qml,/text: "\. ݁₊⊹"/);
    assert.match(qml,/text: "🏙︎"/);
    assert.match(qml,/text: "๋࣭⭑"/);
    assert.match(qml,/openGlowColor: Colors\.magenta/);
    assert.match(qml,/normalContentGlowColor: Colors\.blue/);
    assert.match(qml,/openFillColor: Colors\.yellow/);
    assert.match(qml,/openForegroundColor: Colors\.magenta/);
    assert.doesNotMatch(qml,/openFillColor: Colors\.black/);
    assert.match(qml,/color: companyDock\.open \? companyDock\.openForegroundColor : Colors\.white/);
    assert.match(qml,/color: companyDock\.open \? companyDock\.openForegroundColor : Colors\.yellow/);
    assert.equal((qml.match(/color: companyDock\.open \? companyDock\.openForegroundColor/g)||[]).length,3,
        "all three artwork layers must use the open-magenta color");
    assert.match(qml,/onLeftClicked: toggleRequested\(\)/);
});

test("city icon and star ornaments share one vertical text-cell frame in dock and header",()=>{
    const dock=source("modules/CompanyNetwork.qml");
    const widget=source("widgets/CompanyNetworkW.qml");
    // Mixed-size Noto glyphs previously used incompatible top/baseline
    // placement. Equal-height text cells with centered line boxes make
    // the stars and city share a common geometric center.
    const dockStart=dock.indexOf("id: companyMark\n");
    const headerStart=widget.indexOf("id: headerCity\n");
    assert.ok(dockStart>=0 && headerStart>=0);
    const dockMark=dock.slice(dockStart).split("onLeftClicked: toggleRequested()",1)[0];
    const headerMark=widget.slice(headerStart).split("\n        managedHeaderExtras:",1)[0];
    for(const [label,mark,id,height] of [
        ["dock",dockMark,"companyMark",30],
        ["header",headerMark,"headerCity",24]
    ]) {
        assert.match(mark,new RegExp("height: "+height));
        assert.equal((mark.match(/NotoText\s*\{/g)||[]).length,3,
            label+" keeps exactly three art layers");
        assert.equal((mark.match(new RegExp("height: "+id+"\\.height","g"))||[]).length,5,
            label+" shares a vertical box across three glyphs and two artwork wrappers");
        assert.equal((mark.match(/verticalAlignment: Text\.AlignVCenter/g)||[]).length,3,
            label+" centers each text line box");
        assert.doesNotMatch(mark,/NotoText\s*\{\s*anchors\.verticalCenter:/,
            label+" must not anchor child glyphs inside the Row");
        for(const glyph of ['". ݁₊⊹"','"🏙︎"','"๋࣭⭑"'])
            assert.ok(mark.includes("text: "+glyph),label+" preserves icon artwork");
        if(label==="dock") {
            assert.match(mark,/color: companyDock\.open \? companyDock\.openForegroundColor : Colors\.white/);
            assert.match(mark,/color: companyDock\.open \? companyDock\.openForegroundColor : Colors\.yellow/);
        } else {
            assert.match(mark,/color: Colors\.white/);
            assert.match(mark,/color: Colors\.yellow/);
        }
    }
    assert.match(dock,/anchors\.centerIn: parent/);
    assert.match(widget,/anchors\.verticalCenter: parent\.verticalCenter/);
});

test("central yellow city sits 6px below the white ornaments without shifting their cells",()=>{
    const cases=[
        ["dock",source("modules/CompanyNetwork.qml"),"companyMark","cityGlyphCell","cityGlyph",24],
        ["header",source("widgets/CompanyNetworkW.qml"),"headerCity","headerCityGlyphCell","headerCityGlyph",18]
    ];
    for(const [label,sourceText,rowId,cellId,glyphId,fontSize] of cases) {
        const rowStart=sourceText.indexOf("id: "+rowId+"\n");
        assert.ok(rowStart>=0,label+" Row still exists");
        const tail=sourceText.slice(rowStart);
        const row=tail.split(label==="dock"
            ? "onLeftClicked: toggleRequested()"
            : "\n        managedHeaderExtras:",1)[0];
        const cityBlock=row.split("id: "+cellId,2)[1];
        assert.ok(cityBlock,label+" owns a city-only wrapper");
        assert.match(cityBlock,new RegExp("width: "+glyphId+"\\.implicitWidth"),
            label+" retains intrinsic city width");
        assert.match(cityBlock,new RegExp("height: "+rowId+"\\.height"),
            label+" leaves shared Row geometry unchanged");
        assert.match(cityBlock,new RegExp("id: "+glyphId+"\\s+x: -2\\s+y: 6"),
            label+" lowers only the yellow city 6px");
        assert.match(cityBlock,new RegExp("font\\.pixelSize: "+fontSize),
            label+" preserves city glyph size");
        assert.match(cityBlock,/text: "🏙︎"/);
        assert.match(cityBlock,label==="dock"
            ? /color: companyDock\.open \? companyDock\.openForegroundColor : Colors\.yellow/
            : /color: Colors\.yellow/);
        // Both white ornament glyphs remain direct Row children and
        // preserve their original centered text cells.
        const firstStar=row.indexOf('text: ". ݁₊⊹"');
        const lastStar=row.indexOf('text: "๋࣭⭑"');
        const cell=row.indexOf("id: "+cellId);
        assert.ok(firstStar>=0 && cell>firstStar && lastStar>cell,
            label+" preserves the three-glyph artwork order");
        assert.equal((row.match(/y: 6/g)||[]).length,1,
            label+" applies only one intentional pixel offset");
    }
});

test("yellow city and left star shift 2px left while right stars and y6 remain fixed",()=>{
    const checks=[
        ["dock",source("modules/CompanyNetwork.qml"),"companyMark",
         "leftStarCell","leftStarGlyph","cityGlyphCell","cityGlyph"],
        ["header",source("widgets/CompanyNetworkW.qml"),"headerCity",
         "headerLeftStarCell","headerLeftStarGlyph","headerCityGlyphCell","headerCityGlyph"]
    ];
    for (const [label,qml,rowId,leftCell,leftGlyph,cityCell,cityGlyph] of checks) {
        const start=qml.indexOf("id: "+rowId+"\n");
        assert.ok(start>=0,label+" has the requested Row");
        const row=qml.slice(start).split(label==="dock"
            ? "onLeftClicked: toggleRequested()"
            : "\n        managedHeaderExtras:",1)[0];
        assert.equal((row.match(/x: -2/g)||[]).length,2,
            label+" offsets exactly left star and city");
        for(const [cell,glyph] of [[leftCell,leftGlyph],[cityCell,cityGlyph]]) {
            const p=row.indexOf("id: "+cell+"\n");
            assert.ok(p>=0,label+" "+cell+" retains its own layout cell");
            const block=row.slice(p).split("id: "+glyph+"\n",2);
            assert.equal(block.length,2,label+" "+glyph+" is nested in its cell");
            assert.match(block[0],new RegExp("width: "+glyph+"\\.implicitWidth"),
                label+" wrapper keeps intrinsic Row width");
            assert.match(block[1],/^\s*x: -2\s*$/m,
                label+" shifts only glyph artwork left 2px");
        }
        const city=row.split("id: "+cityGlyph+"\n",2)[1];
        assert.match(city,/^\s*y: 6\s*$/m,label+" preserves 6px downward city offset");
        const right=row.split('text: "๋࣭⭑"',1)[0];
        assert.ok(right.includes("id: "+cityGlyph),
            label+" keeps right-hand stars after the city");
        const rightBlock=row.slice(row.lastIndexOf("NotoText {"));
        assert.doesNotMatch(rightBlock,/\bx\s*:/,
            label+" does not nudge the right-hand ornament");
    }
});

test("coverage UI is interactive, reference-only and contains no company data writer",()=>{
    const pane=source("widgets/CompanyCoveragePane.qml");
    const widget=source("widgets/CompanyNetworkW.qml");
    assert.match(pane,/StationNaturalEarthLand110\.js/);
    assert.match(pane,/StationNaturalEarthContext110\.js/);
    assert.match(pane,/Geo\.nearestState/);
    assert.match(pane,/Geo\.zoomAt/);
    assert.match(pane,/Geo\.pan/);
    assert.match(pane,/TextInput \{/);
    assert.match(pane,/NO COMPANY/gi);
    assert.doesNotMatch(pane,/Process\s*\{|FileView\s*\{/);
    assert.match(widget,/CompanyChassisPolicy\.frame/);
    assert.match(widget,/CompanyCoveragePane/);
    assert.match(widget,/coverageLoaded = true/);
    // Both shared resize routes go through the existing owner router.
    assert.match(widget,/managed: true/);
    assert.match(widget,/onManagedSizeRequested: level => root.submitSpatial\("size", \{level: level\}\)/);
    const chrome=source("components/WidgetChrome.qml");
    // Shared chrome now routes dedicated local tray tools separately;
    // ordinary managed widgets like Company still use the owner size route.
    assert.match(chrome,/readonly property bool useLocalTrayTools: contextualControlsHost\?\.localPopupActions === true/);
    assert.match(chrome,/managementEnabled: !root\.useLocalTrayTools/);
    assert.match(chrome,/onResizeStepRequested: delta => \{ if \(!root\.useLocalTrayTools\) root\.stepSize\(delta\); \}/);
    assert.match(chrome,/return next !== sizeIndex && requestSize\(sizeOptions\[next\]\.id\);/);
    assert.match(widget,/function expandChassis\(\)\s*\{\s*return submitSpatial\("size", \{level: CompanyChassisPolicy\.step\(chassisLevel, 1\)\}\);/);
    assert.match(widget,/function collapseChassis\(\)\s*\{\s*return submitSpatial\("size", \{level: CompanyChassisPolicy\.step\(chassisLevel, -1\)\}\);/);
    assert.match(widget,/Colors\.magenta/);
    assert.doesNotMatch(widget,/Process\s*\{|FileView\s*\{/);
});

test("shell remains mounted beside Tasks and is untouched by M1",()=>{
    const shell=source("shell.qml");
    const a=shell.indexOf("id: companyNetworkHost");
    const b=shell.indexOf("id: tasksHost");
    assert.ok(a>=0 && b>a);
    assert.match(shell,/onToggleRequested: companyNetworkWindow\.toggle\(\)/);
});
