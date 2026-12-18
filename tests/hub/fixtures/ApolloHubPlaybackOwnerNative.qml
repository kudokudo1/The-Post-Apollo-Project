// Copy to checkout root for an isolated display/temporary home; no player.
import QtQuick
import Quickshell
import "widgets"
import "services/hub"

ShellRoot {
    id: test
    MediaDeckW { id: deck; menuOpen: false }
    ApolloHubLiveBridge { id: hub; mediaControllerSource: deck.hubMediaController }
    function check(yes, reason) {
        if (!yes) throw Error("HUB_PLAYBACK_OWNER_FAIL " + reason);
    }
    function observe(owner, title) {
        owner.pendingAction = "snapshot";
        owner.snapshot = {session:{backend:"mpd",state:"playing",observed:true,ownedByController:true,
                                  current:{title:title,artist:"TEST",queueId:"5"}}};
        owner.pendingAction = "";
    }
    Timer {
        interval: 100
        running: true
        onTriggered: {
            try {
                const owned = deck.playbackController;
                test.check(owned?.ownedHifiRoute && hub.mediaControllerSource === owned, "initial owned route");
                test.observe(owned,"OWNED CURRENT");
                test.check(hub.mpdSnapshot.title === "OWNED CURRENT", "observe exact playing source");
                deck.catalogSource = "youtube";
                const shared = deck.headless;
                test.check(shared !== owned && !shared.ownedHifiRoute, "catalog route is independent");
                test.observe(shared,"BROWSER CANNOT STEAL HUB");
                test.check(hub.mediaControllerSource === owned && hub.mpdSnapshot.title === "OWNED CURRENT",
                           "browser changes do not retarget Hub or overwrite observations");

                const expected = {source:"local-mpd",kind:"track",id:"test.ogg"};
                deck.pendingLoadController = shared;
                deck.pendingLoadRef = expected;
                deck.finishBrowserLoad(shared,{source:"local-mpd",kind:"track",id:"wrong.ogg"});
                test.check(hub.mediaControllerSource === owned, "mismatched receipt not adopted");
                deck.pendingLoadController = shared;
                deck.pendingLoadRef = expected;
                deck.finishBrowserLoad(shared,expected);
                test.check(hub.mediaControllerSource === shared && hub.mediaObservedAtMs === 0,
                           "matched receipt switches observation without inheriting stale freshness");
                test.observe(shared,"CONFIRMED SHARED");
                test.check(hub.mpdSnapshot.title === "CONFIRMED SHARED", "Hub follows confirmed route");
                console.error("HUB_PLAYBACK_OWNER_NATIVE_PASS");
                Qt.quit();
            } catch(error) {
                console.error(String(error));
                Qt.exit(1);
            }
        }
    }
}
