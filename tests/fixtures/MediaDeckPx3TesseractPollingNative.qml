import QtQuick
import QtTest
import Quickshell
import "widgets"

ShellRoot {
    id: h
    TestCase { id: pointer; when: false }
    property int phase: 0
    property int turns: 0
    property bool dispatching: false
    property var controller: null
    property int initialTick: 50
    property int nextTick: 60
    MediaDeckW {
        id: deck
        menuOpen: true
        selectedOutput: Quickshell.screens[0]
        panelWidth: Number(Quickshell.env("PA_CONTEXT_WIDTH"))
        panelLeftMargin: 200
        splitHifiPlayers: false
        contextTrayManualOpen: true
        opticalOpen: true
        resizePreferencesEnabled: false
        anchors.top: true; anchors.left: true
    }
    function find(item,name) {
        if (!item) return null;
        if (item.objectName === name) return item;
        for (const child of item.children ?? []) { const hit=find(child,name); if(hit) return hit; }
        return null;
    }
    function findController(item, seen) {
        if (!item || seen.includes(item)) return null;
        seen.push(item);
        if(item.ownedOpticalRoute === true) return item;
        for(const list of [item.data,item.resources,item.children]) {
            for(const child of list ?? []) { const hit=findController(child,seen); if(hit) return hit; }
        }
        return null;
    }
    function fail(message) { console.error("PX3_TESSERACT_POLL_FAIL", phase, message); Qt.exit(1); }
    Timer {
        id: witnessTimer
        running: true; repeat: true; interval: 190
        onTriggered: {
            if(h.dispatching) return;
            if (++h.turns>100) return h.fail("timeout " + JSON.stringify([deck.contextTrayOwnSizeAvailable,deck.layoutBusy,deck.contextTrayOutside,deck.layoutReady,!!h.controller]));
            const slider=h.find(deck.contentItem,"mediaDeckControlTrayOwnSizeTrack");
            const thumb=slider && h.find(slider,"selectorHardwareThumb");
            const owner=h.find(deck.contentItem,"mediaDeckControlTraySizeTrack");
            if(!slider?.visible||!thumb) return;
            switch(h.phase) {
            case 0:
                if(!slider.enabledSlider) return;
                h.controller=h.findController(deck,[]) || h.findController(deck.contentItem,[]);
                if(!h.controller) return h.fail("optical controller not found");
                if(h.controller.activeRequest) return;
                h.initialTick=deck.contextTraySizeTick;
                h.controller.activeRequest={action:"snapshot"};
                h.phase++;
                return;
            case 1:
                if(!slider.enabledSlider || deck.layoutBusy || !deck.contextTrayOwnSizeAvailable)
                    return h.fail("Read-only PX9 snapshot incorrectly disables PX3 track");
                // Physically grab the actual mounted knob while a read-only snapshot exists.
                h.dispatching=true;
                try {
                    const p=thumb.mapToItem(slider,thumb.width/2,thumb.height/2);
                    const d=p.y+slider.handleYForValue(h.nextTick)-slider.handleYForValue(slider.currentValue);
                    pointer.mousePress(slider,p.x,p.y);
                    if(!slider.stepGestureActive) return h.fail("actual thumb did not grab");
                    h.controller.activeRequest=null;
                    h.controller.activeRequest={action:"snapshot"};
                    if(!slider.enabledSlider||!slider.stepGestureActive) return h.fail("snapshot boundary interrupted active thumb");
                    pointer.mouseMove(slider,p.x,d,20,Qt.LeftButton);
                    pointer.mouseRelease(slider,p.x,d);
                } finally { h.dispatching=false; }
                h.phase++;
                return;
            case 2:
                if(deck.contextTraySizeTick===h.initialTick) return h.fail("drag during snapshot did not commit size");
                if(!slider.enabledSlider || deck.layoutBusy || deck.contextTraySizeTick<57 || deck.contextTraySizeTick>63)
                    return h.fail("unsettled resulting size " + deck.contextTraySizeTick);
                h.controller.activeRequest={action:"load"};
                h.phase++;
                return;
            case 3:
                if(slider.enabledSlider || !deck.layoutBusy || deck.requestContextTraySize(50))
                    return h.fail("mutating request no longer blocks layout");
                h.controller.activeRequest={action:"snapshot"};
                h.controller.queuedIntent={action:"load"};
                h.phase++;
                return;
            case 4:
                if(slider.enabledSlider || !deck.layoutBusy) return h.fail("queued mutation no longer blocks layout");
                h.controller.queuedIntent=null;
                h.controller.activeRequest=null;
                deck.layoutDimensionLocked=true;
                h.phase++;
                return;
            case 5:
                if(slider.enabledSlider || deck.requestContextTraySize(50)) return h.fail("dimension lock lost");
                const before=deck.contextTraySizeTick;
                pointer.mouseClick(slider,slider.width/2,slider.height/2,Qt.MiddleButton);
                if(deck.contextTraySizeTick!==before) return h.fail("middle reset bypassed size lock");
                deck.layoutDimensionLocked=false;
                h.phase++;
                return;
            case 6:
                if(!slider.enabledSlider) return;
                pointer.mouseClick(slider,slider.width/2,slider.height/2,Qt.MiddleButton);
                if(deck.contextTraySizeTick!==50 || deck.contextTraySessionSize!==null)
                    return h.fail("middle-click matched midpoint restoration failed");
                if(!deck.requestSizeTick(50)) return h.fail("owner size fixture not writable");
                h.phase++;return;
            case 7:
                if(!owner?.enabledSlider)return;
                pointer.mouseClick(owner,owner.width/2,owner.height/2,Qt.MiddleButton);
                if(deck.sizeTick!==deck.defaultSizeTick) return h.fail("Hi-Fi owner reset failed");
                witnessTimer.stop();
                console.info("PX3_TESSERACT_POLL_PASS",deck.panelWidth);
                Qt.exit(0);
            }
        }
    }
}
