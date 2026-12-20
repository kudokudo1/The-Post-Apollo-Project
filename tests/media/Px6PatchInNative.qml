import QtQuick
import Quickshell
import "widgets"
ShellRoot {
 id: root
 property int phase: 0
 property int ticks: 0
 property point dockPoint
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
        root.fail("timeout " + root.phase + " socket=" + JSON.stringify(row)
                  + " speaker=" + deck.px6ChannelSurface?.patchTicket
                  + " linked=" + deck.px6PatchLinked);
        return;
      }
      switch(root.phase) {
       case 0:
        if (!deck.px6ChannelSurface?.patchTicket || !row?.visible || !neighbor?.visible || !registry.current(out)?.visible) return;
        if (row.role !== "in" || row.audioSignal !== "stereo" || row.point.x - neighbor.point.x < 9)
            return root.fail("wrong role or overlapping bottom collars");
        root.dockPoint = row.jointPoint;
        deck.toggleNativeSidecarDetach(false);
        root.phase++;
        return;
       case 1:
        if (!deck.px6Detached || !row?.visible || !deck.px6ChannelSurface?.patchTicket) return;
        if (Math.hypot(row.jointPoint.x-root.dockPoint.x,row.jointPoint.y-root.dockPoint.y)<8) return;
        // Seed the attested actual Optical producer already running on this
        // private PipeWire graph; the real registry and complete cord owner
        // must publish the pair themselves, not a test-supplied audio claim.
        registry.rows = registry.rows.map(n => n.id === out ? Object.assign({},n,{
           audioEpoch: Quickshell.env("PA_TEST_OPTICAL_EPOCH")}) : n);
        if (!registry.attach(cable.firstId, out, "cable")) return root.fail("output claim");
        cable.endpointA.socketKey = out;
        if (deck.px6PatchRequest) return root.fail("one end armed");
        if (!registry.attach(cable.secondId, dest, "cable")) return root.fail("input claim");
        cable.endpointB.socketKey = dest;
        root.phase++;
        return;
       case 2:
        if (!deck.px6PatchLinked) return;
        if (!deck.px6ChannelSurface.patchActive) return root.fail("readout never enabled");
        registry.detach(cable.secondId);
        cable.endpointB.socketKey = "";
        root.phase++;
        return;
       case 3:
        if (deck.px6PatchLinked || deck.px6PatchRequest) return;
        console.info("PX6_PATCH_IN_UI_PASS", deck.screen.width); Qt.exit(0);
      }
    }
 }
}
