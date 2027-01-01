import QtQuick
import Quickshell
import Quickshell.Io

// Unmounted per-shell host. Only explicit callers launch the fixed worker;
// nothing here reads or saves on load, scene changes, drop, or reset.
Scope {
    id: bridge
    readonly property bool busy: !!request.pending
    signal finished(int ticket, string operation, var result)

    function proveCassette(folder) {
        return request.start({action:"prove-cassette", folder});
    }
    function saveTake(uri, identity, pose, diameter, savedId = null) {
        return request.start({action:"save", receipt:{kind:"take", uri, identity},
            pose:request.poseFor(pose), size:diameter, savedId});
    }
    function saveOpticalWritten(receipt,pose,diameter,savedId=null) {
        if (receipt?.kind!=="optical-written") return 0;
        return request.start({action:"save",receipt,pose:request.poseFor(pose),size:diameter,savedId});
    }
    function savePhoto(receipt,pose,diameter,savedId=null){
        if(receipt?.kind!=="photo")return 0;
        return request.start({action:"save",receipt,pose:request.poseFor(pose),size:diameter,savedId});
    }
    function photoPreview(row){
        if(row?.receipt?.kind!=="photo")return 0;
        return request.start({action:"photo-preview",id:row.id,receipt:row.receipt,pose:request.poseFor(row.pose),size:row.size});
    }
    function saveCassette(folder, identity, pose, scale, savedId = null) {
        return request.start({action:"save", receipt:{kind:"cassette", folder, identity},
            pose:request.poseFor(pose), size:scale, savedId});
    }
    function loadSaved(screens) {
        if (!screens || !Number.isInteger(screens.length) || screens.length > 32) return 0;
        return request.start({action:"restore", displays:Array.from(screens, screen => ({
            output:screen?.name, screenWidth:screen?.width, screenHeight:screen?.height
        }))});
    }
    function forgetTake(row) { return forgetPlacement(row,"take"); }
    function forgetCassette(row) { return forgetPlacement(row,"cassette"); }
    function forgetPlacement(row,kind) {
        if (!row || !["take","cassette","optical-written","photo"].includes(kind) || row.receipt?.kind!==kind) return 0;
        return request.start({action:"forget", id:row.id, receipt:row.receipt,
            pose:request.poseFor(row.pose), size:row.size});
    }

    QtObject {
        id: request
        property var pending: null
        property int sequence: 0
        function poseFor(pose) {
            return {output:pose?.output, screenWidth:pose?.screenWidth, screenHeight:pose?.screenHeight,
                x:pose?.x, y:pose?.y};
        }
        function start(packet) {
            if (bridge.busy || worker.running || !Quickshell.dataDir) return 0;
            const encoded = JSON.stringify(packet);
            if (encoded.length > 16000) return 0;
            const ticket = ++sequence;
            pending = {ticket, action:packet.action, encoded};
            deadline.restart();
            worker.running = true;
            return ticket;
        }
        function complete(result) {
            if (!pending) return;
            const exact = pending;
            pending = null;
            deadline.stop();
            bridge.finished(exact.ticket, exact.action, result);
        }
    }
    Timer {
        id: deadline
        interval: 5000
        onTriggered: {
            // Atomic replacement may have happened before the worker replied.
            // The caller must reread before retrying a write.
            const mutation = request.pending?.action === "save" || request.pending?.action === "forget";
            request.complete({state:mutation ? "outcome-unknown" : "timeout"});
            worker.running = false;
        }
    }
    Process {
        id: worker
        command: ["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/media/desktop_media_bridge.py")]
        clearEnvironment: true
        environment: ({
            HOME: null, XDG_STATE_HOME: null,
            POST_APOLLO_QS_DATA_DIR: Quickshell.dataDir
        })
        stdinEnabled: true
        onStarted: if (request.pending) worker.write(request.pending.encoded + "\n")
        stdout: StdioCollector { id: response }
        onExited: code => {
            let result = {state:"refused"};
            try {
                const doc = JSON.parse(response.text);
                const expected = {"prove-cassette":["verified","source-unavailable"],
                    save:["saved"], restore:["restored"], forget:["forgotten"],"photo-preview":["photo-ready"]};
                if (code === 0 && expected[request.pending?.action]?.includes(doc?.state))
                    result = doc;
            } catch (_) {}
            request.complete(result);
        }
    }
}
