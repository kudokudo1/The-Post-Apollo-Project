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
                } else {
                    if (!lab.require(!loader.active && loader.item === null, "exhibit released when leaving")) return;
                    clock.stop();
                    console.log("PROJECTOR_NATIVE_PASS");
                    Qt.quit();
                }
            }
        }
    }
}
