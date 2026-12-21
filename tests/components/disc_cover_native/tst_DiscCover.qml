import QtQuick
import QtTest
import "../../../components" as Art

Item {
    width: 242
    height: 242
    Art.MediaFormatIcon {
        id: icon
        anchors.fill: parent
        undersideLipEnabled: false
    }
    TestCase {
        when: windowShown
        name: "MediaDiscCoverMask"
        readonly property string fixturePng: "iVBORw0KGgoAAAANSUhEUgAAAMAAAADACAIAAADdvvtQAAAB50lEQVR4nO3SwQkAIBDAsBvdzXUH+xAhkAH66OxZcG2eF/A1A5EYiMRAJAYiMRCJgUgMRGIgEgORGIjEQCQGIjEQiYFIDERiIBIDkRiIxEAkBiIxEImBSAxEYiASA5EYiMRAJAYiMRCJgUgMRGIgEgORGIjEQCQGIjEQiYFIDERiIBIDkRiIxEAkBiIxEImBSAxEYiASA5EYiMRAJAYiMRCJgUgMRGIgEgORGIjEQCQGIjEQiYFIDERiIBIDkRiIxEAkBiIxEImBSAxEYiASA5EYiMRAJAYiMRCJgUgMRGIgEgORGIjEQCQGIjEQiYFIDERiIBIDkRiIxEAkBiIxEImBSAxEYiASA5EYiMRAJAYiMRCJgUgMRGIgEgORGIjEQCQGIjEQiYFIDERiIBIDkRiIxEAkBiIxEImBSAxEYiASA5EYiMRAJAYiMRCJgUgMRGIgEgORGIjEQCQGIjEQiYFIDERiIBIDkRiIxEAkBiIxEImBSAxEYiASA5EYiMRAJAYiMRCJgUgMRGIgEgORGIjEQCQGIjEQiYFIDERiIBIDkRiIxEAkBiIxEImBSAxEYiASA5EYiMRAJAYiMRCJgUgMRGIgEgORGIjEQCQGIjEQiYFIDERiIBIDkRiIxEAkBiIxEImBSA4icXyaWRClIQAAAABJRU5ErkJggg=="

        function checkArt(format, detailed, hitX, hitY, outsideX, outsideY) {
            icon.fileName = "fixture." + format
            icon.detailed = detailed
            icon.coverPng = ""
            tryCompare(icon, "status", Image.Ready)
            wait(50)
            const initial = grabImage(icon)
            icon.coverPng = fixturePng
            tryVerify(function() {
                const img = grabImage(icon)
                return img.red(hitX, hitY) === 255 && img.green(hitX, hitY) === 0 && img.blue(hitX, hitY) === 128
            }, 1200)
            const painted = grabImage(icon)
            compare(painted.pixel(121,121), initial.pixel(121,121), "center hardware stays intact")
            compare(painted.pixel(outsideX,outsideY),initial.pixel(outsideX,outsideY),"unprinted material stays intact")
            icon.coverPng = ""
            wait(70)
            compare(grabImage(icon).pixel(hitX,hitY),initial.pixel(hitX,hitY),"fallback art restored")
        }
        function test_full_discs() {
            for (const format of ["mp3", "flac", "ogg", "mp4", "mkv"])
                checkArt(format, true, 185, 121, 121, 3)
        }
        function test_wav_full_and_mini() {
            checkArt("wav", true, 180, 121, 121, 3)
            checkArt("wav", false, 180, 121, 121, 40)
        }
        function test_vinyl_center_label_only() {
            checkArt("opus", true, 170, 119, 200, 119)
            checkArt("opus", false, 170, 119, 200, 119)
        }
        function test_untrusted_url_ignored() {
            icon.coverPng = ""
            icon.fileName = "fixture.mp3"
            tryCompare(icon, "status", Image.Ready)
            verify(!findChild(icon,"mediaFormatDiscCoverPrint").active)
            icon.coverPng = "file:///etc/passwd"
            verify(!findChild(icon,"mediaFormatDiscCoverPrint").active)
        }
    }
}
