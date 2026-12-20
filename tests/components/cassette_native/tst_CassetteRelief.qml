import QtQuick
import QtTest
import "../../../components" as Components

Item {
    width: 360
    height: 220
    Rectangle { anchors.fill: parent; color: "#37e519" }
    Components.MediaCassetteArtwork {
        id: art
        objectName: "cassetteReliefUnderTest"
        width: 280; height: 165
        frontOn: true
    }

    TestCase {
        name: "CassetteRelief"
        when: windowShown
        function test_apertures_data() {
            return [{tag:"apollo", palette:"apollo"}, {tag:"retro-apollo", palette:"retro-apollo"}]
        }
        function test_apertures(data) {
            art.cassettePalette = data.palette
            const relief = findChild(art, "mediaCassetteMoldedDepth")
            verify(relief !== null)
            tryCompare(relief, "status", Image.Ready)
            tryVerify(function() { return grabImage(art).pixel(130, 128).a > 0.9 })
            const snapshot = grabImage(art)
            for (const point of [[73,140], [97,138], [163,138], [187,140]]) {
                verify(Qt.colorEqual(snapshot.pixel(point[0],point[1]), "#37e519"), "background shows through " + point)
            }
            verify(!Qt.colorEqual(snapshot.pixel(130,128), "#37e519"), "center screw stays solid")
            verify(!Qt.colorEqual(snapshot.pixel(115,139), "#37e519"), "trapezoid material stays solid between holes")
        }
    }
}
