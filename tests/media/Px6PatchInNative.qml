import QtQuick
import Quickshell
import "widgets"
ShellRoot {
 id: root
 readonly property bool modeOnly: Quickshell.env("PA_TEST_PX6_MODE_ONLY") === "1"
 property int phase: 0
 property int ticks: 0
 onPhaseChanged: console.info("PX6_PATCH_PHASE",phase)
 property point dockPoint
 property bool fixtureSourceAttested:false
 function retainFixtureSourceEpoch() {
    if(!fixtureSourceAttested)return;
    const registry=deck.patchRegistry, out="optical:line-out", epoch=Quickshell.env("PA_TEST_OPTICAL_EPOCH");
    if (registry.current(out) && registry.current(out).audioEpoch!==epoch)
        registry.rows=registry.rows.map(n=>n.id===out ? Object.assign({},n,{audioEpoch:epoch}) : n);
 }
 Connections {
    target: deck.patchRegistry
    function onRowsChanged(){root.retainFixtureSourceEpoch()}
 }
 MediaDeckW {
    id: deck
    menuOpen: true
    selectedOutput: Quickshell.screens[0]
    panelLeftMargin: Math.round(screen.width * 0.25)
    panelWidth: screen.width < 1500 ? 355 : 430
    anchors.top: true
    anchors.left: true
    splitHifiPlayers: false
    pxNativeDetachAvailable: true
    sideMixerOpen: true
    opticalOpen: true
 }
 MediaDeckApolloSongAnalog {
    id: cable
    cordId: "native-px6-patch-witness"
    sourceScreen: deck.screen
    registry: deck.patchRegistry
    initialA: Qt.point(320,120)
    initialB: Qt.point(420,120)
 }
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children??[]){const f=find(c,n);if(f)return f;}return null;}
 function fail(text) { console.error("PX6_PATCH_IN_UI_FAIL " + text); Qt.exit(1); }
 Timer {
    interval: 110
    running: true
    repeat: true
    onTriggered: {
      const out = "optical:line-out", dest = "px6:patch-in";
      const registry = deck.patchRegistry;
      const row = registry.current(dest), neighbor = registry.current("px6:main-mix-out");
      if (++root.ticks > 150) {
        root.fail("timeout " + root.phase + " socket=" + JSON.stringify([row?.id,row?.visible,row?.role,row?.point,registry.current(out)?.visible])
                  + " speaker=" + deck.px6ChannelSurface?.patchTicket
                  + " linked=" + deck.px6PatchLinked + " requested=" + deck.px6PatchInputMode + " active=" + deck.px6PatchActiveMode + " request="+ deck.px6PatchRequest
                  + " attempt="+ deck.px6PatchAttempt + " inflight="+ deck.px6PatchInFlight + " worker="+ deck.px6PatchLastStatus);
        return;
      }
      switch(root.phase) {
       case 0:
        if (!deck.px6ChannelSurface?.patchTicket || !row?.visible || !neighbor?.visible || !registry.current(out)?.visible) return;
        if (row.role !== "in" || row.audioSignal !== "stereo" || row.point.x - neighbor.point.x < 9)
            return root.fail("wrong role or overlapping bottom collars");
        root.dockPoint = row.jointPoint;
        if (!root.modeOnly) deck.toggleNativeSidecarDetach(false);
        root.phase++;
        return;
       case 1:
        if (!row?.visible || !deck.px6ChannelSurface?.patchTicket) return;
        if (!root.modeOnly && (!deck.px6Detached || Math.hypot(row.jointPoint.x-root.dockPoint.x,row.jointPoint.y-root.dockPoint.y)<8)) return;
        // Seed the attested actual Optical producer already running on this
        // private PipeWire graph; the real registry and complete cord owner
        // must publish the pair themselves, not a test-supplied audio claim.
        // This disposable provider uses an independently locked real audio
        // export, not the deck's ordinary player process. Preserve its
        // synthetic observation through actual geometry republication.
        root.fixtureSourceAttested=true;
        root.retainFixtureSourceEpoch();
        if (!registry.attach(cable.firstId, out, "cable")) return root.fail("output claim");
        cable.endpointA.socketKey = out;
        if (deck.px6PatchRequest) return root.fail("one end armed");
        if (!registry.attach(cable.secondId, dest, "cable")) return root.fail("input claim");
        cable.endpointB.socketKey = dest;
        root.phase++;
        return;
       case 2:
        if (!deck.px6PatchLinked || deck.px6PatchActiveMode!=="stereo") return;
        if (!deck.px6ChannelSurface.patchActive) return root.fail("readout never enabled");
        const menu=root.find(deck.contentItem,"mediaDeckPx6SystemMenu");
        if(!menu?.ready)return;
        menu.openInputMode();menu.inputIndex=2;menu.select();
        if(deck.px6PatchInputMode!=="stereo"||menu.inputStatus!=="NOT WIRED")return root.fail("split wrongly admitted");
        menu.inputIndex=0;menu.select();
        root.phase=4;return;
       case 4:
        if (deck.px6PatchActiveMode!=="mono") return;
        if (!cable.endpointA.hasClaim || !cable.endpointB.hasClaim) return root.fail("mode lost physical seat");
        const menu=root.find(deck.contentItem,"mediaDeckPx6SystemMenu");
        if(!menu?.ready)return;
        menu.openInputMode();menu.inputIndex=1;menu.select();
        root.phase=5;return;
       case 5:
        if (deck.px6PatchActiveMode!=="stereo") return;
        cable.channelMode="mono";
        root.phase=6;return;
       case 6:
        if (deck.px6PatchActiveMode!=="mono") return;
        root.fixtureSourceAttested=false;
        registry.detach(cable.secondId);
        cable.endpointB.socketKey = "";
        root.phase=3;
        return;
       case 3:
        if (deck.px6PatchLinked || deck.px6PatchRequest || deck.px6PatchActiveMode) return;
        console.info("PX6_PATCH_IN_UI_PASS", deck.screen.width); Qt.exit(0);
      }
    }
 }
}
