import QtQuick
import QtTest
import "../../../widgets" as Deck
import "../../../components"

Item {
    id: stage
    width: 250; height: 130
    Rectangle {
        id: sample
        width: 4 * (802/17) - 2; height: 90
        color: Colors.dark
        Deck.MediaDeckScreenBevel {
            id: bevel
            anchors.fill: parent
            housingPalette: Colors.shelfPlastic
            sceneLight: ({x:.57,y:-.82,ink:Qt.lighter(Colors.shelfPlastic.highlight,1.40)})
            inner: 5
        }
        Deck.MediaDeckActiveScreenGlass {
            anchors.fill: parent; anchors.margins: 5
            borderStrength: 0
        }
        transformOrigin: Item.TopLeft
    }
    TestCase {
        name: "KeyboardScreenBevel"
        when: windowShown
        function test_realBevel_data() {
            return [{tag:"compact",scale:.43},{tag:"standard",scale:.62}];
        }
        function test_realBevel(data) {
            sample.scale=data.scale;
            wait(100);
            const image=grabImage(stage);
            const x=Math.floor(sample.width*data.scale/2);
            const center=image.pixel(x,Math.floor(sample.height*data.scale/2));
            const top=image.pixel(x,0);
            const bottom=image.pixel(x,Math.floor(sample.height*data.scale)-1);
            verify(top.b < center.b,"upper wall is darker than actual glass: "+top+" vs "+center);
            verify(bottom.r > top.r,"lower wall takes existing reflective highlight: "+bottom+" vs "+top);
            compare(bevel.inner,5);
            compare(bevel.bottomInner,5);
            compare(sample.width,4*(802/17)-2);
        }
    }
}
