import QtQuick
import QtQuick.Window
import Quickshell
import qs.components
import "widgets" as Widgets

ShellRoot {
    Window {
        id: lab
        width: 432
        height: 700
        visible: true
        color: Colors.dark
        property int stage: 0
        property int attempts: 0
        property int pausedFrame: -1
        property string soulAtlasSource: ""
        property int runningSamples: 0
        property int lastRunningFrame: -1
        function find(item, name) {
            if (!item) return null;
            if (item.objectName === name) return item;
            for (const child of item.children || []) {
                const match = find(child, name);
                if (match) return match;
            }
            return null;
        }
        function images(item) {
            let result = [];
            if (item.source !== undefined && String(item.source).indexOf("projector-p42-") >= 0)
                result.push(item);
            for (const child of item.children || []) result = result.concat(images(child));
            return result;
        }
        function require(ok, message) {
            if (!ok) {
                console.error("PROJECTOR_NATIVE_FAIL " + message);
                clock.stop();
                Qt.quit();
            }
            return ok;
        }
        Widgets.PrismSoulReader { id: reader; anchors.fill: parent }
        Timer {
            id: clock
            interval: 150
            running: true
            repeat: true
            onTriggered: {
                if (++lab.attempts > 60) { lab.require(false, "bounded initialization"); return; }
                const loader = lab.find(reader, "prismProjectorExhibitLoader");
                if (!loader) return;
                if (lab.stage === 0) {
                    if (!lab.require(!loader.active, "Orange does not mount artwork")) return;
                    reader.selectSubject("artifact");
                    if (!lab.require(reader.chapterId === "artist-eyes", "first Artifact chapter")) return;
                    reader.selectChapter("projector");
                    lab.stage++;
                } else if (lab.stage === 1) {
                    const exhibit = loader.item;
                    const sample = lab.find(exhibit, "prismProjectorSample");
                    if (!sample) return;
                    const assets = lab.images(sample);
                    if (assets.length !== 11 || assets.some(a => a.status === Image.Loading)) return;
                    if (!lab.require(assets.every(a => a.status === Image.Ready), "all eleven SVG assets decoded")) return;
                    if (!lab.require(sample.width === 96 && sample.beamGlowEnabled, "initial preview")) return;
                    exhibit.selectSize(24);
                    exhibit.glowEnabled = false;
                    lab.stage++;
                } else if (lab.stage === 2) {
                    const sample = lab.find(loader.item, "prismProjectorSample");
                    if (!lab.require(sample && sample.width === 24 && !sample.beamGlowEnabled, "small sample, no glow")) return;
                    reader.stepSize(1);
                    if (!lab.require(reader.sizeLevel === 1 && reader.chapterId === "projector", "local full preserves selection")) return;
                    reader.stepSize(-1);
                    reader.selectChapter("artist-eyes");
                    lab.stage++;
                } else if (lab.stage === 3) {
                    if (!lab.require(!loader.active && loader.item === null, "Projector exhibit released when leaving")) return;
                    reader.selectChapter("the-soul");
                    lab.stage++;
                } else if (lab.stage === 4) {
                    const soul = lab.find(reader, "prismSoulExhibitLoader");
                    const exhibit = soul ? soul.item : null;
                    const sample = lab.find(exhibit, "prismSoulSC10JSample");
                    if (!sample || sample.status === Image.Loading) return;
                    if (!lab.require(sample.status === Image.Ready, "SC10J SVG decoded")) return;
                    if (lab.soulAtlasSource === "") lab.soulAtlasSource = String(sample.source);
                    if (!lab.require(String(sample.source) === lab.soulAtlasSource, "SC10J image source remains stable")) return;
                    if (!lab.require(exhibit.playbackActive, "SC10J playback active when atlas ready")) return;
                    if (lab.lastRunningFrame === exhibit.frameIndex) return;
                    lab.lastRunningFrame = exhibit.frameIndex;
                    if (++lab.runningSamples < 5) return;
                    const toggle = lab.find(exhibit, "prismSoulAnimationToggle");
                    if (!lab.require(toggle !== null, "SC10J toggle exists")) return;
                    toggle.leftClicked(null);
                    lab.pausedFrame = exhibit.frameIndex;
                    lab.stage++;
                } else if (lab.stage === 5) {
                    const exhibit = lab.find(reader, "prismSoulExhibit");
                    const sample = lab.find(exhibit, "prismSoulSC10JSample");
                    if (!lab.require(exhibit && !exhibit.playing && exhibit.frameIndex === lab.pausedFrame, "SC10J stops when disabled")) return;
                    if (!lab.require(sample && sample.status === Image.Ready && String(sample.source) === lab.soulAtlasSource, "paused frame remains decoded")) return;
                    lab.find(exhibit, "prismSoulAnimationToggle").leftClicked(null);
                    lab.stage++;
                } else if (lab.stage === 6) {
                    const exhibit = lab.find(reader, "prismSoulExhibit");
                    if (!lab.require(exhibit && exhibit.playing, "SC10J resumes")) return;
                    if (exhibit.frameIndex === lab.pausedFrame) return;
                    const sample = lab.find(exhibit, "prismSoulSC10JSample");
                    if (!lab.require(sample && sample.status === Image.Ready && String(sample.source) === lab.soulAtlasSource, "resumed frame remains decoded")) return;
                    const artifact = lab.find(reader, "prismSoulArtifact");
                    if (!lab.require(artifact !== null, "Artifact navigation control exists")) return;
                    artifact.rightClicked(null);
                    if (!lab.require(reader.subjectId === "orange" && reader.chapterId === "favorites", "right-click restores prior subject and chapter")) return;
                    lab.stage++;
                } else if (lab.stage === 7) {
                    const soul = lab.find(reader, "prismSoulExhibitLoader");
                    if (!lab.require(soul && !soul.active && soul.item === null, "SC10J released when leaving")) return;
                    const artifact = lab.find(reader, "prismSoulArtifact");
                    artifact.leftClicked(null);
                    if (!lab.require(reader.subjectId === "artifact" && reader.chapterId === "the-soul", "Artifact reopens remembered chapter")) return;
                    artifact.leftClicked(null);
                    if (!lab.require(reader.subjectId === "orange", "second left-click returns")) return;
                    lab.stage++;
                } else {
                    const soul = lab.find(reader, "prismSoulExhibitLoader");
                    if (!lab.require(soul && !soul.active && soul.item === null, "SC10J released after toggle return")) return;
                    clock.stop();
                    console.log("PROJECTOR_NATIVE_PASS");
                    Qt.quit();
                }
            }
        }
    }
}
