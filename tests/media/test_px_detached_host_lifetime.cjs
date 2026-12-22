const assert=require("node:assert/strict"), fs=require("node:fs"), vm=require("node:vm"), p=require("node:path");
const source=fs.readFileSync(p.join(__dirname,"../../widgets/MediaDeckW.qml"),"utf8");
const close=source.match(/onMenuOpenChanged: \{([\s\S]+?)\n    \}/)[1];
const modules=[["px6","sideMixerOpen"],["px7","rightSidePanelOpen"],["optical","opticalOpen"]];
for(let active=0; active<8; ++active){
    const ctx={menuOpen:false,pendingNativeDockMap:"optical",sharedRadioRecoveryProbed:true,deckQueueOpen:true,
        libraryFolders:{opened:true},resizePreferencesEnabled:true,
        px1Detached:true,px2Detached:true,contextTrayDetached:true,transportMode:"mpd",
        playbackController:{refresh(){throw new Error("close must not start playback or refresh");}},
        Qt:{callLater(){throw new Error("must not recover dock while closed");}}};
    for(let i=0;i<3;++i){const [id,key]=modules[i];ctx[id+"Detached"]=Boolean(active&(1<<i));ctx[key]=true;}
    vm.runInNewContext(close,ctx);
    for(const [id,key] of modules) assert.equal(ctx[key],ctx[id+"Detached"],key);
    for(const id of ["px1","px2","contextTray"]) assert.ok(ctx[id+"Detached"]);
    assert.equal(ctx.pendingNativeDockMap,"");
    assert.equal(ctx.deckQueueOpen,false);
}
for(const id of ["contextTray","px6","px7","optical"])
    assert.ok(source.includes("visible: (deck."+id+"Detached || (deck.menuOpen && stagedDockMap))"));
assert.match(source,/visible: lowerShowing && \(owned \|\| \(deck.menuOpen && stagedDockMap\)\)/);
assert.match(source,/active: moduleFace.showsTransport && \(deck.rightSidePanelCanOpen \|\| deck.px7Detached\)/);
assert.match(source,/active: deck.sideMixerCanOpen \|\| deck.px6Detached/);
assert.match(source,/visible: \(deck.menuOpen \|\| detached\) && socket.visible && !!actual/);
assert.match(source,/internalCordLauncherOwner: !menuOpen/);
assert.match(source,/deckOpen: \(deck.menuOpen[\s\S]*?\|\| \(deck.opticalDetached && opticalHousing.opticalControlsReady\)/);
console.log("PX close retains each detached native owner/transport and connected geometry; dock-only panels and transient main controls still close");
assert.match(source,/TrayHdmiRail\.place\(contextTrayShellWidth/);
assert.match(source,/exposedWidth: deck.trayHardwareExposedWidth/);
assert.match(source,/trayHardwareExposedWidth: contextNativeOwner \? contextTrayShellWidth : contextTray.width/);
assert.match(source,/accepting:contextTrayMotion.ready, dataRole:"tx", dataEpoch:trayUsbExposed \? trayUsbEpoch : 0/);
