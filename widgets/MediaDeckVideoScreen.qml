import QtQuick
import QtQuick.Window
import QtMultimedia
import Quickshell
import Quickshell.Io
import "../components"

Item {
    id: preview
    required property bool deckOpen
    readonly property bool selected: !!media && seated
    property bool seated: false
    property bool showing: false
    property var media: null
    property int epoch: 0
    property string feedback: ""
    readonly property string ticket: selected ? JSON.stringify([epoch,media?.identity ?? ""]) : ""
    // A physical disc can remain seated after STOP invalidates its active
    // playback ticket. Session cue memory tracks the seat generation, while
    // the actual seek still demands the renewed playing/paused scrub ticket.
    property int cueSeatGeneration: 0
    onSelectedChanged: cueSeatGeneration++
    readonly property string cueSeatTicket: selected ? JSON.stringify([cueSeatGeneration,media?.identity ?? ""]) : ""
    readonly property bool playing: player.playbackState === MediaPlayer.PlayingState
    readonly property bool paused: player.playbackState === MediaPlayer.PausedState
    // Only the verified, loaded DVD that owns this preview can seek.
    readonly property string scrubTicket: selected && !starting && (playing || paused)
        && player.seekable && player.duration > 0 && String(player.source) === media?.uri ? ticket : ""
    readonly property real scrubDuration: scrubTicket ? player.duration : 0
    readonly property real scrubPosition: scrubTicket ? player.position : 0
    function seekOwnedDvd(expected, fraction) {
        if (!expected || expected !== scrubTicket || !Number.isFinite(fraction)) return false;
        player.position = Math.round(Math.max(0, Math.min(1, fraction)) * player.duration);
        return true;
    }
    readonly property bool starting: worker.running || CredenzaFilePicker.owns(preview)
    readonly property alias videoSurface: surface
    readonly property alias videoAperture: aperture
    // This is the existing DVD player's audio, not a desktop monitor or
    // a second decoder. No sound device is attached without an exact HDMI
    // seat, a separate output choice, and the verified Play operation.
    // PX9 source control, separate from the receiving PX3 monitor's gain.
    readonly property bool exactPlayingSource: selected && !starting && !!media?.uri
        && String(player.source)===media.uri && (playing || paused)
    readonly property string varispeedTicket: exactPlayingSource ? ticket : ""
    readonly property real playbackRate: player.playbackRate
    readonly property string pitchTreatment: player.pitchCompensationAvailability===MediaPlayer.PitchCompensationAvailability.Available
        ? (player.pitchCompensation ? "pitch preserved" : "pitch follows rate")
        : player.pitchCompensationAvailability===MediaPlayer.PitchCompensationAvailability.AlwaysOn
            ? "pitch preserved by backend" : "backend pitch behavior"
    function setVarispeed(expected,rate) {
        if(!expected||expected!==varispeedTicket||!Number.isFinite(rate)||rate<.5||rate>2)return false;
        if(player.pitchCompensationAvailability===MediaPlayer.PitchCompensationAvailability.Available)
            player.pitchCompensation=false;
        player.playbackRate=rate;
        return Math.abs(player.playbackRate-rate)<.001;
    }
    property int sourceLineLevel: 100
    readonly property string sourceLineTicket: exactPlayingSource && hdmiMonitorAttached ? ticket : ""
    function setSourceLineLevel(expected,percent) {
        if(!expected||expected!==sourceLineTicket||!Number.isInteger(percent)||percent<0||percent>100)return false;
        sourceLineLevel=percent;return true;
    }
    property bool hdmiMonitorAvailable: false
    property bool hdmiMonitorChoosing: false
    property string hdmiMonitorDeviceId: ""
    readonly property int defaultHdmiMonitorGain: 65
    property int hdmiMonitorGain: defaultHdmiMonitorGain
    property bool hdmiMonitorMuted: false
    readonly property var hdmiMonitorOutputs: Array.from(hdmiDevices.audioOutputs)
        .filter(device => !!device.id)
    readonly property string hdmiMonitorTicket: hdmiMonitorDeviceId ? ticket : ""
    readonly property bool hdmiMonitorCanChoose: deckOpen && hdmiMonitorAvailable && selected
    readonly property var hdmiMonitorDevice: exactHdmiDevice(hdmiMonitorDeviceId)
    readonly property bool hdmiMonitorAttached: hdmiMonitorCanChoose && !!hdmiMonitorDevice
        && !!media?.uri && String(player.source) === media.uri
    readonly property string hdmiMonitorStatus: !hdmiMonitorCanChoose ? "SEAT AN HDMI VIDEO DISC"
        : hdmiMonitorDevice ? (playing ? hdmiMonitorDevice.description : "HDMI / PRESS PLAY")
        : "HDMI / CHOOSE AUDIO OUTPUT"

    function exactHdmiDevice(id) {
        if (!id) return null;
        const match=hdmiMonitorOutputs.filter(device=>device.id===id);
        return match.length===1 ? match[0] : null;
    }
    function toggleHdmiMonitorPicker() {
        if (!hdmiMonitorCanChoose) return false;
        hdmiMonitorChoosing=!hdmiMonitorChoosing;
        return true;
    }
    function disconnectHdmiMonitor() {
        // Mute before removing the AudioOutput; never pass a null device
        // to AudioOutput, because Qt treats it as an instruction to use default.
        hdmiMonitorDeviceId="";
        hdmiMonitorChoosing=false;
        hdmiMonitorMuted=false;
        hdmiMonitorGain=defaultHdmiMonitorGain;
    }
    function chooseHdmiMonitor(id) {
        const device=exactHdmiDevice(id);
        if (!hdmiMonitorChoosing || !hdmiMonitorCanChoose || !device) return false;
        hdmiAudio.device=device;
        if (hdmiAudio.device.id !== id) return false;
        hdmiMonitorDeviceId=id;
        hdmiMonitorChoosing=false;
        return true;
    }
    onHdmiMonitorCanChooseChanged: if (!hdmiMonitorCanChoose) disconnectHdmiMonitor()
    onTicketChanged: {
        if (hdmiMonitorDeviceId) disconnectHdmiMonitor();
        sourceLineLevel=100;
        player.playbackRate=1;
        if(player.pitchCompensationAvailability===MediaPlayer.PitchCompensationAvailability.Available)
            player.pitchCompensation=true;
    }
    onHdmiMonitorDeviceChanged: if (hdmiMonitorDeviceId && !hdmiMonitorDevice) disconnectHdmiMonitor()

    MediaDevices { id: hdmiDevices }
    AudioOutput {
        id: hdmiAudio
        objectName: "mediaDeckDvdHdmiAudio"
        muted: !preview.hdmiMonitorAttached || !preview.playing || preview.hdmiMonitorMuted
        volume: preview.hdmiMonitorGain * preview.sourceLineLevel / 10000
    }
    property Item adjacentAperture: null
    property bool trayOnly: false
    property Item trayOnlyAperture: null
    property vector3d displayGrade: Qt.vector3d(0,0,0)
    readonly property bool pictureGradeSupported: GraphicsInfo.api === GraphicsInfo.OpenGL
        || GraphicsInfo.api === GraphicsInfo.Vulkan || GraphicsInfo.api === GraphicsInfo.Direct3D11
        || GraphicsInfo.api === GraphicsInfo.Metal
    readonly property bool pictureGradeActive: pictureGradeSupported && selected && showing
        && (trayOnly ? trayOnlyPresenting : visible)
        && (displayGrade.x !== 0 || displayGrade.y !== 0 || displayGrade.z !== 0)
    // An explicit tray selection never takes over Hi-Fi while tucked or
    // covered. The verified media owner and its playhead stay unchanged.
    readonly property bool trayOnlyPresenting: trayOnly && showing && selected
        && !!trayOnlyAperture && trayOnlyAperture.visible && trayOnlyAperture.width > 0
        && trayOnlyAperture.height > 0 && !!trayOnlyAperture.Window.window
        && trayOnlyAperture.Window.window === aperture.Window.window
    // Optional closed planar cassette pane; its owner alone decides when
    // the mechanism is safe to surrender to video.
    property Item lowerAperture: null
    property Item secondLowerAperture: null
    property Item lowerReference: null
    property Item secondLowerReference: null
    readonly property bool canSpan: !trayOnly && visible && selected && !!media
        && GraphicsInfo.api !== GraphicsInfo.Software

    function apertureInMain(target) {
        if (!canSpan || !target || !target.visible || target.width <= 0 || target.height <= 0
                || !aperture.Window.window || target.Window.window !== aperture.Window.window)
            return Qt.rect(0,0,0,0);
        // mapToItem does not expose dependencies on ancestor geometry.
        for (const anchor of [aperture,target]) {
            for (let part=anchor; part; part=part.parent) {
                const observed = part.x + part.y + part.width + part.height
                    + part.scale + part.rotation;
                if (!Number.isFinite(observed)) return Qt.rect(0,0,0,0);
            }
        }
        const topLeft = target.mapToItem(aperture,0,0);
        const right = target.mapToItem(aperture,target.width,0);
        const bottom = target.mapToItem(aperture,0,target.height);
        const far = target.mapToItem(aperture,target.width,target.height);
        // Reject skewed/open/rotated surfaces. Uniform scaling in the
        // cassette mechanism is fine; the true painted edges set the crop.
        if (Math.abs(right.y-topLeft.y)>.75 || Math.abs(bottom.x-topLeft.x)>.75
                || Math.abs(far.x-right.x)>.75 || Math.abs(far.y-bottom.y)>.75
                || right.x<=topLeft.x || bottom.y<=topLeft.y)
            return Qt.rect(0,0,0,0);
        const x = Math.round(topLeft.x), y = Math.round(topLeft.y);
        return Qt.rect(x,y,Math.round(right.x)-x,Math.round(bottom.y)-y);
    }
    readonly property rect adjacentRect: {
        const rect = apertureInMain(adjacentAperture);
        // Preserve the two-screen policy: outside left with a real gap,
        // never an overlapping or detached fallback tray.
        return rect.width > 0 && rect.height > 0 && rect.x+rect.width < 0
            && rect.y < aperture.height && rect.y+rect.height > 0 ? rect : Qt.rect(0,0,0,0);
    }
    function lowerInMain(target) {
        const rect = apertureInMain(target);
        const tray = adjacentRect;
        const overlapsTray = tray.width > 0 && rect.x < tray.x+tray.width && rect.x+rect.width > tray.x
            && rect.y < tray.y+tray.height && rect.y+rect.height > tray.y;
        return rect.width > 0 && rect.height > 0 && rect.y > aperture.height
            && rect.x < aperture.width && rect.x+rect.width > 0 && !overlapsTray ? rect : Qt.rect(0,0,0,0);
    }
    readonly property rect lowerRect: lowerInMain(lowerAperture)
    readonly property rect secondLowerRect: lowerInMain(secondLowerAperture)
    readonly property bool secondLowerSpanning: secondLowerRect.width > 0
    readonly property bool lowerFrameSpanning: lowerSpanning || secondLowerSpanning
    readonly property rect lowerFrameA: lowerFrameSpanning && lowerReference ? lowerInMain(lowerReference) : lowerRect
    readonly property rect lowerFrameB: lowerFrameSpanning && secondLowerReference ? lowerInMain(secondLowerReference) : secondLowerRect
    readonly property bool traySpanning: adjacentRect.width > 0
    readonly property bool lowerSpanning: lowerRect.width > 0
    readonly property bool spanning: traySpanning || lowerFrameSpanning
    readonly property real spanLeft: Math.min(0,adjacentRect.x,lowerFrameA.x,lowerFrameB.x)
    readonly property real spanTop: Math.min(0,adjacentRect.y,lowerFrameA.y,lowerFrameB.y)
    readonly property real spanRight: Math.max(aperture.width,adjacentRect.x+adjacentRect.width,lowerFrameA.x+lowerFrameA.width,lowerFrameB.x+lowerFrameB.width)
    readonly property real spanBottom: Math.max(aperture.height,adjacentRect.y+adjacentRect.height,lowerFrameA.y+lowerFrameA.height,lowerFrameB.y+lowerFrameB.height)
    function sourceRect(rect) {
        return Qt.rect(rect.x-spanLeft,rect.y-spanTop,rect.width,rect.height);
    }
    readonly property rect traySourceRect: sourceRect(adjacentRect)
    readonly property rect lowerSourceRect: sourceRect(lowerRect)
    readonly property rect secondLowerSourceRect: sourceRect(secondLowerRect)
    readonly property Item spanSource: spanning ? (pictureGradeActive ? gradedSurface : surface) : null

    function dismiss() {
        epoch++;
        if(CredenzaFilePicker.owns(preview))CredenzaFilePicker.cancel(preview,false);
        showing = false;
        seated = false;
        if (worker.running) worker.running = false;
        player.stop();
        player.source = "";
        media = null;
        feedback = "";
    }
    onDeckOpenChanged: if (!deckOpen) dismiss()
    Component.onDestruction:if(CredenzaFilePicker.owns(preview))CredenzaFilePicker.cancel(preview,false)

    function choose() {
        if (!deckOpen || starting || selected) return false;
        const request=++epoch;
        feedback = "";
        const admitted=CredenzaFilePicker.request(preview,{mode:"file",title:"SELECT LOCAL MP4 FOR HI-FI",extensions:["mp4"]},
            urls=>{
                if(!deckOpen||selected||worker.running||request!==epoch)return;
                worker.operation="choose";worker.requestEpoch=request;
                worker.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/hifi_choose_video.py"),"--inspect-uri",urls[0]]);
            },()=>{if(epoch===request)feedback="";});
        if(!admitted)feedback="PICKER UNAVAILABLE";
        return admitted;
    }
    function seatParkedDvd(expected) {
        if (!deckOpen || starting || media || !valid(expected)) return false;
        // The matching Optical desk owner only provides descriptors it
        // ejected itself. Play still re-verifies the local file identity.
        media = expected;
        seated = true;
        return true;
    }
    function seatLocalDvd(expected) {
        if (!deckOpen || selected || starting || !media || media !== expected) return false;
        seated = true;
        return true;
    }
    function canRun(action) {
        return selected && (action === "stop" ? !!media || worker.running
            : action === "play" ? !!media && !playing && !worker.running
            : action === "pause" ? playing : false);
    }
    function run(action) {
        if (!canRun(action)) return false;
        if (action === "stop") {
            epoch++;
            showing = false;
            player.stop();
        } else if (action === "pause") player.pause();
        else {
            worker.operation = "play";
            worker.requestEpoch = epoch;
            worker.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/hifi_choose_video.py"),
                "--verify",media.path,media.identity]);
        }
        return true;
    }
    function valid(row) {
        return row && typeof row.path === "string" && row.path.startsWith("/")
            && typeof row.uri === "string" && row.uri.startsWith("file:///")
            && typeof row.name === "string" && /\.mp4$/i.test(row.name)
            && /^[0-9]+(?::[0-9]+){4}$/.test(row.identity);
    }
    Process {
        id: worker
        objectName:"hifiVideoSelectionWorker"
        property string operation: ""
        property int requestEpoch: -1
        stdout: StdioCollector { id: receipt }
        onExited: code => {
            if (!preview.deckOpen || requestEpoch !== preview.epoch) return;
            if (code !== 0) {
                if (operation === "play") { player.stop(); player.source = ""; preview.showing = false; }
                preview.feedback = code === 1 ? "" : code === 69 ? "PICKER UNAVAILABLE" : "MP4 UNAVAILABLE";
                return;
            }
            let row;
            try { row = JSON.parse(receipt.text); } catch (_) { return; }
            if (!preview.valid(row)) return;
            preview.feedback = "";
            if (operation === "choose") {
                player.stop(); player.source = "";
                preview.epoch++;
                preview.media = Object.freeze(row);
            } else if (preview.media?.identity === row.identity && preview.media?.path === row.path) {
                if (String(player.source) !== row.uri) player.source = row.uri;
                player.play();
            }
        }
    }
    MediaPlayer {
        id: player
        autoPlay: false
        videoOutput: surface
        audioOutput: preview.hdmiMonitorAttached && hdmiAudio.device.id === preview.hdmiMonitorDeviceId
            ? hdmiAudio : null
        onPlaybackStateChanged: {
            if (playbackState === MediaPlayer.PlayingState) preview.showing = true;
        }
        onMediaStatusChanged: {
            if (mediaStatus === MediaPlayer.EndOfMedia) preview.showing = false;
        }
        onErrorOccurred: {
            preview.showing = false;
            preview.feedback = "VIDEO COULD NOT PLAY";
        }
    }
    Rectangle {
        anchors.fill: parent
        color: "#08060a"
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onWheel: wheel => { wheel.accepted = true; }
        }
    }
    Rectangle {
        id: aperture
        anchors.fill: parent
        anchors.topMargin: 22
        anchors.bottomMargin: 20
        visible: preview.selected
        color: "#08060a"
        clip: true
        VideoOutput {
            id: surface
            // Directly reparent the one real VideoOutput, so tray-only
            // presentation also works with the Qt software backend.
            parent: preview.trayOnlyPresenting ? preview.trayOnlyAperture : aperture
            visible: !preview.trayOnly || preview.trayOnlyPresenting
            width: preview.trayOnlyPresenting ? parent.width : preview.spanRight-preview.spanLeft
            height: preview.trayOnlyPresenting ? parent.height : preview.spanBottom-preview.spanTop
            fillMode: preview.spanning ? VideoOutput.PreserveAspectCrop : VideoOutput.PreserveAspectFit
        }
        ShaderEffectSource {
            id: gradeInput
            sourceItem: preview.pictureGradeActive ? surface : null
            hideSource: preview.pictureGradeActive
            live: preview.pictureGradeActive
            visible: false
        }
        MediaDeckPictureGradeEffect {
            id: gradedSurface
            objectName: "mediaDeckGradedVideoSurface"
            parent: surface.parent
            width: surface.width; height: surface.height
            visible: preview.pictureGradeActive
            source: gradeInput
            grade: preview.displayGrade
        }
        Loader {
            anchors.fill: parent
            active: preview.spanning
            sourceComponent: ShaderEffectSource {
                sourceItem: preview.spanSource
                sourceRect: Qt.rect(-preview.spanLeft,-preview.spanTop,aperture.width,aperture.height)
                hideSource: true
            }
        }
    }
    Loader {
        objectName: "mediaDeckLowerVideoCrop"
        parent: active ? preview.lowerAperture : preview
        anchors.fill: parent
        active: preview.lowerSpanning
        visible: active
        sourceComponent: ShaderEffectSource {
            sourceItem: preview.spanSource
            sourceRect: preview.lowerSourceRect
            hideSource: true
        }
    }
    Loader {
        objectName: "mediaDeckSecondLowerVideoCrop"
        parent: active ? preview.secondLowerAperture : preview
        anchors.fill: parent
        active: preview.secondLowerSpanning
        visible: active
        sourceComponent: ShaderEffectSource {
            sourceItem: preview.spanSource
            sourceRect: preview.secondLowerSourceRect
            hideSource: true
        }
    }
    Text {
        x: 2; width: parent.width - 4; height: 18; y: 2
        visible: preview.selected; text: preview.feedback || (preview.media?.name ?? "LOCAL MP4")
            + (preview.hdmiMonitorAttached ? " / HDMI AUDIO" : " / SILENT")
        elide: Text.ElideRight; font.pixelSize: 9; color: Colors.cyan
    }
}
