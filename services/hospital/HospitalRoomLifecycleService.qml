import QtQuick
import Quickshell
import Quickshell.Io
import qs.components

// Source-owned PX Room lifecycle transport, separate from GIO and Trash++
// managed copies. UI state is never source authority. Production must remain
// locked until an independently verified operator grant is available.
Scope {
    id: root

    property string roomId: ""
    property bool active: false
    property bool loading: false
    readonly property var refreshLifecycle: reviewScope === String(roomId||"").trim() && active
        ? reviewLife : ({phase:"idle",progress:-1})
    property string reviewScope:""
    property bool queryStdoutSeen:false
    property bool queryStderrSeen:false
    property bool queryExitSeen:false
    property int queryExitCode:-1
    RepeatOperationLifecycle{id:reviewLife}
    property bool operating: false
    property bool nativeClientInstalled: false
    property string lastError: ""
    property string outcome: ""
    property var review: ({})
    property bool reviewReady: false
    property string pendingAction: ""
    property string pendingRoomId: ""
    property int pendingRevision: -1
    property string pendingDigest: ""

    // A native failure after dispatch is not proof that PX did nothing.
    // This fence is local to this service object's lifetime, NOT durable
    // original-operation custody or an authenticated recovery provider.
    readonly property bool unresolvedOutcome: originalHold.held
    readonly property string unresolvedAction: originalHold.action
    readonly property string unresolvedRoomId: originalHold.room
    readonly property string unknownHoldMessage:
        "HOSPITAL NATIVE HOLD // ORIGINAL " + (unresolvedAction || "ROOM")
        + " OUTCOME UNKNOWN // NO RETRY"
    QtObject {
        id: originalHold
        property bool held: false
        property string action: ""
        property string room: ""
    }

    // Historical shared UI binding name. This is ONLY native transport
    // readiness, NEVER human approval or verified ownership. The C5-H2
    // issuer obtains independent protected Room state and interactive
    // approval, and PX alone commits a one-use signed grant.
    // Do not rely on the legacy user-UID PX preview to request consent.
    readonly property bool permissionReady:
        active && nativeClientInstalled && !unresolvedOutcome

    signal committed(var receipt)
    signal refused(string reason)

    onRoomIdChanged: {
        if(reviewLife.busy)reviewLife.invalidate(reviewLife.ticket);
        reviewReady = false;
        review = ({});
        if (!unresolvedOutcome && !operating) {
            outcome = "";
            lastError = "";
        }
    }
    onActiveChanged: {
        if (!active) {
            if(reviewLife.busy)reviewLife.invalidate(reviewLife.ticket);
            reviewReady = false;
            nativeClientInstalled = false;
        } else {
            Qt.callLater(function() { root.probeNativeClient(); });
        }
    }

    readonly property string nativeClientPath:
        "/usr/libexec/post-apollo/hospital/hospital-room-request"

    function probeNativeClient() {
        if (!active || nativeProbe.running || operating || unresolvedOutcome)
            return false;
        nativeClientInstalled = false;
        try {
            nativeProbe.exec([nativeClientPath, "--check"]);
            return true;
        } catch (error) {
            nativeClientInstalled = false;
            lastError = "HOSPITAL BACKEND NOT READY // NATIVE CLIENT NOT INSTALLED";
            return false;
        }
    }

    // Fixed read-only native executable. It opens only PX's approved
    // protected writer socket with owner/peer UID and config checks.
    // No fallback to desktop-owned hospital.db or old px hospital CLI.
    readonly property string nativeReadPath:
        "/usr/libexec/post-apollo/hospital/hospital-room-read"

    function refresh() {
        const id = String(roomId || "").trim();
        if (!active || loading || operating || queryProcess.running
                || !/^[A-Za-z0-9._:/-]{1,160}$/.test(id))
            return false;
        reviewReady = false;
        review = ({});
        if (!unresolvedOutcome) lastError = "";
        reviewScope=id;
        reviewLife.begin(id);
        queryStdoutSeen=false;queryStderrSeen=false;queryExitSeen=false;queryExitCode=-1;
        queryProcess.outputText="";queryProcess.errorText="";
        loading = true;
        if (!nativeClientInstalled && !nativeProbe.running)
            probeNativeClient();
        try {
            queryProcess.exec([nativeReadPath, "review", id]);
        } catch (error) {
            reviewLife.complete(reviewLife.ticket,"failure");
            loading = false;
            reviewReady = false;
            if (!unresolvedOutcome) lastError = "HOSPITAL BACKEND NOT READY // PROTECTED ROOM READER UNAVAILABLE";
            return false;
        }
        return true;
    }

    // Called only after two exact-Room UI gestures. The request contains
    // action + Room ID, never a desktop graph digest, grant or permission.
    // The installed issuer independently performs a protected source
    // PREPARE, rechecks operator + seat + Polkit + retention, then commits.
    // A missing/stale legacy PX review must not spoof or veto that authority.
    function execute(action, witness) {
        const room = String(roomId || "").trim();
        if (unresolvedOutcome) {
            lastError = unknownHoldMessage;
            refused(lastError);
            return false;
        }
        if (!active || !nativeClientInstalled || operating
                || executeProcess.running
                || (action !== "TRASH" && action !== "RESTORE")
                || !/^[A-Za-z0-9._:/-]{1,160}$/.test(room)) {
            lastError = "HOSPITAL NATIVE HOLD // REQUEST PATH NOT VERIFIED";
            refused(lastError);
            return false;
        }
        pendingAction = action;
        pendingRoomId = room;
        pendingDigest = "";
        pendingRevision = -1;
        operating = true;
        outcome = "NATIVE APPROVAL REQUESTED // " + action;
        lastError = "";
        try {
            executeProcess.exec([nativeClientPath, action, room]);
            return true;
        } catch (error) {
            // exec() threw after handing off to the process API; the
            // UI has no authoritative proof that no operation was sent.
            completion.unknown();
            return false;
        }
    }

    // This status check cannot authorize a Room. The native executable
    // itself verifies its ROOT-owned inode and the ROOT-owned issuer socket;
    // production still requires the separate issuer/PX service installation.
    Process {
        id: nativeProbe
        property string outputText: ""
        stdout: StdioCollector {
            onStreamFinished: nativeProbe.outputText = String(this.text || "")
        }
        onExited: function(code, status) {
            const output = nativeProbe.outputText;
            nativeProbe.outputText = "";
            let installed = false;
            try {
                if (Number(code) === 0) {
                    const payload = JSON.parse(output || "{}");
                    installed = payload.schema === "postapollo.hospital.native-client.v1"
                        && payload.status === "INSTALLED";
                }
            } catch (error) {
                installed = false;
            }
            root.nativeClientInstalled = installed;
        }
    }

    function finishReview() {
        if (!queryStdoutSeen || !queryStderrSeen || !queryExitSeen || !loading) return;
        const exact=reviewLife.ticket;
        const output=queryProcess.outputText;
        const error=queryProcess.errorText;
        queryProcess.outputText="";queryProcess.errorText="";
        loading=false;
        if(!exact || !active || exact.scope!==String(roomId||"").trim()) {
            if(exact)reviewLife.invalidate(exact);
            return;
        }
        try {
            if(queryExitCode!==0 || String(error).trim())
                throw new Error("HOSPITAL BACKEND NOT READY // PROTECTED ROOM REVIEW UNAVAILABLE");
            const payload=JSON.parse(output);
            if(String(payload.roomId||"") !== exact.scope
                    || !/^[0-9a-f]{64}$/.test(String(payload.digest || ""))
                    || !Number.isSafeInteger(payload.revision)
                    || (payload.state !== "ACTIVE" && payload.state !== "TRASHED")
                    || !Array.isArray(payload.blockers))
                throw new Error("PX EXACT ROOM REVIEW MISMATCH");
            review=payload;
            reviewReady=true;
            if (!root.unresolvedOutcome) root.lastError = "";
            reviewLife.complete(exact,"success");
        }catch(e){
            review=({});reviewReady=false;
            if (!root.unresolvedOutcome) root.lastError = "HOSPITAL BACKEND NOT READY // "
                + (String(e).includes("PROTECTED ROOM REVIEW")
                   ? "PROTECTED ROOM REVIEW UNAVAILABLE"
                   : "PROTECTED REVIEW FORMAT REFUSED");
            reviewLife.complete(exact,"failure");
        }
    }
    Process {
        id: queryProcess
        property string outputText: ""
        property string errorText: ""
        stdout: StdioCollector {
            onStreamFinished:{queryProcess.outputText=String(text||"");root.queryStdoutSeen=true;root.finishReview();}
        }
        stderr: StdioCollector {
            onStreamFinished:{queryProcess.errorText=String(text||"");root.queryStderrSeen=true;root.finishReview();}
        }
        onExited:function(code,status){root.queryExitCode=Number(status)===0?Number(code):-1;root.queryExitSeen=true;root.finishReview();}
    }

    // Internal completion logic shared by the actual native Process exit.
    // Neither a malformed frame nor nonzero exit distinguishes no-effect
    // from lost acknowledgement. Keep the first local action and Room;
    // never replace it with a later selection or read-only refresh.
    QtObject {
        id: completion
        function unknown() {
            if (!root.operating || root.unresolvedOutcome)
                return;
            originalHold.action = root.pendingAction;
            originalHold.room = root.pendingRoomId;
            originalHold.held = true;
            root.operating = false;
            root.reviewReady = false;
            root.review = ({});
            root.lastError = root.unknownHoldMessage;
            root.outcome = root.unknownHoldMessage;
            root.refused(root.lastError);
        }
        function finish(code, status, result) {
            if (!root.operating || root.unresolvedOutcome)
                return;
            let payload;
            try {
                if (Number(code) !== 0 || Number(status) !== 0)
                    throw new Error("PROTECTED ISSUER OUTCOME UNVERIFIED");
                payload = JSON.parse(result || "{}");
                if (payload.schema !== "postapollo.connections.hospital-native-issuer-response.v1"
                        || payload.status !== "COMMITTED"
                        || payload.action !== root.pendingAction
                        || payload.roomId !== root.pendingRoomId
                        || !Number.isSafeInteger(payload.revision)
                        || payload.revision <= 0
                        || payload.originalPreserved !== true
                        || payload.burnAllowed !== false)
                    throw new Error("PROTECTED COMMIT RECEIPT IDENTITY MISMATCH");
            } catch (e) {
                unknown();
                return;
            }
            root.operating = false;
            root.pendingAction = "";
            root.pendingRoomId = "";
            root.pendingRevision = -1;
            root.pendingDigest = "";
            root.reviewReady = false;
            root.review = ({});
            root.lastError = "";
            root.outcome = "PROTECTED PX // "
                + (payload.action === "TRASH" ? "TRASHED" : "RESTORED")
                + " // RECEIPT CONFIRMED";
            root.committed(payload);
        }
    }

    Process {
        id: executeProcess
        property string outputText: ""
        property string errorText: ""
        stdout: StdioCollector {
            onStreamFinished: executeProcess.outputText = String(this.text || "")
        }
        stderr: StdioCollector {
            onStreamFinished: executeProcess.errorText = String(this.text || "")
        }
        onExited: function(code, status) {
            const result = executeProcess.outputText;
            executeProcess.outputText = "";
            executeProcess.errorText = "";
            completion.finish(code, status, result);
        }
    }
}
