const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const read = path => fs.readFileSync(path, "utf8");
const policy = Function(read("services/prism/SoulOrigins.js").replace(/^\.pragma library\s*/, "") + "\nreturn { orange, chapter, artifact, subject, subjectIds, blocks, surfaceHeight };")();

test("Orange contains one excerpt and seven unique ordered authored chapters", () => {
    const e = policy.orange();
    assert.equal(e.id, "orange");
    assert.equal(e.status, "author-review");
    assert.equal(e.revision, 1);
    assert.match(e.excerpt, /Orange, Pink and Cyan/);
    assert.deepEqual(e.chapters.map(c => c.id), ["favorites", "artist", "compromise", "life", "copper", "wax", "hologram"]);
    for (const c of e.chapters) {
        assert.equal(policy.chapter(e, c.id), c);
        assert.ok(c.label && c.title && c.text.length > 100);
        assert.ok(Array.isArray(c.swatches));
        for (const [name, color] of c.swatches) {
            assert.ok(name);
            assert.match(color, /^#[0-9A-F]{6}$/);
        }
        if (c.swatches.some(s => s[0].includes("*"))) assert.ok(c.note.includes("Illustrative") || c.note.includes("Approximate"));
    }
    assert.match(policy.chapter(e, "wax").text, /golden-yellow/);
    assert.match(policy.chapter(e, "artist").text, /experience as an artist/);
    assert.equal(policy.chapter(e, "missing"), null);
    assert.equal(policy.chapter(null, "favorites"), null);
});
test("catalog reads are independent, not editable theme state", () => {
    const e = policy.orange();
    e.chapters[0].text = "changed";
    e.chapters[0].swatches[0][1] = "#000000";
    const next = policy.orange();
    assert.notEqual(next.chapters[0].text, "changed");
    assert.equal(next.chapters[0].swatches[0][1], "#ED981A");
    assert.doesNotMatch(read("services/prism/SoulOrigins.js"), /FileView|Process\s*\{|XMLHttpRequest/);
});
test("mounted Prism route and independently scrolled reader remain bounded", () => {
    const prism = read("widgets/ProjectorW.qml");
    const help = read("widgets/PrismHelpContent.qml");
    const reader = read("widgets/PrismSoulReader.qml");
    assert.match(prism, /id: "soul", label: "SOUL"/);
    assert.match(prism, /page !== "soul"/);
    assert.match(prism, /prismMainModes\.spacing \* \(root\.helpModes\.length - 1\)/);
    assert.match(help, /PrismSoulReader\s*\{[\s\S]*?visible: help\.page === "soul"/);
    assert.match(help, /visible: help\.page === "syntagma"/);
    assert.match(help, /visible: help\.page === "atlas"/);
    assert.equal((reader.match(/NeonScrollPaneV2\s*\{/g) || []).length, 2);
    assert.match(reader, /reading\.flickable\.cancelFlick\(\)/);
    assert.match(reader, /reading\.flickable\.contentY = 0/);
    assert.match(reader, /if \(tesseractOpen \|\| !Origins\.chapter\(entry, id\) \|\| \(id === chapterId && !selfHelp\)\) return/);
    assert.match(reader, /visible: reader\.entry\.chapters\.length > 0/);
    assert.match(reader, /textFormat: Text\.PlainText/);
    assert.doesNotMatch(reader, /PanelWindow\s*\{|Process\s*\{|FileView\s*\{/);
});

test("recursive header controls manage only the immediate Soul surface", () => {
    const reader = read("widgets/PrismSoulReader.qml");
    const prism = read("widgets/ProjectorW.qml");
    const help = read("widgets/PrismHelpContent.qml");
    assert.match(reader, /SoulButton\s*\{[\s\S]*?objectName: "prismSoulDepth"[\s\S]*?onLeftClicked: reader\.showOrigins\(!reader\.expanded\)/);
    assert.match(reader, /ResizeCubeButton\s*\{[\s\S]*?objectName: "prismSoulTesseract"[\s\S]*?managementEnabled: true/);
    assert.doesNotMatch(reader, /EXPLORE THE ORIGIN|BACK \/\/ EXCERPT|prismSoulOriginsToggle/);
    assert.match(reader, /TesseractMenu\s*\{[\s\S]*?hostWidth: surface\.width[\s\S]*?hostHeight: surface\.height/);
    assert.match(reader, /currentSize: reader\.sizeOptions\[reader\.sizeLevel\]\.id/);
    assert.match(reader, /if \(descendantOpen\) return/);
    assert.match(reader, /if \(!sizeMenu\.closeDescendant\(\)\) tesseractOpen = false/);
    assert.match(reader, /onVisibleChanged: if \(!visible\) tesseractOpen = false/);
    assert.match(reader, /label: "SOUL \/\/ HELP"/);
    assert.match(reader, /reader\.selfHelp \? "SYSTEM INFORMATION"/);
    assert.match(reader, /enabled: !reader\.tesseractOpen/);
    assert.doesNotMatch(reader, /submitSpatial|geometryStore|positionRequested|screen\.width/);
    assert.match(help, /page === "soul" && soulReader\.closeDescendant\(\)/);
    assert.match(prism, /if \(!prismFrame\.dismissMenus\(\) && !prismHelpContent\.closeDescendant\(\)\)\s*root\.requestClose\(false\)/);
    const frame = read("components/WindowPanelFrame.qml");
    const chrome = read("components/WidgetChrome.qml");
    assert.match(frame, /function dismissMenus\(\) \{\s*return managedChrome.item \? managedChrome.item.dismissMenus\(\) : false/);
    assert.match(chrome, /if \(tesseractOpen\) \{\s*if \(!tesseractPart\.instance\?\.closeDescendant\(\)\) tesseractOpen = false;\s*return true;/);
    // f9cb5b789: one Escape closes only the deepest open layer, so nested
    // Prism help closes before its Prism or Soul information owner.
    assert.match(chrome, /if \(prismOpen\) \{\s*if \(!prismPart\.instance\?\.closePrismHelp\(\)\) prismOpen = false;\s*return true;\s*\}/);
    assert.match(chrome, /if \(root.contextualSoulOpen\) \{\s*if \(soulPart\.instance\?\.closePrismHelp\(\)\) return true;\s*root.dismissContextSoul\(\);\s*return true;/);
    assert.match(chrome, /contextualSoulOpen: useLocalTrayTools \? trayRootSoulOpen : soul\.informationOpen/);
    assert.match(chrome, /function dismissContextSoul\(\) \{\s*trayRootSoulOpen = false;\s*soul\.dismissInformation\(\);/);
    assert.match(chrome, /SoulPopup \{\s*id: information\b/);
    assert.match(chrome, /SoulPopup \{\s*id: prismInformation\b/);
    const popup = read("components/SoulPopup.qml");
    assert.match(popup, /function closePrismHelp\(\) \{\s*if \(traySoulHelpOpen\) \{\s*traySoulHelpOpen = false;\s*return true;\s*\}\s*if \(!prismHelpOpen\) return false;/);
    assert.match(reader, /height: Origins.surfaceHeight\(reader.height, reader.navigationReserve, reader.sizeLevel === 1\)/);
    for (const h of [0, 20, 200, 360, 420, 650, 1000, 1300]) {
        assert.equal(policy.surfaceHeight(h, 43, false), Math.max(0, h-43));
        assert.equal(policy.surfaceHeight(h, 43, true), h);
    }
});

test("Artifact preserves the operator-final author text and supports future chapters", () => {
    const e = policy.artifact();
    assert.equal(e.status, "author-approved");
    assert.deepEqual(e.chapters.map(c => c.id), ["artist-eyes", "projector", "the-soul", "embers-of-the-flame", "hamilton", "nf", "minecraft", "dream-smp", "technoblade", "wilbur", "ranboo"]);
    for (const c of e.chapters.slice(2)) {
        assert.ok(c.title && c.text.length > 100);
        assert.equal(policy.chapter(e, c.id), c);
        assert.ok(policy.blocks(c.text).length > 1);
    }
    const songs = policy.chapter(e, "ranboo").musicCommentary;
    assert.equal(songs.length, 1);
    assert.equal(songs[0].id, "typical-me");
    assert.equal(songs[0].artist, "Kroh");
    assert.ok(songs[0].text.length > 100);
    assert.equal(policy.chapter(e, "projector").kind, "exhibit");
    assert.equal(policy.chapter(e, "projector").text, "");
    assert.equal(policy.chapter(e, "the-soul").kind, "exhibit");
    assert.equal(policy.chapter(e, "the-soul").status, "author-review");
    const c = policy.chapter(e, "artist-eyes");
    assert.match(c.markdown, /^# Artist Eyes\n\n## The Geometry of Intention/);
    assert.match(c.markdown, /because they look pretty/);
    assert.match(c.markdown, /thickness or even color of that line/);
    assert.match(c.markdown, /it'self, another shape, and\/\/or the whole/);
    assert.match(c.markdown, /Artist Eyes is what I call the ability to perceive, understand and appreciate/);
    assert.match(c.markdown, /A tangent in a conversation can introduce an entirely new perspective, uncover an unexpected relationship, lead to the creation of something that would not have existed otherwise or completely derail a conversation or even start an argument or ruin a relationship\./);
    assert.match(c.markdown, /Artist Eyes is one expression of that appreciation\.$/);
    assert.deepEqual(policy.blocks(c.text).filter(b => b.heading).map(b => b.text), ["The Geometry of Intention", "The Anatomy of a Line", "Tangents and Intentional Proximity", "Precision and Relationships", "Designing for Transformation", "Perception and Creation", "Beyond Art"]);
    assert.equal(policy.blocks(c.text).map(b => b.text).join("\n\n"), c.text.replace(/^#{2,3} /gm, ""));
    e.chapters[0].text = "modified";
    assert.notEqual(policy.artifact().chapters[0].text, "modified");
    assert.equal(policy.subjectIds().length, 15);
    assert.equal(new Set(policy.subjectIds()).size, 15);
    assert.ok(policy.subjectIds().includes("rose"));
    assert.deepEqual(policy.subjectIds().slice(-2), ["prism", "artifact"]);
    for (const id of policy.subjectIds()) {
        const item = policy.subject(id);
        assert.equal(item.id, id);
        if (id !== "orange" && id !== "artifact") {
            assert.equal(item.status, "not-authored");
            assert.equal(item.chapters.length, 0);
        }
    }
    assert.equal(policy.subject("unknown"), null);
});

test("subject navigation and local geometry remain independent", () => {
    const reader = read("widgets/PrismSoulReader.qml");
    const prism = read("widgets/ProjectorW.qml");
    assert.match(reader, /colorSubjects: Origins.subjectIds\(\).slice\(0, -2\)/);
    assert.match(reader, /model: subjectRow.colorSubjects/);
    assert.match(reader, /tileCount: colorSubjects.length \+ 2/);
    assert.match(reader, /reader.subjectId === "rose" \? \[\["Rose", String\(Colors.rose\).toUpperCase\(\)\]\]/);
    assert.match(read("components/PrismContext.js"),/row\("rose", "MAGENTA FAMILY"/);
    assert.match(reader, /PrismButton\s*\{[\s\S]*?reader.selectSubject\("prism"\)[\s\S]*?SoulButton\s*\{[\s\S]*?objectName: "prismSoulArtifact"[\s\S]*?onLeftClicked: reader.toggleArtifact\(\)[\s\S]*?onRightClicked: reader.returnFromArtifact\(\)/);
    assert.match(reader, /visible: reader.sizeLevel === 0\s+enabled: visible && !reader.tesseractOpen/);
    assert.match(reader, /SectionFrame\s*\{[\s\S]*?id: readingFrame[\s\S]*?id: heading[\s\S]*?id: soulControl[\s\S]*?id: cube[\s\S]*?id: divider[\s\S]*?id: reading/);
    assert.match(reader, /reader.readingEpoch === epoch && reader.readingKey\(\) === key/);
    assert.match(reader, /chapterMemory\[subjectId\] = chapterId/);
    assert.match(reader, /scrollMemory\[readingKey\(\)\] = reading.flickable.contentY/);
    assert.match(prism, /objectName: "prismSoulModeDivider"/);
    assert.match(reader, /previousArtifactSubject = subjectId/);
    assert.match(reader, /selectSubject\(previousArtifactSubject\)/);
    assert.match(reader, /if \(subjectId === "artifact"\) returnFromArtifact\(\)/);
    const fn = reader.slice(reader.indexOf("    function selectSubject("), reader.indexOf("    function showSelfHelp("));
    assert.doesNotMatch(fn, /expanded\s*=|sizeLevel\s*=/);
    const step = reader.slice(reader.indexOf("    function stepSize("), reader.indexOf("    function closeDescendant("));
    assert.doesNotMatch(step, /subjectId\s*=|chapterId\s*=|expanded\s*=/);
});

test("Projector exhibit is local, lazy, and never presented as authored commentary", () => {
    const reader = read("widgets/PrismSoulReader.qml");
    const exhibit = read("widgets/PrismProjectorExhibit.qml");
    assert.match(reader, /projectorExhibitActive: expanded && !selfHelp && subjectId === "artifact"/);
    assert.match(reader, /currentChapter.kind === "exhibit" && currentChapter.id === "projector"/);
    assert.match(reader, /active: reader.visible && reader.projectorExhibitActive/);
    assert.match(reader, /NATIVE ARTWORK EXHIBIT/);
    assert.match(reader, /model: reader.projectorExhibitActive \? \[\] : Origins.blocks/);
    assert.match(exhibit, /sizes: \[24, 32, 48, 96, 160\]/);
    assert.match(exhibit, /actualSize: Math.min\(sampleSize, Math.max\(0, width - 16\)\)/);
    assert.match(exhibit, /ProjectorArtwork\s*\{[\s\S]*?beamGlowEnabled: exhibit.glowEnabled/);
    assert.match(exhibit, /onLeftClicked: exhibit.glowEnabled = !exhibit.glowEnabled/);
    assert.doesNotMatch(exhibit, /ProjectorButton\s*\{|Process\s*\{|FileView\s*\{|XMLHttpRequest|paletteWrite|submitSpatial/);
});

test("Projector Prism subnavigation reserves space as a sibling above the body", () => {
    const prism = read("widgets/ProjectorW.qml");
    const main = prism.indexOf("        Row {\n            id: prismMainModes");
    const sub = prism.indexOf("        Row {\n            id: prismSubModes");
    const body = prism.indexOf("        Item {\n            id: prismBody");
    assert.ok(main >= 0 && sub > main && body > sub);
    const soulSub = prism.indexOf("        Row {\n            id: soulSubModes");
    assert.ok(soulSub > sub && body > soulSub);
    const row = prism.slice(sub, soulSub);
    const divider = prism.slice(prism.indexOf("id: prismSoulModeDivider"), sub);
    assert.match(divider, /anchors\.top: prismMainModes\.bottom/);
    assert.match(divider, /anchors\.topMargin: 3/);
    assert.match(divider, /height: 1/);
    assert.match(row, /anchors\.top: prismSoulModeDivider\.bottom/);
    assert.match(row, /anchors\.topMargin: prismSoulModeDivider\.anchors\.topMargin/);
    assert.match(row, /height: 28/);
    assert.match(row, /visible: root\.helpPage === "prism"/);
    assert.match(row, /\n        \}\s*$/);
    assert.match(prism.slice(body), /anchors\.top: root\.helpPage === "prism" \? prismSubModes\.bottom\s*: root\.helpPage === "soul" \? soulSubModes\.bottom : prismMainModes\.bottom\s+anchors\.topMargin: 8/);
    assert.doesNotMatch(prism.slice(body), /id: prismSubModes/);
});

test("local knowledge is explicitly opened and separated from creator commentary", () => {
    const help = read("widgets/PrismHelpContent.qml");
    const reader = read("widgets/PrismSoulReader.qml");
    const library = read("widgets/PrismKnowledgeReader.qml");
    assert.match(help, /rules: true\s+visible: help\.page === "syntagma"/);
    assert.match(help, /onKnowledgeRequested: help\.soulLibraryOpen = true/);
    assert.match(help, /onBackRequested: help\.soulLibraryOpen = false/);
    assert.match(reader, /label: "DOCUMENTS"\s+visible: reader\.subjectId === "artifact"/);
    assert.match(library, /Knowledge\.KnowledgeExecution\.request\(clientId, op, params\)/);
    assert.match(library, /start\("read", \{id: doc\.id, revision: doc\.revision, blob: doc\.blob\}\)/);
    assert.match(library, /textFormat: library\.formattedView \? TextEdit\.RichText : TextEdit\.PlainText/);
    assert.match(library, /if \(client !== clientId \|\| token !== requestId \|\| !requestId\) return/);
    assert.match(library, /if \(!visible\) \{ lastResult = "DISCARDED"/);
    assert.doesNotMatch(library, /Component\.onCompleted|XMLHttpRequest|start\("build"/);
});

test("knowledge diagnostics reuse Soul and retain bounded error details", () => {
    const library = read("widgets/PrismKnowledgeReader.qml");
    assert.match(library, /SoulButton\s*\{[\s\S]*?id: diagnosticSoul/);
    assert.match(library, /diagnosticsOpen: diagnosticSoul\.informationOpen/);
    assert.match(library, /SoulPopup\s*\{[\s\S]*?id: diagnostics/);
    assert.match(library, /text: library\.formattedView \? library\.formattedBody : library\.body/);
    assert.match(library, /onCloseRequested: diagnosticSoul\.dismissInformation\(\)/);
    assert.doesNotMatch(library, /text: library\.diagnosticsOpen \? library\.diagnosticText\(\) : library\.body/);
    assert.match(library, /snapshotPath: Knowledge\.KnowledgeExecution\.snapshotPath/);
    assert.match(library, /target: Knowledge\.KnowledgeExecution/);
    assert.match(library, /Knowledge\.KnowledgeExecution\.cancel\(clientId, requestId\)/);
    assert.doesNotMatch(library, /Quickshell\.dataDir/);
    assert.match(library, /errorOutput = String\(receipt\.error \|\| ""\)\.slice\(0, 4096\)/);
    assert.match(library, /receivedBytes = receipt\.bytes/);
    assert.match(library, /resolvedPath = snapshotPath/);
});


test("knowledge presentation uses shared inert formatter and preserves exact source", () => {
    const library = read("widgets/PrismKnowledgeReader.qml");
    assert.match(library, /import "\.\.\/services\/hub\/ApolloHubNotesPolicy\.js" as NotesPolicy/);
    assert.match(library, /visible && !rawSource && integrity === "VERIFIED BY SNAPSHOT READER"/);
    assert.match(library, /NotesPolicy\.knowledgeMarkdownPreview\(body\)/);
    assert.match(library, /formattedBody !== null/);
    assert.match(library, /readOnly: true\s+selectByMouse: true/);
    assert.match(library, /label: library\.rawSource \? "FORMATTED" : "RAW SOURCE"/);
    assert.match(library, /contentExtent: prose\.contentHeight/);
    assert.doesNotMatch(library, /boundedMarkdownPreview|onLinkActivated|openUrlExternally|FileView\s*\{/);
    const toggle = library.slice(library.indexOf("    function toggleSource("), library.indexOf("    property string status:"));
    assert.doesNotMatch(toggle, /\bbody\s*=|\bstart\(|worker\./);
});


test("User Soul and CPU++ mount one direct cursor settings authority", () => {
    const projector = read("widgets/ProjectorW.qml");
    const mouse = read("widgets/cpuplus/CpuPlusSettingsMouseScrollPane.qml");
    const pane = read("components/CursorSettingsPane.qml");
    const settings = read("services/input/CursorSettings.qml");
    assert.match(projector, /label: "CREATOR SOUL"/);
    assert.match(projector, /label: "USER SOUL"/);
    assert.match(projector, /root\.menuOpen && root\.helpPage === "soul" && root\.soulSubPage === "user"/);
    assert.match(projector, /root\.soulSubPage === "creator"/);
    assert.match(projector, /CursorSettingsPane\s*\{/);
    assert.match(mouse, /mousePane\.area === "factor"\s*&& mousePane\.cursorControlsOpen/);
    assert.match(mouse, /sourceComponent: CursorSettingsPane/);
    assert.match(read("services/input/qmldir"), /singleton CursorSettings 1\.0 CursorSettings\.qml/);
    assert.match(pane, /SelectorSlider\s*\{/);
    assert.match(pane, /selectorProfile: "step"/);
    assert.match(pane, /horizontalStepPresentation: true/);
    assert.match(pane, /valueStep: 1/);
    assert.match(pane, /CursorSettings\.selectSize\(CursorSettings\.sizes\[Math\.round\(value\)\]\)/);
    assert.match(pane, /CursorSettings\.setAnimation\(!CursorSettings\.animationEnabled\)/);
    assert.match(settings, /property int intensity: 75/);
    assert.match(settings, /property bool runtimeAvailable: false/);
    assert.match(pane, /onVisibleChanged: if \(visible\) CursorSettings\.inspect\(\)/);
    assert.match(pane, /onLeftClicked: CursorSettings\.applySelection\(\)/);
    assert.match(pane, /onLeftClicked: CursorSettings\.restoreOriginal\(\)/);
    assert.doesNotMatch(pane, /CONFIRM APPLY|REVIEW APPLY|RESET DRAFT/);
    assert.match(settings, /Quickshell\.shellPath\("services\/input\/SwayCursorControl\.py"\)/);
    assert.match(settings, /if \(busy \|\| !observation \|\| !runtimeAvailable \|\| !canApply\) return false/);
    assert.match(settings, /if \(busy \|\| !observation \|\| !runtimeAvailable \|\| !canRestore\) return false/);
    assert.match(settings, /launch\("apply", \[JSON\.stringify\(observation\)/);
    assert.match(settings, /launch\("restore", \[JSON\.stringify\(observation\)/);
    assert.match(pane, /label: "APPLY \+ REMEMBER SOUL"/);
    assert.match(settings, /function resumeSavedSelection\(\)/);
    assert.match(settings, /if \(startupAttempted\) return false/);
    assert.match(settings, /launch\("resume-persisted", \[\]\)/);
    assert.equal((read("shell.qml").match(/CursorSettings\.resumeSavedSelection\(\)/g) || []).length, 1);
    assert.doesNotMatch(settings, /Component\.onCompleted|FileView\s*\{|Timer\s*\{|XMLHttpRequest/);
});


test("knowledge reading positions are bounded, revision scoped and restored only after verification", () => {
    const library = read("widgets/PrismKnowledgeReader.qml");
    assert.match(library, /JSON\.stringify\(\[selectedId, revision, raw \? "raw" : "formatted"\]\)/);
    assert.match(library, /while \(order\.length > 128\) delete next\[order\.shift\(\)\]/);
    assert.match(library, /library\.readingEpoch !== epoch/);
    assert.match(library, /library\.positionKey\(library\.rawSource\) !== key/);
    assert.match(library, /Math\.max\(0, reading\.contentExtent - reading\.height\)/);
    assert.match(library, /status = "PINNED SOURCE \/\/ READ ONLY";\s+restorePosition\(\)/);
    assert.match(library, /rememberPosition\(\);\s+rawSource = !rawSource;\s+restorePosition\(\)/);
    assert.match(library, /if \(!visible\) \{\s+rememberPosition\(\);\s+\+\+readingEpoch;/);
    assert.doesNotMatch(library, /FileView|Settings\s*\{|localStorage/);
});


test("knowledge outline preserves hierarchy, duplicate identity and exact source offsets", () => {
    const outline = Function(read("services/knowledge/DocumentOutline.js").replace(/^\.pragma library\s*/, "") + "\nreturn outline;")();
    const body = "---\r\n# metadata\r\n---\r\n# Root\r\n### Same\r\n```md\r\n# ignored\r\n```\r\n~~~\r\n# hidden\r\n~~~\r\n## Same\r\n# Next\r\n";
    const result = outline(body);
    assert.deepEqual(result.rows.map(r => [r.title,r.level,r.depth,r.parent,r.line]), [
        ["Root",1,0,0,4],["Same",3,1,4,5],["Same",2,1,4,12],["Next",1,0,0,13]
    ]);
    for (const row of result.rows) assert.ok(body.slice(row.offset).startsWith("#"));
    assert.equal(outline("# x\n".repeat(513)).rows.length,512);
    assert.equal(outline("# x\n".repeat(513)).truncated,true);
    assert.equal(outline("x".repeat(2097153)).rows.length,0);
    assert.equal(outline("# Root\n    # code\n## child ###\n").rows[1].title,"child");
    const library = read("widgets/PrismKnowledgeReader.qml");
    assert.match(library, /Outline\.outline\(body\)/);
    assert.match(library, /model: library\.outlineOpen \? library\.documentOutline\.rows : \[\]/);
    assert.match(library, /prose\.positionToRectangle/);
    assert.match(library, /library\.readingEpoch !== epoch/);
    assert.match(library, /rawSource = true/);
});


test("knowledge search is explicit, scoped and reopens verified source", () => {
    const library = read("widgets/PrismKnowledgeReader.qml");
    assert.match(library, /start\("search", \{query: query\}\)/);
    assert.match(library, /reply\.verifiedDocuments !== documents\.length/);
    assert.match(library, /reply\.results\.length > 100/);
    assert.match(library, /openDocument\(doc, row\.line\)/);
    assert.match(library, /jumpToOffset\(offset, true\)/);
    assert.match(library, /onAccepted: library\.submitSearch\(\)/);
    assert.doesNotMatch(library, /onTextChanged:\s*library\.submitSearch/);
});


test("portable knowledge references bind exact identity, revision, blob and optional line", () => {
    const p = Function(read("services/knowledge/SourceReference.js").replace(/^\.pragma library\s*/, "") + "\nreturn {encode, decode, resolve};")();
    const doc = {kind:"document",id:"Meta-Apollo-Logos-Syntagma/OPERATE/README.md",revision:"a".repeat(40),blob:"b".repeat(40)};
    const ref = p.encode(doc.id,doc.revision,doc.blob,42);
    assert.equal(p.decode(ref).line,42);
    assert.equal(p.resolve(ref,[doc]).document,doc);
    assert.equal(p.decode(p.encode(doc.id,doc.revision,doc.blob,0)).line,0);
    for (const invalid of [ref+"x",ref+"\n",ref.replace("#L42","#L042"),ref.replace("OPERATE/","../"),ref.replace("knowledge:v1:","file:")]) assert.equal(p.decode(invalid),null);
    assert.equal(p.resolve(ref,[{...doc,revision:"c".repeat(40)}]),null);
    assert.equal(p.resolve(ref,[{...doc,blob:"c".repeat(40)}]),null);
    assert.equal(p.resolve(ref,[]),null);
    assert.equal(p.resolve(ref,[doc,doc]),null);
    assert.equal(p.encode(doc.id,doc.revision,doc.blob,2097154),"");
    const library = read("widgets/PrismKnowledgeReader.qml");
    assert.match(library,/Reference\.resolve\(referenceField\.text\.trim\(\), documents\)/);
    assert.match(library,/openDocument\(target\.document, target\.line\)/);
    assert.match(library,/referenceField\.selectAll\(\)/);
    assert.match(library,/REFUSED \/\/ SOURCE LINE OUT OF RANGE/);
});


test("knowledge visual assets use explicit scoped verified receipts and no file URLs", () => {
    const library = read("widgets/PrismKnowledgeReader.qml");
    assert.match(library,/start\("assets", \{\}\)/);
    assert.match(library,/start\("asset", \{id: row\.id, revision: row\.revision, blob: row\.blob\}\)/);
    assert.match(library,/reply\.blob === selectedAsset\.blob/);
    assert.match(library,/reply\.bytes <= 65536/);
    assert.match(library,/"data:image\/svg\+xml;base64," \+ assetReceipt\.base64/);
    assert.match(library,/source: library\.assetSource/);
    assert.match(library,/cache: false; asynchronous: true/);
    assert.match(library,/assetsOpen = false; assets = \[\]; clearAsset\(\)/);
    assert.doesNotMatch(library,/source:\s*(?:library\.snapshotPath|["']file:)/);
});


test("knowledge search uses full-width Post Apollo prompt and existing label glow", () => {
    const library = read("widgets/PrismKnowledgeReader.qml");
    const header = library.slice(library.indexOf("    Column {\n        id: header"),library.indexOf("    NeonScrollPaneV2 {\n        id: navigation"));
    assert.match(header,/id: searchPrompt/);
    assert.match(header,/searchField\.activeFocus \? Colors\.magenta : searchHover\.hovered \? Colors\.orange : Colors\.cyan/);
    assert.match(header,/objectName: "prismKnowledgeSearchPrompt"/);
    assert.match(header,/selectionColor: Colors\.yellow/);
    assert.match(header,/maximumLength: 120/);
    assert.match(header,/AnimatedTextCursor \{ input: searchField \}/);
    assert.match(header,/safeSource: searchField/);
    assert.match(header,/onAccepted: library\.submitSearch\(\)/);
    assert.match(header,/onLeftClicked: library\.submitSearch\(\)/);
    assert.match(header,/DOCUMENT TEXT ONLY/);
    assert.match(library,/if \(searchOpen\) searchField\.forceActiveFocus\(\)/);
    // Ordinary, actual loading and approved Open key controls all retain
    // the reader's exact label-glow recipe. Counting only ActionButton
    // would miss OPEN REFERENCE after the canonical Open migration.
    const buttons=[...library.matchAll(/\b(?:ActionButton|LoadingActionButton|OpenButton)\s*\{/g)];
    assert.ok(buttons.length >= 10);
    assert.equal((library.match(/contentGlowIdleOpacity: 0\.70/g)||[]).length,buttons.length);
    for(const button of buttons){
        const body=library.slice(button.index+button[0].length);
        assert.match(body,/^\s*contentGlowEnabled: true\s+contentGlowIdleOpacity: 0\.70\s+contentGlowHoverOpacity: 0\.85\s+contentGlowRadius: 7\s+contentGlowSamples: 9/);
    }
    assert.match(library,/OpenButton\s*\{[^{}]*label: "OPEN REFERENCE"[^{}]*onLeftClicked: library\.openReference\(\)/s);
    assert.match(library,/LoadingActionButton\s*\{[^{}]*id: refresh[^{}]*loadingPhase:library\.indexLifecycle\.phase[^{}]*label: "INDEX"/s);
    assert.doesNotMatch(library,/onTextChanged:\s*library\.submitSearch/);
});


test("both knowledge readers use the single shared worker and discard hidden requests",()=>{
    const library=read("widgets/PrismKnowledgeReader.qml");
    const service=read("services/knowledge/KnowledgeExecution.qml");
    assert.match(library,/clientId: rules \? "rules-reader" : "soul-reader"/);
    assert.match(library,/busy: requestId !== "" \|\| Knowledge\.KnowledgeExecution\.busy/);
    assert.match(library,/receipt\.status !== "READY"/);
    assert.match(library,/body = receipt\.data\.body/);
    assert.match(library,/const reply = receipt\.data\.search/);
    assert.match(library,/const reply = receipt\.data\.asset/);
    assert.match(library,/if \(requestId\) Knowledge\.KnowledgeExecution\.cancel\(clientId, requestId\);\s+requestId = ""; operation = ""/);
    assert.doesNotMatch(library,/\bProcess\s*\{|StdioCollector|worker\.exec|id: deadline/);
    assert.equal((service.match(/\bProcess \{/g)||[]).length,1);
});

test("Notes recognizes bounded standalone knowledge locators without resolving or editing",()=>{
 const P=Function(read("services/knowledge/SourceReference.js").replace(/^\.pragma library\s*/,"")+";return {encode,noteReferences};")();
 const a=P.encode("Meta-Apollo-Logos-Syntagma/AGENTS.md","a".repeat(40),"b".repeat(40),2);
 const b=P.encode("Meta-Apollo-Logos/README.md","a".repeat(40),"c".repeat(40),0);
 const body=["text",a,a,"    "+b,"```",b,"```","prefix "+b,b].join("\n");
 assert.deepEqual(P.noteReferences(body).map(r=>r.value),[a,b]);
 assert.equal(P.noteReferences("x".repeat(65537)).length,0);
 assert.equal(P.noteReferences(Array.from({length:20},(_,i)=>P.encode("Meta-Apollo-Logos/README.md","a".repeat(40),"b".repeat(40),i)).join("\n")).length,16);
 const panel=read("widgets/hub/NoteKnowledgeReferences.qml");
 assert.match(panel,/copyField\.copy\(\)/);
 assert.doesNotMatch(panel,/Process\s*\{|Timer\s*\{|KnowledgeExecution|openUrlExternally|saveNote/);
 assert.match(read("widgets/hub/ApolloHubNotesMini.qml"),/NoteKnowledgeReferences \{/);
});

test("Notes navigation is explicit, scope-bound and owner-routed",()=>{
 const panel=read("widgets/hub/NoteKnowledgeReferences.qml"), shell=read("shell.qml"),reader=read("widgets/PrismKnowledgeReader.qml");
 assert.match(panel,/label: "OPEN SOURCE"/);assert.match(panel,/root.openSource\(root.selected.value\)/);
 assert.equal((shell.match(/return projectorEntry.openKnowledgeReference\(value\)/g)||[]).length,2);
 assert.match(shell, /ProjectorEntryFacade\s*\{\s*id: projectorEntry\s*localOwner: projectorWindow\s*\}/);
 assert.match(shell, /menuOpen: projectorEntry\.menuOpen\s+onToggleRequested: projectorEntry\.toggle\(\)/);
 assert.doesNotMatch(shell, /projectorWindow\.(toggle|openKnowledgeReference)\(/);
 const entry=read("components/ProjectorEntryFacade.qml");
 assert.doesNotMatch(entry, /PanelWindow|Process\s*\{|FileView|requestPosition|geometryStore|Quickshell\.exec/);
 assert.match(reader,/function acceptReference\(value\)/);assert.match(reader,/pendingRouteReference=value;\s*start\("list",\{\}\)/);
 assert.match(reader,/referenceField.text===value\) openReference\(\)/);
 assert.match(reader,/Reference.resolve\(referenceField.text.trim\(\), documents\)/);
 assert.doesNotMatch(panel,/openUrlExternally|KnowledgeExecution|Process\s*\{/);
});
