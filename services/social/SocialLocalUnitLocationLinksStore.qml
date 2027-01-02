pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../components"

// Manual local unit ↔ location relationships, never authority or login state.
Scope {
    id: placement
    property string state: "loading"
    property string errorCode: ""
    property var saved: ({
        schema:"post-apollo.social-local-unit-location-links.v1",
        revision:0, nextId:1, links:[]
    })
    property var pending: null
    property string readText: ""
    property string writeText: ""

    RepeatOperationLifecycle { id: readLifecycle }
    readonly property alias readbackLifecycle: readLifecycle
    function refresh() {
        if (state === "saving" || state === "loading" || reader.running || writer.running || readLifecycle.busy)
            return false;
        state = "loading";
        errorCode = "";
        readText = "";
        if (!readLifecycle.begin("local-read")) return false;
        reader.running = true;
        return true;
    }
    function update(fields) {
        if (state !== "ready" || pending !== null || writer.running || readLifecycle.busy)
            return false;
        readLifecycle.reset();
        pending = Object.assign({}, fields, {expectedRevision:saved.revision});
        state = "saving";
        errorCode = "";
        writeText = "";
        writer.running = true;
        return true;
    }

    function linkToLocation(orgId, functionId, locationId) {
        return update({action:"add", orgId:String(orgId),
                       functionId:String(functionId),
                       locationId:String(locationId)});
    }
    function unlinkFromLocation(linkId) {
        return update({action:"remove", linkId:String(linkId)});
    }

    Process {
        id: reader
        command: ["/usr/bin/python3",
                  Quickshell.shellPath("services/social/SocialLocalUnitLocationLinks.py"),
                  "read"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: placement.readText = String(text || "")
        }
        onExited: function(exitCode) {
            var result = null;
            try { result = JSON.parse(placement.readText); } catch (e) {}
            if (exitCode === 0 && result && result.ok === true
                    && result.document?.schema===placement.saved.schema
                    && Number.isSafeInteger(result.document.revision) && result.document.revision>=0
                    && Array.isArray(result.document.links)) {
                placement.saved = result.document;
                placement.state = "ready";
                placement.errorCode = "";
            } else {
                placement.state = "error";
                placement.errorCode = result && result.error
                    ? result.error : "READ_UNAVAILABLE";
            }
            if (readLifecycle.busy)
                readLifecycle.complete(readLifecycle.ticket,placement.state==="ready"?"success":"failure");
        }
    }
    Process {
        id: writer
        command: ["/usr/bin/python3",
                  Quickshell.shellPath("services/social/SocialLocalUnitLocationLinks.py"),
                  "update"]
        stdinEnabled: true
        stdout: StdioCollector {
            onStreamFinished: placement.writeText = String(text || "")
        }
        onStarted: {
            writer.write(JSON.stringify(placement.pending) + "\n");
            placement.pending = null;
        }
        onExited: function(exitCode) {
            var result = null;
            try { result = JSON.parse(placement.writeText); } catch (e) {}
            if (exitCode === 0 && result && result.ok === true) {
                placement.saved = result.document;
                placement.state = "ready";
                placement.errorCode = "";
            } else {
                placement.state = "error";
                placement.errorCode = result && result.error
                    ? result.error : "SAVE_UNAVAILABLE";
            }
        }
    }
}
